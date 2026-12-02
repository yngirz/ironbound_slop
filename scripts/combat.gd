extends "res://scripts/progression.gd"

const Meter = preload("res://scripts/battle_meter.gd")
const Playtest = preload("res://scripts/playtest_log.gd")
const FightReports = preload("res://scripts/fight_reports.gd")
const KnightAnimation = preload("res://scripts/knight_animation.gd")
var meter := Meter.new()
var playtest := Playtest.new()
var fight_reports := FightReports.new()
var meter_time := 0.0
const STEP := .10
const RUN_TIME := 1.15
const ENTRY_TIME := .75
const REST_TIME := 5.0
const HERO_MOVE_SPEEDS := [126.0,107.0,109.0,156.0]
const ENEMY_MOVE_SPEED := 193.0
const SWEEP_REACH := 16.0
const FRONT_GAP := 25.0
const NORMAL_ROUTE := [40,125,190,325,410,470,530,600,660,720]
const HARD_ROUTE := [115,150,210,250,295,330,385,420,470,510]
const ROUTE_SECTIONS := 5
const NORMAL_MOB_XP := [8,10,18,38,62,92,134,176,224,165]
const HARD_MOB_XP := [68,88,112,140,172,204,240,284,332,305]
const NORMAL_CLEAR_XP := [50,95,190,360,600,1000,1600,2300,3500,5500]
const HARD_CLEAR_XP := [465,625,840,1080,1400,1720,2120,2720,3480,4960]
const NORMAL_CLEAR_GOLD := [0,25,45,75,120,190,290,420,600,900]
const HARD_CLEAR_GOLD := [145,180,240,320,430,560,720,910,1150,1500]
const SUPPORT_SKILLS := [2,3,4,9]
const AUTO_ORDER := [2,3,4,9,0,1,5,6,7,8,10,11]
const EMPTY_EFFECTS := {"swing":0.0,"hurt":0.0,"enemy_hurt":0.0,"enemy_swing":0.0,"death":0.0,"heal":0.0,"blessing":0.0,
	"assassin_strike":0.0,"assassin_dodge":0.0,"assassin_evade":0.0,"assassin_shadow":0.0,
	"priest_hurt":0.0,"gunner_hurt":0.0,"assassin_hurt":0.0}
var effects := EMPTY_EFFECTS.duplicate()
var heal_fx_target := 0
var assassin_move := 0
var knight_attack_kind := KnightAnimation.SWORD
var shadow_from := 0.0
var shadow_to := 0.0
var encounter_serial := 0
var skill_ready_counts := filled(C.ACTIVE.size(),0)

func tick(delta: float) -> void:
	if not offline:
		meter_time += delta
	if s.paused or s.done:
		return
	if s.enemy != null and fight_reports.fight.is_empty():
		begin_fight_report(true)
	s.time += delta
	if not offline:
		s.activeTime += delta
	update_cooldowns(delta)
	for key in ["ward","stun","bless","cast","gunnerShot","gunnerAnim","dodgeBuff"]:
		s[key] = maxf(0,s[key]-delta)
	if s.shadowTime > 0:
		if s.shadowTime <= delta+.00001 or not active(C.ASSASSIN) or s.assassinHP <= 0:
			end_shadow()
		else:
			s.shadowTime -= delta
	if s.rest > 0:
		s.rest = maxf(0,s.rest-delta)
		if s.rest < .00001:
			s.rest = 0.0
			restore_party()
			s.cycle = 0.0
		return
	var living := living_party()
	if living.is_empty():
		retreat(s.enemy != null and s.enemy.b)
		return
	var lineup := {}
	for hero: int in living:
		var values := stats(hero)
		lineup[hero] = values
		var key := hp_key(hero)
		var regen: float = values.health*[.008/6,.003,.002,.002][hero]
		var before: float = s[key]
		s[key] = minf(values.health,before+regen*delta)
		fight_reports.add(C.HERO_IDS[hero],"regeneration",s[key]-before)
	s.cycle += delta
	if s.enemy == null:
		if s.stage == 9 and s.farmLock and not s.attempt:
			if can_summon():
				summon()
			elif s.cleared[9] and s.seals <= 0:
				leave_final_farm()
				return
		if s.cycle >= RUN_TIME:
			s.cycle = 0.0
			spawn_enemy()
		return
	advance_positions(delta,living)
	if s.cycle < ENTRY_TIME:
		return
	if auto_actions():
		return
	s.boltCD = maxf(0,s.boltCD-delta)
	if s.bolt > 0:
		s.bolt = maxf(0,s.bolt-delta)
		if s.bolt == 0 and lineup.has(C.PRIEST):
			if strike(lineup[C.PRIEST].damage*.60*blessing(C.PRIEST),0,1,true,false,C.PRIEST):
				return
	if lineup.has(C.PRIEST) and hero_in_range(C.PRIEST) and s.cast <= 0 and s.boltCD <= 0:
		s.bolt = .45
		s.boltCD = 2.4
		s.cast = .48
		s.castKind = 6
	if can_fire() and s.gunnerShot <= 0 and s.gunnerAnim <= 0 and fire_gunner(-1):
		return
	if lineup.has(C.KNIGHT) and hero_in_range(C.KNIGHT) and knight_attack(lineup[C.KNIGHT],delta):
		return
	if lineup.has(C.ASSASSIN) and hero_in_range(C.ASSASSIN):
		var assassin: Dictionary = lineup[C.ASSASSIN]
		s.assassinAttack += delta
		var interval := 1.0/float(assassin.speed)
		if s.assassinAttack >= interval:
			s.assassinAttack = fposmod(s.assassinAttack,interval)
			if fire_assassin(-1,assassin):
				return
	for attacker in s.enemies:
		attacker.hurt = maxf(0,attacker.hurt-delta)
		attacker.pose = maxf(0,attacker.pose-delta)
		if attacker.stun > 0:
			attacker.stun = maxf(0,attacker.stun-delta)
			continue
		attacker.attackIn -= delta
		if attacker.attackIn <= 0 and has_enemy_target(attacker):
			enemy_strike(attacker)
			if s.rest > 0:
				return
			attacker.attackIn += enemy_profile(attacker)[2]
		else:
			attacker.attackIn = maxf(0,attacker.attackIn)

