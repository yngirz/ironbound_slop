extends Node

signal changed
signal unread_changed

const Network = preload("res://scripts/friends_network.gd")
const Trades = preload("res://scripts/friends_trade.gd")
const C = preload("res://scripts/catalog.gd")
const PROFILE_PATH := "user://ironbound_friends.json"
const HISTORY_LIMIT := 60
const GROUP_LIMIT := 16
const GROUP_SIZE := 8
var path := PROFILE_PATH
var data: Dictionary
var network: Node
var trades := Trades.new()
var game
var store
var notice := ""
var last_online := {}
var profile_timer := 0.0
var last_snapshot := ""

func _ready() -> void:
	load_profile()
	network = Network.new()
	network.local_id = data.id
	network.secret = data.secret
	network.contacts = data.contacts
	network.port = data.port
	network.paired.connect(on_pair)
	network.invitation_failed.connect(func():
		notice = "Не удалось связаться с другом. Проверь код и доступность его адреса."
		changed.emit())
	network.presence_changed.connect(on_presence)
	network.received.connect(on_receive)
	add_child(network)
	trades.game = game
	trades.store = store
	trades.network = network
	if data.enabled:
		start_network(data.port)

func load_profile() -> void:
	data = {"id":Network.token(),"secret":Network.token(),"profile":{"nick":"Странник","status":"","avatar":0},
		"contacts":{},"groups":{},"history":{},"deletedGroups":{},"enabled":false,"port":Network.DEFAULT_PORT,
		"unread":{"direct":{},"groups":{},"invites":{},"friends":{}}}
	for candidate in [path,path+".bak"]:
		var file := FileAccess.open(candidate,FileAccess.READ)
		if file == null or file.get_length() > 4_000_000:
			continue
		var stored: Variant = JSON.parse_string(file.get_as_text())
		if not stored is Dictionary or not Network.valid_token(stored.get("id")) or not Network.valid_token(stored.get("secret")):
			continue
		for key in ["profile","contacts","groups","history"]:
			if stored.get(key) is Dictionary:
				data[key] = stored[key]
		if stored.get("deletedGroups") is Dictionary:
			for id in stored.deletedGroups.keys().slice(-128):
				var deletion: Variant = stored.deletedGroups[id]
				if Network.valid_token(id) and deletion is Dictionary and Network.valid_token(deletion.get("host")) and deletion.get("members") is Array:
					data.deletedGroups[id] = {"host":deletion.host,"members":deletion.members.filter(
						func(member): return Network.valid_token(member)).slice(0,GROUP_SIZE)}
		if stored.get("unread") is Dictionary:
			for key in data.unread:
				if stored.unread.get(key) is Dictionary:
					for id in stored.unread[key]:
						var count: Variant = stored.unread[key][id]
						if Network.valid_token(id) and (count is int or count is float) and count > 0:
							data.unread[key][id] = clampi(int(count),1,999)
		data.id = stored.id
		data.secret = stored.secret
		data.profile = clean_profile(data.profile)
		data.enabled = stored.get("enabled") == true
		if stored.get("port") is float or stored.get("port") is int:
			data.port = clampi(int(stored.port),1024,65535)
		break

func save_profile() -> void:
	if store.write_snapshot(data,path) != OK:
		notice = "Не удалось сохранить профиль друзей."

func start_network(port: int) -> bool:
	var result: Error = network.listen_at(port)
	if result != OK:
		notice = "Порт %d недоступен. Выбери другой." % port
		changed.emit()
		return false
	data.port = port
	data.enabled = true
	notice = "Сеть включена. Скопируй код для друга или введи его код."
	save_profile()
	changed.emit()
	return true

func stop_network() -> void:
	network.stop()
	data.enabled = false
	save_profile()
	notice = "Сеть выключена."
	changed.emit()

func update_profile(nick: String, status: String, avatar: int) -> void:
	data.profile = clean_profile({"nick":nick,"status":status,"avatar":avatar})
	save_profile()
	broadcast_profile()
	notice = "Профиль сохранён."
	changed.emit()

func clean_profile(raw: Dictionary) -> Dictionary:
	var nick := line(raw.get("nick"),24)
	return {"nick":nick if not nick.is_empty() else "Странник","status":line(raw.get("status"),72),
		"avatar":clampi(int(raw.avatar),0,C.HERO_IDS.size()-1) if raw.get("avatar") is float or raw.get("avatar") is int else 0,
		"costume":clampi(int(raw.costume),0,2) if raw.get("costume") is int or raw.get("costume") is float else 0}

