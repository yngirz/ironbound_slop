extends "res://scripts/progression.gd"

const Meter = preload("res://scripts/battle_meter.gd")
const Playtest = preload("res://scripts/playtest_log.gd")
const FightReports = preload("res://scripts/fight_reports.gd")
const KnightAnimation = preload("res://scripts/knight_animation.gd")
const BattleDialogue = preload("res://scripts/battle_dialogue.gd")
const ExpansionCombat = preload("res://scripts/expansion_combat.gd")
const N = C.Expansion
var training_targets := 0
var meter := Meter.new()
var playtest := Playtest.new()
var fight_reports := FightReports.new()
var meter_time := 0.0
var pet_cooldown := 0.0
var pet_current := -1
var pet_pending := {}
var pet_fx := {}
const STEP := .10
const RUN_TIME := 1.15
const ENTRY_TIME := .75
const SPAWN_X := 454.0
const PACK_SPACING := 24.0
var animation_rates := {}
var enemy_previous_x := {}

func attack_rate(hero: int, speed: float) -> float:
	var base: float = base_attack_speed(hero)
	return clampf(speed/base,.5,3.0)

func route_speed() -> float:
	var runners := 0
	var stones := 0.0
	for hero: int in s.partySlots:
		if available(hero) and s[hp_key(hero)] > 0:
			runners += 1
			stones += wind_runes(hero)
	return movement_multiplier()*(1.0+.04*stones/maxi(1,runners))

func entry_time() -> float:
	return ENTRY_TIME if training_targets or s.cycle >= ENTRY_TIME else ENTRY_TIME/route_speed()

const REST_TIME := 5.0
const RETRY_DELAY := 900.0
const SHORT_RETRY := 300.0
const BOSS_LOSS_LIMIT := 3
var first_boss_death := {}
var boss_report := {}

func boss_key(stage: int) -> int:
	return stage+(20 if s.hell else (10 if s.hardcore else 0))
const HERO_MOVE_SPEEDS := [126.0,107.0,109.0,156.0,122.0,110.0,113.0,116.0,138.0,125.0,133.0,148.0] + N.MOVE
const ENEMY_MOVE_SPEED := 193.0
const SWEEP_REACH := 16.0
const FRONT_GAP := 25.0
const ROUTE_SECTIONS := 5
const SEAL_DROP_CHANCE := .0012 * DROP_FACTOR
const SEAL_PITY_KILLS := 1493
const FINAL_BOSS_AREA_SCALE := .65
const NORMAL_MOB_XP := [8,11,21,42,71,104,151,195,236,165]
const HARD_MOB_XP := [65,84,106,130,155,183,211,239,258,245]
const NORMAL_CLEAR_XP := [50,95,190,360,600,1000,1600,2300,3500,5500]
const HARD_CLEAR_XP := [500,675,900,1175,1520,1860,2300,2900,3700,5100]
const NORMAL_CLEAR_GOLD := [0,25,45,75,120,190,290,420,600,900]
const HARD_CLEAR_GOLD := [145,180,240,320,430,560,720,910,1150,1500]
const SUPPORT_SKILLS := [2,3,4,9,12,13,16,18,19,21,23,29,30,32,33,34]
const AUTO_ORDER := [32,2,3,4,9,12,13,16,18,19,21,23,15,17,14,0,1,5,6,7,8,10,11,20,22,29,24,25,26,27,28,30,31,33,34,41,40,39,45,51,53,55,56,36,37,38,42,43,44,46,47,48,49,50,52,54, 59, 57, 58, 62, 60, 61, 63, 64, 65, 68, 66, 67]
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
var charmed := {}
var charmed_fade := {}
var hunt_mark := {}
var blood_mark := {}
var rune_guard := {}
var new_action := {}
var new_attack := filled(C.HERO_IDS.size()-C.SUCCUBUS,0.0)
var sword_guard := 0.0
var noon_rage := 0.0
var noon_fireball := {}
var noon_beam := {}
var samurai_dash := {}
var action_serial := 0
var samurai_sequence := {}
var lina_echo := {}
var lina_link_time := 0.0
var lina_slow := {}
var lina_pulse := 0.0
var skill_ready_counts := filled(C.ACTIVE.size(),0)
var skill_cast_counts := filled(C.ACTIVE.size(),0)
var earned_combat_gold := 0
var dialogue := BattleDialogue.new()
var expansion := ExpansionCombat.new()
var seraph := preload("res://scripts/seraph.gd").new()
var presentation_events: Array[Dictionary] = []

func present(event: Dictionary) -> void:
	if offline:
		return
	event.encounter = encounter_serial
	event.time = s.time
	if presentation_events.size() >= 48:
		presentation_events.pop_front()
	presentation_events.append(event)

func assign_party(position: int, hero: int) -> bool:
	var changed_party := super.assign_party(position,hero)
	if changed_party:
		expansion.trio.dismiss(self)
		expansion = ExpansionCombat.new()
		if not active(C.SUCCUBUS):
			dismiss_charmed()
	return changed_party

const CAMP_REST_SECONDS := 1800.0
const CAMP_BUFF_SECONDS := 7200.0
const CAMP_DAMAGE := 1.15
const CAMP_GOLD := 1.20

func can_camp() -> bool:
	return not s.starterPending and s.campRemaining <= 0.0 and (not s.abyss or not s.abyssActive) and not living_party().is_empty()

func start_camp() -> bool:
	if not can_camp():
		return false
	s.campRemaining = CAMP_REST_SECONDS
	log_entry("Отряд разбил лагерь")
	changed()
	return true

func leave_camp() -> bool:
	if s.campRemaining <= 0.0:
		return false
	s.campRemaining = 0.0
	s.campRetry = s.activeTime+600.0
	log_entry("Отряд свернул лагерь раньше срока")
	changed()
	return true

func advance_camp(delta: float) -> void:
	if s.campRemaining <= 0.0:
		return
	s.campRemaining = maxf(0.0,s.campRemaining-delta)
	if s.campRemaining <= .0001:
		s.campRemaining = 0.0
		s.campBuff = CAMP_BUFF_SECONDS
		restore_party()
		log_entry("Отряд отдохнул · +%d%% урона, +20%% золота за бой" % camp_damage_percent())
		changed()

func tick(delta: float) -> void:
	if s.campRemaining > 0.0:
		advance_camp(delta)
		return
	if not charmed.is_empty() and not active(C.SUCCUBUS):
		dismiss_charmed()
	if s.starterPending:
		return
	if s.paused or (s.abyss and (not s.abyssActive or offline)) or (s.done and not s.abyss):
		return
	if seraph.update(self,delta): return
	if not offline:
		meter_time += delta
	s.campBuff = maxf(0.0,s.campBuff-delta)
	if s.abyss:
		s.abyssElapsed += delta
	if s.enemy != null and fight_reports.fight.is_empty():
		begin_fight_report(true)
	s.time += delta
	if not training_targets:
		advance_profile(delta)
	if not offline:
		s.activeTime += delta
		dialogue.tick(delta,living_party(),s.enemy == null and s.rest <= 0.0)
		if s.retryZone >= 0:
			s.retryRemaining = maxf(0.0,s.retryRemaining-delta)
	update_cooldowns(delta)
	tick_new_hero_effects(delta)
	for key in ["ward","stun","bless","cast","gunnerShot","gunnerAnim","dodgeBuff"]:
		var rate := 1.0
		if key == "gunnerAnim" and s.gunnerKind < 0:
			rate = animation_rates.get(C.GUNNER,1.0)
		elif key == "cast" and s.castKind == 6:
			rate = animation_rates.get(C.PRIEST,1.0)
		s[key] = maxf(0,s[key]-delta*rate)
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
	tick_support_and_shield(delta,living)
	var lineup := {}
	for hero: int in living:
		var values := stats(hero)
		lineup[hero] = values
		animation_rates[hero] = attack_rate(hero,values.speed)
		var key := hp_key(hero)
		var regen: float = values.health*(.008/6 if hero == C.KNIGHT else .003 if hero == C.PRIEST else .002)
		var before: float = s[key]
		if hero==19 and expansion.trio.stand>0:regen=0
		if hero!=21 and expansion.trio.curse>s.time:regen*=.5
		s[key] = minf(values.health,before+regen*delta)
		fight_reports.add(C.HERO_IDS[hero],"regeneration",s[key]-before)
	s.cycle += delta
	if s.enemy == null:
		if not offline and s.retryZone >= 0 and s.retryRemaining <= 0.0:
			var destination: int = s.retryZone
			if travel_to(destination):
				if destination == 9:
					summon()
				log_entry("Повторная попытка · этап %d" % (destination+1))
				return
			cancel_recovery_retry()
		if not charmed.is_empty():
			charmed.x = move_toward(charmed.x,clampf(hero_x(C.SUCCUBUS)+22.0,8.0,318.0),150.0*delta)
		if hero_channeling(C.NOON) or hero_channeling(C.SAMURAI):
			return
		if s.cycle >= RUN_TIME/route_speed() or (s.stage == 9 and not s.abyss):
			s.cycle = 0.0
			spawn_enemy()
		return
	advance_positions(delta,living)
	if s.cycle < entry_time():
		return
	if living.any(func(hero): return hero >= N.FIRST) and expansion.tick(self,delta):
		return
	if tick_pet(delta,living):
		return
	if tick_strike_sequences(delta) or tick_bleeds(delta) or tick_burns(delta):
		return
	if auto_actions() or seraph.skill == 2:
		return
	for hero in living:
		if chained(hero):
			lineup.erase(hero)
	s.boltCD = maxf(0,s.boltCD-delta)
	if s.bolt > 0:
		s.bolt = maxf(0,s.bolt-delta)
		if s.bolt == 0 and lineup.has(C.PRIEST):
			if strike(lineup[C.PRIEST].damage*.60*blessing(C.PRIEST),0,1,true,false,C.PRIEST):
				return
	if lineup.has(C.PRIEST) and hero_in_range(C.PRIEST) and s.cast <= 0 and s.boltCD <= 0:
		var target: Dictionary = hero_target(C.PRIEST)
		var offset := enemy_x(target)-hero_x(C.PRIEST)
		var distance := absf(offset-16.0)
		s.bolt = 0.0 if offset >= -6.0 and offset <= 28.0 else clampf(distance/560.0, STEP, .25)
		s.boltCD = 2.4/float(animation_rates.get(C.PRIEST,1.0))
		s.cast = .48
		s.castKind = 6
		if s.bolt > 0.0:
			present({"kind":"priest_bolt","hero":C.PRIEST,"enemy":target,"duration":s.bolt})
		elif strike(lineup[C.PRIEST].damage*.60*blessing(C.PRIEST),0,1,true,false,C.PRIEST):
			return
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
	for hero in range(C.SUCCUBUS,C.HERO_IDS.size()):
		if lineup.has(hero) and hero_in_range(hero) and new_hero_attack(hero,lineup[hero],delta):
			return
	if tick_charmed(delta):
		return
	for attacker in s.enemies:
		attacker.hurt = maxf(0,attacker.hurt-delta)
		attacker.pose = maxf(0,attacker.pose-delta)
		if attacker.stun > 0:
			attacker.stun = maxf(0,attacker.stun-delta)
			continue
		attacker.attackIn -= delta*(.68 if lina_slow.get("target",-1) == attacker.ordinal else 1.0)*expansion.enemy_speed(attacker,s.time)
		if attacker.attackIn <= 0 and has_enemy_target(attacker):
			enemy_strike(attacker)
			if s.rest > 0:
				return
			attacker.attackIn += enemy_profile(attacker)[2]
		else:
			attacker.attackIn = maxf(0,attacker.attackIn)