func formation_x(slot: int) -> float:
	return 110.0-43.0*slot

func hero_x(hero: int) -> float:
	var position: float = s.heroX[hero]
	return position if s.enemy != null and position >= 0 else formation_x(party_position(hero))

func enemy_start_x(ordinal: int) -> float:
	return 327.0+ordinal*22.0

func enemy_x(enemy: Dictionary) -> float:
	return enemy.get("x",enemy_start_x(enemy.ordinal))

func enemy_range(enemy: Dictionary) -> float:
	return enemy_profile(enemy)[1]

func enemy_profile(enemy: Dictionary) -> Array:
	return C.enemy_profile(enemy.get("species",s.stage),enemy.b)

func enemy_in_range(enemy: Dictionary, hero: int, extra := 0.0) -> bool:
	return absf(enemy_x(enemy)-hero_x(hero)) <= enemy_range(enemy)+extra

func has_enemy_target(enemy: Dictionary) -> bool:
	for hero: int in living_party():
		if not ignores_hero(hero) and enemy_in_range(enemy,hero):
			return true
	return false

func hero_in_range(hero: int, enemy: Variant = null, extra := 0.0) -> bool:
	if enemy == null:
		enemy = hero_target(hero)
	return enemy != null and absf(hero_x(hero)-enemy_x(enemy)) <= float(C.ATTACK_RANGES[hero])+extra

func approach_range(origin: float, target: float, reach: float, speed: float) -> float:
	var distance := target-origin
	var boundary := maxf(1,reach-1.0)
	if absf(distance) <= boundary:
		return origin
	return move_toward(origin,target-signf(distance)*boundary,speed)

func advance_positions(delta: float, living: Array) -> void:
	if s.enemy == null or living.is_empty():
		return
	var enemy_front := enemy_x(s.enemy)
	for enemy: Dictionary in s.enemies:
		enemy_front = minf(enemy_front,enemy_x(enemy))
	for hero: int in living:
		if ignores_hero(hero):
			s.heroX[hero] = shadow_position()
			continue
		var target: Dictionary = hero_target(hero)
		var next := approach_range(hero_x(hero),enemy_x(target),C.ATTACK_RANGES[hero],HERO_MOVE_SPEEDS[hero]*delta)
		s.heroX[hero] = minf(next,maxf(0.0,enemy_front-FRONT_GAP))
	if C.PRIEST in living and C.GUNNER in living and party_position(C.PRIEST) == 1:
		var behind := maxf(16.0,hero_x(C.GUNNER)-8.0)
		if hero_x(C.PRIEST) > behind:
			s.heroX[C.PRIEST] = move_toward(hero_x(C.PRIEST),behind,HERO_MOVE_SPEEDS[C.PRIEST]*delta)
	var front_x := 0.0
	for hero: int in living:
		if not ignores_hero(hero):
			front_x = maxf(front_x,hero_x(hero))
	if front_x <= 0:
		return
	for enemy: Dictionary in s.enemies:
		if enemy.stun > 0:
			continue
		var speed := ENEMY_MOVE_SPEED + (14.0 if enemy.b else 0.0)
		var target_x := front_x
		if enemy_profile(enemy)[0] == "rear":
			for index in range(living.size()-1,-1,-1):
				var hero: int = living[index]
				if not ignores_hero(hero):
					target_x = hero_x(hero)
					break
		enemy.x = maxf(front_x+FRONT_GAP,approach_range(enemy_x(enemy),target_x,enemy_range(enemy),speed*delta))

