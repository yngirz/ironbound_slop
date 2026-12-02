extends RefCounted

const C = preload("res://scripts/catalog.gd")
const LEGACY_GROUPS := ["","master","tier3","tier4"]
const GEAR_KEYS := ["gear","priestGear","gunnerGear","assassinGear"]
const HP_KEYS := ["hp","priestHP","gunnerHP","assassinHP"]
const LEVEL_KEYS := ["level","priestLevel","gunnerLevel","assassinLevel"]
const XP_KEYS := ["xp","priestXP","gunnerXP","assassinXP"]
const POINT_KEYS := ["points","priestPoints","gunnerPoints","assassinPoints"]
const TALENT_KEYS := ["skills","priestSkills","gunnerSkills","assassinSkills"]
const MOB_RARITY := [1.0,.38,.10,.012,0.0]
const BOSS_RARITY := [1.0,1.0,.32,.08,0.0]
const EQUIPMENT_DROP_SCALE := 1.0/3.0
const BAG_TAB_SIZE := 70
const BAG_TAB_LIMIT := 3
var s: Dictionary
var rng := RandomNumberGenerator.new()
var revision := 0
var selected := 0
var last_notice := ""
var notice_time := 0.0
var offline := false

func _init() -> void:
	rng.randomize()
	reset()

static func filled(length: int, value: Variant) -> Array:
	var result := []
	result.resize(length)
	result.fill(value)
	return result

static func fresh() -> Dictionary:
	return {
		"v":1, "balanceRevision":C.BALANCE_REVISION, "stage":0, "frontier":0, "cleared":filled(10,false), "kills":0,
		"total":0, "level":1, "xp":0, "priestLevel":1, "priestXP":0, "gunnerLevel":1, "gunnerXP":0,
		"gold":0, "points":1, "priestPoints":1, "gunnerPoints":1,
		"assassinLevel":1, "assassinXP":0, "assassinPoints":1, "assassinSkills":filled(8,0),
		"assassinGear":filled(8,null), "assassinHP":450.0, "assassinCD":filled(3,0.0), "assassinAttack":0.0,
		"dodgeBuff":0.0, "shadowTime":0.0, "blessTarget":0, "heroX":filled(C.HERO_IDS.size(),-1.0),
		"skills":filled(5,0), "knightExtra":filled(3,0), "priestSkills":filled(8,0), "gunnerSkills":filled(8,0),
		"gear":filled(8,null), "priestGear":filled(8,null), "gunnerGear":filled(8,null), "bag":[],
		"hp":600.0, "priestHP":420.0, "gunnerHP":480.0, "enemy":null, "enemies":[], "cycle":0.0, "rest":0.0,
		"attempt":false, "attack":0.0, "enemyAttack":0.0, "hits":0, "time":0.0, "activeTime":0.0,
		"auto":true, "done":false, "paused":false, "logs":["Путь начинается."],
		"stamp":int(Time.get_unix_time_from_system() * 1000), "selectedHero":0,
		"meta":{"slots":1,"gold":0,"luck":0,"bag":0,"xp":0,"master":{},"tier3":{},"tier4":{}},
		"partySlots":[0,-1,-1], "seals":0, "sealCell":-1, "sealMeter":0, "packLeft":1, "encounterSize":1,
		"cool":filled(6,0.0), "gunnerCD":filled(3,0.0), "ward":0.0, "stun":0.0, "bless":0.0,
		"cast":0.0, "castKind":0, "castTarget":0, "bolt":0.0, "boltCD":0.0, "gunnerShot":0.0,
		"gunnerAnim":0.0, "gunnerKind":0, "hardcore":false, "hardcoreUnlocked":false,
		"farmLock":false, "difficultyProgress":{"normal":null,"hardcore":null}
	}

func reset() -> void:
	s = fresh()
	selected = 0
	notice_time = 0
	changed()

