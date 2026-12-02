extends RefCounted

const Progress = preload("res://scripts/progression.gd")
const DEFAULT_PATH := "user://ironbound_party15.json"
var path := DEFAULT_PATH

func write_game(game) -> Error:
	game.s.stamp = int(Time.get_unix_time_from_system()*1000)
	return write_snapshot(game.s,path)

func export_game(game, destination: String) -> Error:
	var absolute := ProjectSettings.globalize_path(destination).simplify_path().to_lower()
	var live := ProjectSettings.globalize_path(path).simplify_path().to_lower()
	if absolute in [live,live+".bak",live+".tmp"]:
		return ERR_INVALID_PARAMETER
	var snapshot: Dictionary = game.s.duplicate(true)
	snapshot.stamp = int(Time.get_unix_time_from_system()*1000)
	return write_snapshot(snapshot,destination)

func write_snapshot(snapshot: Dictionary, filename: String) -> Error:
	var temp := filename + ".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return result
	var current := ProjectSettings.globalize_path(filename)
	var backup := current + ".bak"
	if FileAccess.file_exists(current):
		result = DirAccess.rename_absolute(current,backup)
		if result != OK:
			return result
	result = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),current)
	if result != OK and FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup,current)
	return result

func read_file(filename: String) -> Dictionary:
	var file := FileAccess.open(filename,FileAccess.READ)
	if file == null or file.get_length() > 2_000_000:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {}
	var data: Variant = parser.data
	if data is String:
		if parser.parse(data) != OK:
			return {}
		data = parser.data
	if not data is Dictionary or data.get("v") != 1:
		return {}
	if not data.get("gear") is Array or not data.get("bag") is Array:
		return {}
	return data

func load_game(game) -> bool:
	var data := read_file(path)
	if data.is_empty():
		data = read_file(path + ".bak")
	return install(game,data)

func clean_item(raw: Variant, hero: int, slot: int = -1) -> Variant:
	if not raw is Dictionary or not raw.get("id") is String or not raw.get("name") is String:
		return null
	for key in ["slot","power","q"]:
		if typeof(raw.get(key)) not in [TYPE_INT,TYPE_FLOAT]:
			return null
	var index := int(raw.slot)
	if index < 0 or index >= 8 or (slot >= 0 and index != slot):
		return null
	var owner: String = raw.get("owner") if raw.get("owner") is String else ""
	if index >= 2:
		owner = "shared"
	elif hero >= 0:
		owner = Progress.C.HERO_IDS[hero]
	elif owner not in Progress.C.HERO_IDS:
		owner = "knight"
		for word in ["посох","книга","кодекс","молитвенник","евангелие"]:
			if word in raw.name.to_lower():
				owner = "priest"
				break
	var item := {"id":raw.id.left(120),"name":raw.name.left(120),"slot":index,"q":clampi(raw.q,0,3),"power":clampi(raw.power,1,1_000_000_000),"owner":owner}
	item.zone = clampi(safe_number(raw.get("zone"),0),0,10)
	if hero < 0:
		item.cell = clampi(safe_number(raw.get("cell"),-1),-1,Progress.BAG_TAB_SIZE*Progress.BAG_TAB_LIMIT-1)
	return item

func safe_number(value: Variant, fallback: Variant) -> Variant:
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)):
		return fallback
	return int(value) if fallback is int else float(value)

func clean_array(raw: Variant, defaults: Array) -> Array:
	var values := defaults.duplicate()
	if raw is Array:
		for i in range(mini(raw.size(),defaults.size())):
			if defaults[i] is bool:
				values[i] = raw[i] if raw[i] is bool else defaults[i]
			else:
				values[i] = safe_number(raw[i],defaults[i])
	return values

