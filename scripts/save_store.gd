extends RefCounted

const Bond = preload("res://scripts/hero_bond.gd")

const Progress = preload("res://scripts/progression.gd")
const C = Progress.C
const DEFAULT_PATH := "user://ironbound_party15.json"
const OFFLINE_RATE := .25
const OFFLINE_CAP_SECONDS := 43200.0
const OFFLINE_REPORT_SECONDS := 3600.0
var path := DEFAULT_PATH

func persistent_state(game) -> Dictionary:
	if game is Progress and "expansion" in game and game.expansion.trio.shell>0:
		var snapshot=game.s.duplicate()
		snapshot[game.hp_key(game.expansion.trio.copy)]=0
		return snapshot
	return game.s

func write_game(game) -> Error:
	game.s.stamp = int(Time.get_unix_time_from_system()*1000)
	return write_snapshot(persistent_state(game),path)

func export_game(game, destination: String) -> Error:
	var absolute := ProjectSettings.globalize_path(destination).simplify_path().to_lower()
	var live := ProjectSettings.globalize_path(path).simplify_path().to_lower()
	if absolute in [live,live+".bak",live+".tmp"]:
		return ERR_INVALID_PARAMETER
	var snapshot: Dictionary = persistent_state(game).duplicate(true)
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
	var item := {"id":raw.id.left(120),"name":raw.name.left(120),"slot":index,"q":clampi(raw.q,0,C.VOID),"power":clampi(raw.power,1,1_000_000_000),"owner":owner}
	item.zone = clampi(safe_number(raw.get("zone"),0),0,10)
	if raw.get("origin") in ["craft","shop","abyss"]:
		item["origin"] = raw.origin
	if raw.get("new") == true:
		item["new"] = true
	if item.q == C.VOID and raw.get("fourSockets") == true:
		item.fourSockets = true
	if raw.get("runes") is Array:
		var stones := []
		for value in raw.runes.slice(0,Progress.sockets(item)):
			if (value is int or value is float) and value >= 0 and value < Progress.RUNE_COUNT and value == int(value):
				stones.append(int(value))
		if not stones.is_empty():
			item.runes = stones
			if raw.get("botRunes") is Array:
				var automatic := []
				for code in raw.botRunes.slice(0,stones.size()):
					if (code is int or code is float) and code == int(code):
						var k := int(code)
						if automatic.count(k) < stones.count(k):
							automatic.append(k)
				if not automatic.is_empty():
					item.botRunes = automatic
	if raw.get("pinned") is bool and raw.pinned:
		item["pinned"] = true
	if hero < 0:
		item.cell = clampi(safe_number(raw.get("cell"),-1),-1,Progress.BAG_SAVE_LIMIT-1)
	return item

func migrate_route_kills(kills: int, stage: int, hardcore: bool, looping: bool, saved_version: int) -> int:
	var previous: int = (Progress.C.SHORT_HARD_ROUTE if hardcore else Progress.C.SHORT_NORMAL_ROUTE)[stage] if saved_version == 1 else Progress.C.previous_route_goal(stage,hardcore)
	var progress := 1+posmod(kills-1,previous) if looping and kills > 0 else mini(kills,previous)
	return floori(float(progress)*Progress.C.route_goal(stage,hardcore)/previous)

