extends RefCounted

const C = preload("res://scripts/catalog.gd")
const PROFILE_XP_CAP := 1_000_000_000
const FINEK := 3
const PET_NAMES := ["Летучая мышь","Парящий меч","Голубой огонёк","Финек"]
const PET_GOALS := ["Убить 300 обычных врагов на первом этапе обычной сложности.","Победить босса менее чем за 30с.","Завершить обычную кампанию.","Открыть Нун · огненную лису."]
const PET_ATTACKS := ["Зелёный плевок · дальний бой","Рубящий удар · ближний бой","Голубой огненный шар · дальний бой","Не атакует · +5% к шансу выпадения снаряжения"]
const PET_COLORS := [Color("#99d85f"),Color("#e7c181"),Color("#80d9ff"),Color("#ffcc63")]
const PROFILE_UNLOCKS := {
	1:[["Отряд и добыча","Экипируй добычу и выбирай локацию на карте."]],
	2:[["Таланты","Вкладывай свободные очки и золото в умения бойцов."]],
	3:[["Герои и наследие","Улучшай наследие и собирай отряд из трёх героев."]],
	4:[["Разбор","Превращай лишние вещи в материалы в меню сумки."]],
	5:[["Магазин","Покупай снаряжение, катализаторы и печати."]],
	6:[["Крафт","Создавай вещи нужного типа из материалов и катализатора."]],
	7:[["Друзья","Открылись профиль, список друзей и обмен."]],
	8:[["Хардкор","Режим станет доступен после завершения обычной кампании."]],
	10:[["Питомцы","Выполняй испытания и выбирай спутника, который помогает отряду в бою."]],
	12:[["Бездна","Цепочка боссов откроется после завершения хардкора."]]
}
const TAB_UNLOCKS := {1:2,4:3,5:3,8:7,9:10}
const LEGACY_GROUPS := ["","master","tier3","tier4","special","rush","storm"]
const GEAR_KEYS := ["gear","priestGear","gunnerGear","assassinGear","succubusGear","runemageGear","linaGear","klinGear","archerGear","swordsmanGear","noonGear","samuraiGear","abysswitchGear", "soulguideGear", "archivistGear", "executionerGear", "harlequinGear", "bonequeenGear", "mothmotherGear","martyrGear","maidGear","aureliaGear","seraphGear"]
const HP_KEYS := ["hp","priestHP","gunnerHP","assassinHP","succubusHP","runemageHP","linaHP","klinHP","archerHP","swordsmanHP","noonHP","samuraiHP","abysswitchHP", "soulguideHP", "archivistHP", "executionerHP", "harlequinHP", "bonequeenHP", "mothmotherHP","martyrHP","maidHP","aureliaHP","seraphHP"]
const LEVEL_KEYS := ["level","priestLevel","gunnerLevel","assassinLevel","succubusLevel","runemageLevel","linaLevel","klinLevel","archerLevel","swordsmanLevel","noonLevel","samuraiLevel","abysswitchLevel", "soulguideLevel", "archivistLevel", "executionerLevel", "harlequinLevel", "bonequeenLevel", "mothmotherLevel","martyrLevel","maidLevel","aureliaLevel","seraphLevel"]
const XP_KEYS := ["xp","priestXP","gunnerXP","assassinXP","succubusXP","runemageXP","linaXP","klinXP","archerXP","swordsmanXP","noonXP","samuraiXP","abysswitchXP", "soulguideXP", "archivistXP", "executionerXP", "harlequinXP", "bonequeenXP", "mothmotherXP","martyrXP","maidXP","aureliaXP","seraphXP"]
const POINT_KEYS := ["points","priestPoints","gunnerPoints","assassinPoints","succubusPoints","runemagePoints","linaPoints","klinPoints","archerPoints","swordsmanPoints","noonPoints","samuraiPoints","abysswitchPoints", "soulguidePoints", "archivistPoints", "executionerPoints", "harlequinPoints", "bonequeenPoints", "mothmotherPoints","martyrPoints","maidPoints","aureliaPoints","seraphPoints"]
const TALENT_KEYS := ["skills","priestSkills","gunnerSkills","assassinSkills","succubusSkills","runemageSkills","linaSkills","klinSkills","archerSkills","swordsmanSkills","noonSkills","samuraiSkills","abysswitchSkills", "soulguideSkills", "archivistSkills", "executionerSkills", "harlequinSkills", "bonequeenSkills", "mothmotherSkills","martyrSkills","maidSkills","aureliaSkills","seraphSkills"]
const BASE_HEALTH := [600,420,480,450,650,445,425,570,415,505,420,475] + C.Expansion.HP
const HEALTH_GAIN := [120,84,96,92,125,87,86,109,83,102,82,91] + C.Expansion.HP_GAIN
const MOB_RARITY := [1.0,.38,.10,.012]
const BOSS_RARITY := [1.0,1.0,.32,.08]
# Cumulative weights give exact 1 : 1/2 : 1/4 : 1/8 tier odds.
const HIGH_RARITY_THRESHOLDS := [1.875,.875,.375,.125,0.]
const RARITY_POWER := [1.0,1.5,2.0,2.5,3.5,4.8,6.5]
const EQUIPMENT_DROP_SCALE := 1.0/3.0
const DROP_FACTOR := .67
const EQUIPMENT_DROP_REDUCTION := .375 * DROP_FACTOR
const BAG_TAB_SIZE := 54
const BAG_SAVE_LIMIT := 210 # Older inventories may need a temporary fourth tab.
const BAG_TAB_LIMIT := 3
const STACK_LIMIT := 99
const SUPPLY_TYPES := ["fragments","catalysts"]
const WORLD_EVENT_TITLES := ["Золотой час","Охота за реликвиями","Опыт похода"]
const WORLD_EVENT_BONUSES := ["+75% золота за бой","×2 шанс добычи снаряжения"," +50% опыта героя"]
const WORLD_EVENT_ICONS := ["legacy_gold","legacy_loot","legacy_xp"]
const WORLD_EVENT_COLORS := [Color("#ffd781"),Color("#e2a2ff"),Color("#88d5ff")]
const FRAGMENTS_FROM_ITEM := [2,3,4,5]
const FRAGMENTS_TO_CRAFT := [6,9,12,15]
const SALVAGE_GOLD := [15,45,130,390]
const CATALYST_GOLD := [90,260,850,2700]
const CRAFT_GOLD := [65,200,650,2100]
const MARKET_GEAR_GOLD := [900,3200,12000,45000]
var s: Dictionary
var rng := RandomNumberGenerator.new()
var revision := 0
var selected := 0
var affix_cache := {}
var last_notice := ""
var notice_time := 0.0
var offline := false
var offline_farm := false
var offline_highlights: Array[Dictionary] = []
var offline_items := 0

func _init() -> void:
	rng.randomize()
	reset()

static func filled(length: int, value: Variant) -> Array:
	var result := []
	result.resize(length)
	result.fill(value)
	return result