func ignores_hero(hero: int) -> bool:
	return hero == C.ASSASSIN and s.shadowTime > 0

func hero_target(hero: int) -> Variant:
	if s.enemies.is_empty():
		return null
	var origin := hero_x(hero)
	var rear := ignores_hero(hero)
	var nearest: Dictionary = s.enemies[0]
	for enemy: Dictionary in s.enemies:
		if closer_target(enemy,nearest,origin,rear):
			nearest = enemy
	return nearest

func closer_target(first: Dictionary, second: Dictionary, origin: float, rear: bool) -> bool:
	var first_distance := absf(enemy_x(first)-origin)
	var second_distance := absf(enemy_x(second)-origin)
	if is_equal_approx(first_distance,second_distance):
		return first.ordinal > second.ordinal if rear else first.ordinal < second.ordinal
	return first_distance < second_distance

func shadow_position() -> float:
	var rear := 0.0
	for enemy: Dictionary in s.enemies:
		rear = maxf(rear,enemy_x(enemy))
	return rear+10.0

func end_shadow() -> void:
	if s.shadowTime <= 0:
		return
	shadow_from = hero_x(C.ASSASSIN)
	s.shadowTime = 0.0
	s.heroX[C.ASSASSIN] = -1.0
	shadow_to = hero_x(C.ASSASSIN)
	fx("assassin_shadow",.42)

func restore_party() -> void:
	for hero in range(C.HERO_IDS.size()):
		s[hp_key(hero)] = stats(hero).health

func recover_downed_allies() -> void:
	if s.rest > 0:
		return
	for hero: int in s.partySlots:
		if available(hero) and s[hp_key(hero)] <= 0:
			s[hp_key(hero)] = stats(hero).health

func blessing(hero: int) -> float:
	return 1.25 + .03*s.priestSkills[3] if s.bless > 0 and s.blessTarget == hero else 1.0

func knight_attack(knight: Dictionary, delta: float) -> bool:
	s.attack += delta
	var interval := 1.0 / float(knight.speed)
	if s.attack < interval:
		return false
	s.attack -= interval
	s.hits += 1
	var damage: float = knight.damage
	damage *= 1 + (.35 * s.skills[0] if s.hits % 3 == 0 else 0.0) + (.55 * s.skills[3] if s.hits % 5 == 0 else 0.0)
	if rng.randf() < knight.crit:
		damage *= 1.7
	animate_knight_attack(KnightAnimation.SWORD)
	return strike(damage*blessing(C.KNIGHT),0,1,false,false,C.KNIGHT,knight.leech)

func fx(key: String, duration: float) -> void:
	if not offline:
		effects[key] = duration

func animate_knight_attack(kind: int) -> void:
	knight_attack_kind = kind
	fx("swing",KnightAnimation.SWING_DURATION)

func update_cooldowns(delta: float) -> void:
	for index in range(skill_ready_counts.size()):
		var timers := cooldown_bank(index)
		var slot := cooldown_slot(index)
		var previous := float(timers[slot])
		var next := maxf(0,previous-delta)
		if next < .00001:
			next = 0.0
		timers[slot] = next
		if previous > 0 and next == 0 and not offline:
			skill_ready_counts[index] += 1

func auto_actions() -> bool:
	for index in AUTO_ORDER:
		if can_cast(index) and cast_skill(index):
			return true
	return false

func can_fire() -> bool:
	return active(C.GUNNER) and s.gunnerHP > 0 and s.cycle >= ENTRY_TIME and hero_in_range(C.GUNNER)

func cooldown_bank(index: int) -> Array:
	if index < 6:
		return s.cool
	return s.gunnerCD if index < 9 else s.assassinCD

func cooldown_slot(index: int) -> int:
	return index if index < 6 else index%3

func cooldown(index: int) -> float:
	return cooldown_bank(index)[cooldown_slot(index)]

func can_cast(index: int) -> bool:
	if index < 0 or index >= C.ACTIVE.size() or s.enemy == null or s.cycle < ENTRY_TIME or s.paused or s.done or cooldown(index) > 0:
		return false
	var hero := floori(index/3.0)
	if index == 10 and (ignores_hero(hero) or shadow_position() > 302):
		return false
	return active(hero) and s[hp_key(hero)] > 0 and (index in SUPPORT_SKILLS or hero_in_range(hero))