func resume_timed_out_route(data: Dictionary, raw: Dictionary) -> void:
	var stage := clampi(safe_number(raw.get("retryStage"),-1),-1,data.frontier)
	if stage < 0 or safe_number(raw.get("retryKills"),0) != 0 or raw.get("retryBoss") == true:
		return
	for entry: String in data.logs:
		if entry.begins_with("Время вышло · этап %d · " % (stage+1)):
			data.stage = stage
			data.kills = 0
			data.enemies.clear()
			data.enemy = null
			data.cycle = 0.0
			data.rest = 0.0
			data.attempt = false
			data.farmLock = false
			var marks: Array = data.wipeMarksHardcore if data.hardcore else data.wipeMarksNormal
			marks[stage] = -1.0
			return
		if entry.begins_with("Отряд погиб · этап ") or entry.begins_with("Новая попытка · этап "):
			return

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
	if revision == 10 and data.hell and not data.abyss and boss and stage in [7,8]:
		attack = roundf(attack*Progress.C.hell_boss_attack_scale(stage)/3.3)
	elif revision == 7:
		attack *= Progress.C.attack_boost(stage,boss)
	elif revision in [4,5,6]:
		var factor := Progress.C.encounter_health(stage,boss,data.hardcore)/Progress.C.base_encounter_health(stage,boss,data.hardcore)
		health *= factor
		maximum *= factor
		attack *= Progress.C.encounter_attack(stage,boss,data.hardcore)/Progress.C.base_encounter_attack(stage,boss,data.hardcore)
	elif revision in [2,3]:
		var old_health := Progress.C.base_encounter_health(stage,boss,data.hardcore)
		var old_attack := Progress.C.base_encounter_attack(stage,boss,data.hardcore)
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
	if revision < 12 and boss and not data.abyss and not (data.hardcore and not data.hell and stage == 3):
		var health_factor := Progress.C.campaign_boss_health_scale(stage,data.hardcore,data.hell)
		health *= health_factor
		maximum *= health_factor
		attack *= Progress.C.campaign_boss_attack_scale(stage,data.hardcore,data.hell)
		if data.hell and stage == 6:
			attack *= Progress.C.hell_boss_attack_scale(stage)/3.3
	if revision < 13 and boss and not data.abyss and data.hardcore and not data.hell and stage == 3:
		health *= .93
		maximum *= .93
		attack *= .88
	return {
		"hp":minf(health,maximum),"max":maximum,"atk":attack,"b":boss,"magic":raw.get("magic") == true,
		"armor":saved_armor,"species":clampi(safe_number(raw.get("species"),stage),0,9),"ordinal":clampi(safe_number(raw.get("ordinal"),fallback_slot),0,Progress.C.MAX_PACK_SIZE-1),
		"x":clampf(safe_number(raw.get("x"),454.0+fallback_slot*24.0),5,530),
		"attackIn":clampf(safe_number(raw.get("attackIn"),1.35+fallback_slot*.47),0,4),
		"moves":maxi(0,safe_number(raw.get("moves"),0)),"stun":clampf(safe_number(raw.get("stun"),0.0),0,4),
		"pose":0.0,"hurt":0.0,"balanceRevision":Progress.C.BALANCE_REVISION
	}