static func fresh() -> Dictionary:
	var data := {
		"v":1, "balanceRevision":C.BALANCE_REVISION, "stage":0, "frontier":0, "cleared":filled(10,false), "kills":0,
		"relics":filled(C.RELICS.size(),false),"relicSlots":[-1,-1],"relicPhoenixUsed":false,
		"routeVersion":2,"petMobKills":0,"petFastBoss":false,"petSelected":-1,
		"total":0, "level":1, "xp":0, "priestLevel":1, "priestXP":0, "gunnerLevel":1, "gunnerXP":0,
		"gold":0, "points":1, "priestPoints":1, "gunnerPoints":1,
		"assassinLevel":1, "assassinXP":0, "assassinPoints":1, "assassinSkills":filled(8,0),
		"assassinGear":filled(8,null), "assassinHP":450.0, "assassinCD":filled(3,0.0), "assassinAttack":0.0,
		"succubusLevel":1,"succubusXP":0,"succubusPoints":1,"succubusSkills":filled(8,0),
		"succubusGear":filled(8,null),"succubusHP":650.0,"succubusCD":filled(3,0.0),
		"runemageLevel":1,"runemageXP":0,"runemagePoints":1,"runemageSkills":filled(8,0),
		"runemageGear":filled(8,null),"runemageHP":445.0,"runemageCD":filled(3,0.0),
		"linaLevel":1,"linaXP":0,"linaPoints":1,"linaSkills":filled(8,0),
		"linaGear":filled(8,null),"linaHP":425.0,"linaCD":filled(3,0.0),
		"klinLevel":1,"klinXP":0,"klinPoints":1,"klinSkills":filled(8,0),
		"klinGear":filled(8,null),"klinHP":570.0,"klinCD":filled(3,0.0),
		"klinShield":-1.0,"klinGuard":0.0,"klinReboot":0.0,"klinAbsorbed":0.0,
		"archerLevel":1,"archerXP":0,"archerPoints":1,"archerSkills":filled(8,0),
		"archerGear":filled(8,null),"archerHP":415.0,"archerCD":filled(3,0.0),
		"swordsmanLevel":1,"swordsmanXP":0,"swordsmanPoints":1,"swordsmanSkills":filled(8,0),
		"swordsmanGear":filled(8,null),"swordsmanHP":505.0,"swordsmanCD":filled(3,0.0),
		"noonLevel":1,"noonXP":0,"noonPoints":1,"noonSkills":filled(8,0),"noonGear":filled(8,null),"noonHP":420.0,"noonCD":filled(3,0.0),
		"samuraiLevel":1,"samuraiXP":0,"samuraiPoints":1,"samuraiSkills":filled(8,0),"samuraiGear":filled(8,null),"samuraiHP":475.0,"samuraiCD":filled(3,0.0),
		"heroUnlocked":[true]+filled(C.HERO_IDS.size()-1,false),"starterPending":false,
		"debugModifiers":[1.0,1.0,1.0],"damageRules":2,
		"dodgeBuff":0.0, "shadowTime":0.0, "blessTarget":0, "heroX":filled(C.HERO_IDS.size(),-1.0),
		"upperTalents":filled(C.HERO_IDS.size(),null).map(func(_hero): return filled(C.TALENT_COUNT-C.BASE_TALENT_COUNT,0)),
		"talentGold":filled(C.HERO_IDS.size(),0),
		"talentPointsSpent":filled(C.HERO_IDS.size(),0),
		"skills":filled(5,0), "knightExtra":filled(3,0), "priestSkills":filled(8,0), "gunnerSkills":filled(8,0),
		"gear":filled(8,null), "priestGear":filled(8,null), "gunnerGear":filled(8,null), "bag":[], "bagSortByType":false, "bagSortMode":2, "bagUnsortedCells":{},
		"runeStock":filled(RUNE_COUNT,0), "fragments":filled(4,0), "catalysts":filled(4,0), "supplySlots":{},
		"hp":600.0, "priestHP":420.0, "gunnerHP":480.0, "enemy":null, "enemies":[], "cycle":0.0, "rest":0.0,
		"attempt":false, "attack":0.0, "enemyAttack":0.0, "hits":0, "time":0.0, "activeTime":0.0,
		"auto":true, "done":false, "paused":false, "logs":["Путь начинается."],
		"stamp":int(Time.get_unix_time_from_system() * 1000), "selectedHero":0,
		"meta":{"slots":1,"gold":0,"luck":0,"bag":0,"xp":0,"travel":0,"master":{},"tier3":{},"tier4":{},"special":{},"rush":{},"storm":{}},
		"partySlots":[0,-1,-1], "vacatedHealth":[1.0,1.0,1.0], "seals":0, "sealCell":-1, "sealMeter":0, "packLeft":1, "encounterSize":1,
		"cool":filled(6,0.0), "gunnerCD":filled(3,0.0), "ward":0.0, "stun":0.0, "bless":0.0,
		"cast":0.0, "castKind":0, "castTarget":0, "bolt":0.0, "boltCD":0.0, "gunnerShot":0.0,
		"gunnerAnim":0.0, "gunnerKind":0, "hardcore":false, "hardcoreUnlocked":false,"hell":false,
		"farmLock":false, "retryZone":-1, "retryRemaining":0.0, "retryDuration":900.0,
		"bossLosses":0, "lossBoss":-1, "reserveFifths":filled(C.HERO_IDS.size(),0), "abyss":false,"abyssActive":false,"abyssElapsed":0.0,"abyssWave":0,
		"abyssBest":0.0,"abyssBestBosses":0,"profileXp":0,"profileXpFraction":0.0,"priestCostume":0,"gunnerCostume":0,
		"heroCostumes":filled(C.HERO_IDS.size(),0),
		"bondLegacy":filled(C.HERO_IDS.size(),0),"bondBest":filled(C.HERO_IDS.size(),0),
		"bondRoutes":filled(C.HERO_IDS.size(),0),"bondFollowups":filled(C.HERO_IDS.size(),0),
		"bondCostumeFloor":filled(C.HERO_IDS.size(),0),"bondCostumesDebug":false,
		"campRemaining":0.0,"campBuff":0.0,"campRetry":0.0,
		"profileTutorialSeen":0,"profileUnlockFloor":0,
		"wipeMarksNormal":filled(C.ZONES.size(),-1.0),"wipeMarksHardcore":filled(C.ZONES.size(),-1.0),
		"wipeMarksHell":filled(C.ZONES.size(),-1.0),"wipeMarkerVersion":1,
		"worldEventSeed":0,"worldEventHour":-1,"worldEventZone":0,"worldEventKind":0,
		"difficultyProgress":{"normal":null,"hardcore":null,"hell":null},
		"friend_records":{"bosses":0,"wipes":0,"normal":{},"hardcore":{},"hell":{}},"friend_trades":{}
	}

	for hero in range(C.Expansion.FIRST,C.HERO_IDS.size()):
		data[HP_KEYS[hero]] = float(BASE_HEALTH[hero])
		data[LEVEL_KEYS[hero]] = 1
		data[XP_KEYS[hero]] = 0
		data[POINT_KEYS[hero]] = 1
		data[TALENT_KEYS[hero]] = filled(C.BASE_TALENT_COUNT,0)
		data[GEAR_KEYS[hero]] = filled(C.EQUIPMENT_SLOTS,null)
	data.expansionCD = filled(C.Expansion.COOLDOWNS.size(),0.0)
	return data

func pet_unlocked(pet: int) -> bool:
	match pet:
		0: return int(s.petMobKills) >= 300
		1: return s.petFastBoss
		2: return s.hardcoreUnlocked
		FINEK: return available(C.NOON)
	return false

func pet_best_boss_time() -> float:
	var best := 0.0
	for difficulty in ["normal","hardcore","hell"]:
		var record: Dictionary = s.friend_records[difficulty]
		var seconds: float = record.get("time",0.0)
		if seconds > 0.0 and (best == 0.0 or seconds < best):
			best = seconds
	return best

func pet_campaign_clears() -> int:
	if s.hardcoreUnlocked:
		return 10
	var normal: Variant = s.difficultyProgress.get("normal")
	if s.hardcore and normal is Dictionary:
		return normal.cleared.count(true)
	return s.cleared.count(true) if not s.hardcore else 0

func pet_progress(pet: int) -> float:
	if pet_unlocked(pet):
		return 1.0
	match pet:
		0: return clampf(float(s.petMobKills)/300.0,0.0,1.0)
		1:
			var best := pet_best_boss_time()
			return minf(.99,30.0/best) if best > 0.0 else 0.0
		2: return float(pet_campaign_clears())/10.0
	return 0.0

func pet_active() -> int:
	var pet: int = s.petSelected
	return pet if profile_access_level() >= 10 and pet_unlocked(pet) else -1

func select_pet(pet: int) -> bool:
	if profile_access_level() < 10 or not pet_unlocked(pet):
		return false
	s.petSelected = -1 if s.petSelected == pet else pet
	changed()
	return true

func reset() -> void:
	s = fresh()
	s.worldEventSeed = randi()
	selected = 0
	notice_time = 0
	changed()

func changed() -> void:
	revision += 1

func relic_unlocked(id: int) -> bool:
	return id >= 0 and id < C.RELICS.size() and id < s.relics.size() and s.relics[id] == true

func relic_active(id: int) -> bool:
	return relic_unlocked(id) and id in s.relicSlots

func unlock_relic_for_stage(stage: int) -> int:
	for index in range(C.RELICS.size()):
		if int(C.RELICS[index].unlock_stage) != stage or relic_unlocked(index):
			continue
		s.relics[index] = true
		log_entry("Открыта реликвия · "+C.RELICS[index].name)
		last_notice = "Новая реликвия · "+C.RELICS[index].name
		notice_time = 7.0
		changed()
		return index
	return -1

func migrate_relics() -> void:
	var cleared: Array = s.cleared.duplicate()
	for mode in ["normal","hardcore","hell"]:
		var progress: Variant = s.difficultyProgress.get(mode)
		if progress is Dictionary and progress.get("cleared") is Array:
			for stage in range(mini(10,progress.cleared.size())):
				cleared[stage] = cleared[stage] or progress.cleared[stage] == true
	for index in range(C.RELICS.size()):
		var stage := int(C.RELICS[index].unlock_stage)
		if stage >= 0 and stage < cleared.size() and cleared[stage]:
			s.relics[index] = true
	var seen := []
	for slot in range(2):
		var id := int(s.relicSlots[slot])
		if id < 0 or id >= C.RELICS.size() or not relic_unlocked(id) or id in seen:
			s.relicSlots[slot] = -1
		else:
			seen.append(id)