static func line(value: Variant, max_chars: int) -> String:
	if not value is String:
		return ""
	return value.replace("\r"," ").replace("\n"," ").replace("\t"," ").strip_edges().left(max_chars)

func stats_text() -> String:
	var data_save: Dictionary = game.s
	var records: Dictionary = data_save.friend_records
	return "Победы: %d  ·  Уровень профиля: %d\nЛокация %d из 10  ·  %s\nАктивная игра: %d ч %02d мин\nБоссов побеждено: %d  ·  Отступлений: %d\nРекорд босса (обычная): %s\nРекорд босса (хардкор): %s" % [
		data_save.total,game.profile_level(),int(data_save.stage)+1,game.difficulty_name(),
		int(data_save.activeTime/3600),int(data_save.activeTime/60)%60,
		records.get("bosses",0),records.get("wipes",0),record_label(records,"normal"),record_label(records,"hardcore")]

func profile_summary() -> Dictionary:
	var records: Dictionary = game.s.friend_records
	return {"location":"Цепочка боссов" if game.s.abyss else "%d · %s" % [game.s.stage+1,C.ZONES[game.s.stage]],
		"difficulty":game.difficulty_name(),
		"profile_level":str(game.profile_level()),"profile_xp":"%d / %d" % [game.profile_level_progress(),game.profile_level_goal()],
		"abyss":game.abyss_record_label(),
		"bosses":str(records.bosses),
		"normal":record_label(records,"normal"),"hardcore":record_label(records,"hardcore")}

func unread_count(category: String, id := "") -> int:
	if category == "trades":
		return trades.incoming.size() if id.is_empty() else int(trades.incoming.has(id))
	var entries: Dictionary = data.unread[category]
	if not id.is_empty():
		return entries.get(id,0)
	var count := 0
	for value: int in entries.values():
		count += value
	return count

func notification_count() -> int:
	return unread_count("direct")+unread_count("groups")+unread_count("invites")+unread_count("friends")+unread_count("trades")

func flag(category: String, id: String) -> void:
	var entries: Dictionary = data.unread[category]
	entries[id] = mini(999,int(entries.get(id,0))+1)
	unread_changed.emit()

func acknowledge(category: String, id := "") -> bool:
	var entries: Dictionary = data.unread[category]
	if entries.is_empty() or (not id.is_empty() and not entries.has(id)):
		return false
	if id.is_empty():
		entries.clear()
	else:
		entries.erase(id)
	save_profile()
	unread_changed.emit()
	return true

func record_label(records: Dictionary, difficulty: String) -> String:
	var record: Dictionary = records.get(difficulty,{})
	if record.is_empty():
		return "—"
	var zone := clampi(int(record.zone),0,C.BOSSES.size()-1)
	return "%s · %.1f с" % [C.BOSSES[zone],record.time]

func snapshot() -> Dictionary:
	var party := []
	for member: Dictionary in game.playtest_party():
		var hero := C.HERO_IDS.find(member.hero)
		var equipment := PackedStringArray()
		for item in member.gear:
			if item is Dictionary:
				equipment.append("%s +%d" % [item.name,item.power])
		party.append({"name":C.HEROES[hero],"level":member.level,"hp":roundi(member.stats.health),
			"damage":snappedf(member.stats.damage,.1),"armor":snappedf(member.stats.armor,.1),
			"items":", ".join(equipment)})
	var profile: Dictionary = data.profile.duplicate()
	profile.costume = preload("res://scripts/wardrobe.gd").selected_costume(game.s,profile.avatar)
	return {"type":"profile","profile":profile,"stats":stats_text(),"summary":profile_summary(),"party":party}

func broadcast_profile() -> void:
	var packet := snapshot()
	last_snapshot = JSON.stringify(packet)
	for peer: String in data.contacts:
		network.send(peer,packet)

func _process(delta: float) -> void:
	if not network.enabled:
		return
	profile_timer += delta
	if profile_timer < 12:
		return
	profile_timer = 0.0
	if JSON.stringify(snapshot()) != last_snapshot:
		broadcast_profile()
	for peer: String in last_online:
		trades.replay(peer)

func add_friend(code: String) -> void:
	var error: Error = network.add_code(code.strip_edges())
	notice = "Подключаюсь. Друг должен быть онлайн." if error == OK else "Проверь код и включи сеть."
	changed.emit()