func cast_skill(index: int) -> bool:
	# The return value signals that this hit finished the enemy.
	if not can_cast(index):
		return false
	if index >= 9:
		return fire_assassin(index-9,stats(C.ASSASSIN))
	if index >= 6:
		return fire_gunner(index - 6)
	var priest := stats(1) if index >= 3 else {}
	var attack: float = stats(0).damage if index < 2 else 0.0
	s.cool[index] = C.COOLDOWNS[index] * (1.0 - .04*s.priestSkills[4] if index >= 3 else 1.0)
	if index >= 3:
		s.cast = .7
		s.castKind = index
	match index:
		0:
			s.stun = 2 + .15*s.knightExtra[0]
			for target in s.enemies:
				if hero_in_range(C.KNIGHT,target,SWEEP_REACH):
					target.stun = s.stun
			animate_knight_attack(KnightAnimation.BASH)
			return strike(attack*1.35*(1+.12*s.knightExtra[0]),0,1,false,false,C.KNIGHT)
		1:
			animate_knight_attack(KnightAnimation.LUNGE)
			var impact: float = attack*(1+.12*s.knightExtra[1])
			return strike(impact*1.9,impact*.45,3,false,false,C.KNIGHT)
		2:
			s.ward = 2 + .2*s.knightExtra[2]
		3:
			var target := C.PRIEST
			var hp_max: float = priest.health
			var lowest := 2.0
			for hero: int in living_party():
				var maximum: float = priest.health if hero == C.PRIEST else stats(hero).health
				var ratio := float(s[hp_key(hero)]) / maximum
				if ratio < lowest:
					target = hero
					hp_max = maximum
					lowest = ratio
			var healing := priest_healing()
			credit_heal(target,healing,hp_max,C.PRIEST)
			s.castTarget = target
			heal_fx_target = target
			fx("heal",.82)
		4:
			s.bless = 6 + .6*s.priestSkills[6]
			s.blessTarget = living_party()[0]
			s.castTarget = s.blessTarget
			fx("blessing",.70)
		5:
			return strike(priest.damage*1.6*(1+.15*s.priestSkills[7]),0,1,true,false,C.PRIEST)
	return false

func fire_gunner(index: int) -> bool:
	var gunner := stats(2)
	var talents: Array = s.gunnerSkills
	var growth := [1+.15*talents[5],1+.12*talents[6],1+.15*talents[7],1+.10*talents[4]]
	var scale: float = gunner.damage * growth[index if index >= 0 else 3]
	if rng.randf() < gunner.crit:
		scale *= 1.7
	if index >= 0:
		s.gunnerCD[index] = C.COOLDOWNS[index + 6] * (1-.04*talents[3])
	s.gunnerAnim = .9 if index == 1 else .6
	s.gunnerKind = index
	s.gunnerShot = 1.50 / gunner.speed
	match index:
		0: return strike(scale*2.2,scale*.65,3,false,false,C.GUNNER)
		1: return strike(scale*2.7,scale*.9,2,false,false,C.GUNNER)
		2: return strike(scale*3.1,0,1,false,true,C.GUNNER)
	return strike(scale*.94*blessing(C.GUNNER),0,1,false,false,C.GUNNER)

func fire_assassin(index: int, assassin: Dictionary) -> bool:
	var talents: Array = s.assassinSkills
	if index >= 0:
		s.assassinCD[index] = C.COOLDOWNS[index+9]*(1-.04*talents[4])
	assassin_move = index
	if index == 0:
		s.dodgeBuff = 4.0+.4*talents[3]
		fx("assassin_dodge",.6)
		return false
	fx("assassin_strike",.38)
	match index:
		1:
			shadow_from = hero_x(C.ASSASSIN)
			s.shadowTime = 4.0+.35*talents[5]
			s.heroX[C.ASSASSIN] = shadow_position()
			shadow_to = s.heroX[C.ASSASSIN]
			fx("assassin_shadow",.42)
			return strike(assassin.damage*2.35,0,1,false,true,C.ASSASSIN)
		2:
			var damage: float = assassin.damage*(1+.12*talents[6])
			return strike(damage*1.45,damage*1.05,2,false,false,C.ASSASSIN)
	var crit := 1.7 if rng.randf() < assassin.crit else 1.0
	return strike(assassin.damage*crit*blessing(C.ASSASSIN),0,1,false,false,C.ASSASSIN)

static func route_goal(zone: int, hardcore: bool) -> int:
	return (HARD_ROUTE if hardcore else NORMAL_ROUTE)[zone]