func equip_relic(slot: int, id: int) -> bool:
	if slot < 0 or slot >= 2 or id < -1 or id >= C.RELICS.size():
		return false
	if id >= 0 and not relic_unlocked(id):
		return false
	if int(s.relicSlots[slot]) == id:
		return false
	var other := 1-slot
	if id >= 0 and int(s.relicSlots[other]) == id:
		s.relicSlots[other] = s.relicSlots[slot]
	s.relicSlots[slot] = id
	changed()
	return true

func set_relic_loadout(loadout: Array) -> bool:
	var next := [-1,-1]
	var seen := []
	for slot in range(mini(2,loadout.size())):
		var id := int(loadout[slot])
		if id >= 0 and id < C.RELICS.size() and relic_unlocked(id) and id not in seen:
			next[slot] = id
			seen.append(id)
	if s.relicSlots == next:
		return false
	s.relicSlots = next
	changed()
	return true

func active_synergies() -> Array:
	var counts := {}
	for hero: int in s.partySlots.slice(0,party_capacity()):
		if not available(hero):
			continue
		for role: String in C.HERO_ROLE_TAGS[hero]:
			counts[role] = int(counts.get(role,0))+1
	var result := []
	for synergy: Dictionary in C.SYNERGIES:
		if int(counts.get(synergy.role,0)) >= int(synergy.required):
			result.append(synergy)
	return result

func has_synergy(id: String) -> bool:
	for synergy: Dictionary in active_synergies():
		if synergy.id == id:
			return true
	return false

func synergy_summary() -> String:
	var names := []
	for synergy: Dictionary in active_synergies():
		names.append(str(synergy.name))
	return "  ·  ".join(names)

func synergy_tooltip() -> String:
	var lines := []
	for synergy: Dictionary in active_synergies():
		lines.append(str(synergy.name)+" · "+str(synergy.desc))
	return "\n".join(lines)

func log_entry(message: String) -> void:
	s.logs.push_front(message)
	if s.logs.size() > 30:
		s.logs.resize(30)
	if not offline:
		last_notice = message
		notice_time = 3.0
	changed()

func gear(hero: int) -> Array:
	return s[GEAR_KEYS[hero]]

func hp_key(hero: int) -> String:
	return HP_KEYS[hero]

func master(key: String) -> int:
	return legacy_rank(key,1)

func legacy_rank(key: String,tier: int) -> int:
	return int(s.meta.get(key,0) if tier == 0 else s.meta[LEGACY_GROUPS[tier]].get(key,0))

func upper_bonus(key: String,third: float,fourth: float) -> float:
	return third*legacy_rank(key,2)+fourth*legacy_rank(key,3)

func gold_multiplier() -> float:
	return (1.0 + .15 * s.meta.gold) * (1.0 + .04 * master("gold") + upper_bonus("gold",.06,.08)) * (3.0 if s.hell else (1.5 if s.hardcore else 1.0))

func xp_multiplier() -> float:
	return (1.0 + .12 * s.meta.xp) * (1.0 + .04 * master("xp") + upper_bonus("xp",.06,.08)) * (2.475 if s.hell else (1.5 if s.hardcore else 1.0))

func rarity_multiplier() -> float:
	return loot_multiplier()*(1+.08*legacy_rank("luck",4))/(1.0-.055*s.meta.luck)

func loot_multiplier() -> float:
	return 1.0+.04*master("luck")+upper_bonus("luck",.04,.06)

func effective_item_power(raw: float) -> float:
	return raw if raw <= 25 else 25+100*(sqrt(1+(raw-25)/190.0)-1)

func base_item_stats(item: Variant, hero: int) -> Dictionary:
	var power := 0.0 if item == null else effective_item_power(float(item.power))
	var slot := 0 if item == null else int(item.slot)
	if hero in [C.GUNNER,C.ARCHER] and slot == 1:
		return {"health":0.0,"damage":power*.54,"armor":0.0,"crit":minf(.15,power*.00065),"speed":0.0,"res":0.0,"dodge":0.0}
	if hero == C.ASSASSIN and slot < 2:
		return {"health":0.0,"damage":power*[.9,.65][slot],"armor":0.0,"crit":0.0,"speed":0.0,"res":0.0,"dodge":0.0}
	if hero == C.NOON and slot == 1:
		return {"health":0.0,"damage":power*.65,"armor":0.0,"crit":minf(.16,power*.00068),"speed":0.0,"res":0.0,"dodge":0.0}
	if hero == C.SAMURAI and slot == 1:
		return {"health":0.0,"damage":power*.36,"armor":0.0,"crit":0.0,"speed":minf(.20,power*.0007),"res":0.0,"dodge":0.0}
	return {
		"health":[0,0,9,3,0,2,0,3][slot] * power,
		"damage":[1.55,0,0,0,.28,0,.22,.12][slot] * power,
		"armor":[0,.36,.19,.12,0,.055,0,.08][slot] * power,
		"crit":minf(.20,power*.00072) if slot == 6 else 0.0,
		"speed":minf(.27,power*.00095) if slot == 4 else 0.0,
		"res":minf(.20,power*.00075) if slot == 7 else 0.0, "dodge":0.0
	}

func item_affixes(item: Variant) -> Dictionary:
	if item == null:
		return {}
	var quality := clampi(int(item.get("q",0)),0,C.VOID)
	var cache_key := "%s:%d:%d" % [item.id,quality,item.power]
	if affix_cache.has(cache_key):
		return affix_cache[cache_key]
	var power := effective_item_power(float(item.power))
	var keys := ["health","damage","armor","crit","speed","res","dodge"]
	var seed_value := int(str(item.id).hash())
	var values := {"health":4.0+power*1.35,"damage":.4+power*.16,"armor":.3+power*.075,
		"crit":minf(.075,.008+power*.00016),"speed":minf(.085,.012+power*.00017),
		"res":minf(.085,.01+power*.00018),"dodge":minf(.065,.008+power*.00013)}
	var affixes := {}
	for index in range(quality+1):
		var pick := posmod((seed_value >> (index*7)) + index*13,keys.size())
		var key: String = keys.pop_at(pick)
		affixes[key] = values[key]*(1.0+.12*quality)
	if affix_cache.size() >= 512:
		affix_cache.clear()
	affix_cache[cache_key] = affixes
	return affixes

func item_stats(item: Variant, hero: int) -> Dictionary:
	var stats := base_item_stats(item,hero)
	var bonuses := item_affixes(item)
	for key: String in bonuses:
		stats[key] += bonuses[key]
	return stats

func priest_healing() -> float:
	var priest := stats(C.PRIEST)
	var base: float = (priest.health*C.PRIEST_HEAL_HEALTH_PERCENT+priest.damage*C.PRIEST_HEAL_ATTACK_PERCENT)/100.0
	return base*(1+.12*s.priestSkills[0]+.10*s.priestSkills[5])

func legacy_max_health(hero: int) -> float:
	var maximum: float = BASE_HEALTH[hero]+HEALTH_GAIN[hero]*(hero_level(hero)-1)
	var old_slot_health := [0,0,30,12,0,6,0,12]
	for item in gear(hero):
		if item != null:
			maximum += old_slot_health[item.slot]*float(item.power)
	if hero < 2:
		maximum *= 1+.02*master("slots")
	maximum *= 1+upper_bonus("slots",.03,.04)
	if hero == C.PRIEST:
		maximum = roundf(maximum*(1+.06*s.priestSkills[1]))
	elif hero == C.GUNNER:
		maximum *= 1+.06*s.gunnerSkills[1]
	return maximum

static func base_attack_speed(hero: int) -> float:
	if hero >= C.Expansion.FIRST:
		return C.Expansion.STATS[hero-C.Expansion.FIRST][5]
	return [1.0,1.0,1.0,1.28,.92,.72,.68,.86,1.03,.82,.88,1.18][hero]

