extends RefCounted

const BATCH_SECONDS := 180.0
const BATCH_FIGHTS := 50
const METRICS := ["damage_dealt","damage_taken","healing_done","healing_received","regeneration","armor_absorbed","shield_absorbed","other_mitigation","dodges","damage_dodged","hits_taken","link_absorbed","charms"]
const ENEMY_STATS := ["max_hp","armor","attack"]
var fight := {}
var batch := {}
var batch_key := ""
var sampled_wipes := {}
var sampled_deaths := {}

func begin(context: Dictionary, enemies: Array, party: Array, legacy: Dictionary, continued: bool) -> void:
	fight = {"context":context,"start_party":party,"legacy":legacy.duplicate(true),"enemies":enemies,
		"heroes":{},"deaths":{},"battle_gold":0,"battle_xp":0,"continued":continued,"build_changed":false}
	for member in party:
		observe(member.hero,member.hp,member.stats.health)

func row_for(rows: Dictionary, hero: String) -> Dictionary:
	if not rows.has(hero):
		var row := {"min_hp":-1.0,"min_hp_ratio":-1.0}
		for metric in METRICS:
			row[metric] = 0.0
		rows[hero] = row
	return rows[hero]

func add(hero: String, metric: String, amount: float) -> void:
	if not fight.is_empty() and amount > 0:
		var row := row_for(fight.heroes,hero)
		row[metric] += amount

func observe(hero: String, hp: float, maximum: float) -> void:
	if not fight.is_empty():
		merge_minimum(row_for(fight.heroes,hero),{"min_hp":hp,"min_hp_ratio":clampf(hp/maxf(1,maximum),0,1)})

func merge_minimum(row: Dictionary, sample: Dictionary) -> void:
	for key in ["min_hp","min_hp_ratio"]:
		if sample[key] >= 0:
			row[key] = sample[key] if row[key] < 0 else minf(row[key],sample[key])

func gold(amount: int) -> void:
	if not fight.is_empty():
		fight.battle_gold += amount

func experience(amount: int) -> void:
	if not fight.is_empty():
		fight.battle_xp += amount

func configuration_changed() -> void:
	if not fight.is_empty():
		fight.build_changed = true

func death(data: Dictionary) -> bool:
	if fight.is_empty():
		return true
	var cause := "%s · %s · %s" % [data.hero,data.cause,data.attack]
	fight.deaths[cause] = int(fight.deaths.get(cause,0))+1
	if fight.context.boss:
		return true
	var key := "%s · %s · %s" % [fight.context.zone,fight.context.difficulty,cause]
	if sampled_deaths.has(key):
		return false
	sampled_deaths[key] = true
	return true

func submit(log, outcome: String, ended: Dictionary) -> void:
	if fight.is_empty():
		return
	var current := fight
	fight = {}
	var duration: float = snappedf(maxf(0,ended.game_seconds-current.context.game_seconds),.1)
	var context: Dictionary = current.context
	var debug: Dictionary = context.get("debug_modifiers",{})
	var end_debug: Dictionary = ended.get("debug_modifiers",debug)
	var signature := JSON.stringify([context.zone,context.difficulty,context.offline,debug,current.start_party.map(func(member):
		return [member.hero,member.position,member.level,member.talents,member.gear]),current.legacy])
	var first_wipe := outcome == "wipe" and not sampled_wipes.has(signature)
	if first_wipe:
		sampled_wipes[signature] = true
	if context.boss or outcome not in ["win","wipe"] or first_wipe or current.continued or current.build_changed or context.offline != ended.offline:
		flush_batch(log)
		round_rows(current.heroes)
		log.append({"event":"fight_summary","schema":3,"base_enemy_damage_scale":context.get("base_enemy_damage_scale",1.0),"debug_modifiers":debug,"zone":context.zone,"difficulty":context.difficulty,"offline":context.offline,
			"encounter":context.encounter,"game_seconds":ended.game_seconds,"active_seconds":ended.active_seconds,
			"data":{"outcome":outcome,"boss":context.boss,"started_game_seconds":context.game_seconds,
				"duration_seconds":duration,"battle_gold":current.battle_gold,"battle_xp":current.battle_xp,
				"debug_modifiers_end":end_debug,"enemies":current.enemies,"heroes":current.heroes,"deaths":current.deaths,
				"continued":current.continued,"build_changed":current.build_changed},"party":current.start_party,"legacy":current.legacy})
		return
	if batch_key != signature:
		flush_batch(log)
	if batch.is_empty():
		batch_key = signature
		batch = {"event":"fight_batch","schema":3,"base_enemy_damage_scale":context.get("base_enemy_damage_scale",1.0),"debug_modifiers":debug,"zone":context.zone,"difficulty":context.difficulty,"offline":context.offline,
			"party":current.start_party,"legacy":current.legacy,
			"data":{"started_game_seconds":context.game_seconds,"started_active_seconds":context.active_seconds,
				"first_encounter":context.encounter,"fight_count":0,"wins":0,"wipes":0,"battle_gold":0,"battle_xp":0,"duration_seconds":0.0,"heroes":{},"enemies":{},"deaths":{}}}
	batch.game_seconds = ended.game_seconds
	batch.active_seconds = ended.active_seconds
	var totals: Dictionary = batch.data
	totals.last_encounter = context.encounter
	totals.fight_count += 1
	totals.wins += int(outcome == "win")
	totals.wipes += int(outcome == "wipe")
	totals.duration_seconds += duration
	totals.battle_gold += current.battle_gold
	totals.battle_xp += current.battle_xp
	for hero: String in current.heroes:
		var row := row_for(totals.heroes,hero)
		for metric in METRICS:
			row[metric] += current.heroes[hero][metric]
		merge_minimum(row,current.heroes[hero])
	for enemy: Dictionary in current.enemies:
		accumulate_enemy(totals.enemies,enemy)
	for cause: String in current.deaths:
		totals.deaths[cause] = int(totals.deaths.get(cause,0))+int(current.deaths[cause])
	if totals.fight_count >= BATCH_FIGHTS or batch.game_seconds-totals.started_game_seconds >= BATCH_SECONDS:
		flush_batch(log)

func flush_due(log, game_seconds: float) -> void:
	if not batch.is_empty() and game_seconds-batch.data.started_game_seconds >= BATCH_SECONDS:
		flush_batch(log)

func accumulate_enemy(profiles: Dictionary, enemy: Dictionary) -> void:
	var key := str(enemy.species)
	if not profiles.has(key):
		profiles[key] = {"name":enemy.name,"pattern":enemy.pattern,"count":0}
	var profile: Dictionary = profiles[key]
	profile.count += 1
	for stat in ENEMY_STATS:
		var value: float = enemy[stat]
		if profile.count == 1:
			profile[stat] = {"min":value,"max":value,"sum":value}
		else:
			var total: Dictionary = profile[stat]
			total.min = minf(total.min,value)
			total.max = maxf(total.max,value)
			total.sum += value

func flush_batch(log) -> void:
	if batch.is_empty():
		return
	for profile: Dictionary in batch.data.enemies.values():
		for stat in ENEMY_STATS:
			var total: Dictionary = profile[stat]
			total.mean = snappedf(total.sum/profile.count,.001)
			total.erase("sum")
	round_rows(batch.data.heroes)
	log.append(batch)
	batch = {}
	batch_key = ""

func round_rows(rows: Dictionary) -> void:
	for row: Dictionary in rows.values():
		for metric in METRICS:
			row[metric] = snappedf(row[metric],.01)
		row.min_hp = snappedf(row.min_hp,.01)
		row.min_hp_ratio = snappedf(row.min_hp_ratio,.0001)