func pet_x() -> float:
	var rear := 320.0
	for hero: int in living_party():
		rear = minf(rear,hero_x(hero))
	return clampf(rear-18.0,12.0,302.0)

func tick_pet(delta: float, living: Array) -> bool:
	var pet := pet_active()
	if pet != pet_current:
		pet_current = pet
		pet_cooldown = 0.0
		pet_pending.clear()
		pet_fx.clear()
	if pet < 0 or pet == FINEK or living.is_empty() or s.rest > 0 or s.enemies.is_empty():
		pet_pending.clear()
		return false
	pet_cooldown = maxf(0.0,pet_cooldown-delta)
	if not pet_pending.is_empty():
		if int(pet_pending.encounter) != encounter_serial:
			pet_pending.clear()
		elif s.time >= float(pet_pending.impact):
			var target: Dictionary = {}
			for enemy: Dictionary in s.enemies:
				if int(enemy.ordinal) == int(pet_pending.ordinal):
					target = enemy
					break
			var power: float = pet_pending.power
			pet_pending.clear()
			if not target.is_empty() and hit_target(target,power,pet != 1,false,-1,0.0,false):
				return finish_hits([target])
		return false
	if pet_cooldown > 0.0:
		return false
	var target: Dictionary = s.enemies[0]
	for enemy: Dictionary in s.enemies:
		if enemy_x(enemy) < enemy_x(target):
			target = enemy
	var front := 0.0
	var power := 0.0
	for hero: int in living:
		front = maxf(front,hero_x(hero))
		power += float(stats(hero).damage)
	var reach: float = 43.0 if pet == 1 else 185.0
	if enemy_x(target)-(front if pet == 1 else pet_x()) > reach:
		return false
	power = maxf(1.0,power/maxi(1,living.size())*[.23,.33,.28][pet])
	var delay: float = [.32,.30,.40][pet]
	pet_cooldown = [2.4,2.1,2.6][pet]
	pet_pending = {"encounter":encounter_serial,"ordinal":target.ordinal,"impact":s.time+delay,"power":power}
	if not offline:
		pet_fx = {"pet":pet,"start":s.time,"delay":delay,"from":pet_x(),"to":enemy_x(target)}
	return false

func formation_x(slot: int) -> float:
	return 110.0-43.0*slot

func hero_x(hero: int) -> float:
	var position: float = s.heroX[hero]
	return position if s.enemy != null and position >= 0 else formation_x(party_position(hero))

func enemy_start_x(ordinal: int) -> float:
	return 327.0+ordinal*22.0 if training_targets else SPAWN_X+ordinal*PACK_SPACING

func enemy_x(enemy: Dictionary) -> float:
	return enemy.get("x",enemy_start_x(enemy.ordinal))

func enemy_range(enemy: Dictionary) -> float:
	return enemy_profile(enemy)[1]

func enemy_profile(enemy: Dictionary) -> Array:
	return C.enemy_profile(enemy.get("species",s.stage),enemy.b)

func enemy_in_range(enemy: Dictionary, hero: int, extra := 0.0) -> bool:
	return absf(enemy_x(enemy)-hero_x(hero)) <= enemy_range(enemy)+extra

func has_enemy_target(enemy: Dictionary) -> bool:
	# The charmed servant can only intercept an attack when it is already in reach.
	# It never becomes a movement target, so enemies keep advancing toward the party front.
	if charm_has_priority(enemy):
		return true
	if not enemy.b:
		var front := mob_target(living_party())
		return front >= 0 and enemy_in_range(enemy,front)
	for hero: int in living_party():
		if not ignores_hero(hero) and enemy_in_range(enemy,hero):
			return true
	return false

func charm_has_priority(enemy: Dictionary) -> bool:
	return not charmed.is_empty() and (not enemy.b or enemy_profile(enemy)[0] != "rear") and charm_in_range(enemy)

func charm_in_range(enemy: Dictionary) -> bool:
	return absf(enemy_x(enemy)-float(charmed.x)) <= enemy_range(enemy)

func mob_target(living: Array) -> int:
	var first := -1
	for hero: int in living:
		if ignores_hero(hero):
			continue
		if C.has_role(hero,"tank"):
			return hero
		if first < 0:
			first = hero
	return first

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

func chained(hero:int) -> bool:
	return hero != N.GOLD and s.enemy != null and expansion.trio.curse > s.time

func bind_allies() -> void:
	# Interrupt actions only. Ongoing ailments, regeneration and reactive passives keep ticking.
	noon_beam.clear()
	noon_fireball.clear()
	samurai_dash.clear()
	samurai_sequence.clear()
	s.bolt = 0.0
	s.cast = 0.0
	s.gunnerAnim = 0.0
	s.shadowTime = 0.0
	for ally in living_party():
		if ally != N.GOLD:
			new_action.erase(ally)
			s.heroX[ally] = hero_x(ally)

func advance_positions(delta: float, living: Array) -> void:
	if s.enemy == null or living.is_empty():
		return
	var entering: bool = not training_targets and s.cycle <= ENTRY_TIME+STEP
	var approach := route_speed() if entering else 1.0
	var enemy_front := enemy_x(s.enemy)
	for enemy: Dictionary in s.enemies:
		enemy_front = minf(enemy_front,enemy_x(enemy))
	for hero: int in living:
		if chained(hero) or hero_channeling(hero) or (hero >= N.FIRST and new_action.has(hero)):
			continue
		if ignores_hero(hero):
			s.heroX[hero] = shadow_position()
			continue
		var target: Dictionary = hero_target(hero)
		var next := approach_range(hero_x(hero),enemy_x(target),C.ATTACK_RANGES[hero],hero_move_speed(hero)*delta)
		s.heroX[hero] = minf(next,maxf(0.0,enemy_front-FRONT_GAP))
	if not chained(C.PRIEST) and C.PRIEST in living and C.GUNNER in living and party_position(C.PRIEST) == 1:
		var behind := maxf(16.0,hero_x(C.GUNNER)-8.0)
		if hero_x(C.PRIEST) > behind:
			s.heroX[C.PRIEST] = move_toward(hero_x(C.PRIEST),behind,hero_move_speed(C.PRIEST)*delta)
	var front_x := 0.0
	for hero: int in living:
		if not ignores_hero(hero):
			front_x = maxf(front_x,hero_x(hero))
	if front_x <= 0:
		return
	var tank := mob_target(living)
	for enemy: Dictionary in s.enemies:
		enemy_previous_x[enemy.ordinal] = enemy_x(enemy)
		if enemy.stun > 0 or expansion.rooted(enemy,s.time):
			continue
		var speed := (ENEMY_MOVE_SPEED + (14.0 if enemy.b else 0.0))*expansion.enemy_speed(enemy,s.time)
		if entering:
			# During the approach both the pack and scrolling terrain close the gap.
			var entry := smoothstep(230.0,320.0,enemy_x(enemy))
			speed = lerpf(speed,(speed+142.0)*approach,entry)
		var target_x := front_x
		if not enemy.b and tank >= 0:
			target_x = hero_x(tank)
		elif enemy.b and enemy_profile(enemy)[0] == "rear":
			for index in range(living.size()-1,-1,-1):
				var hero: int = living[index]
				if not ignores_hero(hero):
					target_x = hero_x(hero)
					break
		# Summons are never movement anchors: enemies always advance toward the party.
		var limit := target_x if not enemy.b else front_x
		var reach := enemy_range(enemy)
		if not training_targets:
			reach = minf(reach,maxf(FRONT_GAP,284.0-target_x))
		enemy.x = maxf(limit+FRONT_GAP,approach_range(enemy_x(enemy),target_x,reach,speed*delta))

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
	seraph.victims.clear()
	seraph.skill = -1
	seraph.fury = 0
	expansion.trio.dismiss(self)
	for hero in range(C.HERO_IDS.size()):
		s[hp_key(hero)] = stats(hero).health
	s.klinShield = -1.0
	s.klinGuard = 0.0
	s.klinReboot = 0.0
	s.klinAbsorbed = 0.0

func recover_downed_allies() -> void:
	if s.rest > 0 or s.abyss:
		return
	for hero: int in s.partySlots:
		if available(hero) and s[hp_key(hero)] <= 0 and not seraph.victims.has(hero):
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
		if can_cast(index) and (cast_skill(index) or seraph.skill == 2):
			return true
	return false

func can_fire() -> bool:
	return not chained(C.GUNNER) and active(C.GUNNER) and s.gunnerHP > 0 and s.cycle >= entry_time() and hero_in_range(C.GUNNER)

func cooldown_bank(index: int) -> Array:
	if index >= N.FIRST*3:
		return s.expansionCD
	if index < 6:
		return s.cool
	return [s.gunnerCD,s.assassinCD,s.succubusCD,s.runemageCD,s.linaCD,s.klinCD,s.archerCD,s.swordsmanCD,s.noonCD,s.samuraiCD][index/3-2]