func stats(hero: int) -> Dictionary:
	var level := hero_level(hero) - 1
	var training := 1.0+.026*maxi(0,level-15)+.04*maxi(0,level-47)
	var base: Array = C.Expansion.STATS[hero-C.Expansion.FIRST] if hero >= C.Expansion.FIRST else []
	var result := {
		"health":BASE_HEALTH[hero] + HEALTH_GAIN[hero] * level,
		"damage":(base[0] if not base.is_empty() else [12,10,14,12,11,11,9,10,13,16,15,14][hero]) + (base[1] if not base.is_empty() else [3,2.5,3.3,3.0,2.65,2.7,2.35,2.65,3.1,3.65,3.35,3.2][hero])*level*training,
		"armor":(base[2] if not base.is_empty() else [2,1,1.5,1.3,3,1.2,1.2,3.3,1.25,2.15,1.05,1.6][hero]) + (base[3] if not base.is_empty() else [.65,.45,.5,.5,.75,.45,.45,.79,.45,.60,.42,.55][hero]) * level,
		"crit":(base[4] if not base.is_empty() else [.05,.05,.08,.12,.05,.06,.05,.05,.09,.07,.07,.10][hero]), "speed":base_attack_speed(hero),
		"res":0.0, "dodge":.12 if hero == C.ASSASSIN else 0.0, "range":C.ATTACK_RANGES[hero]
	}
	var rune_counts := [0,0,0,0]
	for item in gear(hero):
		if item != null:
			for kind in item.get("runes",[]):
				rune_counts[kind%4] += rune_strength(kind)
			var values := item_stats(item, hero)
			for key in values:
				result[key] += values[key]
	if hero < 2:
		result.health *= 1 + .02 * master("slots")
	result.health *= 1 + upper_bonus("slots",.03,.04)
	match hero:
		0:
			result.dr = minf(.65,.08 * s.skills[1])
			result.leech = .025 * s.skills[2]
			result.regen = result.health * (.008 / 6.0)
			result.drop = equipment_drop_chance(false)
		1:
			result.health = roundf(result.health * (1 + .06 * s.priestSkills[1]))
			result.damage *= 1 + .08 * s.priestSkills[2]
		2:
			result.health *= 1 + .06 * s.gunnerSkills[1]
			result.damage *= 1 + .08 * s.gunnerSkills[0]
			result.crit += .02 * s.gunnerSkills[2]
		C.ASSASSIN:
			result.damage *= 1 + .07*s.assassinSkills[1]
			result.crit += .02*s.assassinSkills[2]
			result.dodge += .02*s.assassinSkills[0]
		C.SUCCUBUS:
			result.health *= 1+.06*s.succubusSkills[0]
			result.dr = .05*s.succubusSkills[1]
			result.damage *= .85*(1+.07*s.succubusSkills[2])
		C.RUNEMAGE:
			result.damage *= 1+.07*s.runemageSkills[0]
			result.health *= 1+.06*s.runemageSkills[1]
			result.res = minf(.75,result.res+.02*s.runemageSkills[2])
		C.LINA:
			result.health *= 1+.06*s.linaSkills[1]
			result.damage *= 1+.07*s.linaSkills[2]
		C.KLIN:
			result.health *= 1+.06*s.klinSkills[0]
			result.damage *= 1+.07*s.klinSkills[2]
		_: # Standard first row for all heroes without custom talent layouts.
			var talents: Array = s[TALENT_KEYS[hero]]
			result.damage *= 1+.07*talents[0]
			result.health *= 1+.06*talents[1]
			result.crit += .02*talents[2]
	apply_upper_talents(hero,result)
	result.speed *= 1.0+.02*rune_counts[0]
	result.damage *= 1.0+.02*rune_counts[2]
	result.armor *= 1.0+.03*rune_counts[3]
	if relic_active(0):
		result.health *= 1.10
	if relic_active(1):
		result.crit += .06
	if relic_active(3):
		result.speed *= 1.08
	if relic_active(5):
		result.res += .10
	var roles: Array = C.HERO_ROLE_TAGS[hero]
	for synergy: Dictionary in active_synergies():
		match synergy.id:
			"steel_line":
				result.health *= 1.06
				result.armor *= 1.08
			"melee_duet":
				if "melee" in roles:
					result.damage *= 1.08
			"ranged_volley":
				if "ranged" in roles:
					result.speed *= 1.08
			"arcane_resonance":
				if "magic" in roles:
					result.damage *= 1.08
	result.crit = diminishing_chance(result.crit,.35,.85)
	result.dodge = diminishing_chance(result.dodge,.20,.80 if hero == C.ASSASSIN else .65)
	if hero == C.ASSASSIN and s.dodgeBuff > 0:
		result.dodge = minf(.80,result.dodge+assassin_dodge_bonus())
	result.res = clampf(result.res,0.0,.75)
	return result

static func diminishing_chance(raw: float, knee: float, limit: float) -> float:
	var value := maxf(0.0,raw)
	if value <= knee:
		return value
	var excess := value-knee
	var room := limit-knee
	return knee+room*excess/(room+excess)

func apply_upper_talents(hero: int, values: Dictionary) -> void:
	var bonuses := {}
	var ranks: Array = s.upperTalents[hero]
	for index in range(ranks.size()):
		if ranks[index] <= 0:
			continue
		var definition: Array = C.UPPER_TALENTS[hero][index]
		var stat: String = definition[1]
		bonuses[stat] = bonuses.get(stat,0.0)+definition[2]*ranks[index]
	for stat: String in bonuses:
		match stat:
			"crit": values.crit += bonuses.crit
			"res": values.res = minf(.75,values.res+bonuses.res)
			"dodge": values.dodge += bonuses.dodge
			_: values[stat] *= 1.0+bonuses[stat]

func assassin_dodge_bonus() -> float:
	return .30 + .03*s.assassinSkills[7]

func clamp_hp(hero: int) -> void:
	var key := hp_key(hero)
	s[key] = clampf(s[key], 0, stats(hero).health)

func available(hero: int) -> bool:
	return hero >= 0 and hero < C.HERO_IDS.size() and s.heroUnlocked[hero]

func hero_choices() -> int:
	return maxi(0,s.meta.slots-s.heroUnlocked.count(true)-(2 if available(C.Expansion.SERAPH) else 0))

func recruit_cost(hero: int) -> int:
	return 3 if hero == C.Expansion.SERAPH else 1

func prepare_starter_selection() -> void:
	s.starterPending = true
	s.heroUnlocked.fill(false)
	s.partySlots.fill(-1)
	changed()

func recruit_hero(hero: int) -> bool:
	if hero < 0 or hero >= C.HERO_IDS.size() or available(hero) or hero_choices() < recruit_cost(hero):
		return false
	var first: bool = s.starterPending
	var previous := party_capacity()
	s.heroUnlocked[hero] = true
	if party_capacity() > previous:
		s.partySlots[previous] = hero
	if first:
		s.starterPending = false
		select_hero(hero)
		s[hp_key(hero)] = stats(hero).health
	record_progress("hero_recruited",{"hero":C.HERO_IDS[hero],"choices":hero_choices()},true)
	auto_equip()
	changed()
	return true

func party_capacity() -> int:
	return mini(C.PARTY_LIMIT,s.heroUnlocked.count(true))

func party_position(hero: int) -> int:
	if not available(hero):
		return -1
	var index: int = s.partySlots.find(hero)
	return index if index < party_capacity() else -1

func active(hero: int) -> bool:
	return party_position(hero) >= 0

func living_party() -> Array:
	var living := []
	for hero: int in s.partySlots.slice(0,party_capacity()):
		if available(hero) and s[hp_key(hero)] > 0:
			living.append(hero)
	return living

func assign_party(position: int, hero: int) -> bool:
	if position < 0 or position >= party_capacity() or (hero != -1 and not available(hero)):
		return false
	var previous: int = s.partySlots[position]
	if previous == hero:
		return false
	if hero == -1 and s.partySlots.count(-1) >= C.PARTY_LIMIT-1:
		return false
	var source := party_position(hero)
	var health_limit := 1.0
	if s.enemy != null and source < 0:
		if previous >= 0:
			health_limit = clampf(s[hp_key(previous)]/float(stats(previous).health),0.0,1.0)
			if hero < 0:
				s.vacatedHealth[position] = health_limit
		else:
			# Filling a different empty position must not bypass a wounded substitution.
			var vacancy: int = position if s.vacatedHealth[position] < 1.0 else s.vacatedHealth.find(s.vacatedHealth.min())
			health_limit = s.vacatedHealth[vacancy]
			s.vacatedHealth[vacancy] = 1.0
	if source >= 0:
		s.partySlots[source] = previous
	elif previous >= 0:
		s.heroX[previous] = -1.0
	if hero >= 0 and source < 0:
		s.heroX[hero] = -1.0
	s.partySlots[position] = hero
	auto_equip()
	if hero >= 0 and health_limit < 1.0:
		var key := hp_key(hero)
		s[key] = minf(s[key],health_limit*stats(hero).health)
	record_progress("party",{},true)
	changed()
	return true

func select_hero(hero: int) -> bool:
	if not available(hero):
		return false
	selected = hero
	s.selectedHero = hero
	changed()
	return true

func toggle_party(hero: int) -> bool:
	if not available(hero):
		return false
	var position := party_position(hero)
	return assign_party(position,-1) if position >= 0 else assign_party(s.partySlots.find(-1),hero)

func hero_level(hero: int) -> int:
	return int(s[LEVEL_KEYS[hero]])

func experience(hero: int) -> int:
	return int(s[XP_KEYS[hero]])

func profile_level() -> int:
	return maxi(1,floori((1.0+sqrt(1.0+float(s.profileXp)/12.5))*.5))

func profile_access_level() -> int:
	return maxi(profile_level(),s.profileUnlockFloor)

func profile_level_progress() -> int:
	var level := profile_level()
	return s.profileXp-50*level*(level-1)

func profile_level_goal() -> int:
	return profile_level()*100