func spawn_enemy() -> void:
	finish_fight_report("replaced")
	end_shadow()
	recover_downed_allies()
	encounter_serial += 1
	var stage := int(s.stage)
	var boss: bool = s.attempt or (not s.farmLock and not s.cleared[stage] and stage < 9 and s.kills >= route_goal(stage,s.hardcore))
	var count := 1 if boss else rng.randi_range(1,2 if stage < 2 else 3)
	s.encounterSize = count
	s.enemies.clear()
	s.heroX.fill(-1.0)
	for index in range(count):
		var species := (stage ^ 1) if not boss and index == 1 and stage >= 2 else stage
		var kind: String = C.enemy_profile(species,boss)[0]
		var health := C.encounter_health(stage,boss,s.hardcore)
		var attack := C.encounter_attack(stage,boss,s.hardcore)
		if not boss:
			health *= rng.randf_range(.83,1.17)
			attack *= rng.randf_range(.8,1.2)
			if kind == "ranged":
				health *= .78
				attack *= .85
			elif kind == "splash":
				health *= 1.17
				attack *= .84
		var armor := C.encounter_armor(stage,boss,s.hardcore)
		s.enemies.append({"hp":roundf(health),"max":roundf(health),"b":boss,"atk":roundf(attack),"magic":kind == "ranged" or stage >= 7,
			"armor":armor,"species":species,"ordinal":index,"x":enemy_start_x(index),"attackIn":1.35+index*.47,"moves":0,"stun":0.0,"pose":0.0,"hurt":0.0,"balanceRevision":C.BALANCE_REVISION})
	sync_enemies()
	begin_fight_report(false)
	if boss:
		record_progress("encounter_start",{"boss":true,"enemies":s.enemies.map(func(enemy): return enemy.species),"count":count},true)
	s.attempt = false
	s.bolt = 0.0
	s.boltCD = 0.0
	s.attack = 0.0
	s.assassinAttack = 0.0
	s.enemyAttack = 0.0
	s.hits = 0

func sync_enemies() -> void:
	s.enemy = null if s.enemies.is_empty() else s.enemies[0]
	s.packLeft = s.enemies.size()

func strike(damage: float, splash := 0.0, target_limit := 1, magic := false, pierce := false, source := -1, leech := 0.0) -> bool:
	if s.enemies.is_empty() or (source >= 0 and not hero_in_range(source)):
		return false
	var fallen := []
	var targets: Array = s.enemies
	if source >= 0:
		targets = s.enemies.duplicate()
		var origin := hero_x(source)
		var rear := ignores_hero(source)
		targets.sort_custom(func(a,b): return closer_target(a,b,origin,rear))
	for index in range(mini(target_limit,targets.size())):
		var target: Dictionary = targets[index]
		if source >= 0 and index > 0 and not hero_in_range(source,target,SWEEP_REACH):
			continue
		var power := damage if index == 0 else splash
		var armor: float = 0.0 if magic or pierce else target.armor
		var amount := power*(1-armor)
		if source >= 0:
			var effective := minf(target.hp,amount)
			track_metric(Meter.DAMAGE,effective)
			fight_reports.add(C.HERO_IDS[source],"damage_dealt",effective)
			if leech > 0:
				var maximum: float = stats(source).health
				credit_heal(source,minf(effective*leech,maximum*.035),maximum,source)
		target.hp -= amount
		target.hurt = .17
		if target.hp <= 0:
			fallen.append(target)
	for target in fallen:
		s.enemies.erase(target)
		win_battle(target.b)
	sync_enemies()
	if not fallen.is_empty() and s.enemies.is_empty():
		end_shadow()
		finish_fight_report("win")
		s.cycle = 0.0
		recover_downed_allies()
		fx("death",.7)
		return true
	return false