func on_pair(peer: String, contact: Dictionary) -> void:
	var old: Dictionary = data.contacts.get(peer,{})
	contact.profile = old.get("profile",{"nick":"Друг","status":"","avatar":0})
	contact.stats = old.get("stats","")
	contact.summary = old.get("summary",{})
	contact.party = old.get("party",[])
	data.contacts[peer] = contact
	if old.is_empty() and not contact.dial:
		flag("friends",peer)
	notice = "Друг добавлен."
	save_profile()
	changed.emit()

func on_presence() -> void:
	var current := {}
	for peer: String in data.contacts:
		if not network.online(peer):
			continue
		current[peer] = true
		if not last_online.has(peer):
			network.send(peer,snapshot())
			trades.replay(peer)
			for id: String in data.deletedGroups:
				var deletion: Dictionary = data.deletedGroups[id]
				if deletion.host == data.id and peer in deletion.members:
					network.send(peer,{"type":"group_delete","group":id})
			for group: Dictionary in data.groups.values():
				if group.host == data.id and peer in group.members:
					send_group(peer,group)
	last_online = current
	for group: Dictionary in data.groups.values():
		if group.host == data.id:
			broadcast_presence(group)
	changed.emit()

func on_receive(peer: String, packet: Dictionary) -> void:
	match packet.get("type"):
		"profile":
			read_profile(peer,packet)
		"chat":
			var body := line(packet.get("body"),360)
			if not body.is_empty():
				flag("direct",peer)
				append_chat(peer,name_of(peer),body)
		"group":
			read_group(peer,packet)
		"group_delete":
			read_group_delete(peer,packet.get("group"))
		"group_submit":
			var id := line(packet.get("group"),32)
			var group: Dictionary = data.groups.get(id,{})
			if group.get("host") == data.id and peer in group.members:
				group_message(group,peer,line(packet.get("body"),360))
		"group_message":
			var id := line(packet.get("group"),32)
			var group: Dictionary = data.groups.get(id,{})
			if group.get("host") == peer:
				var body := line(packet.get("body"),360)
				if not body.is_empty():
					var author := line(packet.get("name"),24)
					if packet.get("author",data.id if author == data.profile.nick else "") != data.id:
						flag("groups",id)
					append_chat(id,author,body)
		_:
			trades.receive(peer,packet)
	changed.emit()

func read_profile(peer: String, packet: Dictionary) -> void:
	if not packet.get("profile") is Dictionary:
		return
	var contact: Dictionary = data.contacts[peer]
	var old_name: String = contact.profile.nick
	contact.profile = clean_profile(packet.profile)
	var stats: Variant = packet.get("stats")
	contact.stats = stats.left(1000) if stats is String else ""
	var summary: Variant = packet.get("summary")
	if summary is Dictionary:
		contact.summary = {}
		for key in ["location","difficulty","bosses","normal","hardcore","profile_level","profile_xp","abyss"]:
			contact.summary[key] = line(summary.get(key),90)
	contact.party = []
	if packet.get("party") is Array:
		for row in packet.party.slice(0,C.PARTY_LIMIT):
			if row is Dictionary:
				contact.party.append({"name":line(row.get("name"),40),"level":line(str(row.get("level",0)),10),
					"hp":line(str(row.get("hp",0)),14),"damage":line(str(row.get("damage",0)),14),
					"armor":line(str(row.get("armor",0)),14),"items":line(row.get("items"),820)})
	save_profile()
	if old_name != contact.profile.nick:
		for group: Dictionary in data.groups.values():
			if group.host == data.id and peer in group.members:
				broadcast_presence(group)

func name_of(peer: String) -> String:
	if peer == data.id:
		return data.profile.nick
	return data.contacts.get(peer,{}).get("profile",{}).get("nick","Друг")

func status_of(peer: String) -> String:
	return "Онлайн" if network.online(peer) else "Оффлайн"

func append_chat(room: String, author: String, body: String) -> void:
	if not data.history.has(room):
		data.history[room] = []
	var history: Array = data.history[room]
	history.append({"name":author,"body":body,"time":int(Time.get_unix_time_from_system())})
	while history.size() > HISTORY_LIMIT:
		history.pop_front()
	save_profile()