func clean_party(raw: Dictionary, roster: Array) -> Array:
	var result := [-1,-1,-1]
	var capacity := mini(roster.count(true),Progress.C.PARTY_LIMIT)
	if capacity == 0:
		return result
	if raw.get("partySlots") is Array:
		for position in range(mini(capacity,raw.partySlots.size())):
			var hero: int = safe_number(raw.partySlots[position],-1)
			if hero >= 0 and hero < roster.size() and roster[hero] and hero not in result:
				result[position] = hero
	else:
		result[0] = roster.find(true)
		var legacy: Dictionary = raw.party if raw.get("party") is Dictionary else {}
		for hero in range(1,capacity):
			if roster[hero] and legacy.get(Progress.C.HERO_IDS[hero],true) == true:
				result[hero] = hero
	if result == [-1,-1,-1]:
		result[0] = roster.find(true)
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
		elif key in Progress.TALENT_KEYS or key in ["cleared","knightExtra","cool","gunnerCD","assassinCD","succubusCD","runemageCD","linaCD","klinCD","archerCD","swordsmanCD","noonCD","samuraiCD"]:
			data[key] = clean_array(value,fallback)
	data.reserveFifths = clean_array(raw.get("reserveFifths"),data.reserveFifths)
	for i in data.reserveFifths.size():
		data.reserveFifths[i] = clampi(data.reserveFifths[i],0,4)
	data.lossBoss = clampi(data.lossBoss,-1,29)
	data.bossLosses = maxi(0,int(data.bossLosses))
	data.retryDuration = game.SHORT_RETRY if data.retryDuration == game.SHORT_RETRY else game.RETRY_DELAY
	data.expansionCD = clean_array(raw.get("expansionCD"),data.expansionCD)
	for index in range(data.expansionCD.size()):
		data.expansionCD[index] = clampf(data.expansionCD[index],0.0,Progress.C.Expansion.COOLDOWNS[index])
	data.relics = clean_array(raw.get("relics"),data.relics)
	data.relicSlots = clean_array(raw.get("relicSlots"),data.relicSlots)
	data.relicPhoenixUsed = raw.get("relicPhoenixUsed") == true
	for key in Progress.TALENT_KEYS+["knightExtra"]:
		for i in range(data[key].size()):
			data[key][i] = clampi(data[key][i],0,5)
	restore_talents(data,raw)
	for resource in ["fragments","catalysts","runeStock"]:
		data[resource] = clean_array(raw.get(resource),data[resource])
		for quality in data[resource].size():
			data[resource][quality] = clampi(data[resource][quality],0,1_000_000_000)
	data.bagSortMode = clampi(int(data.bagSortMode),0,2)
	var unsorted: Variant = raw.get("bagUnsortedCells")
	if unsorted is Dictionary:
		for key in unsorted.keys().slice(0,Progress.BAG_SAVE_LIMIT):
			var cell := int(safe_number(unsorted[key],-1))
			if key is String and cell >= 0 and cell < Progress.BAG_SAVE_LIMIT:
				data.bagUnsortedCells[key] = cell
	var supply_slots: Variant = raw.get("supplySlots")
	if supply_slots is Dictionary:
		for key in ["seal","fragments0","fragments1","fragments2","fragments3","catalysts0","catalysts1","catalysts2","catalysts3"] + range(Progress.RUNE_COUNT).map(func(k): return "rune%d" % k):
			if supply_slots.get(key) is Array:
				data.supplySlots[key] = supply_slots[key].slice(0,Progress.BAG_SAVE_LIMIT).map(
					func(cell): return clampi(safe_number(cell,-1),-1,Progress.BAG_SAVE_LIMIT-1))
	for key in Progress.POINT_KEYS+Progress.XP_KEYS+["gold","kills","seals","total","sealMeter","time","activeTime","rest"]:
		data[key] = maxi(0,data[key]) if data[key] is int else maxf(0,data[key])
	data.petMobKills = clampi(data.petMobKills,0,300)
	data.petSelected = data.petSelected if data.petSelected >= 0 and data.petSelected < Progress.PET_NAMES.size() else -1
	data.level = clampi(data.level,1,1_000_000)
	data.stage = clampi(data.stage,0,9)
	data.frontier = clampi(data.frontier,data.stage,9)
	data.packLeft = clampi(data.packLeft,0,Progress.C.MAX_PACK_SIZE)
	data.encounterSize = clampi(data.encounterSize,0,Progress.C.MAX_PACK_SIZE)
	var hero_count: int = Progress.C.HERO_IDS.size()
	data.castTarget = clampi(data.castTarget,0,hero_count-1)
	data.blessTarget = clampi(data.blessTarget,0,hero_count-1)
	data.dodgeBuff = clampf(data.dodgeBuff,0,6)
	data.shadowTime = clampf(data.shadowTime,0,5.75)
	for index in range(3):
		data.assassinCD[index] = clampf(data.assassinCD[index],0,Progress.C.COOLDOWNS[index+9])
		data.succubusCD[index] = clampf(data.succubusCD[index],0,Progress.C.COOLDOWNS[index+12])
		data.runemageCD[index] = clampf(data.runemageCD[index],0,Progress.C.COOLDOWNS[index+15])
		data.linaCD[index] = clampf(data.linaCD[index],0,Progress.C.COOLDOWNS[index+18])
		data.klinCD[index] = clampf(data.klinCD[index],0,Progress.C.COOLDOWNS[index+21])
		data.archerCD[index] = clampf(data.archerCD[index],0,Progress.C.COOLDOWNS[index+24])
		data.swordsmanCD[index] = clampf(data.swordsmanCD[index],0,Progress.C.COOLDOWNS[index+27])
		data.noonCD[index] = clampf(data.noonCD[index],0,Progress.C.COOLDOWNS[index+30])
		data.samuraiCD[index] = clampf(data.samuraiCD[index],0,Progress.C.COOLDOWNS[index+33])
	data.heroX = clean_array(raw.get("heroX"),data.heroX)
	for hero in range(hero_count):
		data.heroX[hero] = clampf(data.heroX[hero],-1,390)
	if raw.get("meta") is Dictionary:
		for key in Progress.C.LEGACY:
			data.meta[key] = clampi(safe_number(raw.meta.get(key),int(data.meta[key])),1 if key == "slots" else 0,Progress.C.legacy_limit(key,0))
			for tier in range(1,Progress.LEGACY_GROUPS.size()):
				var group: String = Progress.LEGACY_GROUPS[tier]
				if raw.meta.get(group) is Dictionary:
					data.meta[group][key] = clampi(safe_number(raw.meta[group].get(key),0),0,Progress.C.legacy_limit(key,tier))
	if raw.get("heroUnlocked") is Array:
		data.heroUnlocked = clean_array(raw.heroUnlocked,data.heroUnlocked)
	else:
		for hero in range(mini(6,data.meta.slots)):
			data.heroUnlocked[hero] = true
	if data.starterPending:
		data.heroUnlocked.fill(false)
	elif data.heroUnlocked.count(true) == 0:
		data.heroUnlocked[0] = true
	data.meta.slots = maxi(data.meta.slots,data.heroUnlocked.count(true)+(2 if data.heroUnlocked[Progress.C.Expansion.SERAPH] else 0))
	data.partySlots = clean_party(raw,data.heroUnlocked)
	data.debugModifiers = clean_array(raw.get("debugModifiers"),data.debugModifiers)
	if safe_number(raw.get("damageRules"),0) < 2:
		data.debugModifiers[0] = 1.0
		data.debugModifiers[2] = 1.0
	data.damageRules = 2
	for index in range(data.debugModifiers.size()):
		data.debugModifiers[index] = clampf(data.debugModifiers[index],1.0 if index == 0 else 0.0,10.0)
	data.klinGuard = clampf(data.klinGuard,0,2)
	data.klinReboot = clampf(data.klinReboot,0,4)
	data.klinShield = maxf(-1,data.klinShield)
	data.klinAbsorbed = maxf(0,data.klinAbsorbed)
	for hero in range(1,hero_count):
		var level_key: String = Progress.LEVEL_KEYS[hero]
		var xp_key: String = Progress.XP_KEYS[hero]
		var points_key: String = Progress.POINT_KEYS[hero]
		var unlocked: bool = data.heroUnlocked[hero]
		var inherit: bool = unlocked and hero < Progress.C.ASSASSIN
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
			if data.bag.size() >= Progress.BAG_SAVE_LIMIT:
				break
	if (not data.done or data.abyssActive) and data.rest <= 0:
		if raw.get("enemies") is Array:
			for value in raw.enemies.slice(0,Progress.C.MAX_PACK_SIZE):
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
	data.hardcore = data.hardcore or data.hell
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
	restore_friends_data(data,raw)
	if not raw.has("worldEventSeed"):
		data.worldEventSeed = randi()
	data.worldEventHour = maxi(-1,data.worldEventHour)
	data.worldEventZone = clampi(data.worldEventZone,0,9)
	data.worldEventKind = clampi(data.worldEventKind,0,Progress.WORLD_EVENT_TITLES.size()-1)
	data.abyssActive = data.abyss and data.abyssActive
	data.abyssElapsed = clampf(data.abyssElapsed,0,1.0e9)
	data.abyssBest = clampf(data.abyssBest,0,1.0e9)
	data.abyssWave = clampi(data.abyssWave,0,1_000_000)
	data.abyssBestBosses = clampi(data.abyssBestBosses,0,1_000_000)
	if not raw.has("profileXp"):
		data.profileXp = data.total+24*data.friend_records.bosses
	data.profileXp = clampi(data.profileXp,0,Progress.PROFILE_XP_CAP)
	data.campRemaining = clampf(data.campRemaining,0.0,game.CAMP_REST_SECONDS)
	data.campBuff = clampf(data.campBuff,0.0,game.CAMP_BUFF_SECONDS)
	data.campRetry = clampf(data.campRetry,0.0,data.activeTime+600.0)
	data.heroCostumes = clean_array(raw.get("heroCostumes"),data.heroCostumes)
	data.bondLegacy = clean_array(raw.get("bondLegacy"),data.bondLegacy)
	data.bondBest = clean_array(raw.get("bondBest"),data.bondBest)
	data.bondRoutes = clean_array(raw.get("bondRoutes"),data.bondRoutes)
	data.bondFollowups = clean_array(raw.get("bondFollowups"),data.bondFollowups)
	data.bondCostumeFloor = clean_array(raw.get("bondCostumeFloor"),data.bondCostumeFloor)
	var legacy_costumes := not raw.has("bondCostumeFloor")
	var wardrobe_level := maxi(1,floori((1.0+sqrt(1.0+float(data.profileXp)/12.5))*.5))
	var legacy_max := 2 if wardrobe_level >= 7 else (1 if wardrobe_level >= 3 else 0)
	for hero in range(hero_count):
		var picked := int(data.heroCostumes[hero])
		if hero == Progress.C.PRIEST:
			picked = data.priestCostume
		elif hero == Progress.C.GUNNER:
			picked = data.gunnerCostume
		picked = clampi(picked,0,2)
		data.bondRoutes[hero] = Bond.clean_route(data.bondRoutes[hero])
		data.bondFollowups[hero] = Bond.clean_followups(data.bondRoutes[hero],data.bondFollowups[hero],not raw.has("bondFollowups"))
		var finished := Bond.completed(data.bondRoutes[hero],data.bondFollowups[hero])
		data.bondLegacy[hero] = clampi(data.bondLegacy[hero],0,mini(5,finished)) if raw.has("bondLegacy") else mini(5,finished)
		data.bondBest[hero] = clampi(data.bondBest[hero],0,100)
		data.bondCostumeFloor[hero] = mini(picked,legacy_max) if legacy_costumes else clampi(data.bondCostumeFloor[hero],0,2)
		if not Bond.costume_unlocked(data,hero,picked):
			picked = 0
		data.heroCostumes[hero] = picked
		if hero == Progress.C.PRIEST:
			data.priestCostume = picked
		elif hero == Progress.C.GUNNER:
			data.gunnerCostume = picked
	data.profileXpFraction = clampf(safe_number(raw.get("profileXpFraction"),0.0),0.0,0.999999999)
	if not raw.has("profileUnlockFloor") and data.total > 0:
		data.profileUnlockFloor = 12
		data.profileTutorialSeen = 12
	data.profileUnlockFloor = clampi(data.profileUnlockFloor,0,12)
	data.profileTutorialSeen = clampi(data.profileTutorialSeen,0,12)
	for key in ["wipeMarksNormal","wipeMarksHardcore","wipeMarksHell"]:
		data[key] = clean_array(raw.get(key),data[key])
		for index in range(data[key].size()):
			data[key][index] = clampf(data[key][index],-1,1)
	var route_version := int(safe_number(raw.get("routeVersion"),0))
	if route_version < 2:
		data.kills = migrate_route_kills(data.kills,data.stage,data.hardcore,data.farmLock or data.cleared[data.stage],route_version)
		for mode in ["normal","hardcore"]:
			var progress: Variant = data.difficultyProgress.get(mode)
			if progress != null:
				progress.kills = migrate_route_kills(progress.kills,progress.stage,mode == "hardcore",progress.cleared[progress.stage],route_version)
		if route_version == 1:
			resume_timed_out_route(data,raw)
	data.routeVersion = 2
	if data.abyss or not data.farmLock or data.retryZone != data.stage+1 or data.retryZone > data.frontier:
		data.retryZone = -1
		data.retryRemaining = 0.0
	else:
		data.retryRemaining = clampf(data.retryRemaining,0.0,data.retryDuration)
	if not raw.has("wipeMarkerVersion"):
		var active_key := "wipeMarksHell" if data.hell else ("wipeMarksHardcore" if data.hardcore else "wipeMarksNormal")
		for key in ["wipeMarksNormal","wipeMarksHardcore","wipeMarksHell"]:
			var last: float = data[key][data.retryZone] if data.retryZone >= 0 and key == active_key else -1.0
			data[key].fill(-1.0)
			if last >= 0.0:
				data[key][data.retryZone] = last
	data.wipeMarkerVersion = 1
	if data.stage == 9 and not data.abyss:
		data.kills = 0
		data.enemies = data.enemies.filter(func(enemy: Dictionary) -> bool: return enemy.b and enemy.species == 9).slice(0,1)
		data.encounterSize = data.enemies.size()
		if data.enemies.is_empty():
			data.cycle = 0.0
		else:
			data.enemies[0].ordinal = 0
			data.attempt = false
	game.clear_new_hero_effects()
	for difficulty in ["normal","hardcore","hell"]:
		var best: Dictionary = data.friend_records[difficulty]
		if not best.is_empty() and float(best.get("time",0.0)) > 0.0 and float(best.time) < 30.0:
			data.petFastBoss = true
	game.s = data
	game.expansion = game.ExpansionCombat.new()
	game.migrate_relics()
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
	if game.s.enemy != null:
		data.vacatedHealth = clean_array(raw.get("vacatedHealth"),data.vacatedHealth)
		for position in range(data.vacatedHealth.size()):
			data.vacatedHealth[position] = clampf(data.vacatedHealth[position],0,1)
	if game.s.enemy != null and not raw.get("heroX") is Array:
		var elapsed := clampf(data.cycle,0,2.0)
		while elapsed > 0:
			var step := minf(elapsed,.10)
			game.advance_positions(step,game.living_party())
			elapsed -= step
	game.bag_cells()
	var first_hero: int = data.heroUnlocked.find(true)
	game.selected = data.selectedHero if game.available(data.selectedHero) else maxi(0,first_hero)
	data.selectedHero = game.selected
	for hero in range(hero_count):
		game.clamp_hp(hero)
	game.changed()
	return true