func win_battle(boss: bool) -> void:
	s.total += 1
	var stage: int = s.stage
	var first_clear: bool = boss and not s.cleared[stage]
	var goal := route_goal(stage,s.hardcore)
	var checkpoint: int = int((s.kills+1)*ROUTE_SECTIONS/float(goal)) if not boss and not s.cleared[stage] else 0
	var reached: bool = checkpoint > 0 and checkpoint < ROUTE_SECTIONS and (s.kills+1)*ROUTE_SECTIONS == goal*checkpoint
	var early_bonus := maxi(0,12-2*s.stage) if not s.hardcore else 0
	var hardcore_mob_bonus: int = 60+14*s.stage if s.hardcore and not boss else 0
	var clear_gold: int = (HARD_CLEAR_GOLD if s.hardcore else NORMAL_CLEAR_GOLD)[stage] if first_clear else 0
	var reward := roundi((4+stage*2+early_bonus+hardcore_mob_bonus+clear_gold+(45+early_bonus*5 if boss else 0))*gold_multiplier())
	if reached:
		reward += roundi((12+stage*5)*gold_multiplier())
	s.gold += reward
	fight_reports.gold(reward)
	var xp_reward: float = (HARD_MOB_XP if s.hardcore else NORMAL_MOB_XP)[stage]
	if boss:
		xp_reward = (HARD_CLEAR_XP if s.hardcore else NORMAL_CLEAR_XP)[stage] if first_clear else (92+stage*5)/3.0
	elif s.hardcore or stage > 0:
		xp_reward *= 30.0/goal
	earn_experience(roundi(xp_reward*xp_multiplier()))
	if not boss:
		s.sealMeter += 1
		if (rng.randf() < .0035 or s.sealMeter >= 350) and (s.seals > 0 or used() < capacity()):
			s.seals += 1
			s.sealMeter = 0
			log_entry("Найдена печать призыва!")
	loot(boss)
	if boss:
		record_progress("boss_defeated",{"duration":s.cycle,"name":C.BOSSES[s.stage],"first_clear":not s.cleared[s.stage]},true)
		s.cleared[s.stage] = true
		if first_clear and stage == 8 and s.seals == 0:
			if used() < capacity():
				s.seals = 1
				log_entry("Получена печать для призыва Пустого короля")
			else:
				s.sealMeter = maxi(s.sealMeter,349)
		if s.stage == 9:
			s.hardcoreUnlocked = true
			if s.farmLock:
				if s.seals <= 0:
					leave_final_farm()
			elif s.hardcore:
				s.done = true
				log_entry("Хардкор завершён!")
			else:
				s.farmLock = false
				s.stage = 8
				s.kills = 0
				log_entry("Пустой король побеждён · отряд вернулся во Врата бездны. Хардкор открыт!")
		else:
			s.frontier = maxi(s.frontier,s.stage+1)
			if not s.farmLock:
				s.stage += 1
			s.kills = 0
			log_entry("Открыта область · " + C.ZONES[s.frontier])
	else:
		s.kills += 1
		if reached:
			log_entry("Маршрут пройден на %d%% · бонус золота" % (checkpoint*20))
		elif s.kills == goal and not s.cleared[stage]:
			if stage == 9:
				log_entry("Путь к Пустому королю открыт")
			elif not s.farmLock:
				log_entry("Босс готов к вызову")
	changed()

func boss_charging(attacker: Dictionary) -> bool:
	return attacker.b and (int(attacker.moves)+1)%3 == 0 and attacker.attackIn <= .65 and attacker.stun <= 0 and has_enemy_target(attacker)

func boss_alert(attacker: Dictionary) -> String:
	if not attacker.b:
		return ""
	if boss_charging(attacker):
		return enemy_profile(attacker)[3] + "!"
	if attacker.pose > 0 and attacker.get("heavyPose",false):
		return "УДАР!"
	return ""

func enemy_strike(attacker: Variant = null) -> void:
	if attacker == null:
		attacker = s.enemy
	if attacker == null:
		return
	var living := living_party()
	var kind: String = enemy_profile(attacker)[0]
	var primary := -1
	var aim := range(living.size()-1,-1,-1) if kind == "rear" else range(living.size())
	for index in aim:
		if not ignores_hero(living[index]) and enemy_in_range(attacker,living[index]):
			primary = index
			break
	if primary < 0:
		return
	var heavy := boss_charging(attacker)
	attacker.moves += 1
	attacker.pose = .42
	attacker.aimX = hero_x(living[primary])
	attacker.heavyPose = heavy
	var base: float = attacker.atk*(1.65 if heavy else 1.0)
	if s.stage == 9 and attacker.b and attacker.hp < attacker.max*.35:
		base *= 1.22
	if s.hardcore and s.stage == 9 and attacker.b:
		base *= minf(1.60,1+.065*maxi(0,int(attacker.moves)-17))
	var incoming := base
	if kind == "splash":
		for position in range(living.size()):
			if position != primary and not ignores_hero(living[position]) and enemy_in_range(attacker,living[position],22.0 if heavy else 13.0):
				take_hit(living[position],base*(.43 if heavy else .30),attacker.magic,heavy,attacker)
	for position in range(primary+1,living.size()):
		var hero: int = living[position]
		if kind == "melee" and not ignores_hero(hero) and (attacker.ordinal == position or heavy) and enemy_in_range(attacker,hero,12.0 if heavy else 0.0):
			var flank: float = incoming*([.40,.35][position-1] if heavy else [.33,.34][position-1])
			take_hit(hero,flank,attacker.magic,heavy,attacker)
			incoming -= flank
	var primary_hero: int = living[primary]
	if heavy:
		var pressure: float = stats(primary_hero).health*(.035 if not s.hardcore else .065)
		incoming += pressure
	take_hit(primary_hero,incoming,attacker.magic,heavy,attacker)
	fx("enemy_swing",.42)
	if living_party().is_empty():
		retreat(attacker.b)