func cooldown_slot(index: int) -> int:
	return index-N.FIRST*3 if index >= N.FIRST*3 else (index if index < 6 else index%3)

func cooldown(index: int) -> float:
	return cooldown_bank(index)[cooldown_slot(index)]

func can_cast(index: int) -> bool:
	if index < 0 or index >= C.ACTIVE.size() or index in C.PASSIVE_SKILLS or s.enemy == null or s.cycle < entry_time() or s.paused or s.campRemaining > 0.0 or (s.done and not s.abyss) or cooldown(index) > 0:
		return false
	var hero := floori(index/3.0)
	if chained(hero):return false
	if expansion.trio.is_copy(hero) and index%3!=0:return false
	if index == 10 and (ignores_hero(hero) or shadow_position() > 302):
		return false
	if not active(hero) or s[hp_key(hero)] <= 0:
		return false
	if index == 12 and hook_target() == null:
		return false
	if index == 13 and charm_target() == null:
		return false
	if index == 18 and living_party().size() < 2:
		return false
	if index == 19 and (not lina_echo.is_empty() or lowest_living_hp_ratio() >= .94):
		return false
	if index == 21 and (klin_shield() > klin_shield_max()*.72 or s.klinReboot > 0):
		return false
	if index == 23 and (klin_shield() > 0 or s.klinReboot > 0):
		return false
	if hero_channeling(hero) or (hero == C.SAMURAI and not samurai_sequence.is_empty()) or (hero == C.NOON and not noon_fireball.is_empty()):
		return false
	if hero >= N.FIRST:
		return not new_action.has(hero) and (index in ExpansionCombat.SUPPORT or hero_in_range(hero)) and expansion.ready(self,hero,index%3)
	return index in SUPPORT_SKILLS or hero_in_range(hero)

func cast_skill(index: int) -> bool:
	# The return value signals that this hit finished the enemy.
	if not can_cast(index):
		return false
	if not offline:
		skill_cast_counts[index] += 1
	if index >= N.FIRST*3:
		var hero := index/3
		s.expansionCD[cooldown_slot(index)] = C.COOLDOWNS[index]*(1.0-.04*rank(hero,4))
		return expansion.cast(self,hero,index%3)
	if index >= 12:
		return cast_new_skill(index,index/3)
	var caster := floori(index / 3.0)
	var visual_target: Variant = hero_target(caster)
	var target_x := hero_x(caster) if visual_target == null else enemy_x(visual_target)
	if index in [2, 3, 4, 9]:
		target_x = hero_x(caster)
	if index == 10:
		target_x = shadow_position()
	if index not in [3, 4]:
		present_cast(caster,index,target_x)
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
			present_cast(caster,index,hero_x(target))
			heal_fx_target = target
			fx("heal",.82)
		4:
			s.bless = 6 + .6*s.priestSkills[6]
			s.blessTarget = living_party()[0]
			s.castTarget = s.blessTarget
			present_cast(caster,index,hero_x(s.blessTarget))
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
	s.gunnerShot = C.GUNNER_SHOT_INTERVAL / gunner.speed
	match index:
		0: return strike(scale*2.2,scale*.65,3,false,false,C.GUNNER)
		1: return strike(scale*2.7,scale*.9,2,false,false,C.GUNNER)
		2: return strike(scale*3.1,0,1,false,true,C.GUNNER)
	return strike(scale*C.GUNNER_AUTO_SCALE*blessing(C.GUNNER),0,1,false,false,C.GUNNER)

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

func clear_new_hero_effects(preserve_charm := false) -> void:
	if not preserve_charm:
		dismiss_charmed()
	hunt_mark.clear()
	blood_mark.clear()
	rune_guard.clear()
	new_action.clear()
	new_attack.fill(0.0)
	lina_slow.clear()
	lina_link_time = 0.0
	sword_guard = 0.0
	noon_rage = 0.0
	noon_fireball.clear()
	noon_beam.clear()
	samurai_dash.clear()
	samurai_sequence.clear()

func dismiss_charmed() -> void:
	if charmed.is_empty():
		return
	charmed_fade = {"species":int(charmed.get("species",0)),"x":float(charmed.get("x",0.0)),"time":.52,"duration":.52}
	charmed.clear()

func tick_new_hero_effects(delta: float) -> void:
	if not charmed.is_empty():
		charmed.time -= delta
		charmed.buff = maxf(0,charmed.buff-delta)
		charmed.pose = maxf(0,charmed.pose-delta)
		if charmed.time <= 0.00001:
			dismiss_charmed()
	if not charmed_fade.is_empty():
		charmed_fade.time = maxf(0.0,float(charmed_fade.time)-delta)
		if charmed_fade.time <= 0.00001:
			charmed_fade.clear()
	for enemy: Dictionary in s.enemies:
		if enemy.has("whip_mark"):
			enemy.whip_mark = maxf(0.0,enemy.whip_mark-delta)
	sword_guard = maxf(0,sword_guard-delta)
	noon_rage = maxf(0,noon_rage-delta)
	lina_link_time = maxf(0,lina_link_time-delta)
	for effect in [hunt_mark,blood_mark,rune_guard,lina_slow]:
		if not effect.is_empty():
			effect.time -= delta
			if effect.time <= 0:
				effect.clear()
	if not hunt_mark.is_empty():
		hunt_mark.wait = maxf(0,hunt_mark.wait-delta)
	for hero: int in new_action.keys():
		new_action[hero].time -= delta
		if new_action[hero].time <= 0:
			new_action.erase(hero)

func hero_channeling(hero: int) -> bool:
	var action: Dictionary = new_action.get(hero,{})
	var kind: int = action.get("kind",-1)
	return active(hero) and s[hp_key(hero)] > 0 and kind in [30,34]

func new_action_fx(hero: int, kind: int, x: float, duration := .54) -> void:
	if hero == C.SWORDSMAN and kind >= 0:
		duration = .72
	action_serial += 1
	new_action[hero] = {"time":duration,"duration":duration,"kind":kind,"x":x,"serial":action_serial}
	if kind >= 0 and hero != C.NOON:
		present_cast(hero,kind,x)

func present_cast(hero: int, skill: int, x: float) -> void:
	present({"kind":"cast","hero":hero,"skill":skill,"x":x,"origin_x":hero_x(hero)})

func hook_target() -> Variant:
	var found: Variant = null
	var priority := -1
	for enemy: Dictionary in s.enemies:
		if hero_in_range(C.SUCCUBUS,enemy,145.0):
			var score := 1 if enemy_range(enemy) >= 70.0 else 0
			if found == null or score > priority or (score == priority and enemy_x(enemy) > enemy_x(found)):
				found = enemy
				priority = score
	return found

func charm_target() -> Variant:
	if not charmed.is_empty():
		return null
	for enemy: Dictionary in s.enemies:
		if not enemy.b and hero_in_range(C.SUCCUBUS,enemy,12.0):
			return enemy
	return null

func cast_new_skill(index: int, hero: int) -> bool:
	var talents: Array = s[TALENT_KEYS[hero]]
	var values := stats(hero)
	var target: Dictionary = hero_target(hero)
	var x := enemy_x(target)
	cooldown_bank(index)[cooldown_slot(index)] = C.COOLDOWNS[index]*(1-.04*talents[4])
	match index:
		12:
			target = hook_target()
			x = enemy_x(target)
			if not target.b:
				target.x = clampf(hero_x(hero)+FRONT_GAP,FRONT_GAP,390)
				target.stun = maxf(target.stun,1.4+.25*talents[3])
			new_action_fx(hero,index,x)
			var fallen := hit_target(target,values.damage*1.05,false,false,hero,0.0)
			if fallen:
				return finish_hits([target])
			target.whip_mark = C.WHIP_MARK_SECONDS
		13:
			target = charm_target()
			charmed = target.duplicate()
			charmed.max = maxf(1,target.max*(.30+.03*talents[5]))
			charmed.hp = maxf(1,charmed.max*target.hp/target.max)
			charmed.atk = minf(target.atk*(.25+.03*talents[7]),values.damage*.65)
			charmed.x = clampf(hero_x(hero)+22.0,8.0,318.0)
			charmed.pose = 0.0
			charmed.lungeReturnTime = 0.0
			charmed.attackIn = .65
			charmed.buff = 0.0
			charmed.time = C.CHARM_SECONDS
			x = enemy_x(target)
			fight_reports.add(C.HERO_IDS[C.SUCCUBUS],"charms",1)
			new_action_fx(hero,index,x)
			return false if training_targets else finish_hits([target])
		14:
			if not charmed.is_empty():
				charmed.buff = 5.0
			new_action_fx(hero,index,x)
			var power: float = values.damage*(1+.12*talents[6])
			return strike(power*1.55,power*1.05,3,false,false,hero)
		15:
			hunt_mark = {"target":target.ordinal,"time":7+.45*talents[7],"wait":0.0,"bonus":.18+.03*talents[3]}
		16:
			var target_hero: int = living_party()[0]
			for ally: int in living_party():
				if s[hp_key(ally)]/stats(ally).health < s[hp_key(target_hero)]/stats(target_hero).health:
					target_hero = ally
			rune_guard = {"hero":target_hero,"amount":values.health*(.22+.03*talents[5])+values.damage*.5,"time":6.0}
			x = hero_x(target_hero)
		17:
			blood_mark = {"target":target.ordinal,"time":6+.45*talents[7],"bonus":.14+.02*talents[6]}
		18:
			lina_link_time = lina_link_duration()
		19:
			var ally := lowest_living_hero()
			lina_echo = {"hero":ally,"time":2.0,"lost":0.0}
			x = hero_x(ally)
		20:
			lina_slow = {"target":target.ordinal,"time":4.0+.35*talents[6]}
		21:
			s.klinShield = minf(klin_shield_max(),klin_shield()+klin_shield_max()*(.48+.04*talents[3]))
			s.klinGuard = 2.0
			x = hero_x(hero)
		22:
			var charge := minf(values.damage*.85,s.klinAbsorbed*.35)
			s.klinAbsorbed = 0.0
			var base: float = values.damage*(1+.12*talents[5])
			new_action_fx(hero,index,x)
			return strike(base*1.65+charge,base*.95+charge*.55,2,false,false,hero)
		23:
			activate_klin_frame()
			return false
		24:
			new_action_fx(hero,index,x)
			return strike(values.damage*2.25*(1+.12*talents[3]),0,1,false,true,hero)
		25:
			var power: float = values.damage*(1+.10*talents[5])
			new_action_fx(hero,index,x)
			return strike(power*1.50,power,3,false,false,hero)
		26:
			target.stun = maxf(target.stun,(.7 if target.b else 2.1)+.15*talents[6])
			new_action_fx(hero,index,x)
			return strike(values.damage*1.30*(1+.12*talents[7]),0,1,false,false,hero)
		27:
			var power: float = values.damage*(1+.11*talents[3])
			new_action_fx(hero,index,x)
			return strike(power*1.75,power*1.20,3,false,false,hero)
		28:
			var multiplier := 3.60 if target.hp < target.max*.35 else 2.30
			new_action_fx(hero,index,x)
			return strike(values.damage*multiplier*(1+.12*talents[5]),0,1,false,false,hero)
		29:
			sword_guard = 4.0+.3*talents[7]
			x = hero_x(hero)
		30:
			var power: float = values.damage*(1+.12*talents[3])
			noon_beam = {"elapsed":0.0,"pulse":0,"damage":power*.425,"burn":power*.12}
			new_action_fx(hero,index,hero_x(hero),C.NOON_BEAM_DURATION)
			return false
		31:
			var power: float = values.damage*(1+.12*talents[5])
			noon_fireball = {"target":target,"x":x,"time":.30,"damage":power*2.2,"splash":power*1.05}
		32:
			noon_rage = 6.0+.4*talents[7]
			x = hero_x(hero)
		33:
			var targets: Array = s.enemies.duplicate()
			targets.sort_custom(func(a,b): return enemy_x(a) < enemy_x(b))
			var hits := []
			for enemy: Dictionary in targets:
				hits.append(enemy)
				hits.append(enemy)
			samurai_sequence = {"hits":hits,"time":.16,"kind":index,"damage":values.damage*.65*(1+.12*talents[3])}
			x = enemy_x(hits[0])
		34:
			var origin := hero_x(hero)
			samurai_dash = {"elapsed":0.0,"origin":origin,"targets":s.enemies.duplicate(),"damage":values.damage*1.50*(1+.12*talents[5])}
			new_action_fx(hero,index,origin,C.REN_DASH_DURATION)
			return false
	new_action_fx(hero,index,x)
	return false