func advance_profile(delta: float) -> void:
	while delta > 0.000001 and s.profileXp < PROFILE_XP_CAP:
		var level := profile_level()
		var duration := 60.0*(level+4)
		var rate := float(level*100)/duration
		var boundary := mini(50*level*(level+1),PROFILE_XP_CAP)
		var remaining := boundary-int(s.profileXp)-float(s.profileXpFraction)
		var seconds_to_level := remaining/rate
		if delta+0.000001 >= seconds_to_level:
			s.profileXp = boundary
			s.profileXpFraction = 0.0
			delta -= seconds_to_level
		else:
			var progress := float(s.profileXpFraction)+delta*rate
			var gained := floori(progress)
			s.profileXp += gained
			s.profileXpFraction = progress-gained
			return

func abyss_unlocked() -> bool:
	var hard: Variant = s.difficultyProgress.get("hardcore")
	return (s.hardcore and not s.hell and s.cleared[9]) or (hard is Dictionary and hard.cleared[9])

func campaign_key() -> String:
	return "hell" if s.hell else ("hardcore" if s.hardcore else "normal")

func difficulty_key() -> String:
	return "abyss" if s.abyss else campaign_key()

func wipe_marks() -> Array:
	return s.wipeMarksHell if s.hell else (s.wipeMarksHardcore if s.hardcore else s.wipeMarksNormal)

func movement_multiplier() -> float:
	return 1.0+.04*legacy_rank("travel",0)+.03*master("travel")+upper_bonus("travel",.03,.04)+.01*legacy_rank("travel",4)+.02*legacy_rank("travel",5)+.03*legacy_rank("travel",6)

func abyss_record_label() -> String:
	var seconds := floori(s.abyssBest)
	if seconds <= 0:
		return "—"
	return "%02d:%02d:%02d · боссов %d" % [floori(seconds/3600.0),floori(seconds/60.0)%60,seconds%60,s.abyssBestBosses]

func difficulty_name() -> String:
	return "Бездна" if s.abyss else ("Ад" if s.hell else ("Хардкор" if s.hardcore else "Обычная"))

func need_xp(hero: int = 0) -> int:
	var level := hero_level(hero)
	return 90 + floori(42*pow(level,1.35 if level < 5 else 1.15)* (1.0 if level < 5 else pow(5.0,.2)))

func highest_active_level() -> int:
	var highest := 1
	for hero in range(C.HERO_IDS.size()):
		if active(hero):
			highest = maxi(highest,hero_level(hero))
	return highest

func catchup_multiplier(hero: int, highest: int = -1) -> float:
	var leader := highest_active_level() if highest < 0 else highest
	return 1.0 + clampf((leader-hero_level(hero))*.18,0,1.25)

func earn_experience(amount: int) -> void:
	var highest := highest_active_level()
	for hero in range(C.HERO_IDS.size()):
		if not available(hero):
			continue
		var reserve := not active(hero)
		var xp_key: String = XP_KEYS[hero]
		var level_key: String = LEVEL_KEYS[hero]
		var bonus := catchup_multiplier(hero,highest)
		var gain := amount
		if reserve:
			# Carry fractional XP across small kills without stacking the active catch-up bonus.
			var fifths := amount*2+int(s.reserveFifths[hero])
			gain = floori(fifths/5.0)
			s.reserveFifths[hero] = fifths%5
		elif bonus > 1:
			# A recruit can gain at most one level per enemy while catching up.
			gain = mini(roundi(amount*bonus),need_xp(hero)-experience(hero))
		s[xp_key] += gain
		while experience(hero) >= need_xp(hero):
			s[xp_key] -= need_xp(hero)
			s[level_key] += 1
			var level := hero_level(hero)
			var points_gained := int(level <= 35 or level % 2 == 0)+int(level % 5 == 0)
			s[POINT_KEYS[hero]] += points_gained
			if s[hp_key(hero)] > 0:
				s[hp_key(hero)] = stats(hero).health
			record_progress("level_up",{"hero":C.HERO_IDS[hero],"level":hero_level(hero)},true)
			if reserve: continue
			log_entry("%s · уровень %d%s" % [C.SHORT[hero],level," · +%d к талантам" % points_gained if points_gained > 0 else ""])

func grant_point() -> void:
	for key in POINT_KEYS:
		s[key] += 1

func rank(hero: int, index: int) -> int:
	if index >= C.BASE_TALENT_COUNT:
		return int(s.upperTalents[hero][index-C.BASE_TALENT_COUNT])
	if hero == 0:
		return int(s.skills[index] if index < 5 else s.knightExtra[index - 5])
	return int(s[TALENT_KEYS[hero]][index])

func points(hero: int) -> int:
	return int(s[POINT_KEYS[hero]])

func talent_point_cost(index: int) -> int:
	return 1 if index < 8 else (2 if index < 11 else 3)

func talent_tiers(hero: int) -> Array:
	return [[0,1,2],[3,4,5],[6,7]] if hero == C.Expansion.SERAPH else C.TIERS

func can_rank(hero: int, index: int) -> bool:
	if not available(hero) or index < 0 or index >= C.TALENT_COUNT or points(hero) < talent_point_cost(index) or rank(hero,index) >= 5:
		return false
	for tier in talent_tiers(hero):
		if index in tier:
			return true
		var spent := 0
		for node in tier:
			spent += rank(hero,node)
		if spent < 5:
			return false
	return false

func talent_price(_hero: int, index: int) -> int:
	return C.talent_price(index)

func spent_talent_points(hero: int) -> int:
	var spent := 0
	for index in range(C.TALENT_COUNT):
		spent += rank(hero,index)
	return maxi(spent,int(s.talentPointsSpent[hero]))

func talent_refund(hero: int) -> int:
	return floori(s.talentGold[hero]*.75)

func buy_talent(hero: int, index: int) -> bool:
	if not can_rank(hero,index):
		return false
	var price := talent_price(hero,index)
	if s.gold < price:
		return false
	s.gold -= price
	s.talentGold[hero] += price
	s.talentPointsSpent[hero] = spent_talent_points(hero)+talent_point_cost(index)
	record_progress("gold_spent",{"reason":"talent","amount":price,"hero":C.HERO_IDS[hero],"talent":index,"rank":rank(hero,index)+1})
	if index >= C.BASE_TALENT_COUNT:
		s.upperTalents[hero][index-C.BASE_TALENT_COUNT] += 1
	elif hero == 0 and index >= 5:
		s.knightExtra[index - 5] += 1
	else:
		s[TALENT_KEYS[hero]][index] += 1
	s[POINT_KEYS[hero]] -= talent_point_cost(index)
	changed()
	return true

func respec(hero: int) -> bool:
	if not available(hero):
		return false
	var refunded_points := spent_talent_points(hero)
	if refunded_points == 0:
		return false
	var refunded_gold := talent_refund(hero)
	s[POINT_KEYS[hero]] += refunded_points
	s.gold += refunded_gold
	s.talentGold[hero] = 0
	s.talentPointsSpent[hero] = 0
	s[TALENT_KEYS[hero]].fill(0)
	s.upperTalents[hero].fill(0)
	if hero == 0:
		s.knightExtra.fill(0)
	record_progress("talents_reset",{"gold_refunded":refunded_gold,"points_refunded":refunded_points,"hero":C.HERO_IDS[hero]},true)
	clamp_hp(hero)
	changed()
	return true

func legacy_price(key: String, tier: int) -> int:
	var price := legacy_next_price(key,tier)
	if price >= 0 and tier > 0 and legacy_rank(key,C.legacy_parent(tier)) < C.legacy_required(key,tier):
		return -1
	return price

func legacy_next_price(key: String, tier: int) -> int:
	if not C.LEGACY.has(key) or tier < 0 or tier >= LEGACY_GROUPS.size():
		return -1
	var current := legacy_rank(key,tier)
	if current >= C.legacy_limit(key,tier):
		return -1
	if tier == 0:
		if key == "slots":
			return [0,240,1100,12500,18000,26000,32000,40000,52000,68000,84000,104000][current] if current < 12 else 128000+24000*(current-12)
		return roundi(int(C.LEGACY[key][5][current])*(2.5+current*1.6))
	if tier >= 4 and key == "travel":
		return roundi([100000,1000000,10000000][tier-4]*pow(1.35,current)/1000)*1000
	if tier >= 4:
		return [180000,1200000,10000000][tier-4]*(1 << (current*2))
	return roundi([0,8500,55000,240000][tier]*pow(current+1,1.75))

func buy_legacy(key: String, tier: int) -> bool:
	var price := legacy_price(key,tier)
	if price < 0 or s.gold < price:
		return false
	s.gold -= price
	record_progress("gold_spent",{"reason":"legacy","amount":price,"branch":key,"tier":tier+1})
	if tier == 0:
		s.meta[key] += 1
	else:
		s.meta[LEGACY_GROUPS[tier]][key] = legacy_rank(key,tier) + 1
	changed()
	return true

