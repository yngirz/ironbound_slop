extends SceneTree

const Friends = preload("res://scripts/friends.gd")
const Combat = preload("res://scripts/combat.gd")
const Store = preload("res://scripts/save_store.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func until_ready(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+5000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await create_timer(.02).timeout
	return false

func client(alias: String, port: int):
	var node := Friends.new()
	node.game = Combat.new()
	node.store = Store.new()
	node.store.path = "user://friends-test-"+alias+"-save.json"
	node.path = "user://friends-test-"+alias+"-profile.json"
	root.add_child(node)
	node.update_profile(alias,"В бою",2)
	expect(node.start_network(port),"bind loopback client "+alias)
	return node

func item(id: String, title: String) -> Dictionary:
	return {"id":id,"name":title,"power":20,"q":1,"slot":3,"owner":"shared","zone":2,"cell":-1}

func run() -> void:
	var a = client("Алиса",24751)
	var b = client("Борис",24752)
	var c = client("Сергей",24753)
	var a_id: String = a.data.id
	var b_id: String = b.data.id
	var c_id: String = c.data.id
	var invite: String = a.network.invite("127.0.0.1")
	expect(b.network.add_code("broken") != OK,"reject malformed code")
	b.add_friend(invite)
	c.add_friend(invite)
	var paired := await until_ready(func(): return a.network.online(b_id) and a.network.online(c_id) and b.network.online(a_id) and c.network.online(a_id))
	expect(paired,"three clients pair by invitation without a backend")
	if not paired:
		print("Friends checks: %d / %d failed" % [failures,checks])
		quit(1)
		return
	expect(await until_ready(func(): return a.name_of(b_id) == "Борис" and a.data.contacts[b_id].profile.status == "В бою"),"profile fields exchanged")
	expect(a.unread_count("friends") == 2 and a.data.contacts[b_id].summary.has("location"),"new friend notices and structured profiles arrive")
	expect(a.direct_message(b_id,"Привет"),"direct message sent")
	expect(await until_ready(func(): return b.data.history.get(a_id,[]).size() == 1),"direct message received once")
	expect(b.unread_count("direct",a_id) == 1 and b.acknowledge("direct",a_id) and b.unread_count("direct",a_id) == 0,"direct unread state clears after reading")
	var group: String = a.create_group("Отряд",[b_id,c_id])
	expect(await until_ready(func(): return b.data.groups.has(group) and c.data.groups.has(group)),"group is present for all three players")
	expect(c.unread_count("invites",group) == 1,"group invite sets an unread indicator")
	expect(b.post_group(group,"Всем привет"),"group member sends message to host")
	expect(await until_ready(func(): return c.data.history.get(group,[]).size() == 1 and a.data.history.get(group,[]).size() == 1),"host relays to all members")
	expect(c.unread_count("groups",group) == 1 and a.unread_count("groups",group) == 1 and b.unread_count("groups",group) == 0,"group messages are unread for recipients only")
	a.game.s.bag.append(item("alice","Сапоги"))
	b.game.s.bag.append(item("boris","Шлем"))
	a.network.send(b_id,{"type":"trade_bag_request"})
	expect(await until_ready(func(): return a.trades.inventories.get(b_id,[]).size() == 1),"read friend's available equipment")
	expect(a.trades.offer(b_id,"alice","boris") and a.trades.bag_item("alice") == null and a.game.used() == 1,"offered item escrowed and inventory space reserved")
	expect(await until_ready(func(): return b.trades.incoming.has(a_id)),"recipient sees offer")
	expect(b.unread_count("trades") == 1,"incoming trade contributes to the badge")
	expect(b.trades.decide(a_id,true),"recipient confirms trade")
	expect(b.unread_count("trades") == 0,"trade badge clears after a decision")
	expect(await until_ready(func(): return a.trades.bag_item("boris") != null),"sender gets the exact requested item")
	expect(b.trades.bag_item("alice") != null and b.trades.bag_item("boris") == null and a.game.s.bag.size() == 1,"items change hands exactly once")
	var reloaded := Combat.new()
	expect(a.store.load_game(reloaded) and reloaded.s.bag.size() == 1 and reloaded.s.bag[0].id == "boris","trade survives save reload")
	a.game.s.bag.append(item("another","Перчатки"))
	expect(a.trades.offer(b_id,"another","alice"),"second trade offered")
	expect(await until_ready(func(): return b.trades.incoming.has(a_id)),"second trade reaches friend")
	expect(b.trades.decide(a_id,false),"recipient declines")
	expect(await until_ready(func(): return a.trades.bag_item("another") != null),"decline returns escrowed item")
	b.stop_network()
	expect(await until_ready(func(): return a.status_of(b_id) == "Оффлайн" and not c.data.groups[group].presence[b_id].online),"disconnect and group member offline are visible")
	expect(not a.direct_message(b_id,"Не в сети"),"offline chat does not pretend to deliver")
	expect(b.start_network(24752),"network starts again")
	b.network.next_dial = b.network.clock
	expect(await until_ready(func(): return a.network.online(b_id) and b.network.online(a_id)),"contacts reconnect with saved key")
	expect(a.trades.offer(b_id,"another","alice"),"trade before interrupted confirmation")
	expect(await until_ready(func(): return b.trades.incoming.has(a_id)),"interrupted trade reached the recipient")
	expect(b.trades.decide(a_id,true),"recipient saves acceptance before link loss")
	b.stop_network()
	expect(await until_ready(func(): return not a.network.online(b_id)),"connection drops before queued acceptance is delivered")
	expect(a.trades.bag_item("alice") == null and a.trades.pending(b_id).state == "out","sender's escrow remains pending after loss")
	expect(b.start_network(24752),"recipient reconnects after interruption")
	b.network.next_dial = b.network.clock
	expect(await until_ready(func(): return a.trades.bag_item("alice") != null),"saved acceptance is replayed after reconnect")
	expect(b.trades.bag_item("another") != null and a.trades.pending(b_id).is_empty(),"retry resolves escrow once")
	expect(not b.delete_group(group) and a.data.groups.has(group),"only group host can delete it")
	b.stop_network()
	expect(await until_ready(func(): return not a.network.online(b_id)),"deletion fixture includes an offline member")
	expect(a.delete_group(group) and not a.data.groups.has(group),"host deletes group locally")
	expect(await until_ready(func(): return not c.data.groups.has(group) and not c.data.history.has(group)),"online member removes chat and history")
	var persisted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a.path))
	expect(persisted.deletedGroups.has(group),"pending deletion is persisted by the host")
	expect(b.start_network(24752),"offline member reconnects")
	b.network.next_dial = b.network.clock
	expect(await until_ready(func(): return not b.data.groups.has(group) and not b.data.history.has(group)),"offline member receives deletion on reconnect")
	a.game.s.cycle = 73.0
	a.game.record_progress("boss_defeated",{"duration":73.0})
	a.game.record_progress("boss_defeated",{"duration":50.0})
	a.game.record_progress("boss_defeated",{"duration":70.0})
	expect(a.game.s.friend_records.normal.time == 50 and a.game.s.friend_records.bosses == 3,"boss records keep the best time")
	for node in [a,b,c]:
		node.network.stop()
		node.queue_free()
	await process_frame
	print("Friends checks: %d / %d failed" % [failures,checks])
	quit(0 if failures == 0 else 1)