func direct_message(peer: String, body: String) -> bool:
	body = line(body,360)
	if body.is_empty() or not network.send(peer,{"type":"chat","body":body}):
		return false
	append_chat(peer,data.profile.nick,body)
	changed.emit()
	return true

func create_group(title: String, members: Array) -> String:
	title = line(title,28)
	if title.is_empty() or members.is_empty() or members.size() >= GROUP_SIZE or data.groups.size() >= GROUP_LIMIT:
		return ""
	for peer in members:
		if not data.contacts.has(peer):
			return ""
	var id := Network.token()
	var group := {"id":id,"title":title,"host":data.id,"members":[data.id]+members,"presence":{}}
	data.groups[id] = group
	rebuild_presence(group)
	save_profile()
	for peer: String in members:
		send_group(peer,group)
	changed.emit()
	return id

func delete_group(id: String) -> bool:
	var group: Dictionary = data.groups.get(id,{})
	if group.get("host") != data.id:
		return false
	var members: Array = group.members.duplicate()
	remember_group_deleted(id,data.id,members)
	for peer: String in members:
		if peer != data.id:
			network.send(peer,{"type":"group_delete","group":id})
	changed.emit()
	return true

func read_group_delete(peer: String, id: Variant) -> void:
	if not Network.valid_token(id):
		return
	var group: Dictionary = data.groups.get(id,{})
	if (not group.is_empty() and group.host != peer) or data.deletedGroups.has(id):
		return
	remember_group_deleted(id,peer,[])

func remember_group_deleted(id: String, host: String, members: Array) -> void:
	data.deletedGroups[id] = {"host":host,"members":members}
	if data.deletedGroups.size() > 128:
		data.deletedGroups.erase(data.deletedGroups.keys()[0])
	data.groups.erase(id)
	data.history.erase(id)
	data.unread.groups.erase(id)
	data.unread.invites.erase(id)
	save_profile()
	unread_changed.emit()

func group_available(group: Dictionary) -> bool:
	return network.enabled and (group.host == data.id or network.online(group.host))

func post_group(id: String, body: String) -> bool:
	var group: Dictionary = data.groups.get(id,{})
	body = line(body,360)
	if group.is_empty() or body.is_empty() or not group_available(group):
		return false
	if group.host == data.id:
		group_message(group,data.id,body)
		changed.emit()
		return true
	return network.send(group.host,{"type":"group_submit","group":id,"body":body})

func group_message(group: Dictionary, peer: String, body: String) -> void:
	if body.is_empty():
		return
	var author := name_of(peer)
	if peer != data.id:
		flag("groups",group.id)
	append_chat(group.id,author,body)
	for member: String in group.members:
		if member != data.id:
			network.send(member,{"type":"group_message","group":group.id,"author":peer,"name":author,"body":body})

func rebuild_presence(group: Dictionary) -> void:
	group.presence = {}
	for peer: String in group.members:
		group.presence[peer] = {"nick":name_of(peer),"online":peer == data.id or network.online(peer)}

func send_group(peer: String, group: Dictionary) -> void:
	network.send(peer,{"type":"group","group":group})

func broadcast_presence(group: Dictionary) -> void:
	rebuild_presence(group)
	for peer: String in group.members:
		if peer != data.id:
			send_group(peer,group)

func read_group(peer: String, packet: Dictionary) -> void:
	var group: Variant = packet.get("group")
	if not group is Dictionary or not Network.valid_token(group.get("id")) or group.get("host") != peer or not group.get("members") is Array:
		return
	if group.members.size() > GROUP_SIZE or data.id not in group.members or peer not in group.members:
		return
	if data.deletedGroups.get(group.id,{}).get("host") == peer:
		return
	var existing: Dictionary = data.groups.get(group.id,{})
	if (not existing.is_empty() and existing.host != peer) or (existing.is_empty() and data.groups.size() >= GROUP_LIMIT):
		return
	var clean := {"id":group.id,"host":peer,"title":line(group.get("title"),28),"members":[],"presence":{}}
	for member in group.members:
		if not Network.valid_token(member) or member in clean.members:
			continue
		clean.members.append(member)
		var row: Variant = group.get("presence",{}).get(member,{}) if group.get("presence") is Dictionary else {}
		clean.presence[member] = {"nick":line(row.get("nick"),24),"online":row.get("online") == true} if row is Dictionary else {}
	data.groups[group.id] = clean
	if existing.is_empty():
		flag("invites",group.id)
	save_profile()
