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
	check(copy.s.runeStock.slice(0,4) == [1,0,0,1] and copy.s.runeStock.size() == 12 and copy.rune_item(id).get("runes",[]) == [0,1,2],"Rune persistence")
	check(copy.remove_rune(id,0) and copy.s.runeStock[0] == 2 and is_equal_approx(copy.stats(0).speed*1.02,speed),"Extraction")
	app.switch_page(0)
	app.pages.open_slot(2)
	await process_frame
	app.switch_page(7)
	await process_frame
	var slider = app.pages.content.get_node("TransparencySlider")
	slider.value = 50
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var battle_pt: Vector2 = app.battle.get_global_rect().get_center()*app.applied_zoom()
	check(absf(image.get_pixelv(Vector2i(battle_pt)).a-.5)<.02,"Battle opacity")
	check(absf(image.get_pixelv(Vector2i(app.pages.get_global_rect().get_center()*app.applied_zoom())).a-.5)<.02,"Settings opacity")
	check(app.opacity_pass.visible and is_equal_approx(app.opacity_pass.material.get_shader_parameter("opacity"),.5),"Transparency")
	slider.value = 0
	check(app.pages.content.has_node("MonitorSelect"),"Monitor selection")
	app.pages.content.get_node("MonitorSelect").pressed.emit()
	check(app.pages.detail_popup.find_child("Screen0",true,false) != null,"Monitor checklist")
	var original_screen := root.current_screen
	for i in DisplayServer.get_screen_count():
		if i != 0:
			app.pages.monitor_options()
		app.pages.detail_popup.find_child("Screen%d" % i,true,false).pressed.emit()
		await process_frame
		check(root.current_screen == i,"Switch monitor")
	print("Screens tested: ",DisplayServer.get_screen_count())
	app.choose_monitor(original_screen)
	app.pages.content.get_node("EffectsSettings").pressed.emit()
	check(app.pages.content.has_node("CombatFX"),"Effects category")
	app.pages.content.get_node("WindowSettings").pressed.emit()
	copy.s.runeStock[8] = 1
	check(copy.socket_rune(id,8) and is_equal_approx(copy.stats(0).speed,speed/1.02*1.04),"Legendary rune bonus")
	app.switch_page(2)
	await RenderingServer.frame_post_draw
	check(app.pages.content.find_child("RuneCell*",true,false) != null,"Rune visible in bag")
	var saved := Game.new()
	copy.s.runeStock[10] = 3
	var inventory: Dictionary = copy.bag_cells()
	for at in inventory:
		if inventory[at].get("group") == "rune10":
			check(copy.move_inventory_stack(at,20,"rune"),"Move legendary stack")
	check(Save.new().install(saved,JSON.parse_string(JSON.stringify(copy.s))) and saved.s.runeStock[10] == 3 and saved.bag_cells()[20].get("group") == "rune10" and 8 in saved.rune_item(id).runes,"Grades and positions persist")
	app.pages.select_rune_target(3)
	app.pages.close_detail_popup()
	g.s.partySlots = [0,-1,-1]
	g.s.runeStock = [1,1,1,1]
	var armor: Dictionary = g.roll_equipment(0,0,4,1)
	g.gear(0)[0] = armor
	var bot = app.auto_progress
	bot.game = g
	bot.last_rune_drops = g.rune_drops.duplicate()
	check(bot.manage_runes() and armor.get("runes",[]) == [3],"Tank prioritizes armor")
	g.gear(0)[0] = null
	g.s.bag.append(armor)
	check(bot.manage_runes() and not armor.has("runes") and g.s.runeStock[3] == 1,"Recover bot runes")
	g.s.runeStock[3] = 5
	g.rune_drops[3] += 1
	check(bot.manage_runes() and g.s.runeStock[3] == 4,"Limit surplus drops")
	g.s.meta.bag = 3
	g.s.meta.master.bag = 3
	g.s.bag.clear()
	for i in 45:
		g.s.bag.append(g.roll_equipment(0,2,1,1))
	app.switch_page(2)
	for sale in [true,false]:
		app.pages.select_workshop(4 if sale else 0)
		await process_frame
		var effects = app.pages.snapshot_trade_effects(g.s.bag,not sale)
		check(effects.size() == 45 and effects.back().has("cell"),"Entire workshop grid animated")
		check(app.interface_fx.trade_delay(44,45)+.68 < 2.2,"Last animation finishes")
	for i in 165:
		g.s.bag.append(g.roll_equipment(0,2,1,1))
	check(Save.new().install(copy,JSON.parse_string(JSON.stringify(g.s))) and copy.s.bag.size() == 210 and copy.bag_tabs() == 4,"Legacy overflow")
	app.queue_free()
	await process_frame
	print("Rune failures: ",failures)
	quit(failures)