func capacity() -> int:
	return 24+5*mini(3,s.meta.bag)+5*mini(3,master("bag"))+[0,18,36,54][legacy_rank("bag",2)]+[0,18,36,54][legacy_rank("bag",3)]

func bag_tabs() -> int:
	return clampi(ceili(float(maxi(capacity(),used()))/BAG_TAB_SIZE),1,4)

static func stack_count(quantity: int) -> int:
	return ceili(maxi(0,quantity)/float(STACK_LIMIT))

func used() -> int:
	var count: int = s.bag.size()+stack_count(s.seals)
	for amount in s.runeStock:
		count += stack_count(amount)
	for trade: Dictionary in s.friend_trades.values():
		if trade.state == "out":
			count += 1
	for kind in SUPPLY_TYPES:
		for quantity: int in s[kind]:
			count += stack_count(quantity)
	return count

func seal_cell() -> int:
	if s.seals <= 0:
		return -1
	if s.sealCell < 0:
		bag_cells()
	return int(s.sealCell)

func supply_entries() -> Array[Dictionary]:
	var groups := {"seal":s.seals}
	for code in s.runeStock.size():
		groups["rune%d" % code] = s.runeStock[code]
	for kind in SUPPLY_TYPES:
		for quality in range(4):
			groups["%s%d" % [kind,quality]] = s[kind][quality]
	var entries: Array[Dictionary] = []
	for group: String in groups:
		var quantity: int = groups[group]
		var count := mini(stack_count(quantity),BAG_SAVE_LIMIT)
		var positions: Array = s.supplySlots.get(group,[])
		if count == 0:
			s.supplySlots.erase(group)
			continue
		var old_count := positions.size()
		positions.resize(count)
		for stack in range(old_count,count):
			positions[stack] = int(s.sealCell) if group == "seal" and stack == 0 else -1
		s.supplySlots[group] = positions
		var kind: String = group if group == "seal" else group.substr(0,group.length()-1)
		var quality := 0 if kind == "seal" else int(group.right(1))
		if group.begins_with("rune"):
			kind = "rune"
			quality = int(group.trim_prefix("rune"))
		for stack in range(count):
			entries.append({"kind":kind,"q":quality,"group":group,"stack":stack,
				"count":mini(STACK_LIMIT,quantity-stack*STACK_LIMIT),"cell":int(positions[stack])})
	return entries

func bag_cells() -> Dictionary:
	var cells := {}
	var misplaced: Array[Dictionary] = []
	var entries: Array[Dictionary] = supply_entries()
	entries.assign(entries+s.bag)
	for entry in entries:
		var cell := int(entry.get("cell",-1))
		if cell >= 0 and cell < capacity() and not cells.has(cell):
			cells[cell] = entry
		else:
			misplaced.append(entry)
	var next_free := 0
	for entry in misplaced:
		var cell := capacity()-1 if entry.get("kind") == "seal" and entry.stack == 0 else -1
		if cell < 0 or cells.has(cell):
			while cells.has(next_free):
				next_free += 1
			cell = next_free
		set_cell(entry,cell)
		cells[cell] = entry
	if s.seals <= 0:
		s.sealCell = -1
	elif s.supplySlots.has("seal"):
		s.sealCell = s.supplySlots.seal[0]
	return cells

func set_cell(entry: Dictionary, cell: int) -> void:
	entry.cell = cell
	if entry.has("group"):
		s.supplySlots[entry.group][entry.stack] = cell
		if entry.kind == "seal" and entry.stack == 0:
			s.sealCell = cell

func swap_inventory_cells(cells: Dictionary, from: int, to: int) -> bool:
	if from == to or to < 0 or to >= capacity() or not cells.has(from):
		return false
	if cells.has(to):
		set_cell(cells[to],from)
	set_cell(cells[from],to)
	changed()
	return true

func move_bag_item(id: String, to: int) -> bool:
	if id.is_empty():
		return false
	var cells := bag_cells()
	for from: int in cells:
		if cells[from].get("id","") == id:
			return swap_inventory_cells(cells,from,to)
	return false

func move_inventory_stack(from: int, to: int, kind: String) -> bool:
	var cells := bag_cells()
	return cells.has(from) and cells[from].get("kind") == kind and swap_inventory_cells(cells,from,to)

func move_seals(to: int) -> bool:
	return move_inventory_stack(seal_cell(),to,"seal")

func inventory_entry_key(entry: Dictionary) -> String:
	return "%s:%d" % [entry.group,entry.stack] if entry.has("group") else "item:"+str(entry.id)

func sort_inventory(by_type: bool) -> void:
	if s.bagSortMode == 2 or s.bagUnsortedCells.is_empty():
		s.bagUnsortedCells.clear()
		var bag_cells_snapshot := bag_cells()
		for position: int in bag_cells_snapshot:
			var entry: Dictionary = bag_cells_snapshot[position]
			s.bagUnsortedCells[inventory_entry_key(entry)] = position
	s.bagSortMode = 1 if by_type else 0
	s.bagSortByType = by_type
	var supplies := supply_entries()
	supplies.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.kind != b.kind:
			return a.kind < b.kind
		return a.q > b.q if a.q != b.q else a.stack < b.stack)
	s.bag.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if by_type and a.slot != b.slot:
			return a.slot < b.slot
		if a.power != b.power:
			return a.power > b.power
		if a.q != b.q:
			return a.q > b.q
		if a.slot != b.slot:
			return a.slot < b.slot
		return str(a.id) < str(b.id))
	var index := 0
	for entry: Dictionary in supplies+s.bag:
		set_cell(entry,index)
		index += 1
	changed()

func restore_inventory_layout() -> void:
	if s.bagSortMode == 2:
		return
	var entries := bag_cells().values()
	var reserved := {}
	var moved: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var saved := int(s.bagUnsortedCells.get(inventory_entry_key(entry),-1))
		if saved >= 0 and saved < capacity() and not reserved.has(saved):
			set_cell(entry,saved)
			reserved[saved] = true
		else:
			moved.append(entry)
	var free := 0
	for entry in moved:
		while reserved.has(free):
			free += 1
		set_cell(entry,free)
		free += 1
	s.bagSortMode = 2
	s.bagUnsortedCells.clear()
	changed()

func compatible(item: Dictionary, hero: int) -> bool:
	return item.slot >= 2 or item.get("owner","knight") == C.HERO_IDS[hero]

func equip(id: String, hero: int) -> bool:
	if not available(hero):
		return false
	for index in range(s.bag.size()):
		var item: Dictionary = s.bag[index]
		if item.id != id:
			continue
		if not compatible(item,hero):
			return false
		var slot := int(item.slot)
		var current: Variant = gear(hero)[slot]
		gear(hero)[slot] = item
		s.bag.remove_at(index)
		if current != null:
			current.cell = item.get("cell",-1)
			s.bag.append(current)
		item.erase("cell")
		bag_cells()
		clamp_hp(hero)
		record_progress("equipped",{"hero":C.HERO_IDS[hero],"item":item},true)
		changed()
		return true
	return false

func transfer_upgrade(source: int, target: int, slot: int) -> bool:
	if source == target or slot < 0 or slot >= C.EQUIPMENT_SLOTS or not available(source) or not available(target):
		return false
	var moved: Variant = gear(source)[slot]
	var replaced: Variant = gear(target)[slot]
	if moved == null or item_pinned(moved) or not compatible(moved,target):
		return false
	if replaced != null and (item_pinned(replaced) or moved.power <= replaced.power or not compatible(replaced,source)):
		return false
	gear(source)[slot] = replaced
	gear(target)[slot] = moved
	clamp_hp(source)
	clamp_hp(target)
	record_progress("equipped",{"hero":C.HERO_IDS[target],"from_hero":C.HERO_IDS[source],"item":moved},true)
	changed()
	return true

func unequip(hero: int, slot: int) -> bool:
	if not available(hero) or slot < 0 or slot >= 8 or gear(hero)[slot] == null or used() >= capacity():
		return false
	var item: Dictionary = gear(hero)[slot]
	item.erase("cell")
	s.bag.append(item)
	gear(hero)[slot] = null
	bag_cells()
	clamp_hp(hero)
	record_progress("unequipped",{"hero":C.HERO_IDS[hero],"item":item},true)
	changed()
	return true

func auto_equip(force := false) -> void:
	if (not s.auto and not force) or s.bag.is_empty():
		return
	var heroes: Array = s.partySlots.slice(0,party_capacity()).filter(available)
	for slot in range(C.EQUIPMENT_SLOTS):
		for _assignment in heroes:
			var candidate := {}
			var recipient := -1
			var weakest := 0
			for hero: int in heroes:
				var current: Variant = gear(hero)[slot]
				var power := 0 if current == null else int(current.power)
				for item: Dictionary in s.bag:
					if item.slot != slot or item.power <= power or not compatible(item,hero):
						continue
					if candidate.is_empty() or item.power > candidate.power or (item.power == candidate.power and power < weakest):
						candidate = item
						recipient = hero
						weakest = power
			# The replaced item is back in the bag and can upgrade another hero.
			if recipient < 0 or not equip(candidate.id,recipient):
				break

