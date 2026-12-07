extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Store = preload("res://scripts/save_store.gd")
const Scene = preload("res://scenes/main.tscn")
var failed := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failed += 1
func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var g := Game.new()
	var c = Game.C
	check(is_equal_approx(g.diminishing_chance(.20,.35,.85),.20),"early critical chance unchanged")
	check(g.diminishing_chance(1.26,.35,.85) < .85 and g.diminishing_chance(1.26,.35,.85)>g.diminishing_chance(.8,.35,.85),"critical diminishing returns")
	g.s.heroUnlocked = Game.filled(c.HERO_IDS.size(),true)
	for hero in range(c.HERO_IDS.size()):
		for slot in range(c.EQUIPMENT_SLOTS):
			g.gear(hero)[slot] = {"id":"1061-%d-%d"%[hero,slot],"q":6,"power":100000000,"slot":slot}
		var values := g.stats(hero)
		check(values.crit <= .85 and values.dodge <= (.80 if hero == c.ASSASSIN else .65) and values.res <= .75,"bounded stats "+c.HERO_IDS[hero])
	g.s.dodgeBuff = 5.0
	check(g.stats(c.ASSASSIN).dodge <= .80,"assassin active evasion cap")
	g.s.hardcore = true
	g.s.hell = true
	g.s.stage = 6
	g.s.kills = g.route_goal(6,true)
	g.spawn_enemy()
	check(g.s.enemy.b and is_equal_approx(g.s.enemy.atk,roundf(c.encounter_attack(6,true,true)*2.45)),"hell seven attack")
	check(is_equal_approx(g.s.enemy.max,roundf(c.encounter_health(6,true,true)*6*.9)),"hell seven health")
	check(is_equal_approx(c.campaign_boss_health_scale(9,false,false),.9) and is_equal_approx(c.campaign_boss_attack_scale(9,false,false),.9),"normal final boss")
	check(g.workshop_price("gear",4)==0,"premium locked before hell clear")
	g.s.cleared[9] = true
	g.s.frontier = 9
	g.s.gold = 100000000
	g.s.auto = false
	var item := g.workshop_equipment("gear",c.NOON,0,4,12000000,9)
	check(not item.is_empty() and item.q == 4 and item.owner == "noon" and g.s.gold == 88000000,"premium divine purchase")
	item = g.workshop_equipment("gear",c.SAMURAI,0,5,45000000,9)
	check(not item.is_empty() and item.q == 5 and item.owner == "samurai" and g.s.gold == 43000000,"premium transcendent purchase")
	check(g.workshop_price("gear",6)==0 and g.workshop_price("craft",4)==0,"void and higher crafts unavailable")
	check(is_equal_approx(g.gold_multiplier(),3.0),"hell gold multiplier")
	var app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	app.game.s.profileUnlockFloor = 10
	app.game.s.hardcore = true
	app.game.s.hell = true
	app.game.s.cleared[9] = true
	app.game.s.frontier = 9
	app.game.s.gold = 100000000
	app.switch_page(2)
	app.pages.select_workshop(app.pages.Workshop.MARKET_GEAR)
	await process_frame
	check(app.find_child("WorkshopQuality5",true,false)!=null,"premium market UI")
	app.pages.workshop_quality = 5
	app.pages.select_workshop(app.pages.Workshop.CRAFT)
	await process_frame
	check(app.pages.workshop_quality <= 3,"craft selection clamps premium")
	print("TARGETED: %d checks, %d failed" % [checks,failed])
	quit(0 if failed == 0 else 1)
