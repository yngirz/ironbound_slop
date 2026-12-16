extends SceneTree

const Game = preload("res://scripts/combat.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func stage(fast: bool) -> float:
	var g := Game.new()
	g.offline = true
	g.rng.seed = 7331
	g.s.starterPending = false
	g.s.heroUnlocked[0] = true
	g.s.partySlots.assign([0,-1,-1])
	g.s.gear[0] = g.roll_equipment(0,0,4,0)
	g.s.gear[0].power = 20000
	g.s.gear[0].id = "route-test"
	if fast:
		for tier in range(1,g.LEGACY_GROUPS.size()):
			g.s.meta[g.LEGACY_GROUPS[tier]].travel = g.C.legacy_limit("travel",tier)
		g.s.meta.travel = g.C.legacy_limit("travel",0)
	g.restore_party()
	var first := -1.0
	var seen := false
	for i in 6000:
		if g.s.enemy == null:
			g.rng.seed = 7331+g.s.kills
		g.tick(g.STEP)
		if not seen and g.s.enemy != null:
			seen = true
			check(g.enemy_x(g.s.enemy) > 445,"Spawn outside wide strip")
		if first < 0 and g.s.total > 0:
			first = g.s.time
		if g.s.stage > 0 or g.s.cleared[0]:
			break
	print("Route speed ",g.route_speed()," first kill ",first," stage time ",g.s.time," kills ",g.s.total," stage ",g.s.stage)
	check(first > 0 and g.s.time < 599,"Complete first stage")
	return g.s.time

func _initialize() -> void:
	var normal := stage(false)
	var fast := stage(true)
	check(fast < normal,"Faster routes")
	var g := Game.new()
	for i in g.s.heroUnlocked.size():
		var base := g.base_attack_speed(i)
		check(is_equal_approx(g.attack_rate(i,base*1.5),1.5),"Animation speed")
	var hero := g.C.Expansion.FIRST
	g.s.heroUnlocked[hero] = true
	g.s.partySlots.assign([hero,-1,-1])
	g.s.starterPending = false
	g.restore_party()
	g.spawn_enemy()
	var values := g.stats(hero)
	g.new_hero_attack(hero,values,3.0)
	var base_duration: float = g.new_action[hero].duration
	g.new_action.clear()
	values.speed *= 1.5
	g.new_hero_attack(hero,values,3.0)
	check(is_equal_approx(g.new_action[hero].duration*1.5,base_duration),"Attack atlas duration")
	print("Route failures: ",failures)
	quit(failures)