func changed() -> void:
	revision += 1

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
	return (1.0 + .15 * s.meta.gold) * (1.0 + .04 * master("gold") + upper_bonus("gold",.06,.08)) * (1.5 if s.hardcore else 1.0)

func xp_multiplier() -> float:
	return (1.0 + .12 * s.meta.xp) * (1.0 + .04 * master("xp") + upper_bonus("xp",.06,.08)) * (1.5 if s.hardcore else 1.0)

func rarity_multiplier() -> float:
	return loot_multiplier()/(1.0-.055*s.meta.luck)

func loot_multiplier() -> float:
	return 1.0+.04*master("luck")+upper_bonus("luck",.04,.06)

func effective_item_power(raw: float) -> float:
	return raw if raw <= 25 else 25+100*(sqrt(1+(raw-25)/190.0)-1)

func item_stats(item: Variant, hero: int) -> Dictionary:
	var power := 0.0 if item == null else effective_item_power(float(item.power))
	var slot := 0 if item == null else int(item.slot)
	if hero == 2 and slot == 1:
		return {"health":0.0,"damage":power*.54,"armor":0.0,"crit":minf(.15,power*.00065),"speed":0.0,"res":0.0,"dodge":0.0}
	if hero == C.ASSASSIN and slot < 2:
		return {"health":0.0,"damage":power*[.9,.65][slot],"armor":0.0,"crit":0.0,"speed":0.0,"res":0.0,"dodge":0.0}
	return {
		"health":[0,0,9,3,0,2,0,3][slot] * power,
		"damage":[1.55,0,0,0,.28,0,.22,.12][slot] * power,
		"armor":[0,.36,.19,.12,0,.055,0,.08][slot] * power,
		"crit":minf(.20,power*.00072) if slot == 6 else 0.0,
		"speed":minf(.27,power*.00095) if slot == 4 else 0.0,
		"res":minf(.20,power*.00075) if slot == 7 else 0.0, "dodge":0.0
	}

func priest_healing() -> float:
	var priest := stats(C.PRIEST)
	return (priest.health*.15+priest.damage*.85)*(1+.12*s.priestSkills[0]+.10*s.priestSkills[5])

func legacy_max_health(hero: int) -> float:
	var maximum: float = [600,420,480,450][hero]+[120,84,96,92][hero]*(hero_level(hero)-1)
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

func stats(hero: int) -> Dictionary:
	var level := hero_level(hero) - 1
	var training := 1.0+.026*maxi(0,level-15)+.04*maxi(0,level-47)
	var result := {
		"health":[600,420,480,450][hero] + [120,84,96,92][hero] * level,
		"damage":[12,10,14,12][hero] + [3,2.5,3.3,3.0][hero]*level*training,
		"armor":[2,1,1.5,1.3][hero] + [.65,.45,.5,.5][hero] * level,
		"crit":[.05,.05,.08,.12][hero], "speed":1.28 if hero == C.ASSASSIN else 1.0,
		"res":0.0, "dodge":.12 if hero == C.ASSASSIN else 0.0, "range":C.ATTACK_RANGES[hero]
	}
	for item in gear(hero):
		if item != null:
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
			result.drop = drop_chance()
		1:
			result.health = roundf(result.health * (1 + .06 * s.priestSkills[1]))
			result.damage *= 1 + .08 * s.priestSkills[2]
		2:
			result.health *= 1 + .06 * s.gunnerSkills[1]
			result.damage *= 1 + .08 * s.gunnerSkills[0]
			result.crit = minf(.75,result.crit + .02 * s.gunnerSkills[2])
		C.ASSASSIN:
			result.damage *= 1 + .07*s.assassinSkills[1]
			result.crit = minf(.75,result.crit + .02*s.assassinSkills[2])
			result.dodge = minf(.80,result.dodge+.02*s.assassinSkills[0]+(assassin_dodge_bonus() if s.dodgeBuff > 0 else 0.0))
	return result