func restore_talents(data: Dictionary, raw: Dictionary) -> void:
	var catalog = Progress.C
	var saved_upper: Variant = raw.get("upperTalents")
	var saved_gold := clean_array(raw.get("talentGold"),data.talentGold)
	var saved_points := clean_array(raw.get("talentPointsSpent"),data.talentPointsSpent)
	for hero in range(catalog.HERO_IDS.size()):
		if saved_upper is Array and hero < saved_upper.size():
			data.upperTalents[hero] = clean_array(saved_upper[hero],data.upperTalents[hero])
		var legacy: Array = data[Progress.TALENT_KEYS[hero]].duplicate()
		if hero == catalog.KNIGHT:
			legacy.append_array(data.knightExtra)
		var estimate := 0
		var rank_count := 0
		for index in range(catalog.TALENT_COUNT):
			var ranks: int
			if index < catalog.BASE_TALENT_COUNT:
				ranks = legacy[index]
			else:
				var offset: int = index-catalog.BASE_TALENT_COUNT
				ranks = clampi(data.upperTalents[hero][offset],0,5)
				data.upperTalents[hero][offset] = ranks
			estimate += ranks*catalog.talent_price(index)
			rank_count += ranks
		data.talentPointsSpent[hero] = clampi(saved_points[hero],rank_count,rank_count*3)
		data.talentGold[hero] = 0 if estimate == 0 else (
			clampi(saved_gold[hero],0,1_000_000_000) if raw.get("talentGold") is Array and hero < raw.talentGold.size() else estimate)