func stats(hero: int) -> Dictionary:
	var values := super.stats(hero)
	expansion.trio.modify(self,hero,values)
	if expansion.blessing_until > s.time:
		values.speed *= ExpansionCombat.GUIDE_HASTE
	if s.campBuff > 0.0:
		values.damage *= 1.0+.01*camp_damage_percent()
	if hero == C.NOON and noon_rage > 0:
		values.damage *= 1.35+.05*s.noonSkills[6]
		values.speed *= 1.65
	return values

func tick_noon_beam(delta: float) -> bool:
	if noon_beam.is_empty():
		return false
	if not hero_channeling(C.NOON):
		noon_beam.clear()
		return false
	noon_beam.elapsed += delta
	var fallen := []
	while noon_beam.pulse < C.NOON_BEAM_PULSES.size() and noon_beam.elapsed >= C.NOON_BEAM_PULSES[noon_beam.pulse]:
		noon_beam.pulse += 1
		for enemy: Dictionary in s.enemies:
			if enemy.hp <= 0.0:
				continue
			if hit_target(enemy,noon_beam.damage,true,false,C.NOON,0.0):
				fallen.append(enemy)
			else:
				if enemy.get("burn_time",0.0) <= 0.0:
					enemy.burn_tick = 1.0
				enemy.burn_time = C.NOON_BURN_DURATION
				enemy.burn_power = noon_beam.burn
	if noon_beam.pulse >= C.NOON_BEAM_PULSES.size():
		noon_beam.clear()
	return finish_hits(fallen) if not fallen.is_empty() else false

func tick_samurai_dash(delta: float) -> bool:
	if samurai_dash.is_empty():
		return false
	if not hero_channeling(C.SAMURAI):
		samurai_dash.clear()
		return false
	samurai_dash.elapsed += delta
	var travel := clampf((samurai_dash.elapsed-C.REN_DASH_WINDUP)/C.REN_DASH_TRAVEL,0,1)
	if travel <= 0.0:
		return false
	var blade := lerpf(samurai_dash.origin,C.REN_DASH_EDGE,smoothstep(0.0,1.0,travel))
	var fallen := []
	for index in range(samurai_dash.targets.size()-1,-1,-1):
		var enemy: Dictionary = samurai_dash.targets[index]
		if enemy not in s.enemies:
			samurai_dash.targets.remove_at(index)
		elif travel >= 1.0 or enemy_x(enemy) <= blade+10.0:
			samurai_dash.targets.remove_at(index)
			if hit_target(enemy,samurai_dash.damage,false,false,C.SAMURAI,0.0):
				fallen.append(enemy)
	if travel >= 1.0 or samurai_dash.targets.is_empty():
		samurai_dash.clear()
	return finish_hits(fallen) if not fallen.is_empty() else false

func tick_burns(delta: float) -> bool:
	var fallen := []
	for enemy: Dictionary in s.enemies:
		var remaining: float = enemy.get("burn_time",0.0)
		if remaining <= 0.0:
			continue
		var elapsed := minf(remaining,delta)
		enemy.burn_time = maxf(0.0,remaining-elapsed)
		enemy.burn_tick -= elapsed
		while enemy.burn_tick <= .00001:
			enemy.burn_tick += 1.0
			if hit_target(enemy,enemy.burn_power,true,false,C.NOON,0.0):
				fallen.append(enemy)
				break
	return finish_hits(fallen) if not fallen.is_empty() else false

func tick_strike_sequences(delta: float) -> bool:
	if tick_noon_beam(delta) or tick_samurai_dash(delta):
		return true
	if not noon_fireball.is_empty():
		noon_fireball.time -= delta
		if noon_fireball.target in s.enemies and noon_fireball.has("splash"):
			noon_fireball.x = enemy_x(noon_fireball.target)
		if noon_fireball.time <= 0.0:
			var shot := noon_fireball
			noon_fireball = {}
			if shot.has("splash"):
				if explode_noon_fireball(shot):
					return true
			elif shot.target in s.enemies and hit_target(shot.target,shot.damage,true,false,C.NOON,0.0):
				if finish_hits([shot.target]):
					return true
	if samurai_sequence.is_empty():
		return false
	if not active(C.SAMURAI) or s.samuraiHP <= 0:
		samurai_sequence.clear()
		return false
	samurai_sequence.time -= delta
	if samurai_sequence.time > .00001:
		return false
	var kind: int = samurai_sequence.kind
	var hits: Array = samurai_sequence.hits
	if hits.is_empty():
		samurai_sequence.clear()
		return false
	var target: Dictionary = hits.pop_front()
	samurai_sequence.time += .16
	if not hits.is_empty():
		new_action_fx(C.SAMURAI,kind,enemy_x(hits[0]))
	if target in s.enemies and hit_target(target,samurai_sequence.damage,false,false,C.SAMURAI,0.0):
		return finish_hits([target])
	return false

func explode_noon_fireball(shot: Dictionary) -> bool:
	present({"kind":"noon_explosion","x":shot.x})
	var fallen := []
	for enemy: Dictionary in s.enemies:
		if absf(enemy_x(enemy)-float(shot.x)) <= C.NOON_FIREBALL_RADIUS:
			var damage: float = shot.damage if enemy == shot.target else shot.splash
			if hit_target(enemy,damage,true,false,C.NOON,0.0):
				fallen.append(enemy)
	return finish_hits(fallen) if not fallen.is_empty() else false

func tick_bleeds(delta: float) -> bool:
	var fallen := []
	for enemy: Dictionary in s.enemies:
		if enemy.get("bleed_time",0.0) <= 0:
			continue
		enemy.bleed_time = maxf(0.0,enemy.bleed_time-delta)
		enemy.bleed_tick -= delta
		if enemy.bleed_tick <= .00001:
			enemy.bleed_tick += 1.0
			if hit_target(enemy,enemy.bleed_power*enemy.bleed_stacks,false,true,C.SAMURAI,0.0,false):
				fallen.append(enemy)
	return finish_hits(fallen) if not fallen.is_empty() else false

func new_hero_attack(hero: int, values: Dictionary, delta: float) -> bool:
	if hero_channeling(hero) or (hero == C.SAMURAI and not samurai_sequence.is_empty()):
		return false
	if hero >= N.FIRST and new_action.has(hero):
		return false
	if hero == C.NOON and not noon_fireball.is_empty():
		return false
	var index := hero-C.SUCCUBUS
	new_attack[index] += delta
	var interval := 1.0/float(values.speed)
	if new_attack[index] < interval:
		return false
	new_attack[index] = fposmod(new_attack[index],interval)
	var duration := .72 if hero >= N.FIRST else .54
	duration = (.72 if hero == C.SWORDSMAN else duration)/attack_rate(hero,values.speed)
	new_action_fx(hero,-1,enemy_x(hero_target(hero)),duration)
	var power: float = values.damage*blessing(hero)*(1.7 if rng.randf() < values.crit else 1.0)
	if hero >= N.FIRST:
		return expansion.auto_attack(self,hero,hero_target(hero),power)
	if hero == C.NOON:
		noon_fireball = {"target":hero_target(hero),"time":.30*duration/.54,"damage":power}
		return false
	return strike(power,0,1,hero in [C.RUNEMAGE,C.LINA],false,hero)

func klin_shield_max() -> float:
	return stats(C.KLIN).health*(.32+.04*s.klinSkills[1])

func klin_shield() -> float:
	var maximum := klin_shield_max()
	return maximum if s.klinShield < 0 else minf(maximum,s.klinShield)

func activate_klin_frame() -> void:
	s.klinReboot = 2.4+.3*s.klinSkills[6]
	s.klinCD[2] = C.COOLDOWNS[23]*(1-.04*s.klinSkills[4])
	new_action_fx(C.KLIN,23,hero_x(C.KLIN))