func assassin_dodge_bonus() -> float:
	return .30 + .03*s.assassinSkills[7]

func clamp_hp(hero: int) -> void:
	var key := hp_key(hero)
	s[key] = clampf(s[key], 0, stats(hero).health)

func available(hero: int) -> bool:
	return hero >= 0 and hero < C.HERO_IDS.size() and hero < s.meta.slots

func party_capacity() -> int:
	return mini(C.PARTY_LIMIT,s.meta.slots)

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
	if source >= 0:
		s.partySlots[source] = previous
	elif previous >= 0:
		s.heroX[previous] = -1.0
	if hero >= 0 and source < 0:
		s.heroX[hero] = -1.0
	s.partySlots[position] = hero
	record_progress("party",{},true)
	changed()
	return true

func select_hero(hero: int) -> bool:
	if not available(hero):
		return false
	selected = hero
	s.selectedHero = hero
	if s.auto:
		auto_equip()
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
		if not active(hero):
			continue
		var xp_key: String = XP_KEYS[hero]
		var level_key: String = LEVEL_KEYS[hero]
		var bonus := catchup_multiplier(hero,highest)
		var gain := amount
		if bonus > 1:
			# A recruit can gain at most one level per enemy while catching up.
			gain = mini(roundi(amount*bonus),need_xp(hero)-experience(hero))
		s[xp_key] += gain
		while experience(hero) >= need_xp(hero):
			s[xp_key] -= need_xp(hero)
			s[level_key] += 1
			var points_gained := 2 if hero_level(hero) % 5 == 0 else 1
			s[POINT_KEYS[hero]] += points_gained
			if s[hp_key(hero)] > 0:
				s[hp_key(hero)] = stats(hero).health
			record_progress("level_up",{"hero":C.HERO_IDS[hero],"level":hero_level(hero)},true)
			log_entry("%s · уровень %d · +%d к талантам" % [C.SHORT[hero],hero_level(hero),points_gained])

func grant_point() -> void:
	for key in POINT_KEYS:
		s[key] += 1

func rank(hero: int, index: int) -> int:
	if hero == 0:
		return int(s.skills[index] if index < 5 else s.knightExtra[index - 5])
	return int(s[TALENT_KEYS[hero]][index])

func points(hero: int) -> int:
	return int(s[POINT_KEYS[hero]])

func can_rank(hero: int, index: int) -> bool:
	if not available(hero) or index < 0 or index >= 8 or points(hero) <= 0 or rank(hero,index) >= 5:
		return false
	for tier in C.TIERS:
		if index in tier:
			return true
		var spent := 0
		for node in tier:
			spent += rank(hero,node)
		if spent < 5:
			return false
	return false

func talent_price(_hero: int, index: int) -> int:
	var tier := 0 if index < 3 else (1 if index < 5 else 2)
	return [60,1050,9000][tier]

func respec_price(_hero: int) -> int:
	return 4500

func buy_talent(hero: int, index: int) -> bool:
	if not can_rank(hero,index):
		return false
	var price := talent_price(hero,index)
	if s.gold < price:
		return false
	s.gold -= price
	record_progress("gold_spent",{"reason":"talent","amount":price,"hero":C.HERO_IDS[hero],"talent":index,"rank":rank(hero,index)+1})
	if hero == 0 and index >= 5:
		s.knightExtra[index - 5] += 1
	else:
		s[TALENT_KEYS[hero]][index] += 1
	s[POINT_KEYS[hero]] -= 1
	changed()
	return true

func respec(hero: int) -> bool:
	if not available(hero) or s.gold < respec_price(hero):
		return false
	var key: String = POINT_KEYS[hero]
	for index in range(8):
		s[key] += rank(hero,index)
	s[TALENT_KEYS[hero]].fill(0)
	if hero == 0:
		s.knightExtra.fill(0)
	s.gold -= respec_price(hero)
	record_progress("gold_spent",{"reason":"respec","amount":respec_price(hero),"hero":C.HERO_IDS[hero]})
	clamp_hp(hero)
	changed()
	return true

