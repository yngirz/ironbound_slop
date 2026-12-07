extends SceneTree
const Game = preload("res://scripts/combat.gd")
const MainScene = preload("res://scenes/main.tscn")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var app = MainScene.instantiate()
	root.add_child(app)
	await process_frame
	app.game.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	app.game.s.partySlots = [Game.C.KNIGHT,Game.C.KLIN,Game.C.PRIEST]
	app.game.s.relics = Game.filled(Game.C.RELICS.size(),true)
	app.game.s.relicSlots = [0,4]
	app.game.s.profileUnlockFloor = 12
	app.switch_page(4)
	await process_frame
	app.paint()
	await process_frame
	app.get_viewport().get_texture().get_image().save_png("C:/Users/CTAN/AppData/Local/Temp/ironbound-party-ui-1063.png")
	app.pages.open_relic_picker(0)
	await process_frame
	app.get_viewport().get_texture().get_image().save_png("C:/Users/CTAN/AppData/Local/Temp/ironbound-relic-picker-1063.png")
	quit()