func take_hit(hero: int, power: float, magic: bool, heavy: bool, attacker: Dictionary = {}) -> void:
	var hero_id: String = C.HERO_IDS[hero]
	if hero == C.KNIGHT and s.ward > 0:
		track_metric(Meter.ABSORBED,power)
		fight_reports.add(hero_id,"shield_absorbed",power)
		return
	var values := stats(hero)
	if values.dodge > 0 and rng.randf() < values.dodge:
		track_metric(Meter.DODGED,power)
		track_metric(Meter.DODGE_COUNT,1)
		fight_reports.add(hero_id,"dodges",1)
		fight_reports.add(hero_id,"damage_dodged",power)
		fx("assassin_evade",.58)
		return
	var armor_scale: float = 22+11*s.stage+(60+5*s.stage if s.hardcore else 0)
	var armor_rating: float = values.armor*(.78 if heavy else 1.0)*(.48 if magic else 1.0)
	var armor_reduction := minf(.55,armor_rating/(armor_rating+armor_scale))
	var after_armor := power*(1-armor_reduction)
	var amount: float = after_armor*(1-values.get("dr",0.0))
	if magic:
		amount *= 1-values.res
	track_metric(Meter.ABSORBED,maxf(0,power-amount))
	var key := hp_key(hero)
	var before: float = s[key]
	s[key] = maxf(0,s[key]-amount)
	track_metric(Meter.TAKEN,before-s[key])
	fight_reports.add(hero_id,"hits_taken",1)
	fight_reports.add(hero_id,"damage_taken",before-s[key])
	fight_reports.add(hero_id,"armor_absorbed",power-after_armor)
	fight_reports.add(hero_id,"other_mitigation",after_armor-amount)
	fight_reports.observe(hero_id,s[key],values.health)
	if before > 0 and s[key] == 0:
		var species: int = attacker.get("species",s.stage)
		var boss: bool = attacker.get("b",false)
		var cause: String = C.BOSSES[s.stage] if boss else C.MOBS[species]
		var death := {"hero":C.HERO_IDS[hero],"cause":cause,"boss":boss,
			"attack":enemy_profile(attacker)[3] if heavy and boss else C.enemy_profile(species,boss)[0],
			"heavy":heavy,"magic":magic,"raw_damage":power,"damage_after_defense":amount,"hp_before":before}
		if fight_reports.death(death):
			record_progress("hero_died",death,true)
	if hero == C.KNIGHT:
		fx("hurt",.18)
	elif hero == C.PRIEST:
		fx("priest_hurt",.22)
	elif hero == C.GUNNER:
		fx("gunner_hurt",.22)
	elif hero == C.ASSASSIN:
		fx("assassin_hurt",.22)

func credit_heal(hero: int, amount: float, maximum: float, healer := -1) -> void:
	var key := hp_key(hero)
	var effective := minf(amount,maxf(0,maximum-s[key]))
	s[key] += effective
	track_metric(Meter.HEALING,effective)
	fight_reports.add(C.HERO_IDS[hero],"healing_received",effective)
	if healer >= 0:
		fight_reports.add(C.HERO_IDS[healer],"healing_done",effective)

func track_metric(metric: int, amount: float) -> void:
	if not offline:
		meter.record(meter_time,metric,amount)

func retreat(boss: bool) -> void:
	if boss or fight_reports.fight.is_empty():
		record_progress("party_wipe",{"boss":boss,"duration":s.cycle},true)
	finish_fight_report("wipe")
	if boss and s.stage == 9 and s.enemy != null and s.enemy.b:
		s.seals += 1
	refund_queued_seal()
	clear_encounter()
	s.rest = REST_TIME
	if boss:
		var goal := route_goal(s.stage,s.hardcore)
		s.kills = clampi(s.kills,0,goal-ceili(goal*.05))
	log_entry("Отряд отступил от босса." if boss else "Отряд отступил.")

func can_summon() -> bool:
	return s.stage == 9 and not s.done and not s.attempt and s.seals > 0 and (s.enemy == null or not s.enemy.b) and (
		s.cleared[9] or s.kills >= route_goal(9,s.hardcore))

func summon() -> bool:
	if not can_summon():
		return false
	s.seals -= 1
	s.attempt = true
	if s.enemy == null:
		s.cycle = RUN_TIME
	log_entry("Печать использована. Пустой король призван.")
	record_progress("seal_used",{"remaining":s.seals,"repeat":s.farmLock})
	return true

func leave_final_farm() -> void:
	s.stage = 8
	s.kills = 0
	s.cycle = 0.0
	s.farmLock = false
	s.done = false
	log_entry("Печати закончились · отряд вернулся на локацию 9.")
	record_progress("final_farm_finished",{},true)

func record_progress(event: String, fields: Dictionary = {}, snapshot := false) -> void:
	if playtest.path.is_empty():
		return
	if not s.enemies.is_empty() and (event in ["party","equipped","unequipped","level_up"] or (event == "gold_spent" and fields.get("reason") != "debug")):
		fight_reports.configuration_changed()
	var entry := {"event":event,"game_seconds":snappedf(s.time,.1),"active_seconds":snappedf(s.activeTime,.1),
		"offline":offline,"zone":int(s.stage)+1,"difficulty":"hardcore" if s.hardcore else "normal",
		"encounter":encounter_serial,"gold":s.gold,"data":fields}
	if snapshot:
		entry.party = playtest_party()
		entry.legacy = s.meta
	playtest.append(entry)