func toggle_auto() -> void:
	s.auto = not s.auto
	if s.auto:
		auto_equip()
	changed()

func bag_item_by_id(id: String) -> Dictionary:
	for item in s.bag:
		if item.id == id:
			return item
	return {}

const RUNE_NAMES := ["Искра","Буря","Кровь","Гранит"]
const RUNE_COLORS := [Color("#ffce48"),Color("#47ecff"),Color("#ff4768"),Color("#76ed92")]
const RUNE_COUNT := 12
const RUNE_GRADES := ["Редкая","Эпическая","Легендарная"]

static func rune_strength(code: int) -> float:
	return 1.0+.5*floori(code/4.0)

static func rune_label(code: int) -> String:
	return RUNE_GRADES[floori(code/4.0)]+" · "+RUNE_NAMES[code%4]

static func rune_text(code: int) -> String:
	var stat: String = ["Скорость атаки","Скорость бега","Урон","Броня"][code%4]
	return stat+" +"+str([2,4,2,3][code%4]*rune_strength(code)).replace(".",",")+"%"

const FOUR_SOCKET_CHANCE := .25

const RUNE_MOB := .0005 * DROP_FACTOR
const RUNE_BOSS := .01 * DROP_FACTOR

static func sockets(item: Dictionary) -> int:
	if item.q == C.VOID and item.get("fourSockets",false):
		return 4
	return clampi(int(item.q)-C.LEGENDARY,0,3)

var rune_drops := filled(RUNE_COUNT,0)

func roll_rune(boss: bool) -> void:
	if rng.randf() >= (RUNE_BOSS if boss else RUNE_MOB):
		return
	var roll := rng.randf()
	var kind := rng.randi_range(0,3) + (8 if roll < .05 else (4 if roll < .25 else 0))
	if s.runeStock[kind]%STACK_LIMIT == 0 and used() >= capacity():
		log_entry("Нет места для руны «%s»" % rune_label(kind))
		return
	s.runeStock[kind] += 1
	apply_inventory_sort()
	rune_drops[kind] += 1
	var text := "Найдена руна «%s» · %s" % [rune_label(kind),rune_text(kind)]
	log_entry(text)
	if not offline:
		last_notice = text
		notice_time = 4.0
	changed()

func rune_item(id: String) -> Dictionary:
	var item := bag_item_by_id(id)
	if not item.is_empty():
		return item
	for key in GEAR_KEYS:
		for equipped in s[key]:
			if equipped != null and equipped.id == id:
				return equipped
	return {}

func socket_rune(id: String, kind: int) -> bool:
	var item := rune_item(id)
	if item.is_empty() or kind < 0 or kind >= s.runeStock.size():
		return false
	var stones: Array = item.get("runes",[])
	if stones.size() >= sockets(item) or s.runeStock[kind] <= 0:
		return false
	s.runeStock[kind] -= 1
	stones.append(kind)
	item.runes = stones
	changed()
	return true

func remove_rune(id: String, index: int) -> bool:
	var item := rune_item(id)
	var stones: Array = item.get("runes",[])
	if index < 0 or index >= stones.size():
		return false
	var kind := int(stones[index])
	if s.runeStock[kind]%STACK_LIMIT == 0 and used() >= capacity():
		return false
	stones.remove_at(index)
	s.runeStock[kind] += 1
	if item.has("botRunes"):
		item.botRunes.erase(kind)
		if item.botRunes.is_empty():
			item.erase("botRunes")
	if stones.is_empty():
		item.erase("runes")
	changed()
	return true

func item_pinned(item: Dictionary) -> bool:
	return item.get("pinned",false) == true or item.has("runes")

func set_item_pinned(id: String, pinned: bool) -> bool:
	var item := bag_item_by_id(id)
	if item.is_empty():
		return false
	if pinned:
		item["pinned"] = true
	else:
		item.erase("pinned")
	return true

func apply_inventory_sort() -> void:
	if s.bagSortMode in [0,1]:
		sort_inventory(s.bagSortMode == 1)

func sell_bag(ids: Array = [], sort_after := true) -> int:
	var value := 0
	var count := 0
	var retained := []
	for item in s.bag:
		if not item_pinned(item) and (ids.is_empty() or item.id in ids):
			value += sale_price(item)
			count += 1
		else:
			retained.append(item)
	if count == 0:
		return 0
	s.gold += value
	s.bag = retained
	if sort_after:
		apply_inventory_sort()
	record_progress("sold",{"gold":value,"count":count})
	log_entry("Продано предметов: %d" % count)
	return count

func sale_price(item: Dictionary) -> int:
	var raw := float(item.power)
	var effective := effective_item_power(raw)
	return roundi((effective*2.0+(raw-effective)*.45)*gold_multiplier()*(1+upper_bonus("bag",.08,.12)+.15*legacy_rank("bag",4)))

func record_progress(_event: String, _fields: Dictionary = {}, _snapshot := false) -> void:
	pass

func update_world_event(now: float = -1.0) -> bool:
	if now < 0:
		now = Time.get_unix_time_from_system()
	var hour := floori(now/3600.0)
	if hour <= s.worldEventHour:
		return false
	var slots := clampi(s.frontier+1,1,C.ZONES.size())
	# Consecutive hours avoid the same location whenever the campaign has a choice.
	var random := hash("%d:%d" % [s.worldEventSeed,hour])
	var prior: int = s.worldEventZone
	var count := slots-1 if s.worldEventHour >= 0 and prior < slots and slots > 1 else slots
	var zone := posmod(random,count)
	if count < slots and zone >= prior:
		zone += 1
	s.worldEventHour = hour
	s.worldEventZone = zone
	s.worldEventKind = posmod(hash("bonus:%d:%d" % [s.worldEventSeed,hour]),WORLD_EVENT_TITLES.size())
	changed()
	return true

func event_multiplier(kind: int, zone: int, bonus: float) -> float:
	return bonus if not s.abyss and s.worldEventHour >= 0 and s.worldEventZone == zone and s.worldEventKind == kind else 1.0

func event_minutes_left(now: float = -1.0) -> int:
	if now < 0:
		now = Time.get_unix_time_from_system()
	return clampi(ceili(((s.worldEventHour+1)*3600-now)/60.0),0,60)

func drop_chance(zone: int = -1) -> float:
	if zone < 0:
		zone = s.stage
	var fortune: int = s.skills[4] if active(C.KNIGHT) else 0
	var bonus: float = [.42,.33,.24,.15,.12,.08,.05,.03,.02,0.0][zone] if not s.hardcore else .09+.004*zone
	return minf(.65,(.12+bonus+.02*fortune+.02*s.meta.luck)*loot_multiplier())*EQUIPMENT_DROP_SCALE*(1.4 if s.hell else 1.0)

func equipment_drop_rate() -> float:
	return EQUIPMENT_DROP_REDUCTION * (1.05 if pet_active() == FINEK else 1.0)

func equipment_drop_chance(boss: bool, zone: int = -1) -> float:
	var location: int = s.stage if zone < 0 else zone
	if location == 9 and not boss:
		return 0.0
	return equipment_drop_rate()*clampf((1.0 if boss else drop_chance(location)*event_multiplier(1,location,2.0))*s.debugModifiers[1],0,1)

func rarity_threshold(boss: bool, quality: int, hell_loot := false) -> float:
	if quality == 0 or (s.hardcore and quality == 1):
		return 1.0
	var rates := BOSS_RARITY if boss else MOB_RARITY
	var multiplier := rarity_multiplier()*(1.65 if s.hell or hell_loot else 1.0)
	if quality >= C.LEGENDARY:
		var legendary := minf(1.0/HIGH_RARITY_THRESHOLDS[0],rates[C.LEGENDARY]*multiplier)
		return legendary*HIGH_RARITY_THRESHOLDS[quality-C.LEGENDARY]
	return minf(1.0,rates[quality]*multiplier)

func loot_odds(boss: bool, quality: int, zone: int = -1) -> float:
	var roll := rarity_threshold(boss,quality)-rarity_threshold(boss,quality+1)
	return roll*equipment_drop_chance(boss,zone)

const PARTY_WEAPON_SHARE := .75

func weapon_loot_party() -> Array:
	return s.partySlots.slice(0,party_capacity()).filter(available)

func weapon_owner_odds(hero: int) -> float:
	var heroes := weapon_loot_party()
	var base := 1.0/float(C.HERO_IDS.size())
	if heroes.is_empty():
		return base
	return (1.0-PARTY_WEAPON_SHARE)*base + (PARTY_WEAPON_SHARE/float(heroes.size()) if hero in heroes else 0.0)

