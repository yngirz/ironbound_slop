extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Scene = preload("res://scenes/main.tscn")
var fails := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		fails += 1
func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var g := Game.new()
	g.rng.seed = 1060
	g.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	g.s.partySlots = [Game.C.NOON,Game.C.SAMURAI,Game.C.PRIEST]
	var totals := Game.filled(Game.C.HERO_IDS.size(),0)
	for i in range(12000):
		totals[g.roll_weapon_owner()] += 1
	var sum := 0.0
	for h in range(Game.C.HERO_IDS.size()):
		sum += g.weapon_owner_odds(h)
		check(absf(float(totals[h])/12000.0-g.weapon_owner_odds(h)) < .018,"owner distribution "+Game.C.HERO_IDS[h])
	check(is_equal_approx(sum,1.0),"normalized odds")
	check(is_equal_approx(g.weapon_owner_odds(Game.C.NOON)*12.0,3.25),"Noon 3.25x")
	for h in [Game.C.NOON,Game.C.SAMURAI]:
		for slot in range(2):
			for q in range(Game.C.LEGENDARY+1,Game.C.VOID+1):
				var item := g.roll_equipment(h,slot,q,9)
				check(item.q == q and g.compatible(item,h) and g.item_loot_odds(true,q,slot,9,h)>0,"high-rarity "+Game.C.HERO_IDS[h]+" "+str(slot)+" "+str(q))
	var app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	app.game.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	app.game.s.partySlots = [Game.C.NOON,Game.C.SAMURAI,Game.C.PRIEST]
	app.meter_panel.show()
	app.update_meter()
	check(not app.hero_meter_rows[3].track.visible and not app.hero_meter_rows[4].label.visible and app.hero_meter_rows[5].value.visible,"only support HPS visible")
	var h1: float = app.meter_panel.size.y
	app.game.s.partySlots = [Game.C.NOON,Game.C.SAMURAI,Game.C.KNIGHT]
	app.update_meter()
	check(not app.hero_meter_rows[5].track.visible and app.meter_panel.size.y == h1-16,"no support compacts meter")
	app.game.s.partySlots = [Game.C.PRIEST,Game.C.RUNEMAGE,Game.C.LINA]
	app.update_meter()
	check(app.hero_meter_rows[3].track.visible and app.hero_meter_rows[4].track.visible and app.hero_meter_rows[5].track.visible,"three support rows")
	print("TARGETED: %d checks, %d failed" % [checks,fails])
	quit(0 if fails == 0 else 1)