func playtest_party() -> Array:
	var party := []
	for position in range(C.PARTY_LIMIT):
		var hero: int = s.partySlots[position]
		if not available(hero):
			continue
		var talents := []
		for index in range(8):
			talents.append(rank(hero,index))
		party.append({"hero":C.HERO_IDS[hero],"position":position+1,"level":hero_level(hero),"hp":s[hp_key(hero)],
			"talents":talents,"gear":gear(hero).duplicate(true),"stats":stats(hero)})
	return party

func begin_fight_report(continued: bool) -> void:
	if playtest.path.is_empty() or s.enemy == null:
		return
	var enemies := []
	for target: Dictionary in s.enemies:
		var species: int = target.get("species",s.stage)
		enemies.append({"species":species,"name":C.BOSSES[s.stage] if target.b else C.MOBS[species],
			"max_hp":target.max,"start_hp":target.hp,"armor":target.armor,"attack":target.atk,"pattern":enemy_profile(target)[0]})
	var context := {"zone":int(s.stage)+1,"difficulty":"hardcore" if s.hardcore else "normal","offline":offline,
		"encounter":encounter_serial,"boss":s.enemy.b,"game_seconds":snappedf(s.time,.1),"active_seconds":snappedf(s.activeTime,.1)}
	fight_reports.begin(context,enemies,playtest_party(),s.meta,continued)

func finish_fight_report(outcome: String) -> void:
	fight_reports.submit(playtest,outcome,{"game_seconds":snappedf(s.time,.1),"active_seconds":snappedf(s.activeTime,.1),"offline":offline})

func flush_fight_reports() -> void:
	fight_reports.flush_batch(playtest)

func clear_encounter() -> void:
	finish_fight_report("interrupted")
	encounter_serial += 1
	s.heroX.fill(-1.0)
	for key in ["cycle","attack","assassinAttack","enemyAttack","bolt","boltCD","cast","ward","stun","bless","gunnerAnim","dodgeBuff","shadowTime"]:
		s[key] = 0.0
	s.enemy = null
	s.enemies.clear()
	s.hits = 0
	s.attempt = false
	s.packLeft = 0
	effects = EMPTY_EFFECTS.duplicate()

func refund_queued_seal() -> void:
	if s.stage == 9 and s.attempt:
		s.seals += 1

func travel_to(stage: int) -> bool:
	if stage < 0 or stage > s.frontier or stage == s.stage:
		return false
	refund_queued_seal()
	s.stage = stage
	s.done = false
	s.kills = 0
	clear_encounter()
	recover_downed_allies()
	log_entry("Переход · " + C.ZONES[stage])
	record_progress("entered_zone",{},true)
	return true

func set_difficulty(hard: bool) -> bool:
	if hard == s.hardcore or (hard and not s.hardcoreUnlocked):
		return false
	var previous := "hardcore" if s.hardcore else "normal"
	var target := "hardcore" if hard else "normal"
	s.difficultyProgress[previous] = {"stage":s.stage,"frontier":s.frontier,"cleared":s.cleared.duplicate(),"done":s.done,"kills":s.kills}
	var progress: Variant = s.difficultyProgress[target]
	if progress == null:
		progress = {"stage":0,"frontier":0,"cleared":filled(10,false),"done":false,"kills":0}
	refund_queued_seal()
	for key in ["stage","frontier","done","kills"]:
		s[key] = progress[key]
	s.cleared = progress.cleared.duplicate()
	s.hardcore = hard
	s.farmLock = false
	clear_encounter()
	recover_downed_allies()
	log_entry("Начат поход · Хардкор" if hard else "Обычная сложность")
	record_progress("difficulty_changed",{},true)
	return true

func debug_action(action: String) -> void:
	match action:
		"lv+": s.level += 1; grant_point()
		"lv-":
			s.level = maxi(1,s.level-1)
			for hero in range(C.HERO_IDS.size()):
				clamp_hp(hero)
		"gold+": s.gold += 1000
		"gold-":
			var removed := mini(s.gold,1000)
			s.gold -= removed
			record_progress("gold_spent",{"reason":"debug","amount":removed})
		"item": loot(true,1.0)
		"item-":
			if not s.bag.is_empty():
				s.bag.pop_back()
		"seal":
			if s.seals > 0 or used() < capacity():
				s.seals += 1
		"heal": restore_party()
		"zone": s.frontier = mini(9,s.frontier+1)
		"point": grant_point()
	changed()