func lowest_living_hero() -> int:
	var found := -1
	var ratio := 2.0
	for ally: int in living_party():
		var current: float = s[hp_key(ally)]/stats(ally).health
		if current < ratio:
			found = ally
			ratio = current
	return found

func lowest_living_hp_ratio() -> float:
	var ally := lowest_living_hero()
	return 1.0 if ally < 0 else s[hp_key(ally)]/stats(ally).health

func lina_link_duration() -> float:
	return 5.0+.2*s.linaSkills[0]

func lina_link_members() -> Array:
	if lina_link_time <= 0 or not active(C.LINA) or s.linaHP <= 0:
		return []
	return living_party()

func tick_support_and_shield(delta: float, living: Array) -> void:
	s.klinGuard = maxf(0,s.klinGuard-delta)
	if s.klinReboot > 0:
		s.klinReboot = maxf(0,s.klinReboot-delta)
		if s.klinReboot == 0 and C.KLIN in living:
			s.klinShield = minf(klin_shield_max(),klin_shield()+klin_shield_max()*(.22+.03*s.klinSkills[7]))
	if C.LINA not in living:
		lina_echo.clear()
		lina_pulse = 0.0
		return
	if not lina_echo.is_empty():
		lina_echo.time -= delta
		if lina_echo.time <= 0:
			var target: int = lina_echo.hero
			if target in living and lina_echo.lost > 0:
				var cap: float = stats(C.LINA).health*(.25+.03*s.linaSkills[7])
				credit_heal(target,minf(cap,lina_echo.lost*(.35+.04*s.linaSkills[3])),stats(target).health,C.LINA)
				new_action_fx(C.LINA,19,hero_x(target))
			lina_echo.clear()
	lina_pulse += delta
	if lina_pulse >= 2.6:
		lina_pulse = fposmod(lina_pulse,2.6)
		var pulse: float = stats(C.LINA).health*.006*(1+.15*s.linaSkills[5])
		for ally: int in living:
			credit_heal(ally,pulse,stats(ally).health,C.LINA)

func tick_charmed(delta: float) -> bool:
	if charmed.is_empty() or s.enemy == null or s.enemies.is_empty():
		return false
	var target: Dictionary = hero_target(C.SUCCUBUS)
	var target_x: float = enemy_x(target)
	var reach := enemy_range(charmed)
	var front := hero_x(C.SUCCUBUS)
	for ally: int in living_party():
		front = maxf(front,hero_x(ally))
	var desired_x := clampf(minf(front+46.0,target_x-maxf(13.0,minf(reach*.70,44.0))),8,318)
	charmed.x = move_toward(charmed.x,desired_x,150.0*delta)
	charmed.attackIn -= delta
	if absf(target_x-charmed.x) > reach or charmed.attackIn > 0:
		return false
	charmed.attackIn = enemy_profile(charmed)[2]
	charmed.pose = .42
	var damage: float = minf(charmed.atk,stats(C.SUCCUBUS).damage*.65)*(1.2 if charmed.buff > 0 else 1.0)
	if hit_target(target,damage,charmed.magic,false,C.SUCCUBUS,0.0):
		return finish_hits([target])
	return false


static func route_goal(zone: int, hardcore: bool) -> int:
	return C.route_goal(zone,hardcore)

static func route_position(kills: int, goal: int, looping: bool) -> int:
	return 1+posmod(kills-1,goal) if looping and kills > 0 else clampi(kills,0,goal)

static func route_gold_percent(kills: int, goal: int) -> int:
	return clampi(floori(float(kills)*ROUTE_SECTIONS/goal),0,ROUTE_SECTIONS-1)*5

func wind_runes(hero: int) -> float:
	var boots := 0.0
	for item in gear(hero):
		if item != null:
			for code in item.get("runes",[]):
				if code%4 == 1:
					boots += rune_strength(code)
	return boots

func hero_move_speed(hero: int) -> float:
	return HERO_MOVE_SPEEDS[hero]*movement_multiplier()*(1.0+.04*wind_runes(hero))

static func training_copy(state: Dictionary, targets: int):
	assert(targets in [1,3])
	var sim = load("res://scripts/combat.gd").new()
	sim.training_targets = targets
	sim.s = state.duplicate(true)
	sim.clear_encounter()
	sim.cancel_recovery_retry()
	sim.s.paused = false
	sim.s.done = false
	sim.s.rest = 0.0
	sim.s.campRemaining = 0.0
	sim.s.abyssActive = sim.s.abyss
	for index in sim.skill_ready_counts.size():
		sim.cooldown_bank(index)[sim.cooldown_slot(index)] = 0.0
	sim.restore_party()
	sim.spawn_enemy()
	return sim

func spawn_enemy() -> void:
	var final_stage: bool = s.stage == 9 and not s.abyss
	if final_stage and not training_targets:
		if offline_farm or s.done or (s.enemy != null and s.enemy.b and s.enemy.get("species",9) == 9):
			return
		if not s.attempt:
			if s.seals <= 0:
				leave_final_farm()
				return
			if (not s.cleared[9] or s.farmLock) and can_summon():
				summon()
			else:
				return
	s.relicPhoenixUsed = false
	clear_new_hero_effects(true)
	expansion.enemy_effects.clear()
	expansion.jobs.clear()
	finish_fight_report("replaced")
	end_shadow()
	expansion.trio.dismiss(self)
	recover_downed_allies()
	s.vacatedHealth.fill(1.0)
	expansion.trio.reset_wave()
	encounter_serial += 1
	first_boss_death.clear()
	enemy_previous_x.clear()
	pet_pending.clear()
	pet_fx.clear()
	var stage := int(s.abyssWave)%C.BOSSES.size() if s.abyss else int(s.stage)
	var boss: bool = not offline_farm and (s.abyss or final_stage or s.attempt or (not s.farmLock and not s.cleared[stage] and stage < 9 and s.kills >= route_goal(stage,s.hardcore)))
	var count := 1 if boss else rng.randi_range(2 if stage >= 4 else 1,2 if stage < 2 else 3)
	var elite_pack := not boss and stage >= 2 and rng.randf() < (.24 if s.hardcore else .17)
	if elite_pack:
		count = C.MAX_PACK_SIZE
	if training_targets:
		count = training_targets
		boss = count == 1
		elite_pack = false
	s.encounterSize = count
	s.enemies.clear()
	s.heroX.fill(-1.0)
	for index in range(count):
		var species := (stage ^ 1) if not boss and index%2 == 1 and stage >= 2 else stage
		var kind: String = C.enemy_profile(species,boss)[0]
		var health := C.encounter_health(stage,boss,s.hardcore)
		var attack := C.encounter_attack(stage,boss,s.hardcore)
		if s.abyss:
			var growth := pow(1.23,mini(s.abyssWave,100))
			health = C.encounter_health(9,true,true)*1.25*growth
			attack = C.encounter_attack(9,true,true)*1.18*growth
		elif s.hell:
			health *= 6.0 if boss else 3.9
			attack *= C.hell_boss_attack_scale(stage) if boss else 3.0
		if boss and not s.abyss:
			health *= C.campaign_boss_health_scale(stage,s.hardcore,s.hell)
			attack *= C.campaign_boss_attack_scale(stage,s.hardcore,s.hell)
		if not boss:
			health *= rng.randf_range(.83,1.17)
			attack *= rng.randf_range(.8,1.2)
			if stage >= 2:
				health *= 1.08
				attack *= 1.13
			if elite_pack:
				health *= 1.18
				attack *= 1.24
			if kind == "ranged":
				health *= .78
				attack *= .85
			elif kind == "splash":
				health *= 1.17
				attack *= .84
		var armor := C.encounter_armor(stage,boss,s.hardcore)
		if s.abyss:
			armor = minf(.50,C.encounter_armor(9,true,true)+.012*s.abyssWave)
		s.enemies.append({"hp":roundf(health),"max":roundf(health),"b":boss,"atk":roundf(attack),"magic":kind == "ranged" or stage >= 7,
			"armor":armor,"species":species,"ordinal":index,"x":enemy_start_x(index),"attackIn":1.35+index*.47,"moves":0,"stun":0.0,"pose":0.0,"hurt":0.0,"balanceRevision":C.BALANCE_REVISION})
	sync_enemies()
	begin_fight_report(false)
	if not offline:
		dialogue.react("boss" if boss else "pack",living_party(),-1,.88 if boss else (.24 if count > 1 else .09))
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
		if hit_target(target,power,magic,pierce,source,leech):
			fallen.append(target)
	return finish_hits(fallen)

func hit_target(target: Dictionary, power: float, magic: bool, pierce: bool, source: int, leech: float, apply_bleed := true, nonlethal := false) -> bool:
	var armor: float = 0.0 if magic or pierce else target.armor
	var amount := power*(1-armor*expansion.armor_factor(target,s.time))*expansion.vulnerability(target,s.time)
	if target.get("b",false) and relic_active(1):
		amount *= 1.10
	if float(target.get("whip_mark",0.0)) > 0.0:
		amount *= C.WHIP_MARK_MULTIPLIER
	if source >= 0:
		if hunt_mark.get("target",-1) == target.ordinal and hunt_mark.wait <= 0:
			hunt_mark.wait = .6
			amount *= 1+hunt_mark.bonus
		if source == N.SERAPH and seraph.fury_until > s.time and seraph.fury > 0:
			amount *= 1.0+seraph.fury
		if nonlethal and not training_targets:
			amount = minf(amount,maxf(0,target.hp-1.0))
		var effective := amount if training_targets else minf(target.hp,amount)
		if seraph.skill == 1:
			seraph.wounds[target.ordinal] = seraph.wounds.get(target.ordinal,0.0)+effective
		expansion.trio.record(self,target,effective)
		track_metric(Meter.DAMAGE,effective,source)
		fight_reports.add(C.HERO_IDS[source],"damage_dealt",effective)
		if not offline and dialogue.ready() and effective >= target.max*.36:
			dialogue.react("strike",living_party(),source,.21)
		if leech > 0:
			var maximum: float = stats(source).health
			credit_heal(source,minf(effective*leech,maximum*.035),maximum,source)
		if relic_active(2):
			var maximum: float = stats(source).health
			credit_heal(source,minf(effective*.04,maximum*.025),maximum,source)
		if blood_mark.get("target",-1) == target.ordinal:
			var maximum: float = stats(source).health
			credit_heal(source,minf(effective*blood_mark.bonus,maximum*.03),maximum,C.RUNEMAGE)
	var health: float = target.hp
	target.hp -= amount
	if training_targets and target.hp <= 0:
		target.hp = target.max
	target.hurt = .17
	if source == C.SAMURAI and apply_bleed and target.hp > 0:
		if not offline:
			skill_cast_counts[35] += 1
		var talents: Array = s.samuraiSkills
		if target.get("bleed_time",0.0) <= 0.0:
			target.bleed_stacks = 0
			target.bleed_tick = 1.0
		target.bleed_stacks = mini(target.bleed_stacks+1,5+talents[7])
		target.bleed_time = 5.0
		target.bleed_power = stats(C.SAMURAI).damage*.07*(1+.10*talents[6])
	if not offline and amount > 0 and target.has("ordinal") and not (source == N.SERAPH and seraph.skill == 2 and seraph.landed):
		present({"kind":"enemy_hit","enemy":target,"from":source,"health":health,
			"damage":amount if training_targets else minf(health,amount),"fatal":target.hp <= 0,"magic":magic,"piercing":pierce,
			"heavy":amount >= target.max*.15,"bleed":source == C.SAMURAI and not apply_bleed,"attack":knight_attack_kind if source == C.KNIGHT else s.gunnerKind})
	return target.hp <= 0

