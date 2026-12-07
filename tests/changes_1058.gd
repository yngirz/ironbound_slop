extends SceneTree
const Scene = preload("res://scenes/main.tscn")
var failed := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error("FAIL: "+label)
	else:
		print("PASS: "+label)
func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	app.game.s.profileUnlockFloor = 10
	app.game.s.petMobKills = 300
	app.game.s.petFastBoss = true
	app.game.s.hardcoreUnlocked = true
	app.game.s.paused = true
	app.game.restore_party()
	var battle = app.battle
	for pet in range(3):
		app.game.select_pet(pet)
		battle.update_pet_visual(.016)
		battle.queue_redraw()
		await RenderingServer.frame_post_draw
		check(battle.pet_sprite.visible and battle.pet_sprite.texture != null,"pet sprite renders "+str(pet))
		var y: float = battle.pet_visual_y
		var clock: float = battle.pet_visual_clock
		for i in range(10):
			battle.update_pet_visual(.016)
		check(battle.pet_visual_clock > clock and absf(battle.pet_visual_y-y) < 2.0,"continuous hover "+str(pet))
		if pet == 1:
			check(battle.pet_sprite.texture == battle.PET_SWORD and not battle.pet_sprite.region_enabled,"detailed rigid sword")
			var folder := OS.get_environment("IRONBOUND_TEST_CAPTURES")
			if not folder.is_empty():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder.path_join("1058-sword.png"))
	print("1058: 7 checks, %d failures" % failed)
	quit(0 if failed == 0 else 1)
