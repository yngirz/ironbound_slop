extends RefCounted

const Network = preload("res://scripts/friends_network.gd")
const Store = preload("res://scripts/save_store.gd")
const MAX_TRADES := 512
var game
var store
var network
var incoming := {}
var inventories := {}
var notice := ""

func bag_item(id: String) -> Variant:
	for item: Dictionary in game.s.bag:
		if item.id == id:
			return item
	return null

func pending(peer: String = "") -> Dictionary:
	for entry: Dictionary in game.s.friend_trades.values():
		if entry.state == "out" and (peer.is_empty() or entry.peer == peer):
			return entry
	return {}

func clean_item(raw: Variant) -> Variant:
	var item: Variant = Store.new().clean_item(raw,-1)
	if item == null or item.id.is_empty():
		return null
	item.cell = -1
	return item

func offer(peer: String, offered: String, wanted: String) -> bool:
	var mine: Variant = bag_item(offered)
	if not network.online(peer) or mine == null or wanted.is_empty() or owns(wanted) or game.s.friend_trades.size() >= MAX_TRADES:
		return false
	if not pending(peer).is_empty():
		return false
	var id := Network.token()
	var before: Dictionary = game.s.duplicate(true)
	game.s.bag.erase(mine)
	game.s.friend_trades[id] = {"peer":peer,"state":"out","item":mine.duplicate(true),"want":wanted}
	if not persist(before):
		return false
	replay(peer)
	notice = "Предложение отправлено. Твой предмет зарезервирован."
	return true

func receive(peer: String, packet: Dictionary) -> void:
	match packet.get("type"):
		"trade_bag_request":
			network.send(peer,{"type":"trade_bag","items":game.s.bag.slice(0,210).map(trade_item)})
		"trade_bag":
			if packet.get("items") is Array:
				var items := []
				for raw in packet.items.slice(0,210):
					var item: Variant = clean_item(raw)
					if item != null:
						items.append(item)
				inventories[peer] = items
		"trade_offer":
			read_offer(peer,packet)
		"trade_decision":
			read_decision(peer,packet)

func trade_item(item: Dictionary) -> Dictionary:
	var data := item.duplicate()
	data.erase("cell")
	return data

func read_offer(peer: String, packet: Dictionary) -> void:
	var id: Variant = packet.get("id")
	if not Network.valid_token(id):
		return
	var previous: Dictionary = game.s.friend_trades.get(id,{})
	if not previous.is_empty():
		if previous.peer == peer:
			send_decision(id,previous)
		return
	var item: Variant = clean_item(packet.get("item"))
	var want: Variant = packet.get("want")
	if item == null or not want is String or want.is_empty() or want.length() > 120 or want == item.id:
		return
	if incoming.has(peer) and incoming[peer].id != id:
		return
	incoming[peer] = {"id":id,"item":item,"want":want}
	notice = "Получено предложение обмена."

func decide(peer: String, accept: bool) -> bool:
	if not network.online(peer) or not incoming.has(peer):
		return false
	var proposal: Dictionary = incoming[peer]
	var mine: Variant = bag_item(proposal.want)
	if accept and (mine == null or owns(proposal.item.id)):
		notice = "Нужной вещи уже нет в сумке или получаемая вещь уже у тебя. Отклони предложение."
		return false
	var before: Dictionary = game.s.duplicate(true)
	var decision := {"peer":peer,"state":"refused"}
	if accept:
		game.s.bag.erase(mine)
		var received: Dictionary = proposal.item.duplicate(true)
		received["new"] = true
		game.s.bag.append(received)
		decision.state = "accepted"
		decision.item = trade_item(mine)
	game.s.friend_trades[proposal.id] = decision
	if not persist(before):
		return false
	incoming.erase(peer)
	send_decision(proposal.id,decision)
	notice = "Обмен завершён." if accept else "Предложение отклонено."
	return true

func read_decision(peer: String, packet: Dictionary) -> void:
	var id: Variant = packet.get("id")
	if not Network.valid_token(id):
		return
	var entry: Dictionary = game.s.friend_trades.get(id,{})
	if entry.get("peer") != peer or entry.get("state") != "out":
		return
	var accepted: Variant = packet.get("accepted")
	if not accepted is bool:
		return
	var item: Variant = clean_item(packet.get("item")) if accepted else clean_item(entry.item)
	if item == null or (accepted and item.id != entry.want):
		return
	var before: Dictionary = game.s.duplicate(true)
	if not owns(item.id):
		if accepted:
			item["new"] = true
		game.s.bag.append(item)
	game.s.friend_trades[id] = {"peer":peer,"state":"done"}
	if not persist(before):
		return
	notice = "Обмен завершён." if accepted else "Друг отклонил обмен. Предмет вернулся в сумку."

func send_decision(id: String, entry: Dictionary) -> void:
	if entry.state in ["accepted","refused"]:
		network.send(entry.peer,{"type":"trade_decision","id":id,"accepted":entry.state == "accepted","item":entry.get("item")})

func replay(peer: String) -> void:
	for id: String in game.s.friend_trades:
		var entry: Dictionary = game.s.friend_trades[id]
		if entry.peer == peer and entry.state == "out":
			network.send(peer,{"type":"trade_offer","id":id,"item":trade_item(entry.item),"want":entry.want})

func persist(before: Dictionary) -> bool:
	game.bag_cells()
	if store.write_game(game) != OK:
		game.s = before
		game.sync_enemies()
		notice = "Не удалось записать сохранение. Обмен не подтверждён."
		return false
	game.changed()
	return true

func owns(id: String) -> bool:
	if bag_item(id) != null:
		return true
	for hero in range(game.C.HERO_IDS.size()):
		for item in game.gear(hero):
			if item != null and item.id == id:
				return true
	return false