func clean_enemy(raw: Variant, fallback_slot: int, data: Dictionary, legacy := false) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var maximum: float = safe_number(raw.get("max"),0.0)
	var health: float = safe_number(raw.get("hp"),0.0)
	var attack: float = safe_number(raw.get("atk"),0.0)
	if maximum <= 0 or health <= 0 or attack <= 0:
		return {}
	var boss: bool = raw.get("b") == true
	var stage := int(data.stage)
	var previous_hardcore: bool = raw.get("hardBalance") != true
	var previous_max := Progress.C.previous_health(stage,boss,data.hardcore,previous_hardcore)
	if legacy:
		health = maxf(1,health*previous_max/maximum)
		maximum = previous_max
		attack *= (1.30/1.65 if boss else pow(1.56/1.60,stage))*(1.55/1.8 if data.hardcore else 1.0)
	var armor := Progress.C.encounter_armor(stage,boss,data.hardcore)
	var saved_armor := clampf(safe_number(raw.get("armor"),armor),0,.5)
	var revision := int(safe_number(raw.get("balanceRevision"),0))
	if revision in [2,3]:
		var old_health := Progress.C.encounter_health(stage,boss,data.hardcore)
		var old_attack := Progress.C.encounter_attack(stage,boss,data.hardcore)
		if data.hardcore:
			old_health = ([31000,36500,41000,52000,64000,78000,96000,118000,145000,258000] if boss else [10500,11500,13200,15200,17700,20500,24000,28000,33000,40000])[stage]
			old_attack = ([720,775,830,960,1120,1280,1480,1710,2010,2750] if boss else [240,280,330,380,445,510,590,680,775,900])[stage]
		elif boss and stage >= 5:
			old_health = [11500,16400,26000,39000,69000][stage-5]
			old_attack = [340,448,610,820,1280][stage-5]
		elif revision == 2 and stage < 4:
			old_health = ([1197,2500,3900,5600] if boss else [325,510,760,1100])[stage]
			old_attack = ([55,91,133,182] if boss else [10,16,24,38])[stage]
		var factor := Progress.C.encounter_health(stage,boss,data.hardcore)/old_health
		health *= factor
		maximum *= factor
		attack *= Progress.C.encounter_attack(stage,boss,data.hardcore)/old_attack
	elif revision < 2:
		var factor := Progress.C.encounter_health(stage,boss,data.hardcore)/previous_max
		health *= factor
		maximum *= factor
		attack *= Progress.C.encounter_attack(stage,boss,data.hardcore)/Progress.C.previous_attack(stage,boss,data.hardcore,previous_hardcore)
		saved_armor = armor
	return {
		"hp":minf(health,maximum),"max":maximum,"atk":attack,"b":boss,"magic":raw.get("magic") == true,
		"armor":saved_armor,"species":clampi(safe_number(raw.get("species"),stage),0,9),"ordinal":clampi(safe_number(raw.get("ordinal"),fallback_slot),0,2),
		"x":clampf(safe_number(raw.get("x"),327.0+fallback_slot*22.0),5,390),
		"attackIn":clampf(safe_number(raw.get("attackIn"),1.35+fallback_slot*.47),0,4),
		"moves":maxi(0,safe_number(raw.get("moves"),0)),"stun":clampf(safe_number(raw.get("stun"),0.0),0,4),
		"pose":0.0,"hurt":0.0,"balanceRevision":Progress.C.BALANCE_REVISION
	}

func clean_party(raw: Dictionary, rank: int) -> Array:
	var result := [-1,-1,-1]
	var capacity := mini(rank,Progress.C.PARTY_LIMIT)
	if raw.get("partySlots") is Array:
		for position in range(mini(capacity,raw.partySlots.size())):
			var hero: int = safe_number(raw.partySlots[position],-1)
			if hero >= 0 and hero < rank and hero not in result:
				result[position] = hero
	else:
		result[0] = 0
		var legacy: Dictionary = raw.party if raw.get("party") is Dictionary else {}
		for hero in range(1,capacity):
			if legacy.get(Progress.C.HERO_IDS[hero],true) == true:
				result[hero] = hero
	if result == [-1,-1,-1]:
		result[0] = 0
	return result

