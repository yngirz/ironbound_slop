extends SceneTree

const Combat = preload("res://scripts/combat.gd")
const UI = preload("res://scripts/ui_style.gd")
const Wardrobe = preload("res://scripts/wardrobe.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func check_volley(game: Combat, count: int, chained: bool) -> void:
	var sim: Combat = Combat.training_copy(game.s,count)
	sim.rng.seed = 112
	var targets: Array = sim.s.enemies.duplicate()
	if chained:
		sim.expansion.trio.curse = sim.s.time+12.0
	sim.presentation_events.clear()
	sim.expansion.auto_attack(sim,21,targets[0],10.0)
	var hits := {}
	for event in sim.presentation_events:
		if event.kind == "expansion_shot":
			hits[event.enemy.ordinal] = event.arc
	check(hits.size() == (count if chained else 1),"One projectile per target")
	check(sim.expansion.jobs.size() == hits.size(),"One damage event per shot")
	check(sim.s.enemies == targets,"Formation order")
	sim.s.time += .9
	sim.expansion.tick(sim,.1)
	for i in targets.size():
		var victim = targets[i]
		var expected := chained or i == 0
		check(victim.get("crack",0) == (1 if expected else 0),"Individual cracks")
		check(is_equal_approx(victim.max-victim.hp,10.0 if expected else 0.0),"Full damage per target")

func check_hints() -> void:
	var hint = preload("res://scripts/hover_hint.gd").new()
	root.add_child(hint)
	await process_frame
	hint.set_process(false)
	var area := Rect2(4,550,620,444)
	for x in [4,300,601]:
		for y in [550,652,971]:
			for text in ["Тренировочная арена\nБосс или три противника","Длинное описание для проверки переноса слов. ".repeat(5)]:
				hint.place(text,Rect2(x,y,23,23),area)
				check(area.grow(-7).encloses(hint.get_rect()),"Tooltip bounds in compact mode")
				check(hint.body.get_minimum_size().y <= hint.body.size.y,"Wrapped text fits")
	hint.queue_free()

func _initialize():
	run.call_deferred()

func run():
	await check_hints()
	var game := Combat.new()
	game.s.starterPending = false
	game.s.meta.slots = 22
	game.s.heroUnlocked.fill(true)
	game.s.partySlots = [19,20,21]
	game.restore_party()
	game.spawn_enemy()
	var snapshot := game.s.duplicate(true)
	check_volley(game,3,true)
	check_volley(game,3,false)
	check_volley(game,1,true)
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
