extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Save = preload("res://scripts/save_store.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var app = preload("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var g = app.game
	g.s.starterPending = false
	g.s.heroUnlocked[0] = true
	g.s.profileXp = 10000
	g.s.runeStock = [2,1,1,1]
	for q in 7:
		var item: Dictionary = g.roll_equipment(0,2,q,1)
		check(g.sockets(item) == maxi(q-3,0),"Socket count")
		g.s.bag.append(item)
	g.bag_cells()
	var id: String = g.s.bag.back().id
	check(not g.socket_rune(g.s.bag[0].id,0),"Low rarity")
	app.switch_page(2)
	app.pages.open_runes(id)
	app.pages.detail_popup.find_child("Rune0",true,false).pressed.emit()
	check(not g.socket_rune(id,0) and g.s.runeStock[0] == 1,"Duplicate")
	check(g.item_pinned(g.rune_item(id)),"Protected")
	app.pages.close_detail_popup()
	check(g.equip(id,0),"Equip")
	var speed: float = g.stats(0).speed
	var damage: float = g.stats(0).damage
	var move: float = g.hero_move_speed(0)
	check(g.socket_rune(id,1) and g.socket_rune(id,2) and not g.socket_rune(id,3),"Full sockets")
	check(is_equal_approx(g.stats(0).damage,damage*1.02) and is_equal_approx(g.hero_move_speed(0),move*1.04),"Effects")
	var copy := Game.new()
	check(Save.new().install(copy,JSON.parse_string(JSON.stringify(g.s))),"Reload")
	check(copy.s.runeStock == [1,0,0,1] and copy.rune_item(id).get("runes",[]) == [0,1,2],"Rune persistence")
	check(copy.remove_rune(id,0) and copy.s.runeStock[0] == 2 and is_equal_approx(copy.stats(0).speed*1.02,speed),"Extraction")
	app.switch_page(0)
	app.pages.open_slot(2)
	await process_frame
	app.queue_free()
	await process_frame
	print("Rune failures: ",failures)
	quit(failures)