func install(game, raw: Dictionary) -> bool:
	if raw.is_empty():
		return false
	var data := Progress.fresh()
	for key in data:
		var value: Variant = raw.get(key)
		var fallback: Variant = data[key]
		if fallback is bool and value is bool:
			data[key] = value
		elif fallback is float or fallback is int:
			data[key] = safe_number(value,fallback)
		elif key in Progress.TALENT_KEYS or key in ["cleared","knightExtra","cool","gunnerCD","assassinCD"]:
			data[key] = clean_array(value,fallback)
	for key in Progress.TALENT_KEYS+["knightExtra"]:
		for i in range(data[key].size()):
			data[key][i] = clampi(data[key][i],0,5)
	for key in Progress.POINT_KEYS+Progress.XP_KEYS+["gold","kills","seals","total","sealMeter","time","activeTime","rest"]:
		data[key] = maxi(0,data[key]) if data[key] is int else maxf(0,data[key])
	data.level = clampi(data.level,1,1_000_000)
	data.stage = clampi(data.stage,0,9)
	data.frontier = clampi(data.frontier,data.stage,9)
	data.packLeft = clampi(data.packLeft,0,3)
	data.encounterSize = clampi(data.encounterSize,0,3)
	var hero_count: int = Progress.C.HERO_IDS.size()
	data.castTarget = clampi(data.castTarget,0,hero_count-1)
	data.blessTarget = clampi(data.blessTarget,0,hero_count-1)
	data.dodgeBuff = clampf(data.dodgeBuff,0,6)
	data.shadowTime = clampf(data.shadowTime,0,5.75)
	for index in range(3):
		data.assassinCD[index] = clampf(data.assassinCD[index],0,Progress.C.COOLDOWNS[index+9])
	data.heroX = clean_array(raw.get("heroX"),data.heroX)
	for hero in range(hero_count):
		data.heroX[hero] = clampf(data.heroX[hero],-1,390)
	if raw.get("meta") is Dictionary:
		for key in Progress.C.LEGACY:
			var bounds: Array = Progress.C.LEGACY[key]
			data.meta[key] = clampi(safe_number(raw.meta.get(key),int(data.meta[key])),1 if key == "slots" else 0,bounds[3])
			for tier in range(1,Progress.LEGACY_GROUPS.size()):
				var group: String = Progress.LEGACY_GROUPS[tier]
				if raw.meta.get(group) is Dictionary:
					data.meta[group][key] = clampi(safe_number(raw.meta[group].get(key),0),0,Progress.C.legacy_limit(key,tier))
	data.partySlots = clean_party(raw,data.meta.slots)
	for hero in range(1,hero_count):
		var level_key: String = Progress.LEVEL_KEYS[hero]
		var xp_key: String = Progress.XP_KEYS[hero]
		var points_key: String = Progress.POINT_KEYS[hero]
		var unlocked: bool = data.meta.slots > hero
		var inherit: bool = unlocked and hero != Progress.C.ASSASSIN
		if not raw.has(level_key):
			data[level_key] = data.level if inherit else 1
		data[level_key] = clampi(data[level_key],1,1_000_000)
		if not raw.has(xp_key) and inherit:
			data[xp_key] = data.xp
		if not raw.has(points_key):
			data[points_key] = data[level_key]
		elif not unlocked and not raw.has(level_key):
			data[points_key] = 1
	if data.cycle < 0 and not raw.has("rest"):
		data.rest = minf(5.0,3.0-data.cycle)
		data.cycle = 0.0
		data.hp = 0.0
	var visited := {}
	for hero in range(hero_count):
		var key: String = Progress.GEAR_KEYS[hero]
		if raw.get(key) is Array:
			for i in range(mini(raw[key].size(),8)):
				var item: Variant = clean_item(raw[key][i],hero,i)
				if item != null and not visited.has(item.id):
					data[key][i] = item
					visited[item.id] = true
	if raw.get("bag") is Array:
		for value in raw.bag:
			var item: Variant = clean_item(value,-1)
			if item != null and not visited.has(item.id):
				data.bag.append(item)
				visited[item.id] = true
			if data.bag.size() >= Progress.BAG_TAB_SIZE*Progress.BAG_TAB_LIMIT:
				break
	if not data.done and data.rest <= 0:
		if raw.get("enemies") is Array:
			for value in raw.enemies.slice(0,3):
				var enemy := clean_enemy(value,data.enemies.size(),data)
				if not enemy.is_empty():
					data.enemies.append(enemy)
		else:
			var enemy := clean_enemy(raw.get("enemy"),0,data,true)
			if not enemy.is_empty():
				data.enemies.append(enemy)
				for index in range(1,data.packLeft if not enemy.b else 1):
					var companion := enemy.duplicate()
					companion.hp = companion.max
					companion.ordinal = index
					companion.x += index*22
					companion.attackIn += index*.47
					data.enemies.append(companion)
	if raw.get("logs") is Array:
		data.logs.clear()
		for value in raw.logs.slice(0,30):
			if value is String:
				data.logs.append(value.left(180))
	if raw.get("difficultyProgress") is Dictionary:
		for key in data.difficultyProgress:
			var progress: Variant = raw.difficultyProgress.get(key)
			if progress is Dictionary:
				var zone := clampi(safe_number(progress.get("stage"),0),0,9)
				data.difficultyProgress[key] = {"stage":zone,"frontier":clampi(safe_number(progress.get("frontier"),0),zone,9),"cleared":clean_array(progress.get("cleared"),Progress.filled(10,false)),"done":progress.get("done") == true,"kills":maxi(0,safe_number(progress.get("kills"),0))}
	if not raw.has("cleared"):
		for i in range(10):
			data.cleared[i] = i < data.frontier or data.done
	data.hardcoreUnlocked = data.hardcoreUnlocked or data.hardcore or data.cleared[9] or data.done
	if data.done and not data.hardcore:
		data.stage = 8
		data.frontier = 9
		data.cleared[9] = true
		data.done = false
		data.kills = 0
		data.cycle = 0.0
		data.attempt = false
		data.farmLock = false
	if data.hardcore and data.difficultyProgress.normal == null:
		data.difficultyProgress.normal = {"stage":8,"frontier":9,"cleared":Progress.filled(10,true),"done":false,"kills":0}
	var normal: Variant = data.difficultyProgress.normal
	if normal != null and normal.done:
		normal.stage = 8
		normal.frontier = 9
		normal.cleared[9] = true
		normal.done = false
		normal.kills = 0
	game.s = data
	game.s.balanceRevision = Progress.C.BALANCE_REVISION
	if safe_number(raw.get("balanceRevision"),0) < 2:
		for hero in range(hero_count):
			var hp_key: String = game.hp_key(hero)
			if raw.has(hp_key) and data[hp_key] > 0:
				var ratio := clampf(data[hp_key]/game.legacy_max_health(hero),0,1)
				data[hp_key] = maxf(1,ratio*game.stats(hero).health)
	game.encounter_serial += 1
	game.sync_enemies()
	data.encounterSize = maxi(data.encounterSize,data.enemies.size())
	if game.s.enemy == null or not game.active(Progress.C.ASSASSIN):
		data.shadowTime = 0.0
	game.recover_downed_allies()
	if game.s.enemy != null and not raw.get("heroX") is Array:
		var elapsed := clampf(data.cycle,0,2.0)
		while elapsed > 0:
			var step := minf(elapsed,.10)
			game.advance_positions(step,game.living_party())
			elapsed -= step
	game.bag_cells()
	game.selected = clampi(data.selectedHero,0,mini(hero_count-1,data.meta.slots-1))
	data.selectedHero = game.selected
	for hero in range(hero_count):
		game.clamp_hp(hero)
	game.changed()
	return true

func simulate_offline(game, elapsed: float) -> void:
	if elapsed <= 15 or game.s.paused or game.s.done:
		return
	var total: int = game.s.total
	game.offline = true
	for _step in range(floori(minf(elapsed,43200) * 2.0)):
		game.tick(.5)
		if game.s.done:
			break
	game.finish_fight_report("offline_boundary")
	game.flush_fight_reports()
	game.offline = false
	game.log_entry("Офлайн · %d противников" % (game.s.total-total))
