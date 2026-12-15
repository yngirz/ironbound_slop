extends SceneTree

const Combat = preload("res://scripts/combat.gd")
const UI = preload("res://scripts/ui_style.gd")
const Wardrobe = preload("res://scripts/wardrobe.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize():
	var game := Combat.new()
	game.s.starterPending = false
	game.s.meta.slots = 22
	game.s.heroUnlocked.fill(true)
	game.s.partySlots = [19,20,21]
	game.restore_party()
	game.spawn_enemy()
	var snapshot := game.s.duplicate(true)
	check(UI.description("На 12с",Color.RED).contains("12с[/color]"),"Seconds color")
	for hero in [19,20,21]:
		for costume in [1,2]:
			var art = Wardrobe.portrait(hero,costume,null,true)
			check(art != null and art.get_width() == art.get_height(),"Wardrobe crop")
	for count in [1,3]:
		var g: Combat = Combat.training_copy(game.s,count)
		var m = g.s.enemy
		check(m.b == (count == 1) and g.s.enemies.size() == count,"Target choice")
		g.hit_target(m,10000000,true,true,19,0)
		check(m.hp > 0 and g.meter.totals[0] == 10000000,"Overkill")
		g.apply_health_hit(20,1e9,1e9,false,false,m,false)
		check(g.s.maidHP > 0 and g.meter.totals[1] == 0,"Free refill")
		g.apply_health_hit(20,10,10,false,false,m,false)
		g.credit_heal(20,100,g.stats(20).health,20)
		check(is_equal_approx(g.meter.totals[1],10),"Effective healing")
		for i in range(int(125/g.STEP)):
			g.tick(g.STEP)
			g.presentation_events.clear()
		print(count," targets, rates ",g.meter.rates(g.meter_time))
		check(g.meter.rates(g.meter_time)[0] > 0 and g.living_party().size() == 3 and g.s.enemies.size() == count and g.encounter_serial == 2,"Sustained combat")
		check(game.s == snapshot and game.meter_time == 0,"Campaign isolation")
	game.s.partySlots = [3,4,0]
	game.s.stage = 9
	game.s.seals = 0
	var duel: Combat = Combat.training_copy(game.s,1)
	duel.rng.seed = 123
	duel.s.dodgeBuff = 5.0
	for i in 200:
		duel.take_hit(3,10,false,false,duel.s.enemy)
	check(duel.meter.dodge_count(0) > 0 and duel.meter.totals[3] > 0,"Dodge count and avoided damage")
	check(duel.s.enemy.b and duel.s.seals == 0,"Final zone without seals")
	print("Failures ",failures)
	quit(failures)
