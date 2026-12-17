extends RefCounted

const HERO := 22
var eyes := 0
var skill := -1
var age := 0.0
var power := 0.0
var shots := 0
var victims := {}
var fury := 0
var fury_until := 0.0
var wounds := {}
var wave := -1
var target_x := 240.0
const IMPACT := 3.68
var arrivals := {}
var struck := {}
var landed := false

# Both simulation and drawing use the same 320-unit battlefield.
func reach(side: int) -> float:
	return (target_x if side < 0 else 320.0-target_x)+28.0

func duration(side: int) -> float:
	return .37+.39*reach(side)/320.0

func arrival(x: float) -> float:
	var side := -1 if x < target_x else 1
	return IMPACT+duration(side)*minf(1,absf(x-target_x)/reach(side))

func ready(g, slot: int) -> bool:
	if skill >= 0:
		return false
	if slot == 2:
		return eyes >= 8
	return eyes < 8 or g.cooldown(68) > 0

func start(g, slot: int, damage: float) -> void:
	skill = slot
	age = 0
	shots = 0
	power = damage
	wave = g.encounter_serial
	target_x = g.enemy_x(g.hero_target(HERO))
	wounds.clear()
	if slot == 2:
		eyes = 0
		landed = false
		struck.clear()
		arrivals.clear()
		target_x = clampf(g.enemy_x(g.s.enemies[0]),16,310.4)
		for ally in g.living_party():
			if ally != HERO: arrivals[ally] = arrival(g.hero_x(ally))
	else:
		g.new_action_fx(HERO,-2,target_x,.8)

func update(g, dt: float) -> bool:
	for ally in victims.keys():
		if g.s.time >= victims[ally]:
			if g.s[g.hp_key(ally)] <= 0:
				g.s[g.hp_key(ally)] = g.stats(ally).health
			victims.erase(ally)
	if skill < 0:
		return false
	if not g.active(HERO) or g.s.seraphHP <= 0 or (g.s.enemy == null and not (skill == 2 and landed)) or wave != g.encounter_serial or g.chained(HERO):
		skill = -1
		return false
	age += dt
	if skill == 2:
		while shots < 10 and age >= .95+shots*.125 and not g.s.enemies.is_empty():
			var target: Dictionary = g.s.enemies[shots%g.s.enemies.size()]
			g.hit_target(target,power*.55,true,false,HERO,0.0,true,true)
			shots += 1
		if age >= IMPACT: judgment(g)
		if age >= 5.0:
			skill = -1
		return true
	if skill == 0:
		while shots < 10 and age >= .83+shots*.30:
			var enemy: Dictionary = g.s.enemies[shots%g.s.enemies.size()]
			shots += 1
			if g.hit_target(enemy,power*.55,true,false,HERO,0.0) and g.finish_hits([enemy]):
				skill = -1
				return true
		if age >= 4.0: skill = -1
	elif age >= 4.0:
		skill = -1
		var fallen := []
		for enemy in g.s.enemies:
			var echo: float = float(wounds.get(enemy.ordinal,0.0))*(.60+.08*g.rank(HERO,5))
			if g.hit_target(enemy,power+echo,true,false,HERO,0.0):
				fallen.append(enemy)
		return g.finish_hits(fallen)
	return false

func judgment(g) -> void:
	if not landed:
		landed = true
		# Preserve the original spear multiplier regardless of which side is hit first.
		fury = 0 if g.training_targets else arrivals.size()
		fury_until = g.s.time+15
	if not g.training_targets:
		for ally in arrivals:
			if age < arrivals[ally] or victims.has(ally) or not g.active(ally): continue
			g.s[g.hp_key(ally)] = 0.0
			victims[ally] = g.s.time+15.0-g.rank(HERO,6)
	var fallen := []
	for enemy in g.s.enemies:
		if struck.has(enemy.ordinal) or age < arrival(g.enemy_x(enemy)): continue
		struck[enemy.ordinal] = true
		var hit: float = power*(24.0+4*g.rank(HERO,7))
		if not enemy.b and not g.training_targets: hit = maxf(hit,enemy.hp*2)
		if g.hit_target(enemy,hit,true,true,HERO,0.0):
			fallen.append(enemy)
	if not fallen.is_empty(): g.finish_hits(fallen)