func restore_friends_data(data: Dictionary, raw: Dictionary) -> void:
	var records: Variant = raw.get("friend_records")
	if records is Dictionary:
		for key in ["bosses","wipes"]:
			data.friend_records[key] = maxi(0,safe_number(records.get(key),0))
		for difficulty in ["normal","hardcore","hell"]:
			var record: Variant = records.get(difficulty)
			if record is Dictionary and safe_number(record.get("time"),0.0) > 0:
				data.friend_records[difficulty] = {"time":safe_number(record.time,0.0),"zone":clampi(safe_number(record.get("zone"),0),0,9)}
	var trades: Variant = raw.get("friend_trades")
	if not trades is Dictionary:
		return
	for id in trades:
		var row: Variant = trades[id]
		if not friend_token(id) or not row is Dictionary or not friend_token(row.get("peer")):
			continue
		var state: Variant = row.get("state")
		if state not in ["out","accepted","refused","done"]:
			continue
		var entry := {"peer":row.peer,"state":state}
		if state in ["out","accepted"]:
			var item: Variant = clean_item(row.get("item"),-1)
			if item == null:
				continue
			entry.item = item
		if state == "out":
			var wanted: Variant = row.get("want")
			if not wanted is String or wanted.is_empty() or wanted.length() > 120:
				continue
			entry.want = wanted
		data.friend_trades[id] = entry