func finish_hits(fallen: Array) -> bool:
	for target in fallen:
		expansion.trio.collect(self,0)
		s.enemies.erase(target)
		win_battle(target.b)
	sync_enemies()
	if not fallen.is_empty() and s.enemies.is_empty():
		expansion.trio.shatter(self)
		expansion.trio.curse=0
		end_shadow()
		hunt_mark.clear()
		blood_mark.clear()
		rune_guard.clear()
		noon_fireball.clear()
		noon_beam.clear()
		samurai_dash.clear()
		samurai_sequence.clear()
		finish_fight_report("win")
		s.cycle = 0.0
		recover_downed_allies()
		fx("death",.7)
		return true
	return false

func win_battle(boss: bool) -> void:
	if boss and not s.abyss and not training_targets and s.lossBoss == boss_key(s.stage):
		s.bossLosses = 0
		s.lossBoss = -1
		boss_report = {}
	if not training_targets:
		roll_rune(boss)
	if boss and not offline:
		dialogue.react("victory",living_party(),-1,.85)
	if s.abyss:
		s.abyssWave += 1
		record_progress("abyss_boss_defeated",{"bosses":s.abyssWave,"run_seconds":s.abyssElapsed},true)
		loot(true,1.0,8+posmod(int(s.abyssWave)-1,2),"abyss")
		return
	s.total += 1
	var stage: int = s.stage
	if not boss and not s.hardcore and stage == 0:
		s.petMobKills = mini(300,int(s.petMobKills)+1)
	if boss and s.cycle > 0.0 and s.cycle < 30.0:
		s.petFastBoss = true
	var first_clear: bool = boss and not s.cleared[stage]
	if first_clear:
		var relic_id := unlock_relic_for_stage(stage)
		if relic_id >= 0:
			record_progress("relic_unlocked",{"id":C.RELICS[relic_id].id,"name":C.RELICS[relic_id].name},true)
	var goal := route_goal(stage,s.hardcore)
	var checkpoint: int = int((s.kills+1)*ROUTE_SECTIONS/float(goal)) if not offline_farm and not boss and not s.cleared[stage] else 0
	var reached: bool = checkpoint > 0 and checkpoint < ROUTE_SECTIONS and (s.kills+1)*ROUTE_SECTIONS == goal*checkpoint
	var early_bonus := maxi(0,12-2*s.stage) if not s.hardcore else 0
	var hardcore_mob_bonus: int = 45+8*s.stage if s.hardcore and not boss else 0
	var clear_gold: int = (HARD_CLEAR_GOLD if s.hardcore else NORMAL_CLEAR_GOLD)[stage] if first_clear else 0
	var reward := roundi((4+stage*2+early_bonus+hardcore_mob_bonus+clear_gold+(45+early_bonus*5 if boss else 0))*gold_multiplier())
	if reached:
		reward += roundi((12+stage*5)*gold_multiplier())
	if not offline_farm:
		var route_progress := goal if boss else route_position(s.kills+1,goal,s.farmLock or s.cleared[stage])
		reward = roundi(reward*(1.0+route_gold_percent(route_progress,goal)/100.0))
	if boss:
		reward = roundi(reward*(1+.2*legacy_rank("gold",4)))
	reward = roundi(reward*C.combat_gold_multiplier(stage)*s.debugModifiers[2]*event_multiplier(0,stage,1.75))
	if s.campBuff > 0.0:
		reward = roundi(reward*CAMP_GOLD)
	s.gold += reward
	earned_combat_gold += reward
	fight_reports.gold(reward)
	var xp_reward: float = (HARD_MOB_XP if s.hardcore else NORMAL_MOB_XP)[stage]
	if boss:
		xp_reward = (HARD_CLEAR_XP if s.hardcore else NORMAL_CLEAR_XP)[stage] if first_clear else (92+stage*5)/3.0
	elif s.hardcore or stage > 0:
		xp_reward *= 30.0/C.previous_route_goal(stage,s.hardcore)
	var awarded_xp := roundi(xp_reward*xp_multiplier()*(1+.15*legacy_rank("xp",4) if boss else 1.0)*event_multiplier(2,stage,1.5))
	fight_reports.experience(awarded_xp)
	earn_experience(awarded_xp)
	if not boss:
		s.sealMeter += 1
		if (rng.randf() < SEAL_DROP_CHANCE or s.sealMeter >= SEAL_PITY_KILLS) and (s.seals%STACK_LIMIT > 0 or used() < capacity()):
			s.seals += 1
			s.sealMeter = 0
			log_entry("Найдена печать призыва!")
	loot(boss)
	if boss:
		record_progress("boss_defeated",{"duration":s.cycle,"name":C.BOSSES[s.stage],"first_clear":not s.cleared[s.stage]},true)
		wipe_marks()[stage] = -1.0
		s.cleared[s.stage] = true
		if first_clear and stage == 8 and s.seals == 0:
			s.seals = 1
			log_entry("Получена печать для призыва Пустого короля")
		if s.stage == 9:
			s.hardcoreUnlocked = true
			if s.farmLock:
				if s.seals <= 0:
					leave_final_farm()
			elif s.hardcore:
				s.done = true
				log_entry("Ад пройден!" if s.hell else "Хардкор завершён!")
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
	elif not offline_farm:
		s.kills += 1
		if reached:
			log_entry("Маршрут %d%% · +%d%% к золоту" % [checkpoint*20,checkpoint*5])
		elif s.kills == goal and not s.cleared[stage] and not s.farmLock:
			log_entry("Босс готов к вызову")
	if first_clear:
		log_entry("Этап %d пройден · %s" % [stage+1,C.ZONES[stage]])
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
	var decoy := charm_has_priority(attacker)
	var primary := -1
	if decoy:
		if not charm_in_range(attacker):
			return
	elif not attacker.b:
		var tank := mob_target(living)
		if tank >= 0 and enemy_in_range(attacker,tank):
			primary = living.find(tank)
	else:
		var aim := range(living.size()-1,-1,-1) if kind == "rear" else range(living.size())
		for index in aim:
			if not ignores_hero(living[index]) and enemy_in_range(attacker,living[index]):
				primary = index
				break
	if primary < 0 and not decoy:
		return
	if expansion.divert(self,attacker):
		attacker.moves += 1
		return
	var heavy := boss_charging(attacker)
	attacker.moves += 1
	attacker.pose = .42
	attacker.aimX = charmed.x if decoy else hero_x(living[primary])
	attacker.heavyPose = heavy
	var trio=expansion.trio
	if not heavy and kind=="ranged" and trio.vacuum>s.time and trio.caught<5 and expansion.alive(self,20):
		trio.caught+=1
		expansion.effect(self,20,0,enemy_x(attacker),.45,"collect",20)
		return
	var base: float = attacker.atk*(1.65 if heavy else 1.0)
	if s.stage == 9 and attacker.b and attacker.hp < attacker.max*.35:
		base *= 1.22
	if s.abyss:
		base *= 1.0+.018*maxf(0,s.cycle-45.0)
	if s.hardcore and s.stage == 9 and attacker.b:
		base *= minf(1.60,1+.065*maxi(0,int(attacker.moves)-17))
	if decoy:
		charmed.hp -= base*C.CHARMED_DAMAGE_SCALE*s.debugModifiers[0]*(1-charmed.armor)
		if charmed.hp <= 0:
			dismiss_charmed()
		fx("enemy_swing",.42)
		return
	var incoming := base
	var area_scale := FINAL_BOSS_AREA_SCALE if not s.abyss and attacker.b and attacker.get("species",s.stage) == 9 else 1.0
	if kind == "splash":
		for position in range(living.size()):
			if position != primary and not ignores_hero(living[position]) and enemy_in_range(attacker,living[position],22.0 if heavy else 13.0):
				take_hit(living[position],base*(.43 if heavy else .30)*area_scale,attacker.magic,heavy,attacker)
	for position in range(primary+1,living.size()):
		var hero: int = living[position]
		if attacker.b and kind == "melee" and not ignores_hero(hero) and (attacker.ordinal == position or heavy) and enemy_in_range(attacker,hero,12.0 if heavy else 0.0):
			var flank: float = incoming*([.40,.35][position-1] if heavy else [.33,.34][position-1])
			take_hit(hero,flank,attacker.magic,heavy,attacker)
			incoming -= flank
	var primary_hero: int = living[primary]
	if heavy:
		var pressure: float = stats(primary_hero).health*(.10 if s.abyss else .085 if s.hardcore else .05)
		incoming += pressure
	take_hit(primary_hero,incoming,attacker.magic,heavy,attacker)
	if heavy and (s.abyss or s.hardcore or s.stage >= 4):
		for position in range(living.size()-1,-1,-1):
			var ally: int = living[position]
			if ally == primary_hero or s[hp_key(ally)] <= 0 or ignores_hero(ally):
				continue
			var secondary: float = base*(.28 if s.hardcore else .16)+stats(ally).health*(.065 if s.hardcore else .038)
			take_hit(ally,secondary*area_scale,attacker.magic,true,attacker)
			break
	fx("enemy_swing",.42)
	if living_party().is_empty():
		retreat(attacker.b)

