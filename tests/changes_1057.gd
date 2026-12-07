extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Scene = preload("res://scenes/main.tscn")
var failed := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: "+label)
	else:
		print("PASS: "+label)
func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var g := Game.new()
	check(is_equal_approx(g.equipment_drop_chance(false),g.drop_chance()*0.75),"normal equipment chance -25%")
	check(is_equal_approx(g.equipment_drop_chance(true),0.75),"boss equipment chance 75%")
	g.s.petMobKills = 150
	check(is_equal_approx(g.pet_progress(0),.5),"bat progress")
	g.s.friend_records.normal = {"time":60.0,"zone":0}
	check(is_equal_approx(g.pet_progress(1),.5),"boss time progress")
	g.s.cleared[0] = true
	check(is_equal_approx(g.pet_progress(2),.1),"campaign progress")
	var app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	app.game.s.profileUnlockFloor = 10
	app.game.s.petMobKills = 150
	app.game.s.friend_records.normal = {"time":60.0,"zone":0}
	app.game.s.cleared[0] = true
	app.switch_page(9)
	await process_frame
	var scroll := app.find_child("PetScroll",true,false) as ScrollContainer
	check(scroll != null and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page,"pet scroll has overflow")
	check(app.find_child("PetComingSoon",true,false) != null and app.find_child("PetProgress0",true,false) != null and app.find_child("PetProgress1",true,false) != null and app.find_child("PetProgress2",true,false) != null,"placeholder and progress bars")
	scroll.scroll_vertical = 160
	await process_frame
	check(scroll.scroll_vertical > 0,"pet scroll moves down")
	var folder := OS.get_environment("IRONBOUND_TEST_CAPTURES")
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("1057-pets.png"))
	app.game.s.petMobKills = 300
	app.game.s.petFastBoss = true
	app.game.s.hardcoreUnlocked = true
	app.game.select_pet(1)
	app.game.restore_party()
	app.game.spawn_enemy()
	app.game.s.heroX[0] = 100.0
	app.battle.update_positions(.1)
	app.battle.update_pet_visual(.016)
	var x: float = app.battle.pet_visual_x
	var t: float = app.battle.pet_visual_clock
	app.game.s.heroX[0] = 180.0
	app.battle.painted_heroes[0] = 180.0
	app.battle.update_pet_visual(.016)
	check(app.battle.pet_visual_x > x and app.battle.pet_visual_x < 159.0 and app.battle.pet_visual_clock > t,"pet position smoothly interpolates per render frame")
	check(app.battle.PET_ATLASES[0].get_size() == Vector2(480,40) and app.battle.PET_ATLASES[1].get_size() == Vector2(576,48) and app.battle.PET_ATLASES[2].get_size() == Vector2(480,40),"generated atlases imported with 12 frames")
	app.game.s.enemy.x = 205.0
	app.game.tick_pet(.1,app.game.living_party())
	app.battle.update_pet_visual(.016)
	var age: float = app.battle.pet_attack_clock
	app.battle.update_pet_visual(.016)
	check(app.battle.pet_attack_clock > age,"attack clock progresses between combat ticks")
	app.switch_page(0)
	app.battle.queue_redraw()
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("1057-sword.png"))
	print("IRONBOUND 1057: %d checks, %d failures" % [checks,failed])
	quit(0 if failed == 0 else 1)