func legacy_price(key: String, tier: int) -> int:
	if not C.LEGACY.has(key) or tier < 0 or tier >= LEGACY_GROUPS.size():
		return -1
	var current := legacy_rank(key,tier)
	if current >= C.legacy_limit(key,tier) or (tier > 0 and legacy_rank(key,tier-1) < C.legacy_limit(key,tier-1)):
		return -1
	if tier == 0:
		if key == "slots":
			return [0,240,1100,12500][current]
		return roundi(int(C.LEGACY[key][5][current])*(2.5+current*1.6))
	return roundi([0,8500,55000,240000][tier]*pow(current+1,1.75))

func buy_legacy(key: String, tier: int) -> bool:
	var price := legacy_price(key,tier)
	if price < 0 or s.gold < price:
		return false
	s.gold -= price
	record_progress("gold_spent",{"reason":"legacy","amount":price,"branch":key,"tier":tier+1})
	if tier == 0:
		var previous := party_capacity()
		s.meta[key] += 1
		if key == "slots" and party_capacity() > previous:
			s.partySlots[previous] = previous
	else:
		s.meta[LEGACY_GROUPS[tier]][key] = legacy_rank(key,tier) + 1
	changed()
	return true

func capacity() -> int:
	return 28+7*mini(3,s.meta.bag)+7*mini(3,master("bag"))+[0,21,45,70][legacy_rank("bag",2)]+[0,21,45,70][legacy_rank("bag",3)]

func bag_tabs() -> int:
	return clampi(ceili(float(maxi(capacity(),used()))/BAG_TAB_SIZE),1,BAG_TAB_LIMIT)

func used() -> int:
	return s.bag.size() + int(s.seals > 0)

func seal_cell() -> int:
	if s.seals <= 0:
		return -1
	if s.sealCell < 0 or s.sealCell >= capacity():
		s.sealCell = capacity()-1
	return int(s.sealCell)

func bag_cells() -> Dictionary:
	var cells := {}
	var misplaced := []
	var reserved := seal_cell()
	for item in s.bag:
		var cell := int(item.get("cell",-1))
		if cell >= 0 and cell < capacity() and cell != reserved and not cells.has(cell):
			cells[cell] = item
		else:
			misplaced.append(item)
	for item in misplaced:
		# Imported saves may have excess items. Keep those items visible and movable.
		var cell := 0
		while cells.has(cell) or cell == reserved:
			cell += 1
		item.cell = cell
		cells[cell] = item
	return cells

func move_bag_item(id: String, to: int) -> bool:
	if to < 0 or to >= capacity():
		return false
	var cells := bag_cells()
	for from in cells:
		if cells[from].id == id and from != to:
			if to == seal_cell():
				if from >= capacity():
					return false
				s.sealCell = from
			elif cells.has(to):
				cells[to].cell = from
			cells[from].cell = to
			changed()
			return true
	return false

func move_seals(to: int) -> bool:
	var from := seal_cell()
	if from < 0 or to == from or to < 0 or to >= capacity():
		return false
	var cells := bag_cells()
	if cells.has(to):
		cells[to].cell = from
	s.sealCell = to
	changed()
	return true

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

func auto_equip() -> void:
	var hero := selected
	for slot in range(8):
		var current: Variant = gear(hero)[slot]
		var power := 0 if current == null else int(current.power)
		var best := ""
		for item in s.bag:
			if item.slot == slot and compatible(item,hero) and item.power > power:
				best = item.id
				power = item.power
		if not best.is_empty():
			equip(best,hero)

func toggle_auto() -> void:
	s.auto = not s.auto
	if s.auto:
		auto_equip()
	changed()