func take_hit(hero: int, power: float, magic: bool, heavy: bool, attacker: Dictionary = {}) -> void:
	var hero_id: String = C.HERO_IDS[hero]
	power *= C.ENEMY_DAMAGE_SCALE*s.debugModifiers[0]
	if hero == C.KNIGHT and s.ward > 0:
		present({"kind":"block","hero":hero,"heavy":heavy})
		track_metric(Meter.ABSORBED,power)
		fight_reports.add(hero_id,"shield_absorbed",power)
		return
	var values := stats(hero)
	if values.dodge > 0 and rng.randf() < values.dodge:
		var grazes: bool = heavy and attacker.get("b",false)
		var avoided := power*(.70 if grazes else 1.0)
		track_metric(Meter.DODGED,avoided)
		track_metric(Meter.DODGE_COUNT,1)
		fight_reports.add(hero_id,"dodges",1)
		fight_reports.add(hero_id,"damage_dodged",avoided)
		present({"kind":"dodge","hero":hero})
		fx("assassin_evade",.58)
		if not grazes:
			return
		power -= avoided
	var armor_scale: float = 226 if s.abyss else 22+11*s.stage+(60+5*s.stage if s.hardcore else 0)
	var armor_rating: float = values.armor*(.78 if heavy else 1.0)*(.48 if magic else 1.0)
	var armor_reduction := minf(.55,armor_rating/(armor_rating+armor_scale))
	var after_armor := power*(1-armor_reduction)
	var amount: float = after_armor*(1-values.get("dr",0.0))
	if magic:
		amount *= 1-values.res
	if hero == C.SWORDSMAN and sword_guard > 0:
		amount *= 1.0-(.34+.03*s.swordsmanSkills[6])
	var shield := 0.0
	if rune_guard.get("hero",-1) == hero:
		shield = minf(amount,rune_guard.amount)
		rune_guard.amount -= shield
		amount -= shield
		fight_reports.add(hero_id,"shield_absorbed",shield)
		if rune_guard.amount <= 0:
			expansion.trio.collect(self,1)
			expansion.friend(hero).broken=true
			rune_guard.clear()
	if hero == C.KLIN:
		var field := klin_shield()
		var frame_was_active: bool = s.klinReboot > 0
		if field > 0:
			var shield_factor := .70 if s.klinGuard > 0 else 1.0
			var absorbed := minf(field,amount*shield_factor)
			s.klinShield = field-absorbed
			s.klinAbsorbed = minf(s.klinAbsorbed+absorbed,values.health)
			amount -= absorbed/shield_factor
			shield += absorbed
			fight_reports.add(hero_id,"shield_absorbed",absorbed)
			if s.klinShield <= 0:
				expansion.trio.collect(self,1)
				expansion.friend(hero).broken=true
			if s.klinShield <= 0 and s.klinCD[2] <= 0 and not frame_was_active:
				activate_klin_frame()
		if frame_was_active:
			amount *= .68
	amount = expansion.incoming(self,hero,maxf(0,amount),values.health)
	if shield > 0:
		present({"kind":"block","hero":hero,"heavy":heavy})
	var members := lina_link_members()
	var shared := amount
	var link_prevented := 0.0
	if amount > 0 and hero in members and members.size() > 1:
		link_prevented = amount*.20*(members.size()-1)
		shared = (amount-link_prevented)/members.size()
		fight_reports.add(C.HERO_IDS[C.LINA],"link_absorbed",link_prevented)
	track_metric(Meter.ABSORBED,maxf(0,power-amount)+link_prevented)
	fight_reports.add(hero_id,"hits_taken",1)
	fight_reports.add(hero_id,"armor_absorbed",power-after_armor)
	fight_reports.add(hero_id,"other_mitigation",after_armor-amount-shield)
	if shared != amount:
		for ally: int in members:
			apply_health_hit(ally,shared,power,magic,heavy,attacker,ally != hero)
	else:
		apply_health_hit(hero,amount,power,magic,heavy,attacker,false)

func apply_health_hit(hero: int, amount: float, power: float, magic: bool, heavy: bool, attacker: Dictionary, shared: bool) -> void:
	var hero_id: String = C.HERO_IDS[hero]
	var key := hp_key(hero)
	var before: float = s[key]
	var maximum: float = stats(hero).health
	var trio=expansion.trio
	if hero!=19 and trio.bond>s.time and expansion.alive(self,19):
		var redirected=amount*.42*(1.35 if trio.curse>s.time else 1.0)
		var hp=s.martyrHP
		apply_health_hit(19,redirected,power,magic,heavy,attacker,true)
		trio.cup=minf(1,trio.cup+maxf(0,hp-s.martyrHP)*1.6/stats(19).health)
		amount*=.30
	var after_damage := maxf(0.0,before-amount)
	if hero==19 and after_damage<=0 and (not trio.rescued or trio.stand>0):
		if not trio.rescued:
			trio.rescued=true
			trio.stand=s.time+5
			trio.debt=maximum*.5
		after_damage=1
	var actual_loss := before-after_damage
	s[key] = after_damage
	expansion.took_damage(self,hero,actual_loss,maximum)
	trio.hurt(self,hero,actual_loss,maximum)
	if heavy and magic and actual_loss>0 and (expansion.alive(self,N.MOTH) or expansion.alive(self,20) or expansion.alive(self,21)):
		trio.collect(self,2)
		if hero!=21 and not trio.is_copy(hero):trio.gain(self,1)
		expansion.friend(hero).wound = s.time+3.0
	var phoenix_saved := before > 0.0 and after_damage <= 0.0 and expansion.save_life(self,hero)
	if phoenix_saved:
		s[key] = maxf(1.0,maximum*.16)
	if not phoenix_saved and before > 0.0 and after_damage <= 0.0 and relic_active(4) and not s.relicPhoenixUsed:
		s[key] = maxf(1.0,maximum*.25)
		s.relicPhoenixUsed = true
		phoenix_saved = true
		present({"kind":"relic_revive","hero":hero})
		log_entry("Пепел феникса спасает "+C.SHORT[hero]+" от смертельного удара")
	if before > s[key] and not phoenix_saved:
		present({"kind":"hero_hit","hero":hero,"heavy":heavy or amount >= maximum*.20,"magic":magic})
	if lina_echo.get("hero",-1) == hero:
		lina_echo.lost += actual_loss
	track_metric(Meter.TAKEN,actual_loss)
	fight_reports.add(hero_id,"damage_taken",actual_loss)
	fight_reports.observe(hero_id,s[key],maximum)
	# Refresh without crediting healing or triggering death rewards.
	if training_targets and s[key] <= 0:
		s[key] = maximum
	if before > 0 and s[key] == 0:
		trio.death(self,hero)
		if not offline:
			dialogue.react("fallen",living_party(),-1,.95)
		var species: int = attacker.get("species",s.stage)
		var boss: bool = attacker.get("b",false)
		var cause: String = C.BOSSES[species if s.abyss else s.stage] if boss else C.MOBS[species]
		var death := {"hero":C.HERO_IDS[hero],"cause":cause,"boss":boss,
			"attack":enemy_profile(attacker)[3] if heavy and boss else C.enemy_profile(species,boss)[0],
			"heavy":heavy,"magic":magic,"shared_by_lina":shared,"raw_damage":power,"damage_after_defense":amount,"hp_before":before}
		if boss and first_boss_death.is_empty():
			first_boss_death = death.duplicate()
		if fight_reports.death(death):
			record_progress("hero_died",death,true)
	elif not offline and dialogue.ready() and amount >= maxf(1.0,maximum*.055):
		dialogue.react("heavy" if heavy or amount >= before*.26 else "hurt",living_party(),hero,.55 if heavy else .21)
	if hero == C.KNIGHT:
		fx("hurt",.18)
	elif hero == C.PRIEST:
		fx("priest_hurt",.22)
	elif hero == C.GUNNER:
		fx("gunner_hurt",.22)
	elif hero == C.ASSASSIN:
		fx("assassin_hurt",.22)

func credit_heal(hero: int, amount: float, maximum: float, healer := -1, allow_echo := true) -> void:
	if hero==19 and expansion.trio.stand>0:return
	if hero!=21 and expansion.trio.curse>s.time:amount*=.5
	if allow_echo and expansion.blessing_until > s.time:
		amount *= ExpansionCombat.GUIDE_HEALING
	if expansion.hero_effects.get(hero,{}).get("wound",0.0) > s.time:
		amount *= .80
	if allow_echo and healer >= 0 and C.has_role(healer,"support") and has_synergy("field_medic"):
		amount *= 1.12
	var key := hp_key(hero)
	var effective := minf(amount,maxf(0,maximum-s[key]))
	if amount-effective>maximum*.005:expansion.trio.collect(self,3)
	s[key] += effective
	if effective >= maximum*.025:
		present({"kind":"heal","hero":hero,"healer":healer})
	track_metric(Meter.HEALING,effective,healer if healer >= 0 else hero)
	fight_reports.add(C.HERO_IDS[hero],"healing_received",effective)
	if healer >= 0:
		fight_reports.add(C.HERO_IDS[healer],"healing_done",effective)
		if not offline and healer != hero and effective >= maximum*.12:
			dialogue.react("heal",living_party(),hero,.45)
	if allow_echo:
		expansion.share_heal(self,hero,effective,healer)

func track_metric(metric: int, amount: float, hero := -1) -> void:
	if not offline:
		meter.record(meter_time,metric,amount,hero)