func roll_weapon_owner() -> int:
	var heroes := weapon_loot_party()
	if not heroes.is_empty() and rng.randf() < PARTY_WEAPON_SHARE:
		return heroes[rng.randi_range(0,heroes.size()-1)]
	return rng.randi_range(0,C.HERO_IDS.size()-1)

func item_loot_odds(boss: bool, quality: int, slot: int, zone: int = -1, owner: int = -1) -> float:
	var share := 1.0
	if slot < C.WEAPON_SLOTS:
		share = weapon_owner_odds(owner) if owner >= 0 else 1.0/float(C.HERO_IDS.size())
	return loot_odds(boss,quality,zone)*share/float(C.EQUIPMENT_SLOTS)

func item_power_bounds(zone: int, quality: int) -> Vector2i:
	var base := item_power_scale(zone,quality)
	return Vector2i(roundi(base*(.88 if s.hardcore else .65)),roundi(base*1.4))

func item_power_scale(zone: int, quality: int, hell_loot := false) -> float:
	var stage_power := pow(1.60,9)*(1.15+.095*zone) if s.hardcore or hell_loot else pow(1.60,zone)
	return 9*stage_power*RARITY_POWER[quality]*(1.65 if s.hell or hell_loot else 1.0)

func loot(boss: bool, chance_override := -1.0, zone := -1, origin := "") -> void:
	var chance := equipment_drop_chance(boss) if chance_override < 0 else chance_override*(equipment_drop_rate() if origin == "abyss" else 1.0)
	if chance < 1 and rng.randf() >= chance:
		return
	if used() >= capacity():
		if boss:
			record_progress("boss_loot_missed",{"reason":"bag_full","used":used(),"capacity":capacity()})
			log_entry("Добыча босса потеряна · сумка полна.")
		if not offline:
			last_notice = "Сумка полна · добыча не помещается"
			notice_time = 3.0
		return
	var roll := rng.randf()
	var quality := 1 if boss or s.hardcore else 0
	for tier in range(C.VOID,quality,-1):
		if roll < rarity_threshold(boss,tier,origin == "abyss"):
			quality = tier
			break
	var slot := rng.randi_range(0,C.EQUIPMENT_SLOTS-1)
	var owner := roll_weapon_owner() if slot < C.WEAPON_SLOTS else 0
	var item := roll_equipment(owner,slot,quality,s.stage if zone < 0 else zone,origin)
	s.bag.append(item)
	if offline_farm:
		offline_items += 1
		if quality >= 2:
			offline_highlights.append(item.duplicate(true))
	record_progress("drop",{"item":item,"boss":boss},true)
	bag_cells()
	if s.auto:
		auto_equip()
	if quality >= 2 or boss:
		log_entry("%s · %s +%d" % [C.RARITY[quality],item.name,item.power])
	changed()

func roll_equipment(owner: int, slot: int, quality: int, zone: int, origin := "") -> Dictionary:
	var hell_loot := origin == "abyss"
	var power := roundi(item_power_scale(zone,quality,hell_loot)*rng.randf_range(.88 if s.hardcore or hell_loot else .65,1.4))
	var item := {
		"id":"%d-%08x" % [Time.get_ticks_usec(),rng.randi()], "slot":slot, "q":quality,
		"power":power, "new":true, "name":C.item_name(owner,slot,quality),
		"owner":C.HERO_IDS[owner] if slot < C.WEAPON_SLOTS else "shared", "zone":zone+1
	}
	if quality == C.VOID and rng.randf() < FOUR_SOCKET_CHANCE:
		item.fourSockets = true
	if not origin.is_empty():
		item["origin"] = origin
	return item

func salvage_quote(ids: Array) -> Dictionary:
	var quote := {"ids":[],"gold":0,"fragments":filled(4,0)}
	for item: Dictionary in s.bag:
		if item.id in ids and not item_pinned(item):
			var quality: int = item.q
			quote.ids.append(item.id)
			var material := mini(quality,C.LEGENDARY)
			quote.gold += maxi(SALVAGE_GOLD[material],roundi(sale_price(item)*.18))
			quote.fragments[material] += FRAGMENTS_FROM_ITEM[material]+2*(quality-material)
	return quote

func salvage_equipment(quote: Dictionary, sort_after := true) -> bool:
	var current := salvage_quote(quote.ids)
	if current.ids.is_empty() or current != quote or s.gold < current.gold:
		return false
	s.bag = s.bag.filter(func(item): return item.id not in current.ids)
	s.gold -= current.gold
	for quality in range(4):
		s.fragments[quality] += current.fragments[quality]
	bag_cells()
	if sort_after:
		apply_inventory_sort()
	record_progress("salvaged",{"count":current.ids.size(),"gold":current.gold,"fragments":current.fragments},true)
	log_entry("Разобрано предметов: %d" % current.ids.size())
	return true

func workshop_zone() -> int:
	return clampi(s.frontier,0,9)

func workshop_scale() -> float:
	return item_power_scale(workshop_zone(),0)/9.0

func premium_market_available() -> bool:
	return s.hell and not s.abyss and s.cleared[9]

func workshop_max_quality(kind: String) -> int:
	return C.VOID-1 if kind == "gear" and premium_market_available() else C.LEGENDARY

func workshop_price(kind: String, quality := 0) -> int:
	if kind == "gear" and quality > C.LEGENDARY and quality <= workshop_max_quality(kind):
		return 12_000_000 if quality == C.LEGENDARY+1 else 45_000_000
	if quality < 0 or quality > C.LEGENDARY:
		return 0
	match kind:
		"catalyst": return roundi(CATALYST_GOLD[quality]*pow(workshop_scale(),.72))
		"seal": return roundi(1800*workshop_scale())
		"craft": return roundi(CRAFT_GOLD[quality]*workshop_scale())
		"gear": return roundi(MARKET_GEAR_GOLD[quality]*workshop_scale())
	return 0

func market_supply_fits(kind: String, quality: int) -> bool:
	var count: int = s.seals if kind == "seal" else s.catalysts[quality]
	return stack_count(count+1) == stack_count(count) or used() < capacity()

func craft_fits(quality: int) -> bool:
	var fragments: int = s.fragments[quality]
	var catalysts: int = s.catalysts[quality]
	var released := stack_count(fragments)-stack_count(fragments-FRAGMENTS_TO_CRAFT[quality])
	released += stack_count(catalysts)-stack_count(catalysts-1)
	return used()+1-released <= capacity() or released > 0

func market_buy_supply(kind: String, quality: int, expected: int) -> bool:
	if kind not in ["catalyst","seal"] or (kind == "seal" and quality != 0):
		return false
	var price := workshop_price(kind,quality)
	if price <= 0 or price != expected or s.gold < price:
		return false
	if not market_supply_fits(kind,quality):
		return false
	s.gold -= price
	if kind == "seal":
		s.seals += 1
	else:
		s.catalysts[quality] += 1
	bag_cells()
	record_progress("market_supply",{"kind":kind,"quality":quality,"gold":price})
	log_entry("Куплена печать призыва" if kind == "seal" else "Куплен катализатор · "+C.RARITY[quality])
	return true

func workshop_equipment(kind: String, hero: int, slot: int, quality: int, expected: int, zone: int) -> Dictionary:
	if kind not in ["craft","gear"] or hero < 0 or hero >= C.HERO_IDS.size():
		return {}
	if slot >= C.EQUIPMENT_SLOTS or slot < (-1 if kind == "gear" else 0):
		return {}
	if slot >= 0 and slot < C.WEAPON_SLOTS and not available(hero):
		return {}
	var price := workshop_price(kind,quality)
	if price <= 0 or price != expected or zone != workshop_zone() or s.gold < price:
		return {}
	if kind == "craft":
		if s.fragments[quality] < FRAGMENTS_TO_CRAFT[quality] or s.catalysts[quality] < 1 or not craft_fits(quality):
			return {}
	elif used() >= capacity():
		return {}
	if slot == -1:
		slot = rng.randi_range(0,C.EQUIPMENT_SLOTS-1)
		if slot < C.WEAPON_SLOTS:
			var owners := range(C.HERO_IDS.size()).filter(func(candidate): return available(candidate))
			hero = owners[rng.randi_range(0,owners.size()-1)]
	var item := roll_equipment(hero,slot,quality,zone,"craft" if kind == "craft" else "shop")
	s.gold -= price
	if kind == "craft":
		s.fragments[quality] -= FRAGMENTS_TO_CRAFT[quality]
		s.catalysts[quality] -= 1
	s.bag.append(item)
	bag_cells()
	record_progress("crafted" if kind == "craft" else "market_gear",{"item":item,"gold":price},true)
	log_entry(("Создано" if kind == "craft" else "Куплено")+" · "+item.name)
	auto_equip()
	return item