func sell_bag(ids: Array = []) -> int:
	var value := 0
	var count := 0
	var retained := []
	for item in s.bag:
		if ids.is_empty() or item.id in ids:
			value += sale_price(item)
			count += 1
		else:
			retained.append(item)
	if count == 0:
		return 0
	s.gold += value
	s.bag = retained
	record_progress("sold",{"gold":value,"count":count})
	log_entry("Продано предметов: %d" % count)
	return count

func sale_price(item: Dictionary) -> int:
	var raw := float(item.power)
	var effective := effective_item_power(raw)
	return roundi((effective*2.0+(raw-effective)*.45)*gold_multiplier()*(1+upper_bonus("bag",.08,.12)))

func record_progress(_event: String, _fields: Dictionary = {}, _snapshot := false) -> void:
	pass

func drop_chance(zone: int = -1) -> float:
	if zone < 0:
		zone = s.stage
	var fortune: int = s.skills[4] if active(C.KNIGHT) else 0
	var bonus: float = [.42,.33,.24,.15,.09,.03,0.0,0.0,0.0,0.0][zone] if not s.hardcore else .09+.008*zone
	return minf(.65,(.12+bonus+.02*fortune+.02*s.meta.luck)*loot_multiplier())*EQUIPMENT_DROP_SCALE

func equipment_drop_chance(boss: bool, zone: int = -1) -> float:
	if zone < 0:
		zone = s.stage
	if boss:
		return 1.0 if not s.cleared[zone] else (.55 if s.hardcore else EQUIPMENT_DROP_SCALE)
	return drop_chance(zone)

func rarity_threshold(boss: bool, quality: int) -> float:
	return minf(1.0,(BOSS_RARITY if boss else MOB_RARITY)[quality]*rarity_multiplier())

func loot_odds(boss: bool, quality: int, zone: int = -1) -> float:
	var roll := rarity_threshold(boss,quality)-rarity_threshold(boss,quality+1)
	return roll*equipment_drop_chance(boss,zone)

func item_loot_odds(boss: bool, quality: int, slot: int, zone: int = -1) -> float:
	var variants := C.HERO_IDS.size() if slot < C.WEAPON_SLOTS else 1
	return loot_odds(boss,quality,zone)/float(C.EQUIPMENT_SLOTS*variants)

func item_power_bounds(zone: int, quality: int) -> Vector2i:
	var base := item_power_scale(zone,quality)
	return Vector2i(roundi(base*.65),roundi(base*1.4))

func item_power_scale(zone: int, quality: int) -> float:
	return 9*pow(1.60,zone)*(1.55 if s.hardcore else 1.0)*(1+quality*.5)

func loot(boss: bool, chance_override := -1.0) -> void:
	var chance := equipment_drop_chance(boss) if chance_override < 0 else chance_override
	if chance < 1 and rng.randf() >= chance:
		return
	if used() >= capacity():
		if not offline:
			last_notice = "Сумка полна · добыча не помещается"
			notice_time = 3.0
		return
	var roll := rng.randf()
	var quality := 1 if boss else 0
	for tier in range(3,quality,-1):
		if roll < rarity_threshold(boss,tier):
			quality = tier
			break
	var slot := rng.randi_range(0,C.EQUIPMENT_SLOTS-1)
	var owner := rng.randi_range(0,C.HERO_IDS.size()-1) if slot < C.WEAPON_SLOTS else 0
	var power := roundi(item_power_scale(s.stage,quality)*rng.randf_range(.65,1.4))
	var item := {
		"id":"%d-%08x" % [Time.get_ticks_usec(),rng.randi()], "slot":slot, "q":quality,
		"power":power, "name":C.item_name(owner,slot,quality), "owner":C.HERO_IDS[owner] if slot < 2 else "shared", "zone":int(s.stage)+1
	}
	s.bag.append(item)
	record_progress("drop",{"item":item,"boss":boss},true)
	bag_cells()
	if s.auto:
		auto_equip()
	if quality >= 2 or boss:
		log_entry("%s · %s +%d" % [C.RARITY[quality],item.name,power])
	changed()