func retreat(boss: bool) -> void:
	pet_pending.clear()
	pet_fx.clear()
	if s.abyss:
		finish_abyss("wipe")
		return
	if boss and not offline_farm and not training_targets and s.enemy != null:
		var key := boss_key(s.stage)
		s.bossLosses = int(s.bossLosses)+1 if s.lossBoss == key else 1
		s.lossBoss = key
		boss_report = {"key":key,"count":s.bossLosses,"party":s.partySlots.duplicate(),
			"first":first_boss_death.duplicate(),"duration":s.cycle,
			"remaining":clampf(s.enemy.hp/maxf(1,s.enemy.max),0,1)}
	s.friend_records.wipes += 1
	if boss or fight_reports.fight.is_empty():
		record_progress("party_wipe",{"boss":boss,"duration":s.cycle},true)
	finish_fight_report("wipe")
	var failed: int = s.stage
	var goal := route_goal(failed,s.hardcore)
	var marks := wipe_marks()
	if not offline_farm:
		marks.fill(-1.0)
		var kills: int = s.kills
		if s.farmLock and kills > 0:
			kills = 1+posmod(kills-1,goal)
		marks[failed] = 1.0 if boss else clampf(float(kills)/goal,0,1)
	if boss and s.stage == 9 and s.enemy != null and s.enemy.b:
		s.seals += 1
	refund_queued_seal()
	clear_encounter()
	s.rest = REST_TIME
	if not offline_farm and failed > 0 and (not s.farmLock or boss):
		s.stage = failed-1
		s.kills = 0
		s.farmLock = true
		s.retryZone = failed
		s.retryDuration = SHORT_RETRY if boss and s.bossLosses >= BOSS_LOSS_LIMIT else RETRY_DELAY
		s.retryRemaining = s.retryDuration
		log_entry("Отряд погиб · этап %d · фарм на этапе %d" % [failed+1,s.stage+1])
	else:
		if boss and not offline_farm:
			s.kills = 0
		log_entry("Отряд погиб · восстанавливается")
	changed()

func can_summon() -> bool:
	return s.campRemaining <= 0.0 and not s.abyss and s.stage == 9 and not s.done and not s.attempt and s.seals > 0 and s.enemy == null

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
	s.farmLock = true
	s.done = false
	log_entry("Нет печатей · отряд фармит на этапе 9.")
	record_progress("final_farm_finished",{},true)

func record_progress(event: String, fields: Dictionary = {}, snapshot := false) -> void:
	if event == "drop" and not offline and dialogue.ready() and fields.get("item",{}).get("q",0) >= 2:
		dialogue.react("loot",living_party(),-1,.70)
	if event == "boss_defeated":
		var records: Dictionary = s.friend_records
		var difficulty := campaign_key()
		var elapsed: float = fields.get("duration",s.cycle)
		records.bosses += 1
		var previous: Dictionary = records[difficulty]
		if elapsed > 0.0 and (previous.is_empty() or elapsed < previous.time):
			records[difficulty] = {"zone":s.stage,"time":elapsed}
	if playtest.path.is_empty():
		return
	if not s.enemies.is_empty() and (event in ["party","equipped","unequipped","level_up","talents_reset"] or (event == "gold_spent" and fields.get("reason") != "debug")):
		fight_reports.configuration_changed()
	var entry := {"event":event,"game_seconds":snappedf(s.time,.1),"active_seconds":snappedf(s.activeTime,.1),
		"offline":offline,"zone":int(s.stage)+1,"difficulty":difficulty_key(),
		"encounter":encounter_serial,"gold":s.gold,"data":fields}
	if snapshot:
		entry.party = playtest_party()
		entry.legacy = s.meta
		entry.relics = s.relics.duplicate()
		entry.relic_slots = s.relicSlots.duplicate()
		entry.synergies = active_synergies().map(func(value): return value.id)
	if s.debugModifiers != [1.0,1.0,1.0]:
		entry.debug_modifiers = playtest_modifiers()
	playtest.append(entry)

func playtest_modifiers() -> Dictionary:
	return {"incoming":s.debugModifiers[0],"loot":s.debugModifiers[1],"gold":s.debugModifiers[2]}

func playtest_party() -> Array:
	var party := []
	for position in range(C.PARTY_LIMIT):
		var hero: int = s.partySlots[position]
		if not available(hero):
			continue
		var talents := []
		for index in range(C.TALENT_COUNT):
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
			"max_hp":target.max,"start_hp":target.hp,"armor":target.armor,"attack":target.atk*C.ENEMY_DAMAGE_SCALE,"pattern":enemy_profile(target)[0]})
	var context := {"zone":int(s.stage)+1,"difficulty":difficulty_key(),"offline":offline,
		"encounter":encounter_serial,"base_enemy_damage_scale":C.ENEMY_DAMAGE_SCALE,"debug_modifiers":playtest_modifiers(),"boss":s.enemy.b,"game_seconds":snappedf(s.time,.1),"active_seconds":snappedf(s.activeTime,.1)}
	fight_reports.begin(context,enemies,playtest_party(),s.meta,continued)

func finish_fight_report(outcome: String) -> void:
	fight_reports.submit(playtest,outcome,{"game_seconds":snappedf(s.time,.1),"active_seconds":snappedf(s.activeTime,.1),"offline":offline,"debug_modifiers":playtest_modifiers()})

func flush_fight_reports() -> void:
	fight_reports.flush_batch(playtest)

func reset_progress() -> Error:
	var error := playtest.restart()
	if error != OK:
		return error
	fight_reports = FightReports.new()
	meter = Meter.new()
	meter_time = 0.0
	skill_ready_counts.fill(0)
	reset()
	clear_encounter()
	prepare_starter_selection()
	encounter_serial = 0
	dialogue = BattleDialogue.new()
	record_progress("session_started",{"loaded":false,"reason":"progress_reset","balance_revision":C.BALANCE_REVISION},true)
	playtest.flush()
	return OK

func clear_encounter() -> void:
	expansion.trio.dismiss(self)
	s.vacatedHealth.fill(1.0)
	expansion = ExpansionCombat.new()
	pet_pending.clear()
	pet_fx.clear()
	presentation_events.clear()
	clear_new_hero_effects()
	lina_echo.clear()
	lina_pulse = 0.0
	finish_fight_report("interrupted")
	expansion.trio.curse=0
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

func cancel_recovery_retry() -> void:
	s.retryZone = -1
	s.retryRemaining = 0.0

func travel_from_map(stage: int) -> bool:
	if not travel_to(stage):
		return false
	if stage == 9:
		summon()
	return true

func travel_to(stage: int) -> bool:
	if s.campRemaining > 0.0 or s.abyss or stage < 0 or stage > s.frontier or stage == s.stage:
		return false
	s.farmLock = false
	cancel_recovery_retry()
	refund_queued_seal()
	s.stage = stage
	s.done = false
	s.kills = 0
	clear_encounter()
	recover_downed_allies()
	log_entry("Переход · " + C.ZONES[stage])
	record_progress("entered_zone",{},true)
	return true

func set_difficulty(hard: bool, hell := false) -> bool:
	if s.campRemaining > 0.0:
		return false
	if hell and not abyss_unlocked():
		return false
	hard = hard or hell
	if hard and not s.hardcoreUnlocked:
		return false
	var left_abyss: bool = s.abyss
	if left_abyss:
		if s.abyssActive:
			finish_abyss("left")
		s.abyss = false
		restore_party()
	if hard == s.hardcore and hell == s.hell:
		return left_abyss
	var previous := campaign_key()
	var target := "hell" if hell else ("hardcore" if hard else "normal")
	s.difficultyProgress[previous] = {"stage":s.stage,"frontier":s.frontier,"cleared":s.cleared.duplicate(),"done":s.done,"kills":s.kills}
	var progress: Variant = s.difficultyProgress[target]
	if progress == null:
		progress = {"stage":0,"frontier":0,"cleared":filled(10,false),"done":false,"kills":0}
	refund_queued_seal()
	for key in ["stage","frontier","done","kills"]:
		s[key] = progress[key]
	s.cleared = progress.cleared.duplicate()
	s.hardcore = hard
	s.hell = hell
	s.farmLock = false
	cancel_recovery_retry()
	clear_encounter()
	recover_downed_allies()
	log_entry("Начат поход · "+difficulty_name())
	record_progress("difficulty_changed",{},true)
	return true

func enter_abyss() -> bool:
	if s.campRemaining > 0.0 or s.abyss or not abyss_unlocked():
		return false
	refund_queued_seal()
	clear_encounter()
	s.farmLock = false
	cancel_recovery_retry()
	s.abyss = true
	s.abyssActive = false
	return start_abyss()

func start_abyss() -> bool:
	if s.campRemaining > 0.0 or not s.abyss or s.abyssActive:
		return false
	clear_encounter()
	restore_party()
	for index in range(C.ACTIVE.size()):
		cooldown_bank(index)[cooldown_slot(index)] = 0.0
	s.abyssActive = true
	s.abyssElapsed = 0.0
	s.abyssWave = 0
	s.rest = 0.0
	log_entry("Бездна · первый босс приближается")
	record_progress("abyss_started",{},true)
	return true

func finish_abyss(reason: String) -> bool:
	if not s.abyss or not s.abyssActive:
		return false
	s.abyssActive = false
	if s.abyssElapsed > s.abyssBest:
		s.abyssBest = s.abyssElapsed
		s.abyssBestBosses = s.abyssWave
	finish_fight_report("wipe" if reason == "wipe" else "interrupted")
	record_progress("abyss_finished",{"reason":reason,"run_seconds":s.abyssElapsed,"bosses":s.abyssWave},true)
	clear_encounter()
	log_entry("Отряд погиб · забег в Бездне завершён" if reason == "wipe" else "Бездна · забег завершён")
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

func debug_profile_level(change: int) -> bool:
	var before := profile_level()
	var next := maxi(1,before+change)
	var xp := 50*next*(next-1)
	if next == before or xp > PROFILE_XP_CAP:
		return false
	s.profileXp = xp
	s.profileXpFraction = 0.0
	record_progress("debug_profile_level",{"before":before,"level":next,"profile_xp":s.profileXp})
	return true

func set_debug_multiplier(index: int, value: float) -> void:
	if index < 0 or index >= s.debugModifiers.size():
		return
	var next := clampf(value,1.0 if index == 0 else 0.0,10.0)
	if is_equal_approx(s.debugModifiers[index],next):
		return
	s.debugModifiers[index] = next
	fight_reports.configuration_changed()
	record_progress("debug_multiplier",playtest_modifiers())
	changed()

func debug_gold(amount: int) -> void:
	var before: int = s.gold
	s.gold = maxi(0,before+amount)
	record_progress("debug_gold",{"change":s.gold-before})
	changed()

func camp_damage_percent() -> int:
	return roundi((CAMP_DAMAGE-1.0)*100)+5*legacy_rank("slots",4)