static func friend_token(value: Variant) -> bool:
	return value is String and value.length() == 32 and value.to_lower() == value and value.is_valid_hex_number(false)

func simulate_offline(game, elapsed: float) -> Dictionary:
	if game.s.campRemaining > 0.0 and elapsed > 0.0:
		var camp_elapsed := minf(elapsed,game.s.campRemaining)
		game.advance_camp(camp_elapsed)
		elapsed -= camp_elapsed
	if elapsed <= 15 or game.s.paused or game.s.starterPending:
		return {}
	var simulation = game.get_script().new()
	simulation.s = game.s.duplicate(true)
	simulation.s.abyss = false
	simulation.s.done = false
	simulation.s.farmLock = false
	simulation.s.stage = mini(game.s.frontier,8)
	simulation.s.rest = 0.0
	simulation.selected = game.selected
	simulation.offline = true
	simulation.offline_farm = true
	simulation.playtest = game.playtest
	simulation.encounter_serial = game.encounter_serial
	simulation.clear_encounter()
	simulation.restore_party()
	for index in range(Progress.C.ACTIVE.size()):
		simulation.cooldown_bank(index)[simulation.cooldown_slot(index)] = 0.0

	var covered := minf(elapsed,OFFLINE_CAP_SECONDS)
	var step: float = simulation.STEP
	var steps := floori(covered*OFFLINE_RATE/step)
	var clock := Time.get_unix_time_from_system()-covered
	for _step in range(steps):
		clock += step/OFFLINE_RATE
		simulation.update_world_event(clock)
		simulation.tick(step)
	simulation.finish_fight_report("offline_boundary")
	simulation.flush_fight_reports()

	var heroes: Array[Dictionary] = []
	for hero: int in game.s.partySlots:
		if not game.active(hero):
			continue
		heroes.append({"hero":hero,"before":game.hero_level(hero),"level":simulation.hero_level(hero),
			"before_progress":float(game.experience(hero))/game.need_xp(hero),
			"progress":float(simulation.experience(hero))/simulation.need_xp(hero),
			"xp":simulation.experience(hero),"goal":simulation.need_xp(hero)})
	var report := {"elapsed":elapsed,"covered":covered,"simulated":steps*step,"zone":simulation.s.stage,
		"difficulty":simulation.difficulty_name(),"gold":simulation.s.gold-game.s.gold,
		"defeated":simulation.s.total-game.s.total,"items":simulation.offline_items,"drops":simulation.offline_highlights,
		"seals":simulation.s.seals-game.s.seals,"heroes":heroes,
		"before_profile":game.profile_level(),"profile":simulation.profile_level(),
		"profile_xp":simulation.s.profileXp-game.s.profileXp}
	simulation.record_progress("offline_summary",{"elapsed":elapsed,"simulated":report.simulated,"rate":OFFLINE_RATE,
		"gold":report.gold,"defeated":report.defeated,"items":report.items,"seals":report.seals,"profile_xp":report.profile_xp})
	for key in ["gold","total","profileXp","profileXpFraction","reserveFifths","seals","sealMeter","sealCell","bag","time","logs","campBuff","runeStock"] + Progress.LEVEL_KEYS + Progress.XP_KEYS + Progress.POINT_KEYS + Progress.GEAR_KEYS:
		game.s[key] = simulation.s[key]
	game.encounter_serial = simulation.encounter_serial
	for member: Dictionary in heroes:
		var hp_key: String = game.hp_key(member.hero)
		if game.s[hp_key] > 0:
			var maximum: float = game.stats(member.hero).health
			game.s[hp_key] = maximum if member.level > member.before else minf(game.s[hp_key],maximum)
	game.log_entry("Офлайн · %d противников" % report.defeated)
	return report
