extends SceneTree

const Game = preload("res://scripts/combat.gd")
const Save = preload("res://scripts/save_store.gd")
const Scene = preload("res://scenes/main.tscn")
const AutoProgress = preload("res://scripts/auto_progress.gd")
var checks := 0
var failures := 0
var ui_finished := false
var app

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL · " + message)

func item(id: String, slot: int, owner: String, power: int = 20) -> Dictionary:
	return {"id":id,"slot":slot,"owner":owner,"power":power,"q":2,"name":"Тестовый предмет " + id}

func fixture_roster(game, count: int) -> void:
	game.s.meta.slots = count
	for hero in range(Game.C.HERO_IDS.size()):
		game.s.heroUnlocked[hero] = hero < count

func roll_pack(game, count: int) -> void:
	for _attempt in range(60):
		game.spawn_enemy()
		if game.s.enemies.size() == count:
			return
	expect(false,"seeded pack fixture")

func reach_contact(game) -> void:
	for enemy: Dictionary in game.s.enemies:
		if not enemy.b:
			enemy.species = 0
	for _step in range(20):
		game.advance_positions(.1,game.living_party())

func test_systems() -> void:
	var game := Game.new()
	game.rng.seed = 1504
	expect(game.stats(0).health == 600 and game.capacity() == 28,"initial stats and bag")
	expect(not game.active(1) and not game.active(2),"locked initial roster")
	expect(not game.set_difficulty(true),"hardcore locked")
	game.s.gold = 100000
	expect(game.buy_legacy("slots",0) and game.buy_legacy("slots",0),"buy two party slots")
	expect(game.hero_choices() == 2 and not game.available(1),"legacy ranks grant unspent choices")
	expect(game.recruit_hero(1) and game.recruit_hero(2) and game.active(1) and game.active(2),"chosen recruits can join the front three")
	expect(game.toggle_party(1) and not game.active(1) and game.toggle_party(1),"reserve toggle")
	expect(not game.buy_legacy("bag",1),"locked tier two")
	for _i in range(3):
		expect(game.buy_legacy("bag",0),"bag legacy tier one")
	expect(game.buy_legacy("bag",1) and game.capacity() == 56,"bag legacy tier two")
	game.s.bag = [item("knight",0,"knight"),item("priest",0,"priest"),item("gunner",0,"gunner"),item("ammo",1,"gunner"),item("armor",2,"shared")]
	expect(not game.equip("priest",2),"incompatible gear rejected")
	game.auto_equip()
	expect(game.gear(2)[0].id == "gunner" and game.gear(2)[1].id == "ammo","active gunner gets compatible weapon and ammo")
	expect(game.gear(0)[0].id == "knight" and game.gear(1)[0].id == "priest","all active heroes equip compatible weapons in one pass")
	expect(game.select_hero(1) and game.selected == 1,"selection only changes the viewed hero")
	expect(game.unequip(1,0) and game.gear(1)[0] == null,"unequip to bag")
	game.s.seals = 2
	var gold: int = game.s.gold
	game.sell_bag()
	expect(game.s.bag.is_empty() and game.s.seals == 2 and game.s.gold > gold,"sell inventory and keep seals")
	game.s.gunnerPoints = 11
	expect(not game.buy_talent(2,7),"locked fourth-to-eighth talent prerequisites")
	for _i in range(5):
		expect(game.buy_talent(2,0),"first tier rank")
	expect(not game.buy_talent(2,0),"rank cap")
	for _i in range(5):
		expect(game.buy_talent(2,3),"second tier rank")
	expect(game.buy_talent(2,7) and game.points(1) == 1,"personal pool and third tier")
	game.s.gold = 0
	expect(game.respec(2) and game.points(2) == 11 and game.rank(2,7) == 0 and game.s.gold == 10912,"free reset refunds all points and 75% of recorded costs")
	expect(not game.respec(2) and game.s.gold == 10912,"empty talent trees cannot refund twice")
	game.s.priestHP = 400
	game.s.gunnerHP = 12
	game.spawn_enemy()
	game.s.cycle = 1.0
	reach_contact(game)
	expect(game.can_cast(3),"heal available in combat")
	game.cast_skill(3)
	expect(game.s.castTarget == 2 and game.s.gunnerHP > 12 and game.s.cool[3] == 8,"priest heals gunner")
	game.s.enemy.hp = 1500.0
	var hp: float = game.s.enemy.hp
	game.cast_skill(6)
	expect(game.s.enemy.hp < hp and game.s.gunnerCD[0] == 11,"gunner attack and cooldown")
	game.cast_skill(0)
	expect(game.s.stun >= 2.0 and game.s.cool[0] == 12,"bash stun")
	game.cast_skill(2)
	var knight_hp: float = game.s.hp
	game.enemy_strike()
	expect(game.s.hp == knight_hp,"ward blocks incoming damage")
	var active_time: float = game.s.activeTime
	game.s.paused = true
	game.tick(.25)
	expect(game.s.activeTime == active_time,"pause freezes sim")
	game.s.paused = false
	game.s.farmLock = true
	game.s.kills = Game.route_goal(0,false)
	roll_pack(game,2)
	expect(not game.s.enemy.b,"farm suppresses automatic boss")
	game.s.farmLock = false
	game.s.kills = Game.route_goal(0,false)-1
	roll_pack(game,2)
	expect(not game.s.enemy.b,"the boss waits until the location route is complete")
	var other: Dictionary = game.s.enemies[1]
	game.strike(game.s.enemy.hp)
	expect(game.s.enemy == other and not game.s.enemy.b and game.s.packLeft == 1,"surviving enemy stays active instead of respawning")
	game.strike(game.s.enemy.hp)
	game.spawn_enemy()
	expect(game.s.enemy.b,"automatic boss after finishing the mob route and the remaining pack")
	expect(game.s.enemy.max <= 1700,"normal first boss has reduced health")
	game.strike(game.s.enemy.hp,0,1,true)
	expect(game.s.stage == 1 and game.s.frontier == 1 and game.s.cleared[0],"boss unlocks next area")
	expect(not game.travel_to(3) and game.travel_to(0),"map guards and backtracking")
	game.s.frontier = 9
	expect(game.travel_to(9) and game.s.seals == 2,"travel final area")
	expect(game.can_summon(),"final boss needs only a seal")
	expect(game.summon() and game.s.seals == 1 and not game.summon(),"final boss consumes one seal")
	expect(game.travel_to(8) and game.s.seals == 2,"refund unspawned summon on travel")
	game.travel_to(9)
	game.tick(.25)
	expect(game.s.enemy.b and game.s.enemies.size() == 1 and game.s.kills == 0 and game.s.seals == 1,"first entry spawns the final boss immediately using one seal")
	game.strike(game.s.enemy.hp,0,1,true)
	expect(not game.s.done and game.s.stage == 8 and game.s.hardcoreUnlocked and game.s.cleared[9],"normal final boss sends the party back to stage nine")
	expect(game.set_difficulty(true) and game.s.stage == 0 and not game.s.done,"separate hardcore progress")
	var before: float = game.gold_multiplier()
	expect(before >= 1.5,"hardcore rewards")
	expect(game.set_difficulty(false) and game.s.stage == 8 and game.s.cleared[9] and not game.s.done,"restore normal farm after beating the final boss")
	game.set_difficulty(true)
	game.spawn_enemy()
	game.s.hp = 1
	game.s.priestHP = 0
	game.s.gunnerHP = 0
	game.s.ward = 0
	reach_contact(game)
	game.enemy_strike()
	expect(game.s.enemy == null and game.s.rest == game.REST_TIME and game.s.hp == 0,"defeat starts a separate recovery countdown")
	var store := Save.new()
	store.path = "user://ironbound_check_%d.json" % Time.get_ticks_usec()
	expect(store.write_game(game) == OK,"initial disk save")
	game.debug_action("gold+")
	gold = game.s.gold
	expect(store.write_game(game) == OK,"overwrite with backup")
	var restored := Game.new()
	expect(store.load_game(restored) and restored.s.gold == gold and restored.s.hardcore,"round-trip campaign")
	expect(restored.gear(2)[1].id == "ammo" and restored.selected == 1,"round-trip equipment and selected hero")
	expect(restored.s.difficultyProgress.normal.cleared[9] and not restored.s.difficultyProgress.normal.done,"round-trip completed normal progression with farming enabled")
	expect(restored.s.rest == restored.REST_TIME and restored.s.enemies.is_empty(),"round-trip rest")
	restored.s.paused = true
	restored.tick(1.0)
	expect(restored.s.rest == restored.REST_TIME,"pause stops recovery countdown")
	restored.s.paused = false
	for _step in range(49):
		restored.tick(.1)
	expect(restored.s.rest > 0 and restored.s.enemy == null and restored.s.hp == 0,"recovery cannot start an encounter early")
	restored.tick(.1)
	expect(restored.s.rest == 0 and restored.s.hp == restored.stats(0).health,"recovery fully revives the party")
	restored.tick(restored.RUN_TIME)
	expect(restored.s.enemy != null,"encounters resume after shortened travel")
	var file := FileAccess.open(store.path,FileAccess.WRITE)
	file.store_string("invalid json")
	file.close()
	expect(store.load_game(restored) and restored.s.gold == gold-1000,"fallback from damaged primary")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path+suffix))
	expect(store.install(restored,{"v":1,"gear":[],"bag":[item("legacy",0,"",5)],"level":6,"stage":3,"xp":12}),"legacy save import")
	expect(restored.s.stage == 3 and restored.s.priestPoints == 1 and restored.hero_level(1) == 1 and restored.s.bag[0].owner == "knight" and restored.s.cleared[2],"legacy save defaults for locked hero")
	var elapsed: float = restored.s.activeTime
	store.simulate_offline(restored,32.0)
	expect(restored.s.activeTime == elapsed,"offline advancement excludes active timer")
	var idle := Game.new()
	idle.rng.seed = 15
	for _i in range(14400):
		idle.tick(.25)
	expect(idle.s.total > 5 and idle.s.level > 1 and idle.used() <= idle.capacity(),"one simulated hour from fresh save")
	var campaign := Game.new()
	campaign.rng.seed = 15
	campaign.s.hardcoreUnlocked = true
	campaign.set_difficulty(true)
	for zone in range(9):
		campaign.s.kills = Game.route_goal(zone,true)
		campaign.spawn_enemy()
		expect(campaign.s.enemy.b and campaign.s.stage == zone,"hardcore boss at stage %d" % (zone+1))
		campaign.strike(campaign.s.enemy.hp,0,1,true)
	campaign.s.seals = 1
	campaign.s.kills = Game.route_goal(9,true)
	expect(campaign.summon(),"hardcore final boss accepts seal")
	campaign.spawn_enemy()
	campaign.strike(campaign.s.enemy.hp,0,1,true)
	expect(campaign.s.done and campaign.s.cleared.all(func(cleared): return cleared),"all ten hardcore boss routes")

func test_new_rules() -> void:
	var game := Game.new()
	game.rng.seed = 32
	game.s.level = 12
	game.earn_experience(40)
	expect(game.experience(1) == 0 and game.hero_level(2) == 1,"locked recruits do not gain XP")
	fixture_roster(game,3)
	game.s.partySlots = [0,1,2]
	expect(game.hero_level(1) == 1 and game.stats(1).health == 420,"recruit starts at own level and stats")
	game.earn_experience(40)
	expect(game.experience(1) == 90 and game.experience(0) == 80,"recruit earns boosted XP separately")
	var full_bonus := game.catchup_multiplier(2)
	game.s.gunnerLevel = 11
	expect(game.catchup_multiplier(2) < full_bonus and game.catchup_multiplier(2) > 1,"catch-up bonus tapers")
	game.s.gunnerLevel = 12
	expect(game.catchup_multiplier(2) == 1,"catch-up ends at leader level")
	game.toggle_party(2)
	var gunner_xp := game.experience(2)
	game.earn_experience(120)
	expect(game.hero_level(1) == 2 and game.points(1) == 2 and game.experience(2) == gunner_xp,"personal talent rewards and no reserve XP")
	game.toggle_party(2)
	game.s.stage = 2
	game.s.cycle = 1.0
	game.s.farmLock = true
	roll_pack(game,3)
	reach_contact(game)
	for target: Dictionary in game.s.enemies:
		target.hp = 2000.0
		target.max = 2000.0
	var base: Array = game.s.enemies.map(func(target): return target.hp)
	game.cast_skill(1)
	expect(game.s.enemies[0].hp < base[0] and game.s.enemies[1].hp < base[1] and game.s.enemies[2].hp < base[2],"knight splash hits three live targets")
	base = game.s.enemies.map(func(target): return target.hp)
	game.cast_skill(7)
	expect(game.s.enemies[0].hp < base[0] and game.s.enemies[1].hp < base[1] and game.s.enemies[2].hp == base[2],"gunner burst hits two targets")
	game.cast_skill(0)
	expect(game.s.enemies.all(func(target): return target.stun > 0),"bash stuns the entire pack")
	for target in game.s.enemies:
		target.stun = 0.0
		target.attackIn = .01
	var before: Array = game.s.enemies.map(func(target): return target.moves)
	game.tick(.1)
	expect(game.s.enemies.size() == 3 and game.s.enemies[0].moves > before[0] and game.s.enemies[1].moves > before[1] and game.s.enemies[2].moves > before[2],"three enemies can attack simultaneously")
	game.s.auto = false
	game.s.bag = [item("keep",3,"shared"),item("sell",4,"shared")]
	expect(game.move_bag_item("keep",7) and game.bag_cells()[7].id == "keep","bag move to empty cell")
	expect(game.move_bag_item("sell",7) and game.bag_cells()[1].id == "keep","occupied cells swap")
	expect(not game.move_bag_item("sell",40) and game.sell_bag(["sell"]) == 1 and game.s.bag.size() == 1,"locked slots and selected sale")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	var copy := Game.new()
	expect(Save.new().install(copy,saved) and copy.bag_cells()[1].id == "keep" and copy.hero_level(2) == 12 and copy.s.enemies.size() == 3,"round-trip separate levels, pack and bag position")
	game.s.seals = 2
	var last_cell := game.seal_cell()
	expect(game.move_seals(1) and game.seal_cell() == 1 and game.bag_cells()[last_cell].id == "keep","seal swaps with an inventory item")
	expect(game.move_bag_item("keep",1) and game.seal_cell() == last_cell and game.move_seals(6),"item can swap with seal and seal can move to empty cell")
	expect(not game.move_seals(70),"seal cannot enter a locked cell")
	saved = JSON.parse_string(JSON.stringify(game.s))
	expect(Save.new().install(copy,saved) and copy.seal_cell() == 6 and copy.s.seals == 2,"seal location persists")
	var legacy := {"v":1,"gear":[],"bag":[],"level":9,"xp":14,"meta":{"slots":2},"packLeft":2,"enemy":{"hp":500,"max":1000,"atk":20,"b":false}}
	expect(Save.new().install(copy,legacy) and copy.hero_level(1) == 9 and copy.hero_level(2) == 1 and copy.s.enemies.size() == 2 and is_equal_approx(copy.s.enemy.hp/copy.s.enemy.max,.5),"old saves preserve unlocked hero and active encounter")

func test_cooldowns_and_legacy_tiers() -> void:
	var game := Game.new()
	game.rng.seed = 404
	fixture_roster(game,3)
	game.s.partySlots = [0,1,2]
	game.s.stage = 5
	game.spawn_enemy()
	game.s.cycle = game.ENTRY_TIME
	reach_contact(game)
	game.s.cast = .9
	game.s.gunnerAnim = .9
	game.s.cool.fill(.05)
	game.s.gunnerCD.fill(.05)
	game.tick(.1)
	expect(game.s.cool.all(func(value): return value > 1) and game.s.gunnerCD.all(func(value): return value > 1),"all nine skills fire when ready, independent of animation")
	expect(game.skill_ready_counts.slice(0,9).all(func(value): return value == 1),"skill readiness is tracked even when the skill auto-casts instantly")
	expect(game.s.ward > 0 and game.effects.heal > 0 and game.s.bless > 0 and game.s.hp == game.stats(0).health,"shield, healing and blessing cast at full health")

	game.s.gold = 10000000
	expect(not game.buy_legacy("gold",2) and not game.buy_legacy("gold",3),"upper tiers start locked")
	game.s.meta.gold = 5
	game.s.meta.master.gold = 5
	var base := game.gold_multiplier()
	expect(game.buy_legacy("gold",2) and game.gold_multiplier() > base and not game.buy_legacy("gold",3),"tier III applies bonus and gates tier IV")
	expect(game.buy_legacy("gold",2) and game.buy_legacy("gold",2) and not game.buy_legacy("gold",2),"tier III caps at its max rank")
	expect(game.buy_legacy("gold",3) and game.legacy_rank("gold",3) == 1,"tier IV can be bought once III is maxed")
	var restored := Game.new()
	var serialized: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	expect(Save.new().install(restored,serialized) and restored.legacy_rank("gold",3) == 1 and is_equal_approx(restored.gold_multiplier(),game.gold_multiplier()),"tier III and IV round-trip")

func test_assassin_and_loot() -> void:
	var game := Game.new()
	var store := Save.new()
	var assassin: int = Game.C.ASSASSIN
	game.rng.seed = 420
	var sum_mobs := 0.0
	var sum_bosses := 0.0
	for tier in range(Game.C.RARITY.size()):
		sum_mobs += game.loot_odds(false,tier)
		sum_bosses += game.loot_odds(true,tier)
	expect(is_equal_approx(sum_mobs,.18) and is_equal_approx(sum_bosses,1.0),"exclusive drop odds add up to actual starter item chance")
	expect(is_equal_approx(game.loot_odds(false,3),.18*.012) and is_equal_approx(game.loot_odds(true,3),.08) and game.loot_odds(true,0) == 0,"legendary and boss rarity thresholds are exact")
	for tier in range(Game.C.LEGENDARY+1,Game.C.RARITY.size()):
		for boss in [false,true]:
			expect(is_equal_approx(game.loot_odds(boss,tier)*2,game.loot_odds(boss,tier-1)),"higher-tier loot odds halve for tier %d" % tier)
		var high_item := game.roll_equipment(Game.C.KNIGHT,0,tier,0)
		var restored: Dictionary = store.clean_item(high_item,Game.C.KNIGHT)
		expect(restored.q == tier and game.item_affixes(restored).size() == tier+1,"higher rarity and affixes survive loading")
		expect(game.item_power_scale(0,tier) > game.item_power_scale(0,tier-1),"higher rarity raises item power")
	game.s.cleared[8] = true
	expect(is_equal_approx(game.equipment_drop_chance(false,8),.14/3) and is_equal_approx(game.equipment_drop_chance(true,8),1.0),"repeat boss loot guaranteed while mobs use the stage nine odds")
	var normal_power := game.item_power_bounds(0,0)
	expect(game.item_power_bounds(4,0).x > normal_power.x,"zone controls equipment power")
	game.s.hardcore = true
	expect(game.item_power_bounds(0,0).y > normal_power.y,"hardcore preview uses hardcore item scaling")
	game.s.hardcore = false
	game.s.auto = false
	var daggers := [false,false]
	var mob_rolls := Game.filled(Game.C.RARITY.size(),0)
	var boss_rolls := Game.filled(Game.C.RARITY.size(),0)
	for iteration in range(3000):
		var boss := iteration%2 == 0
		game.loot(boss)
		if game.s.bag.is_empty():
			continue
		var drop: Dictionary = game.s.bag.pop_back()
		if drop.owner == "assassin":
			daggers[drop.slot] = true
		var counts := boss_rolls if boss else mob_rolls
		counts[drop.q] += 1
	expect(daggers == [true,true] and boss_rolls[0] == 0,"actual drop rolls generate both daggers and bosses never drop common items")
	for tier in range(Game.C.RARITY.size()):
		expect(absf(float(mob_rolls[tier])/1500-game.loot_odds(false,tier)) < .023 and absf(float(boss_rolls[tier])/1500-game.loot_odds(true,tier)) < .035,"sampled loot matches displayed odds for tier %d" % tier)
	game.s.gold = 100000
	expect(not game.assign_party(0,assassin) and not game.assign_party(1,0) and not game.assign_party(0,-1),"locked heroes, locked slots and empty squad are rejected")
	for _rank in range(3):
		expect(game.buy_legacy("slots",0),"squad legacy grants choices")
	for hero in [1,2,assassin]:
		expect(game.recruit_hero(hero),"available choice can recruit selected hero")
	expect(game.available(assassin) and not game.active(assassin) and game.party_capacity() == 3 and not game.assign_party(3,assassin),"fourth recruit does not unlock a fourth position")
	expect(game.assign_party(2,assassin) and game.assign_party(0,assassin) and game.s.partySlots == [3,1,0],"assigning a hero already in the squad swaps occupied positions")
	expect(game.assign_party(2,-1) and game.assign_party(2,2) and game.s.partySlots == [3,1,2],"reserve and reassign without a knight")
	game.s.skills[4] = 5
	expect(is_equal_approx(game.drop_chance(),.18),"reserve knight does not contribute fortune to live loot odds")
	game.s.bag = [item("right",0,"assassin"),item("left",1,"assassin")]
	var base_damage: float = game.stats(assassin).damage
	expect(not game.equip("right",0) and game.equip("right",assassin) and game.equip("left",assassin) and game.stats(assassin).damage > base_damage,"two independent dagger slots increase melee damage")
	expect(game.buy_talent(assassin,0) and is_equal_approx(game.stats(assassin).dodge,.14),"personal talent raises passive dodge")
	game.s.stage = 4
	game.s.cycle = 1.0
	roll_pack(game,3)
	reach_contact(game)
	var initial: Array = game.s.enemies.map(func(target): return target.hp)
	expect(not game.can_cast(0) and game.can_cast(9),"reserve hero cannot cast")
	game.cast_skill(9)
	expect(is_equal_approx(game.stats(assassin).dodge,.44) and is_equal_approx(game.cooldown(9),12),"dodge skill raises combat chance and starts cooldown")
	game.s.enemies[2].armor = .95
	game.cast_skill(10)
	expect(game.ignores_hero(assassin) and game.hero_x(assassin) > game.enemy_x(game.s.enemies[2]) and game.cooldown(10) == 20,"shadow step moves behind the pack for a 20 second cooldown")
	expect(is_equal_approx(initial[2]-game.s.enemies[2].hp,game.stats(assassin).damage*2.35) and game.s.enemies[0].hp == initial[0],"shadow entry ignores armor and hits the rear enemy")
	initial = game.s.enemies.map(func(target): return target.hp)
	game.cast_skill(11)
	expect(game.s.enemies[2].hp < initial[2] and game.s.enemies[1].hp < initial[1] and game.s.enemies[0].hp == initial[0],"shadow sweep reverses the two-target order")
	var hidden_hp: float = game.s.assassinHP
	game.s.enemies[2].moves = 2
	game.enemy_strike(game.s.enemies[2])
	expect(game.s.assassinHP == hidden_hp,"enemies cannot damage an assassin in shadow even in range")
	game.s.shadowTime = .05
	game.tick(.1)
	reach_contact(game)
	expect(not game.ignores_hero(assassin) and game.hero_x(assassin) < game.enemy_x(game.s.enemy),"assassin returns to his normal side when shadow expires")
	game.s.enemy.ordinal = 0
	var gunner_hp: float = game.s.gunnerHP
	var knight_hp: float = game.s.hp
	var dodge_count := 0
	var hit_count := 0
	for _attempt in range(100):
		game.s.assassinHP = game.stats(assassin).health
		var full: float = game.s.assassinHP
		game.enemy_strike()
		if game.s.assassinHP < full:
			hit_count += 1
		else:
			dodge_count += 1
	expect(dodge_count > 24 and hit_count > 35 and game.s.hp == knight_hp and game.s.gunnerHP == gunner_hp,"front position takes attacks and dodges some in combat")
	game.s.assassinHP = 0
	game.s.priestHP = 18
	game.s.cool[3] = 0
	game.cast_skill(3)
	expect(game.s.castTarget == 1 and game.s.priestHP > 18 and not game.can_cast(9),"healing targets living allies and defeated heroes cannot cast")
	game.s.enemy.ordinal = 0
	var priest_hp: float = game.s.priestHP
	var other_hp: float = game.s.gunnerHP
	reach_contact(game)
	expect(game.hero_x(1) < game.hero_x(2),"slot II priest keeps a position behind the gunner")
	game.enemy_strike()
	expect((game.s.priestHP < priest_hp or game.s.gunnerHP < other_hp) and game.s.rest == 0,"an ally in reach takes over when the front falls")
	game.s.assassinCD[0] = .05
	game.update_cooldowns(.10)
	expect(game.skill_ready_counts[9] == 1 and game.cooldown(9) == 0,"assassin cooldown emits ready event")
	game.s.gunnerLevel = 12
	game.earn_experience(40)
	expect(game.experience(assassin) > 40 and game.experience(0) == 0,"assassin gains catch-up XP while reserve knight gains none")
	game.select_hero(assassin)
	var restored := Game.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	expect(store.install(restored,saved) and restored.s.partySlots == [3,1,2] and restored.selected == assassin and restored.rank(assassin,0) == 1 and restored.gear(assassin)[1].id == "left","squad order and full assassin progression survive save round-trip")
	expect(store.install(restored,{"meta":{"slots":4},"party":{"priest":false},"level":19}) and restored.s.partySlots == [0,-1,2] and restored.hero_level(assassin) == 1,"old save preserves reserves and starts Assassin at level one")
	expect(store.install(restored,{"meta":{"slots":4},"partySlots":[3,3,7,2]}) and restored.s.partySlots == [3,-1,-1],"save sanitizer enforces unique members and three positions")

func test_attack_ranges() -> void:
	var game := Game.new()
	game.rng.seed = 612
	game.s.stage = 3
	fixture_roster(game,4)
	game.s.partySlots = [2,0,3]
	roll_pack(game,3)
	game.s.cycle = 1.0
	var origin := game.hero_x(3)
	var enemy_start := game.enemy_x(game.s.enemy)
	var hp: float = game.s.enemy.hp
	var knight_hp: float = game.s.hp
	expect(enemy_start > 320 and not game.can_cast(1) and not game.can_cast(10) and not game.can_cast(6),"off-screen enemies cannot be attacked by any role")
	game.cast_skill(10)
	game.enemy_strike()
	expect(game.s.enemy.hp == hp and game.s.hp == knight_hp and game.s.enemy.moves == 0,"neither side can strike from outside range")
	reach_contact(game)
	expect(game.hero_x(3) > origin and game.can_cast(1) and game.can_cast(10),"melee heroes in slots II and III close to attack range")
	expect(absf(game.hero_x(3)-game.hero_x(0)) < 12,"melee heroes can approach the same target without blocking each other")
	expect(game.can_cast(6) and absf(game.hero_x(2)-game.enemy_x(game.s.enemy)) > game.stats(0).range,"gunner stays back at longer range")
	expect(game.s.enemies.all(func(enemy): return game.has_enemy_target(enemy) and game.enemy_x(enemy) < enemy_start),"every mob reaches an ally regardless of its original order")
	var near: float = game.enemy_x(game.s.enemy)
	game.s.enemies[1].x = near+80
	var behind: float = game.s.enemies[1].hp
	game.cast_skill(11)
	expect(game.s.enemy.hp < hp and game.s.enemies[1].hp == behind,"melee splash cannot reach a distant second enemy")
	var restored := Game.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	expect(Save.new().install(restored,saved) and is_equal_approx(restored.hero_x(3),game.hero_x(3)) and is_equal_approx(restored.enemy_x(restored.s.enemy),near),"positions survive saving mid-encounter")
	saved.erase("heroX")
	for enemy: Dictionary in saved.enemies:
		enemy.erase("x")
	expect(Save.new().install(restored,saved) and restored.enemy_x(restored.s.enemy) < enemy_start,"older active encounters recover approach positions")
	var front := Game.new()
	front.rng.seed = 612
	front.s.stage = 3
	roll_pack(front,3)
	front.s.heroX[0] = 100.0
	front.s.enemies[0].x = 156.0
	front.s.enemies[1].x = 126.0
	front.s.enemies[2].x = 170.0
	var closest: Dictionary = front.s.enemies[1]
	var closest_hp: float = closest.hp
	var first_hp: float = front.s.enemies[0].hp
	expect(front.hero_target(0) == closest and front.hero_in_range(0),"nearest enemy is selected by position even when it spawned second")
	front.strike(10,0,1,true,false,0)
	expect(closest.hp < closest_hp and front.s.enemies[0].hp == first_hp,"a single-target attack actually damages the nearest enemy")
	front.advance_positions(.2,front.living_party())
	expect(front.s.enemies.all(func(enemy): return front.enemy_x(enemy)-front.hero_x(0) >= front.FRONT_GAP-.001),"melee heroes and approaching enemies keep space between their centers")

func test_farm_continuity() -> void:
	var game := Game.new()
	fixture_roster(game,3)
	game.s.partySlots = [0,1,2]
	game.spawn_enemy()
	game.s.priestHP = 0.0
	game.s.gunnerHP = 0.0
	game.s.hp = 300.0
	var store := Save.new()
	var raw: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	var restored := Game.new()
	expect(store.install(restored,raw) and restored.s.priestHP > 0 and restored.s.gunnerHP > 0 and restored.s.hp == 300.0,"reload recovers downed allies while preserving living hero HP")
	while game.s.enemy != null:
		game.strike(game.s.enemy.hp,0,1,true)
	expect(game.s.priestHP > 0 and game.s.gunnerHP > 0,"downed allies rejoin after the pack without a full wipe")
	game.s.gunnerHP = 0
	game.s.frontier = 1
	expect(game.travel_to(1) and game.s.gunnerHP > 0,"travel revives a downed active hero")
	game.s.stage = 0
	var prior_xp := game.experience(0)
	game.win_battle(false)
	expect(game.experience(0)-prior_xp == 8,"normal opening kill gives eight XP")
	expect(store.install(restored,{"stage":9,"frontier":9,"done":true}) and restored.s.stage == 8 and restored.s.cleared[9] and restored.s.hardcoreUnlocked and not restored.s.done,"legacy completed normal save moves to a playable stage nine")
	restored.tick(restored.RUN_TIME)
	expect(restored.s.enemy != null,"old completed normal save resumes encounters")
	var normal_max: float = Game.C.encounter_health(0,false,false)
	restored.s.hardcoreUnlocked = true
	restored.set_difficulty(true)
	restored.spawn_enemy()
	expect(restored.s.enemy.max > normal_max*20 and restored.s.enemy.atk > 100 and restored.s.enemy.armor >= .12,"hardcore opening wave resists normal endgame one-shots")
	var old_enemy := {"max":normal_max*1.75,"hp":normal_max*.875,"atk":15.5,"b":false,"armor":0.0}
	var migrated := store.clean_enemy(old_enemy,0,restored.s)
	var again := store.clean_enemy(migrated,0,restored.s)
	expect(migrated.max > normal_max*20 and is_equal_approx(migrated.hp/migrated.max,.5) and migrated.max == again.max and migrated.atk == again.atk,"old hardcore encounter scales once and preserves its remaining HP fraction")
	var old_character := {"gear":[null,null,item("old-armor",2,"shared",1500)],"hp":22800}
	expect(store.install(restored,old_character) and restored.gear(0)[2].power == 1500 and is_equal_approx(restored.s.hp/restored.stats(0).health,.5),"old equipment is retained and current HP is migrated as a percentage")
	var first_bonus: float = restored.effective_item_power(500)-restored.effective_item_power(100)
	var late_bonus: float = restored.effective_item_power(1500)-restored.effective_item_power(1100)
	expect(first_bonus > late_bonus and late_bonus > 0,"stronger equipment keeps improving with diminishing returns")

func test_meter_economy_and_enemies() -> void:
	var leech := Game.new()
	leech.spawn_enemy()
	leech.s.heroX[0] = 100.0
	leech.s.enemy.x = 127.0
	leech.s.enemy.hp = 1.0
	leech.s.hp = 200.0
	leech.strike(500.0,0,1,false,false,0,.125)
	expect(is_equal_approx(leech.s.hp,200.125),"overkill does not inflate knight lifesteal")
	var gate := Game.new()
	gate.s.level = 4
	gate.earn_experience(gate.need_xp())
	expect(gate.hero_level(0) == 5 and gate.points(0) == 3,"level five grants an additional talent point")
	gate.s.stage = 8
	gate.s.frontier = 8
	gate.s.kills = Game.route_goal(8,false)
	gate.spawn_enemy()
	gate.s.wipeMarksNormal[5] = .10
	expect(gate.s.enemy.species == 8 and gate.s.enemies.size() == 1,"Obsidian Marshal belongs to stage nine")
	gate.strike(gate.s.enemy.hp*4.0)
	expect(gate.s.stage == 9 and gate.s.seals == 1 and gate.can_summon(),"first zone nine boss grants the seal for the final boss")
	expect(gate.summon(),"the seal can be used without fighting mobs")
	gate.spawn_enemy()
	expect(gate.s.enemy.species == 9 and gate.s.enemies.size() == 1,"the final stage spawns only the Hollow King")
	var king: Dictionary = gate.s.enemy.duplicate()
	var mixed_save: Dictionary = gate.s.duplicate(true)
	var marshal := king.duplicate()
	marshal.species = 8
	var duplicate := king.duplicate()
	duplicate.ordinal = 2
	mixed_save.enemies = [marshal,king,duplicate]
	var repaired := Game.new()
	expect(Save.new().install(repaired,mixed_save) and repaired.s.enemies.size() == 1 and repaired.s.enemy.species == 9 and repaired.s.enemy.ordinal == 0,"an old mixed final encounter restores only one Hollow King")
	for heavy in [false,true]:
		var damage: Array = []
		for species in [6,9]:
			var boss_test := Game.new()
			fixture_roster(boss_test,3)
			boss_test.s.partySlots = [0,1,2]
			boss_test.s.stage = 9
			boss_test.s.heroX[0] = 100.0
			boss_test.s.heroX[1] = 97.0
			boss_test.s.heroX[2] = 94.0
			var attacker := king.duplicate()
			attacker.species = species
			attacker.atk = 20.0
			attacker.x = 130.0
			attacker.attackIn = 0.0
			attacker.moves = 2 if heavy else 0
			var before: Array = [boss_test.s.hp,boss_test.s.priestHP,boss_test.s.gunnerHP]
			boss_test.enemy_strike(attacker)
			damage.append([before[0]-boss_test.s.hp,before[1]-boss_test.s.priestHP,before[2]-boss_test.s.gunnerHP])
		expect(damage[0][1] > 0 and is_equal_approx(damage[0][0],damage[1][0]) and is_equal_approx(damage[1][1],damage[0][1]*.65) and is_equal_approx(damage[1][2],damage[0][2]*.65),"Hollow King reduces collateral hits by 35 percent and preserves the main hit, charged: %s" % heavy)
	gate.retreat(true)
	expect(gate.s.wipeMarksNormal[5] < 0 and gate.s.wipeMarksNormal[9] == 1.0,"a new defeat removes an old marker on another stage")
	expect(gate.s.seals == 1 and gate.s.stage == 8 and gate.s.farmLock,"final boss defeat refunds the seal and starts recovery farming")
	expect(gate.s.wipeMarksNormal[9] == 1.0 and gate.s.retryZone == 9 and gate.s.retryRemaining == Game.RETRY_DELAY,"defeat stores a route marker and starts a fifteen minute recovery")
	var copy := Game.new()
	expect(Save.new().install(copy,JSON.parse_string(JSON.stringify(gate.s))) and copy.s.farmLock and copy.s.stage == 8 and copy.s.wipeMarksNormal[9] == 1.0,"recovery farming and route marker survive save round-trip")
	copy.s.rest = 0.0
	copy.tick(.10)
	expect(copy.s.stage == 8 and not copy.s.attempt and copy.s.seals == 1 and copy.s.retryRemaining < Game.RETRY_DELAY,"the party farms while the saved recovery countdown runs")
	copy.s.retryRemaining = .05
	copy.spawn_enemy()
	copy.tick(.10)
	expect(copy.s.stage == 8 and copy.s.enemy != null and copy.s.retryZone == 9,"expired recovery waits for the ongoing fight to finish")
	copy.clear_encounter()
	copy.tick(.10)
	expect(copy.s.stage == 9 and not copy.s.farmLock and copy.s.attempt and copy.s.retryZone == -1,"elapsed recovery retries the final boss and consumes a seal")
	copy.clear_encounter()
	copy.s.seals = 0
	copy.tick(2.0)
	expect(copy.s.enemy == null and copy.s.stage == 8 and copy.s.farmLock and copy.loot_odds(false,0,9) == 0.0,"no seal sends the party back to farm stage nine instead of spawning mobs")
	var old_final: Dictionary = gate.s.duplicate(true)
	old_final.stage = 9
	old_final.enemies = [{"hp":10,"max":100,"b":false,"atk":1,"ordinal":0}]
	old_final.kills = 25
	expect(Save.new().install(copy,old_final) and copy.s.enemies.is_empty() and copy.s.kills == 0,"upgrading a save removes old final-stage waves")
	var hard := Game.new()
	hard.s.hardcore = true
	hard.win_battle(false)
	expect(hard.s.gold == 74,"first hardcore mob pays 74 base gold")
	var before_reward: int = hard.s.gold
	hard.s.stage = 8
	hard.win_battle(false)
	expect(hard.s.gold-before_reward == 582,"late hardcore mob gold triples the previous payout")
	hard.s.sealMeter = Game.SEAL_PITY_KILLS-1
	hard.win_battle(false)
	expect(hard.s.seals == 1 and hard.s.sealMeter == 0,"a seal still drops after the longer dry spell")
	var game := Game.new()
	var price := game.talent_price(0,0)
	game.s.gold = price-1
	expect(not game.buy_talent(0,0) and game.points(0) == 1 and game.s.gold == price-1,"unaffordable talents consume no points or gold")
	game.s.gold = price
	expect(game.buy_talent(0,0) and game.s.gold == 0 and game.talent_price(0,0) == price,"talent charges fixed gold for each rank in its tier")
	expect(game.legacy_price("slots",0) == 240 and game.talent_refund(0) == 45,"starter recruitment is affordable and the first talent refunds 45 gold")
	game.track_metric(Game.Meter.DAMAGE,120)
	game.s.hp = 575
	game.credit_heal(0,210,600)
	game.s.ward = 1
	game.take_hit(0,240,false,false)
	var rates := game.meter.rates(59.99)
	expect(is_equal_approx(rates[0],2.0) and is_equal_approx(rates[1],25.0/60) and is_equal_approx(rates[2],240.0*Game.C.ENEMY_DAMAGE_SCALE/60),"meter counts effective healing and blocked damage in a one-minute window")
	expect(rates[Game.Meter.TAKEN] == 0,"shielded damage does not count as incoming HP loss")
	expect(game.meter.rates(60)[0] == 0,"meter drops events after exactly 60 seconds")
	var evasion := Game.new()
	evasion.rng.seed = 44
	var avoided := 0
	for _hit in range(120):
		var before: float = evasion.s.assassinHP
		evasion.take_hit(3,1.0,false,false)
		avoided += int(evasion.s.assassinHP == before)
	expect(avoided > 0 and evasion.meter.dodge_count(0) == avoided and is_equal_approx(evasion.meter.rates(0)[Game.Meter.DODGED],avoided*Game.C.ENEMY_DAMAGE_SCALE/60.0),"actual assassin dodges count both avoided hits and damage")
	expect(evasion.meter.dodge_count(60) == 0,"dodge count expires with avoided damage")
	fixture_roster(game,3)
	game.s.partySlots = [0,1,2]
	game.spawn_enemy()
	game.s.heroX = [105.0,85.0,70.0,-1.0]
	var attacker: Dictionary = game.s.enemy
	attacker.species = 2
	attacker.x = 168.0
	game.s.ward = 0
	var hp: float = game.s.hp
	game.enemy_strike(attacker)
	expect(game.s.hp < hp and game.enemy_range(attacker) > 80,"regional archer can actually strike at ranged distance")
	expect(is_equal_approx(game.meter.rates(game.meter_time)[Game.Meter.TAKEN],(hp-game.s.hp)/60.0),"incoming DPS records actual HP loss from enemy attacks")
	attacker.species = 7
	var gunner_hp: float = game.s.gunnerHP
	hp = game.s.hp
	attacker.x = 130.0
	game.enemy_strike(attacker)
	expect(game.s.gunnerHP == gunner_hp and game.s.hp < hp,"a rear-hunting ordinary enemy attacks the tank first")
	var prior_wound: float = game.s.gunnerHP
	attacker.b = true
	game.enemy_strike(attacker)
	expect(game.s.gunnerHP < prior_wound,"a boss with a rear attack can still target the back line")
	attacker.b = false
	attacker.species = 3
	gunner_hp = game.s.gunnerHP
	attacker.x = 112.0
	hp = game.s.hp
	game.enemy_strike(attacker)
	expect(game.s.hp < hp and game.s.gunnerHP < gunner_hp,"area monster damages nearby extra heroes")
	var names := {}
	for zone in range(10):
		game.s.stage = zone
		game.s.attempt = true
		game.spawn_enemy()
		names[game.enemy_profile(game.s.enemy)[3]] = true
	expect(names.size() == 10,"each zone has its own boss special attack")

func test_team_auto_equip() -> void:
	var game := Game.new()
	fixture_roster(game,4)
	game.s.partySlots = [0,1,2]
	game.selected = 3
	game.gear(0)[3] = item("original",3,"shared",80)
	game.s.bag = [item("better",3,"shared",100),item("spare",3,"shared",10),
		item("knight",0,"knight",80),item("assassin",0,"assassin",900),
		item("top",3,"shared",200)]
	game.auto_equip()
	expect(game.gear(1)[3].id == "top" and game.gear(2)[3].id == "better" and game.gear(0)[3].id == "original","strong shared items go to the weakest compatible active slots")
	expect(game.gear(0)[0].id == "knight" and game.gear(3)[0] == null,"active compatible heroes receive weapons and the selected reserve is skipped")
	game.s.bag.append(item("upgrade",3,"shared",95))
	game.s.bag.append(item("next",3,"shared",180))
	game.auto_equip()
	expect(game.gear(0)[3].id == "next" and game.bag_item_by_id("original").id == "original","replaced equipment returns to the bag")
	game.s.auto = false
	game.assign_party(2,3)
	expect(game.gear(3)[0] == null,"disabled auto-equip does not dress a newly assigned hero")
	game.toggle_auto()
	expect(game.gear(3)[0].id == "assassin" and game.gear(2)[3].id == "better","enabling auto-equip dresses active heroes only")

func test_offline_farming() -> void:
	var game := Game.new()
	var store := Save.new()
	game.s.frontier = 3
	game.s.stage = 1
	game.s.kills = 124
	game.s.seals = 2
	game.s.attempt = true
	game.s.level = 25
	game.restore_party()
	var report := store.simulate_offline(game,3604.0)
	expect(report.zone == 3 and is_equal_approx(report.simulated,901.0),"offline farm uses the latest open area at one quarter of elapsed time")
	expect(game.s.stage == 1 and game.s.frontier == 3 and game.s.kills == 124 and game.s.attempt and game.s.cleared.count(true) == 0,"offline farm preserves the online route and boss queue")
	expect(game.s.activeTime == 0 and report.gold > 0 and report.defeated > 0 and game.s.seals >= 2,"offline rewards count ordinary kills without spending seals or active time")
	expect(report.before_profile == 1 and report.profile == 3 and report.profile_xp == 472,"offline profile experience uses simulated farm duration")
	expect(report.heroes[0].before == 25 and report.heroes[0].goal > 0,"offline report compares hero progress against the save")
	game.s.frontier = 9
	var last_report := store.simulate_offline(game,20.0)
	expect(last_report.zone == 8 and game.s.frontier == 9,"offline farming skips the boss-only final stage")
	game.s.paused = true
	expect(store.simulate_offline(game,7200).is_empty(),"explicitly paused parties do not farm offline")

func test_playtest_features() -> void:
	var game := Game.new()
	game.s.auto = false
	var store := Save.new()
	var test_root := "user://ironbound_feature_%d" % Time.get_ticks_usec()
	var export_path := test_root+".json"
	var log_path := test_root+".jsonl"
	game.playtest.start(log_path)
	game.s.activeTime = 27.1
	game.s.time = 29.8
	game.s.gold = 987
	game.s.stage = 9
	game.s.frontier = 9
	game.s.seals = 2
	game.s.farmLock = true
	game.s.kills = Game.route_goal(9,false)
	game.tick(.1)
	expect(game.s.enemy != null and game.s.enemy.b and game.s.seals == 1,"final farm spends exactly one seal starting a boss")
	game.strike(game.s.enemy.hp,0,1,true)
	game.tick(.1)
	expect(game.s.enemy != null and game.s.enemy.b and game.s.seals == 0,"final farm automatically starts a second boss")
	game.strike(game.s.enemy.hp,0,1,true)
	expect(game.s.stage == 8 and game.s.farmLock and not game.s.done,"last seal sends the party to farm world location nine")
	var prior_gold: int = game.s.gold
	game.spawn_enemy()
	var attacker: Dictionary = game.s.enemy
	game.take_hit(0,20000000,false,false,attacker)
	game.retreat(false)
	expect(game.s.gold == prior_gold,"defeats no longer take gold")
	game.loot(true,1.0)
	expect(game.s.bag.size() > 0 and game.s.bag.back().zone == game.s.stage+1,"dropped equipment records the numbered source zone")
	expect(game.playtest.flush() == OK,"separate playtest file flushes")
	var rows: Array = []
	for line in FileAccess.get_file_as_string(log_path).split("\n",false):
		rows.append(JSON.parse_string(line))
	var death: Array = rows.filter(func(row): return row.event == "hero_died")
	var clears: Array = rows.filter(func(row): return row.event == "boss_defeated")
	expect(death.size() == 1 and death[0].data.cause == game.C.MOBS[attacker.species] and death[0].game_seconds >= 29 and death[0].party[0].talents.size() == Game.C.TALENT_COUNT and clears.size() == 2,"journal records killer, global clock, party build and boss victories")
	game.s.meta.bag = 3
	game.s.meta.master.bag = 3
	expect(game.capacity() == 70 and game.bag_tabs() == 1,"original bag progression fills the first tab before opening another")
	game.s.meta.tier3.bag = 1
	expect(game.capacity() == 91 and game.bag_tabs() == 2,"first higher bag rank opens a partially available second tab")
	var found: Dictionary = game.s.bag.back()
	expect(game.move_bag_item(found.id,76),"inventory supports global positions on tab two")
	game.s.meta.tier3.bag = 3
	game.s.meta.tier4.bag = 3
	expect(game.capacity() == 210 and game.bag_tabs() == 3,"all upgrades yield three 70-cell tabs")
	var stamp: int = game.s.stamp
	expect(store.export_game(game,export_path) == OK and game.s.stamp == stamp,"export writes a detached snapshot without touching the live save clock")
	var copy := Game.new()
	expect(store.install(copy,store.read_file(export_path)) and copy.bag_cells()[76].id == found.id and copy.bag_cells()[76].zone == found.zone,"export and import preserve item location and origin")
	expect(store.export_game(game,store.path) == ERR_INVALID_PARAMETER,"export cannot overwrite the live save file")
	var test_sale := copy.sale_price(copy.bag_cells()[76])
	var before_sale: int = copy.s.gold
	expect(copy.sell_bag([found.id]) == 1 and copy.s.gold-before_sale == test_sale,"sale uses the exact price shown in the tooltip")
	var original_session: String = game.playtest.session
	game.spawn_enemy()
	game.record_progress("old_pending")
	var gold_before_reset: int = game.s.gold
	game.playtest.path = test_root+"/unavailable.jsonl"
	expect(game.reset_progress() != OK and game.s.gold == gold_before_reset and not game.playtest.pending.is_empty(),"a journal error preserves progress and queued entries")
	game.playtest.path = log_path
	expect(game.reset_progress() == OK,"progress and journal reset together")
	game.flush_fight_reports()
	expect(game.playtest.flush() == OK,"new journal has no stale reports to flush")
	var new_rows := FileAccess.get_file_as_string(log_path).split("\n",false)
	var first: Dictionary = JSON.parse_string(new_rows[0]) if not new_rows.is_empty() else {}
	expect(new_rows.size() == 1 and first.get("event") == "session_started" and first.get("data",{}).get("reason") == "progress_reset" and first.get("session") != original_session and first.get("game_seconds",-1) == 0,"fresh journal contains only the new zero-time session")
	expect(game.s.gold == 0 and game.s.bag.is_empty() and game.s.stage == 0 and game.fight_reports.fight.is_empty() and game.fight_reports.batch.is_empty(),"reset clears progress and old combat summaries")
	for filename in [export_path,log_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(filename))

func test_compact_fight_reports() -> void:
	var game := Game.new()
	var path := "user://ironbound_compact_fights_%d.jsonl" % Time.get_ticks_usec()
	game.playtest.start(path)
	fixture_roster(game,4)
	game.s.partySlots = [0,1,3]
	game.s.farmLock = true
	game.s.auto = false
	game.rng.seed = 13
	for _fight in range(120):
		game.s.level = 1
		game.s.priestLevel = 1
		game.s.assassinLevel = 1
		game.s.xp = 0
		game.s.priestXP = 0
		game.s.assassinXP = 0
		game.s.time += 2
		game.restore_party()
		game.spawn_enemy()
		game.s.heroX[0] = 110
		for opponent: Dictionary in game.s.enemies:
			opponent.x = 130
		game.s.ward = 1
		game.take_hit(0,100,false,false)
		game.s.ward = 0
		game.take_hit(0,100,true,false)
		game.credit_heal(0,20,game.stats(0).health,1)
		game.s.dodgeBuff = 2.0
		for _retry in range(5):
			game.take_hit(3,10,false,false)
		game.strike(1_000_000,1_000_000,3,true,false,0)
	var expected_gold: int = game.s.gold
	game.s.stage = 9
	game.s.attempt = true
	game.spawn_enemy()
	var boss: Dictionary = game.s.enemy
	game.set_debug_multiplier(0,2.5)
	game.strike(boss.hp,0,1,true)
	game.flush_fight_reports()
	expect(game.playtest.flush() == OK,"compact combat report flushes to disk")
	var rows: Array = []
	for line in FileAccess.get_file_as_string(path).split("\n",false):
		rows.append(JSON.parse_string(line))
	var batches: Array = rows.filter(func(row): return row.event == "fight_batch")
	var detailed: Array = rows.filter(func(row): return row.event == "fight_summary")
	expect(batches.size() == 3 and detailed.size() == 1,"120 ordinary fights compress into three batches and boss retains its individual summary")
	var count := 0
	var rewards := 0
	for batch in batches:
		count += int(batch.data.fight_count)
		rewards += int(batch.data.battle_gold)
	expect(count == 120 and rewards == expected_gold,"batches preserve the gold actually received from all 120 normal fights")
	expect(batches[0].debug_modifiers.incoming == 1.0 and batches[0].data.battle_xp > 0,"farm report records default multipliers and earned XP")
	var summary: Dictionary = batches[0].data
	expect(summary.heroes.knight.damage_dealt > 0 and summary.heroes.knight.damage_taken > 0 and summary.heroes.knight.min_hp < 600 and summary.heroes.knight.armor_absorbed > 0,"hero summary records outgoing damage, health loss, low point and armor")
	expect(summary.heroes.knight.shield_absorbed == 5000*Game.C.ENEMY_DAMAGE_SCALE and summary.heroes.priest.healing_done == 1000 and summary.heroes.knight.healing_received == 1000 and summary.heroes.assassin.dodges > 0,"hero summary separates shields, healing source and target, and dodge count")
	expect(summary.enemies["0"].max_hp.min < summary.enemies["0"].max_hp.max and summary.enemies["0"].armor.has("mean") and summary.enemies["0"].attack.min > 0,"ordinary enemy ranges include real rolled HP, armor and attack")
	expect(detailed[0].debug_modifiers.incoming == 1.0 and detailed[0].data.debug_modifiers_end.incoming == 2.5,"changing debug during a battle preserves both settings")
	expect(detailed[0].schema == 3 and detailed[0].data.enemies[0].max_hp == boss.max and detailed[0].data.enemies[0].attack == boss.atk*Game.C.ENEMY_DAMAGE_SCALE and detailed[0].data.enemies[0].armor == boss.armor,"boss record retains exact starting stats")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func find_button(id: String) -> Button:
	return app.find_child(id,true,false) as Button

func click(id: String) -> void:
	await process_frame
	var control := app.find_child(id,true,false) as Control
	var parent: Node = control
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent != null and parent.name in ["HeroRoster","PartyPickerRoster","TalentScroll"]:
		parent.ensure_control_visible(control)
		await process_frame
		await process_frame
	await click_button(control)

func click_button(button: Control, viewport: Viewport = null, mouse_button := MOUSE_BUTTON_LEFT) -> void:
	if not is_instance_valid(button):
		expect(false,"control missing")
		return
	var point := button.get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = mouse_button
		event.pressed = pressed
		event.position = point
		event.global_position = point
		(viewport if viewport != null else root).push_input(event,true)
	await process_frame

func wheel_on(control: Control, direction: MouseButton, times: int) -> void:
	var point := control.get_global_rect().get_center()
	for _i in range(times):
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = direction
			event.position = point
			event.global_position = point
			event.factor = 1.0
			event.pressed = pressed
			root.push_input(event,true)
		await process_frame

func drag_cell(from_id: String, to_id: String) -> void:
	var from := app.find_child(from_id,true,false) as Control
	var to := app.find_child(to_id,true,false) as Control
	if from == null or to == null:
		expect(false,"drag controls exist")
		return
	var start := from.get_global_rect().get_center()
	var finish := to.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = start
	hover.global_position = start
	root.push_input(hover,true)
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	press.global_position = start
	root.push_input(press,true)
	var previous := start
	for index in range(1,7):
		var point := start.lerp(finish,index/6.0)
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.relative = point-previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		await process_frame
		previous = point
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = finish
	release.global_position = finish
	root.push_input(release,true)
	await process_frame
	await process_frame

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var output := OS.get_environment("IRONBOUND_TEST_CAPTURES")
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	expect(image != null and image.save_png(output.path_join(filename)) == OK,"capture " + filename)

func test_stride_after_kill(battle_script: Script) -> void:
	var combat := Game.new()
	combat.rng.seed = 612
	combat.s.stage = 3
	fixture_roster(combat,4)
	combat.s.partySlots = [0,2,3]
	combat.restore_party()
	roll_pack(combat,2)
	combat.s.heroX = [108.0,-1.0,45.0,110.0]
	combat.s.enemies[0].x = 136.0
	combat.s.enemies[0].hp = 1.0
	combat.s.enemies[1].x = 295.0
	combat.s.enemies[1].stun = 2.0
	var battle = battle_script.new()
	battle.game = combat
	battle.update_positions(1.0/60)
	combat.strike(2,0,1,true,false,3)
	expect(combat.s.enemies.size() == 1 and combat.enemy_x(combat.s.enemy) == 295.0,"after a kill the next member of the same pack is farther away")
	var frames := [{},{}]
	var continuous := true
	var weapons = battle.WeaponAnimations
	for _tick in range(5):
		combat.advance_positions(combat.STEP,combat.living_party())
		for _frame in range(6):
			var last: float = battle.hero_x(3)
			battle.update_positions(1.0/60)
			continuous = continuous and battle.hero_motion[2] and battle.hero_motion[3] and battle.hero_x(3) > last
			frames[0][weapons.gunner(battle.step_clock[2],battle.hero_motion[2],.32,0,0,-1,-1,false,true)] = true
			frames[1][weapons.assassin(battle.step_clock[3],battle.hero_motion[3],.22,-1,.50,0,-1,-1,false,true)] = true
	expect(continuous,"both weapon heroes keep running between consecutive combat position samples")
	expect(frames[0].keys().all(func(frame): return frame in [0,1,2,3]) and frames[0].size() == 4,"gunner uses all four steps even while a previous shot is recovering")
	expect(frames[1].keys().all(func(frame): return frame in [0,1,2,3]) and frames[1].size() == 4,"assassin uses all four steps while strike and dodge effects are still active")
	expect(weapons.gunner(0,true,.54,-1,0,-1,-1) == 7 and weapons.assassin(0,true,.22,2,0,0,-1,-1) == 6,"march and stationary attack priorities are preserved")
	battle.free()

func test_damage_migration() -> void:
	var game := Game.new()
	var old := Game.fresh()
	old.erase("damageRules")
	old.debugModifiers = [3.0,2.0,4.0]
	var store := Save.new()
	expect(store.install(game,old) and game.s.debugModifiers == [1.0,2.0,1.0],"previous saves reset incoming damage and gold while preserving loot")
	game.set_debug_multiplier(0,2.0)
	game.set_debug_multiplier(2,4.0)
	expect(store.install(game,game.s.duplicate(true)) and game.s.debugModifiers == [2.0,2.0,4.0],"current saves retain deliberately changed damage modifier")
	game.s.ward = 1.0
	game.take_hit(0,10.0,false,false)
	expect(is_equal_approx(game.meter.rates(0)[Game.Meter.ABSORBED],1.5),"incoming damage uses the new base multiplier before debug and defenses")
	var foe := {"hp":100.0,"armor":0.0}
	game.hit_target(foe,10.0,false,false,-1,0.0)
	expect(is_equal_approx(foe.hp,90.0),"outgoing damage does not inherit the enemy multiplier")

func test_ui() -> void:
	app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	var game = app.game
	expect(app.pages.page == 0 and find_button("Gear0") != null,"main scene launches")
	expect(find_button("Tab1").disabled and find_button("Tab4").disabled,"new profiles start with key systems gated")
	var tooltip_panel: StyleBox = app.theme.get_stylebox("panel","TooltipPanel")
	expect(find_button("Tab4").tooltip_text.contains("\n") and tooltip_panel.get_content_margin(SIDE_LEFT) >= 20,"locked tabs use a two-line hint with wider tooltip padding")
	game.s.profileXp = 100
	app.paint()
	expect(not find_button("Tab1").disabled and find_button("Tab4").disabled,"profile level two unlocks talents")
	app.show_profile_unlocks()
	expect(app.find_child("ProfileUnlocks",true,false) != null,"profile levels show the unlock explanation")
	await process_frame
	await capture("61-profile-guide.png")
	await click("ProfileUnlockContinue")
	expect(game.s.profileTutorialSeen == 2,"acknowledged milestones are recorded")
	expect(find_button("AutoProgress").size == find_button("PinWindow").size,"robot control matches the other battle controls")
	await click("AutoProgress")
	expect(find_button("StartAutoProgress") != null and not app.auto_progress.enabled,"robot requires explicit confirmation")
	await capture("64-auto-progress-confirmation.png")
	await click("CancelAutoProgress")
	expect(not app.auto_progress.enabled,"cancel keeps the robot off")
	await click("AutoProgress")
	await click("StartAutoProgress")
	expect(app.auto_progress.enabled and find_button("AutoProgress").button_pressed,"confirmed robot shows active state")
	game.s.profileXp = 300
	app.show_profile_unlocks()
	await create_timer(5.2).timeout
	expect(app.find_child("ProfileUnlocks",true,false) == null and game.s.profileTutorialSeen == 3,"robot dismisses a passive profile guide after five seconds")
	game.s.profileTutorialSeen = 2
	await click("AutoProgress")
	var party_lock := app.find_child("AutoProgressPartyLock",true,false) as CheckBox
	expect(party_lock != null and not party_lock.button_pressed,"party lock is available and defaults off")
	party_lock.button_pressed = true
	expect(app.auto_progress.party_locked,"party lock checkbox updates bot state")
	party_lock.button_pressed = false
	expect(not app.auto_progress.party_locked,"party lock can be disabled")
	var robot_mode := app.find_child("AutoProgressMode",true,false) as OptionButton
	expect(robot_mode.item_count == 2,"robot offers only campaign and gold farm")
	robot_mode.select(AutoProgress.MODE_GOLD)
	robot_mode.item_selected.emit(AutoProgress.MODE_GOLD)
	expect(app.auto_progress.mode == AutoProgress.MODE_GOLD,"robot mode can change while enabled")
	await click("StopAutoProgress")
	expect(not app.auto_progress.enabled and not find_button("AutoProgress").button_pressed,"robot can return control to the player")
	game.s.profileXp = 0
	game.s.profileUnlockFloor = 12
	app.paint()
	app.show_offline_summary({"elapsed":7200.0,"covered":7200.0,"simulated":1800.0,"zone":3,"difficulty":"Обычная",
		"gold":4200,"profile":9,"before_profile":8,"profile_xp":260,"defeated":260,"items":19,"seals":2,
		"heroes":[{"hero":0,"before":4,"level":6,"before_progress":.2,"progress":.6,"xp":110,"goal":183},
			{"hero":1,"before":4,"level":5,"before_progress":.1,"progress":.5,"xp":91,"goal":182},
			{"hero":2,"before":3,"level":5,"before_progress":.9,"progress":.3,"xp":73,"goal":240}],
		"drops":[{"owner":"knight","name":"Меч стража","slot":0,"q":3,"power":330,"zone":4},
			{"owner":"shared","name":"Перстень дозора","slot":6,"q":2,"power":145,"zone":4}]})
	await process_frame
	expect(app.find_child("OfflineSummary",true,false) != null,"offline rewards appear in a dedicated overlay")
	await create_timer(1.5).timeout
	await capture("60-offline-rewards.png")
	await click("OfflineContinue")
	expect(app.find_child("OfflineSummary",true,false) == null,"offline rewards can be dismissed")
	var version := app.arena.find_child("GameVersion",true,false) as Label
	expect(version != null and version.text == "v"+str(ProjectSettings.get_setting("application/config/version")) and version.position.x < app.gold_icon.position.x,"build version is shown before the right-aligned currency")
	var animation = app.battle.KnightAnimation
	var boss_bar: Rect2 = app.battle.enemy_health_bar_area({"b":true,"ordinal":0,"species":9},330.0)
	var mob_bar: Rect2 = app.battle.enemy_health_bar_area({"b":false,"ordinal":3,"species":2},318.0)
	expect(boss_bar.has_area() and mob_bar.has_area() and boss_bar.end.x <= 317.0 and mob_bar.end.x <= 317.0 and mob_bar.position.y > boss_bar.position.y,"right-edge bosses and mobs keep their full HP bars inside the battlefield")
	var variants := {}
	var stable_art := true
	for index in range(24):
		var saved_item := {"id":"equipment-variant-%d" % index}
		var art: Texture2D = app.gear_icon(0,2,saved_item)
		variants[art] = true
		stable_art = stable_art and art == app.gear_icon(0,2,saved_item.duplicate())
	expect(stable_art,"an item keeps its appearance after reloading")
	expect(variants.size() == 3,"shared equipment has three stable appearances")
	var all_equipment_valid := true
	for hero in range(Game.C.HERO_IDS.size()):
		var unique := {}
		for slot in range(Game.C.EQUIPMENT_SLOTS):
			var gear: Texture2D = app.gear_icon(hero,slot)
			all_equipment_valid = all_equipment_valid and gear != null and not unique.has(gear)
			unique[gear] = true
		for slot in range(Game.C.WEAPON_SLOTS,Game.C.EQUIPMENT_SLOTS):
			var shared: AtlasTexture = app.gear_icon(hero,slot)
			all_equipment_valid = all_equipment_valid and shared.region.position == Vector2(slot*72,0)
	expect(all_equipment_valid,"all ten heroes use distinct item art for every supported slot")
	var kael_wand: AtlasTexture = app.gear_icon(Game.C.RUNEMAGE,0)
	expect(kael_wand.atlas == app.icon("class_equipment_icons") and kael_wand.region.position == Vector2(576,0)
		and app.gear_icon(Game.C.ARCHER,0) == app.icon("archer_bow"),"Kael uses the wand cell and the archer retains her bow")
	var ground: Image = app.battle.texture("ground_strips").get_image()
	var ground_seams := true
	for strip in range(5):
		var width := 768 if strip == 0 else 1280
		var height := 96 if strip == 0 else 68
		var top := 0 if strip == 0 else 96+(strip-1)*68
		for y in range(top,top+height):
			ground_seams = ground_seams and ground.get_pixel(0,y).is_equal_approx(ground.get_pixel(width-1,y))
			ground_seams = ground_seams and ground.get_pixel(width/2,y).is_equal_approx(ground.get_pixel(width/2-1,y))
	expect(ground_seams,"all five terrain strips match at both scrolling seams")
	var skill_tooltip: Control = app.find_child("Skill0",true,false)._make_custom_tooltip("")
	expect(skill_tooltip is MarginContainer,"skill tooltip relies on one frame drawn by the popup")
	skill_tooltip.free()
	var atlas: Texture2D = app.battle.texture("knight_atlas")
	expect(atlas != null and Rect2(Vector2.ZERO,atlas.get_size()).encloses(animation.atlas_region(15,atlas.get_size())),"knight atlas includes the final pose")
	expect(animation.frame(0,true,0,0,0,0,-1,-1) != animation.frame(.12,true,0,0,0,0,-1,-1),"running advances distinct foot poses")
	var motion_atlas: Texture2D = app.battle.texture("knight_motion")
	expect(motion_atlas != null and Rect2(Vector2.ZERO,motion_atlas.get_size()).encloses(animation.motion_region(7,motion_atlas.get_size())),"knight motion atlas includes eight additional poses")
	expect(animation.frame(0,false,.46,0,0,0,-1,-1) == 17 and animation.frame(0,false,.24,0,0,0,-1,-1) == 6,"sword timeline has added windup while preserving the contact pose")
	expect(animation.frame(0,false,.19,0,0,0,-1,-1,animation.BASH) == 10 and animation.frame(0,false,.46,0,0,0,-1,-1,animation.LUNGE) == 16,"bash and lunge use their own key poses")
	expect(animation.frame(0,false,0,0,1,.13,-1,-1) == 11 and animation.frame(0,false,0,0,0,0,.4,-1) == 15 and animation.frame(0,false,0,0,0,0,-1,.27) == 8,"shield, collapse and rise select their own frames")
	var performance := Game.new()
	fixture_roster(performance,3)
	performance.s.partySlots = [0,1,2]
	performance.spawn_enemy()
	performance.s.paused = true
	var foe: Dictionary = performance.s.enemy
	foe.x = 210.0
	performance.s.heroX[Game.C.GUNNER] = 106.0
	var battle = app.battle
	battle.game = performance
	await process_frame
	battle.moments.clear()
	battle.enemy_health.fill(-1.0)
	var before: float = foe.hp/foe.max
	performance.hit_target(foe,foe.hp*.40,false,false,Game.C.GUNNER,0)
	battle.advance_moments(0.0)
	battle.update_health_tracks(.1)
	var moment: Dictionary = battle.moments.back()
	expect(moment.delay > 0.0 and moment.origin.x < moment.contact.x and is_equal_approx(battle.enemy_health[foe.ordinal],before),"visible HP holds while a ranged attack travels to its actual target")
	battle.advance_moments(moment.delay)
	battle.update_health_tracks(.1)
	expect(battle.enemy_health[foe.ordinal] < before,"visible impact releases the held HP change")
	performance.s.heroX[0] = 170.0
	battle.painted_heroes.fill(-1.0)
	battle.update_positions(.1)
	performance.animate_knight_attack(animation.LUNGE)
	performance.effects.swing = .24
	battle.queue_redraw()
	await capture("combat-performance-knight.png")
	performance.s.enemies = [foe]
	performance.hit_target(foe,foe.max*4.0,false,false,Game.C.GUNNER,0)
	performance.finish_hits([foe])
	battle.advance_moments(0.0)
	expect(not battle.is_marching(),"the visual party does not move on before the last projectile lands")
	battle.moments.clear()
	battle.game = game
	var priest = app.battle.PriestAnimation
	var priest_atlas: Texture2D = app.battle.texture("priest_atlas")
	expect(priest_atlas != null and Rect2(Vector2.ZERO,priest_atlas.get_size()).encloses(priest.atlas_region(15,priest_atlas.get_size())),"priestess atlas includes the final pose")
	expect(priest.frame(0,true,0,0,0,-1,-1) != priest.frame(.24,true,0,0,0,-1,-1),"priestess flight changes poses")
	expect(priest.frame(0,false,.24,6,0,-1,-1) == 6 and priest.frame(0,false,.41,3,0,-1,-1) == 11,"offensive cast and heal select separate action poses")
	expect(priest.frame(0,false,0,0,.20,-1,-1) == 12 and priest.frame(0,false,0,0,0,.4,-1) == 15 and priest.frame(0,false,0,0,0,-1,.07) == 14,"priestess hit, defeat and recovery have their own poses")
	var weapons = app.battle.WeaponAnimations
	for file in ["gunner_atlas","assassin_atlas"]:
		var sheet: Texture2D = app.battle.texture(file)
		expect(sheet != null and Rect2(Vector2.ZERO,sheet.get_size()).encloses(weapons.atlas_region(15,sheet.get_size())),file+" includes all pose cells")
	expect(weapons.gunner(0,true,0,0,0,-1,-1) != weapons.gunner(.12,true,0,0,0,-1,-1),"gunner alternates running steps")
	expect(weapons.gunner(0,false,.54,-1,0,-1,-1) == 7 and weapons.gunner(0,false,.54,2,0,-1,-1) == 11 and weapons.gunner(0,false,.32,0,0,-1,-1) == 8,"gunner uses distinct recoil, heavy shot and reload poses")
	expect(weapons.assassin(0,false,.22,-1,0,0,-1,-1) == 5 and weapons.assassin(0,false,.22,2,0,0,-1,-1) == 6 and weapons.assassin(0,false,.38,1,0,0,-1,-1) == 11,"assassin has separate thrust, sweep and shadow poses")
	expect(weapons.assassin(0,false,0,0,.56,0,-1,-1) == 10 and weapons.gunner(0,false,0,0,0,.4,-1) == 15 and weapons.gunner(0,false,0,0,0,-1,.07) == 14,"weapon heroes have evade and fall/recovery states")
	expect(weapons.gunner(0,false,0,0,0,-1,-1,true) == 4 and weapons.assassin(0,false,0,-1,0,0,-1,-1,true) == 7,"both weapon heroes finish a step before switching to idle")
	fixture_roster(game,4)
	game.s.partySlots = [0,2,3]
	game.restore_party()
	game.spawn_enemy()
	game.s.enemy.x = 183.0
	game.s.heroX = [140.0,-1.0,66.0,156.0]
	app.battle.painted_heroes[3] = 146.0
	game.effects.assassin_strike = .26
	app.battle.update_positions(1.0/60)
	expect(app.battle.painted_heroes[3] > 146.0 and app.battle.painted_heroes[3] < 150.0,"assassin finishing an approach while striking does not snap into position")
	for hero in [2,3]:
		var position: float = app.battle.update_weapon_position(hero,50.0,62.0,false,.10)
		position = app.battle.update_weapon_position(hero,position,62.0,false,.04)
		var planted: bool = not app.battle.hero_motion[hero] and app.battle.step_settle[hero] > 0
		position = app.battle.update_weapon_position(hero,position,65.0,false,.016)
		expect(planted and not app.battle.hero_motion[hero],"small changes in target position do not restart a settled step")
		app.battle.update_weapon_position(hero,position,71.0,false,.016)
		expect(app.battle.hero_motion[hero] and app.battle.step_clock[hero] < .03,"a real approach starts a fresh stride")
	game.clear_encounter()
	test_stride_after_kill(app.battle.get_script())
	fixture_roster(game,2)
	game.s.partySlots = [0,1,-1]
	game.restore_party()
	game.spawn_enemy()
	app.battle.painted_heroes[1] = 67.0
	game.s.heroX[1] = 123.0
	app.battle.update_positions(.25)
	var halfway: float = app.battle.painted_heroes[1]
	var hover: float = app.battle.priest_height
	game.s.cast = .43
	app.battle.update_positions(.25)
	expect(halfway > 67 and halfway < 123 and app.battle.painted_heroes[1] > halfway and app.battle.painted_heroes[1] < 123,"priestess glides toward attack range with an enemy present")
	expect(hover == app.battle.PRIEST_HOVER and app.battle.priest_height == hover,"switching from gliding to a cast preserves levitation height")
	game.s.cast = 0.0
	game.clear_encounter()
	fixture_roster(game,1)
	game.s.partySlots = [0,-1,-1]
	if DisplayServer.get_name() != "headless":
		game.spawn_enemy()
		game.s.enemy.x = game.hero_x(0)+26
		game.knight_attack_kind = animation.SWORD
		game.effects.swing = .23
		await capture("knight-swing.png")
		game.effects.swing = 0
		game.s.ward = 1.24
		await capture("knight-guard.png")
		game.clear_encounter()
		game.s.ward = 0
		fixture_roster(game,2)
		game.s.partySlots = [0,1,-1]
		game.restore_party()
		game.spawn_enemy()
		game.s.enemy.x = 280.0
		game.s.heroX[1] = 115.0
		app.battle.update_positions(.25)
		await capture("priest-flight.png")
		game.s.cast = .43
		game.s.castKind = 3
		game.effects.heal = .52
		game.heal_fx_target = 1
		await capture("priest-heal.png")
		game.s.cast = 0.0
		game.effects.heal = 0.0
		game.clear_encounter()
		fixture_roster(game,4)
		game.s.partySlots = [0,2,3]
		game.restore_party()
		game.spawn_enemy()
		game.s.paused = true
		game.s.enemy.x = 222.0
		game.s.heroX = [193.0,-1.0,92.0,195.0]
		app.battle.painted_heroes[2] = 81.0
		app.battle.painted_heroes[3] = 184.0
		app.battle.update_positions(.04)
		await capture("weapon-approach.png")
		app.battle.update_positions(.08)
		app.battle.update_positions(.016)
		await capture("weapon-settle.png")
		app.battle.update_positions(1.0)
		game.s.gunnerAnim = .54
		game.s.gunnerKind = 2
		game.effects.assassin_strike = .26
		game.assassin_move = 2
		await capture("gunner-and-assassin.png")
		game.s.paused = false
		game.clear_encounter()
		fixture_roster(game,1)
		game.s.partySlots = [0,-1,-1]
	game.track_metric(Game.Meter.DAMAGE,180)
	await click("BattleMeter")
	expect(app.meter_panel.visible and app.meter_values[0].text == "3,0" and app.meter_fills[0].size.x > 0,"meter icon opens a flowing minute summary")
	game.track_metric(Game.Meter.HEALING,120)
	game.track_metric(Game.Meter.TAKEN,540)
	game.track_metric(Game.Meter.DODGED,15)
	app.update_meter()
	var healing_fill: float = app.meter_fills[Game.Meter.HEALING].size.x
	game.track_metric(Game.Meter.DAMAGE,17820)
	app.update_meter()
	expect(app.meter_values[0].text == "300,0" and app.meter_fills[0].size.x < 83 and healing_fill > 0 and is_equal_approx(app.meter_fills[Game.Meter.HEALING].size.x,healing_fill),"outgoing damage leaves headroom and does not flatten the defensive bars")
	expect(app.meter_values[Game.Meter.DODGED].text == "0,25" and app.meter_fills[Game.Meter.DODGED].size.x >= 2 and app.meter_fills[Game.Meter.ABSORBED].size.x == 0,"meter distinguishes small defensive contributions from zero")
	await capture("28-meter.png")
	await click("BattleMeter")
	expect(not app.meter_panel.visible,"meter toggles closed")
	await click("PinWindow")
	expect(app.pinned and (DisplayServer.get_name() == "headless" or root.always_on_top),"pin makes the window topmost")
	await click("PinWindow")
	expect(not app.pinned and (DisplayServer.get_name() == "headless" or not root.always_on_top),"unpin restores normal window layering")
	var full_window: Vector2i = app.frame_size
	for index in range(6):
		await click("Tab%d" % index)
		var expected := full_window+Vector2i(app.SIDE_RAIL_WIDTH if index == 2 else 0,0)
		expect(app.frame_size == expected and app.pages.size.y == app.pages.GEAR_HEIGHT,"tab %d preserves the main panel size" % index)
	await click("Tab4")
	var roster = app.find_child("HeroRoster",true,false)
	roster.scroll_vertical = 350
	await process_frame
	expect(roster.scroll_vertical > 300 and roster.find_child("FutureHero3",true,false) != null,"roster scroll reaches three future hero cards")
	await capture("35-future-heroes.png")
	roster.scroll_vertical = 0
	await click("Tab2")
	await click("LogTab")
	expect(app.frame_size == full_window+Vector2i(app.SIDE_RAIL_WIDTH,0),"journal retains the workshop rail")
	await capture("10-journal.png")
	await click("BagTab")
	await click("Tab0")
	expect(ProjectSettings.get_setting("display/window/size/borderless") and ProjectSettings.get_setting("display/window/size/transparent") and root.transparent_bg,"frameless transparent window configuration")
	if DisplayServer.get_name() != "headless":
		expect(root.borderless and root.transparent,"Windows window is frameless and transparent")
	expect(app.pages.get_global_rect().size.x == app.arena.size.x and app.pages.position.x == app.arena.position.x and app.pages.get_global_rect().end.y < app.arena.position.y,"vertical column with aligned panel and battle borders")
	var bars: Array[Node] = app.arena.find_children("*","ProgressBar",true,false)
	expect(bars.size() == 2 and app.stage_bar.name == "StageProgress" and app.xp_bar.name == "ProfileProgress","only stage and profile bars in footer")
	game.s.kills = 4
	game.s.xp = 100
	game.s.profileXp = 75
	app.paint()
	var prior_fill: float = app.stage_bar.value
	app.update_stage_bar(.05)
	expect(app.stage_bar.value > prior_fill and app.stage_bar.value < app.stage_bar_target,"zone route visibly eases toward a new kill total")
	app.update_stage_bar(1.0)
	expect(is_equal_approx(app.stage_bar.value,4.0/Game.route_goal(0,false)) and is_equal_approx(app.xp_bar.value,.75) and app.xp.text.begins_with("Профиль") and app.stage_bar.position.y < app.xp_bar.position.y,"footer progress uses the profile instead of the selected hero")
	await capture("63-profile-and-hero-bars.png")
	expect(is_equal_approx(app.xp.position.y,app.xp_bar.position.y-1),"profile caption sits one pixel above its bar baseline")
	game.s.farmLock = true
	game.s.rest = 1.0
	game.s.retryZone = 1
	game.s.retryRemaining = Game.RETRY_DELAY
	app.paint()
	expect(app.retry_card.visible and app.retry_caption.text.contains("2") and app.retry_clock.text == "15:00" and app.retry_card.get_rect().end.x < app.farm.position.x,"a recovery countdown identifies the target to the left of the repeat button")
	await click("RepeatRoute")
	expect(not game.s.farmLock and not app.farm.button_pressed and not app.retry_card.visible,"repeat and its countdown can be disabled while the party is recovering")
	game.s.rest = 0.0
	var old_slots: Array = game.s.partySlots.duplicate()
	var priest_unlocked: bool = game.s.heroUnlocked[1]
	game.s.heroUnlocked[1] = true
	game.s.partySlots[1] = 1
	game.restore_party()
	game.dialogue.show_line(0,"Щиты выше. Я первым, остальным держать строй. Если мост не выдержит нашего веса, держитесь ближе. Впереди ещё одна развилка, и там будет удобнее перегруппироваться.",true)
	await process_frame
	await RenderingServer.frame_post_draw
	await capture("65-hero-dialogue.png")
	expect(app.battle.speech_body.visible and app.battle.speech_layer.get_parent() != app.battle and app.battle.speech_layer.z_index > 0 and app.battle.speech_bounds.position.y < 0,"long speech rises into the interface outside the battlefield")
	expect(app.battle.speech_body.get_line_count() > 1 and app.battle.speech_body.get_visible_line_count() == app.battle.speech_body.get_line_count(),"all wrapped lines are visible")
	app.set_dialogue_scale(135)
	await process_frame
	await RenderingServer.frame_post_draw
	expect(is_equal_approx(app.battle.speech_layer.scale.x,1.35) and app.battle.speech_body.get_visible_line_count() == app.battle.speech_body.get_line_count(),"large hero bubbles scale without cropping wrapped text")
	app.set_dialogue_scale(100)
	game.dialogue.line.clear()
	game.s.partySlots = old_slots
	game.s.heroUnlocked[1] = priest_unlocked
	expect(app.stage.text == "Обычный · 1" and app.stage.get_theme_color("font_color") == app.NORMAL_DIFFICULTY_COLOR,"normal footer shows the zone number in the normal difficulty color")
	var skull = app.boss_badge.find_child("BossSkull",false,false)
	expect(app.stage_bar.tooltip_text.contains("4 из %d" % Game.route_goal(0,false)) and app.boss_badge.get_rect().end.x == app.stage_bar.get_rect().end.x and app.stage_bar.get_rect().has_point(app.boss_badge.get_rect().get_center()) and skull.texture == app.BOSS_SKULL and skull.size.x == skull.size.y,"mob count ends at the square red boss skull")
	expect(app.stage_effect.art == app.STAGE_ART and app.find_child("XpGlow",true,false).art == app.XP_ART,"both progress bars use separate illustrated strips")
	game.s.kills = Game.route_goal(0,false)
	app.paint()
	app.update_stage_bar(1.0)
	expect(app.stage_bar.value == 1.0 and app.boss_badge.tooltip_text.ends_with("Доступен"),"finishing the mob track highlights the available boss")
	await capture("location-progress-normal.png")
	game.s.stage = 8
	game.s.hardcore = true
	game.s.farmLock = true
	var hard_route := Game.route_goal(8,true)
	game.s.kills = roundi(.4*hard_route)
	app.paint()
	expect(app.stage.text == "Хардкор · 9" and app.stage.get_theme_color("font_color") == app.HARDCORE_DIFFICULTY_COLOR and app.objective.text.is_empty(),"hardcore footer shows the single zone number without farm text")
	expect(is_equal_approx(app.stage_bar.value,.4) and app.boss_badge.tooltip_text.begins_with(Game.C.BOSSES[8]),"traveling to another area displays its own mob count and names the boss")
	expect(app.stage_bonus.visible and app.stage_bonus_text.text == "40% · +10% золота","route badge shows the real gold bonus")
	await click("RepeatRoute")
	expect(not game.s.farmLock and not app.farm.button_pressed,"repeat control stops farming on click")
	await click("RepeatRoute")
	expect(game.s.farmLock and app.farm.button_pressed,"repeat control enables farming and lights the icon")
	await capture("location-progress-hardcore.png")
	var reclear := Game.new()
	reclear.s.stage = 9
	reclear.s.frontier = 9
	reclear.s.cleared[8] = true
	reclear.s.hardcore = true
	reclear.s.farmLock = true
	expect(reclear.travel_to(8),"the party can revisit a cleared location")
	app.paint_stage_progress(reclear.s)
	expect(is_zero_approx(app.stage_bar.value),"a new visit to a cleared location begins empty")
	var stages: Array[int] = []
	for _kill in range(hard_route+2):
		reclear.spawn_enemy()
		reclear.strike(1.0e9)
		app.paint_stage_progress(reclear.s)
		app.update_stage_bar(1.0)
		stages.append(roundi(app.stage_bar.value*hard_route))
	expect(stages[0] == 1 and stages[hard_route-2] == hard_route-1 and stages[hard_route-1] == hard_route and stages[hard_route] == 1 and stages[hard_route+1] == 2,"actual mob kills fill the complete route and start a fresh pass in a cleared location")
	await capture("location-progress-reclear.png")
	reclear.s.kills = hard_route+10
	reclear.spawn_enemy()
	reclear.strike(1.0e9)
	app.paint_stage_progress(reclear.s)
	app.update_stage_bar(1.0)
	expect(is_equal_approx(app.stage_bar.value,11.0/hard_route),"a saved farm count continues to cycle after another mob is killed")
	game.s.stage = 0
	game.s.hardcore = false
	game.s.farmLock = false
	game.s.kills = 4
	app.paint()
	var xp_glow = app.find_child("XpGlow",true,false)
	expect(xp_glow != null and xp_glow.target == app.xp_bar,"XP sheen tracks the real progress bar")
	app.battle.update_health_tracks(.1)
	var full_health: float = game.s.hp
	game.s.hp = full_health*.50
	app.battle.update_health_tracks(.10)
	expect(app.battle.hero_health[0] > .50 and app.battle.hero_health[0] < .95 and app.battle.hero_health_trail[0] > app.battle.hero_health[0],"HP eases downward with a softer damage trail")
	game.s.hp = full_health
	app.battle.update_health_tracks(.8)
	expect(app.find_child("PanelMist",true,false).material is ShaderMaterial,"tabs use the dark fog shader")
	expect(app.pages.content.find_child("WindowDragHandle",false,false) != null,"equipment title has a window drag target")
	await capture("00-equipment.png")
	var outer_metal := app.game_frame.get_theme_stylebox("panel") as StyleBoxTexture
	expect(outer_metal != null and not outer_metal.draw_center and outer_metal.get_texture_margin(SIDE_LEFT) == outer_metal.get_texture_margin(SIDE_TOP),"outer frame keeps equal unscaled corners and leaves gameplay unobstructed")
	expect(app.game_frame.z_index > app.pages.z_index and app.game_frame.mouse_filter == Control.MOUSE_FILTER_IGNORE,"outer frame draws above the UI without intercepting interaction")
	var stone_band := app.find_child("EquipmentStone",true,false) as Panel
	expect(stone_band.get_theme_stylebox("panel") is StyleBoxEmpty and stone_band.find_child("GothicCorner0",true,false) == null,"dark slate remains unframed")
	var gold_rail := app.find_child("EquipmentGoldRail",true,false) as TextureRect
	var nameplate := app.find_child("EquipmentNameplate",true,false) as Panel
	expect(gold_rail.get_rect().size.x == stone_band.size.x and gold_rail.get_rect().end.y >= stone_band.get_rect().end.y,"gold rail covers the slate seam")
	expect(nameplate.get_theme_stylebox("panel") is StyleBoxTexture and nameplate.z_index > gold_rail.z_index,"equipment title has a separate decorated nameplate")
	var tab := find_button("Tab2")
	var tab_normal := tab.get_theme_stylebox("normal") as StyleBoxTexture
	var tab_hover := tab.get_theme_stylebox("hover") as StyleBoxTexture
	expect(tab_normal.texture.resource_path.ends_with("gothic_button_normal.png") and tab_hover.texture.resource_path.ends_with("gothic_button_hover.png"),"tabs use separate illustrated normal and hover surfaces")
	var gear_button := find_button("Gear0")
	var gear_normal := gear_button.get_theme_stylebox("normal") as StyleBoxTexture
	var gear_hover := gear_button.get_theme_stylebox("hover") as StyleBoxTexture
	expect(gear_normal.texture != gear_hover.texture and gear_normal.get_texture_margin(SIDE_LEFT) >= 8,"gear slot uses ornament insets and a distinct hover surface")
	var hover_event := InputEventMouseMotion.new()
	hover_event.position = gear_button.get_global_rect().get_center()
	hover_event.global_position = hover_event.position
	root.push_input(hover_event,true)
	await process_frame
	expect(gear_button.is_hovered(),"equipment accepts hover with decorative layers above it")
	await capture("45-equipment-hover.png")
	var empty_art := gear_button.get_node("GearArt") as TextureRect
	expect(empty_art.material.get_shader_parameter("placeholder"),"empty equipment slot uses a dim placeholder")
	var original_gear: Variant = game.gear(0)[0]
	game.gear(0)[0] = item("gear-appearance",0,"knight",18)
	app.paint()
	await process_frame
	var equipped_art := find_button("Gear0").get_node("GearArt") as TextureRect
	expect(not equipped_art.material.get_shader_parameter("placeholder") and not equipped_art.material.get_shader_parameter("opaque_matte"),"equipped icon keeps its color and transparent pixels without a matte")
	await capture("46-equipped-appearance.png")
	game.gear(0)[0] = original_gear
	app.paint()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var background := root.get_texture().get_image()
		expect(background.get_pixel(0,background.get_height()-15).a < .05,"exposed window margin is transparent")
	await click("Tab1")
	await process_frame
	var lower := find_button("Talent0")
	var upper := find_button("Talent7")
	expect(upper.get_global_rect().position.y < lower.get_global_rect().position.y,"talent tiers ordered III to I")
	var tier_four := find_button("Talent8")
	var tier_five := find_button("Talent11")
	expect(tier_five.get_global_rect().position.y < tier_four.get_global_rect().position.y and tier_four.get_global_rect().position.y < upper.get_global_rect().position.y,"talent rows remain ordered V to I")
	var tree_scroll := app.find_child("TalentScroll",true,false) as ScrollContainer
	expect(tree_scroll.scroll_vertical > 200 and tree_scroll.get_global_rect().has_point(lower.get_global_rect().get_center()),"the scroll opens at the starter ranks")
	expect(lower.get_node("TalentIcon").size.x >= 44,"talent art is readable")
	await wheel_on(tree_scroll,MOUSE_BUTTON_WHEEL_UP,10)
	expect(tree_scroll.scroll_vertical == 0 and tree_scroll.get_global_rect().has_point(tier_five.get_global_rect().get_center()),"wheel reveals upper tiers")
	await wheel_on(tree_scroll,MOUSE_BUTTON_WHEEL_DOWN,10)
	expect(find_button("Hero0").icon == null and app.find_child("TalentPoints",true,false).text == str(game.points(0)),"talent quick select has no portrait and points are highlighted")
	await capture("08-talents.png")
	game.s.skills[0] = 1
	game.s.talentGold[0] = 60
	app.paint()
	await process_frame
	await click("TalentReset")
	var refund_points := app.find_child("TalentPointsRefund",true,false) as Label
	var refund_gold := app.find_child("TalentGoldRefund",true,false) as Label
	expect(refund_points != null and refund_points.text == "1" and refund_gold != null and refund_gold.text == "45","styled reset shows exact talent point and gold refunds")
	expect(game.rank(0,0) == 1,"opening confirmation does not reset talents")
	await capture("41-talent-reset.png")
	await click("CancelTalentReset")
	expect(game.rank(0,0) == 1,"cancel leaves talents invested")
	var old_gold: int = game.s.gold
	await click("TalentReset")
	await click("ConfirmTalentReset")
	expect(game.rank(0,0) == 0 and game.s.gold == old_gold+45,"confirmed reset refunds points and gold")
	await click("Tab3")
	expect(app.pages.content.find_child("WindowDragHandle",false,false) != null,"map title has a window drag target")
	expect(app.pages.page == 3 and app.pages.map_buttons.size() == 10,"map opens with 10 markers")
	await click("SaveFiles")
	expect(find_button("ExportProgress") != null and find_button("ImportProgress") != null,"save hub exposes export and import together")
	await capture("29-save-files.png")
	var ui_copy := "user://ironbound_ui_copy_%d.json" % Time.get_ticks_usec()
	await click("ExportProgress")
	expect(app.pages.import_dialog.visible and app.pages.import_dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE,"export uses the save-file picker")
	app.pages.import_dialog.file_selected.emit(ProjectSettings.globalize_path(ui_copy))
	app.pages.import_dialog.hide()
	await process_frame
	expect(FileAccess.file_exists(ui_copy),"export picker writes the chosen JSON")
	await click("ImportProgress")
	expect(app.pages.import_dialog.visible and app.pages.import_dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE,"import uses the open-file picker")
	app.pages.import_dialog.hide()
	app.pages.import_dialog.file_selected.emit(ProjectSettings.globalize_path(ui_copy))
	expect(app.pages.confirm.visible,"import asks for confirmation before replacing progress")
	app.pages.confirm.hide()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui_copy))
	await click("CloseDetail")
	expect(find_button("Zone0").has_node("Medallion") and find_button("Zone0").size.x >= 45 and find_button("Zone9").has_node("Crown"),"larger medallions and a crown mark the map")
	var saved_map_stage: int = game.s.stage
	var saved_map_frontier: int = game.s.frontier
	var saved_map_cleared: Array = game.s.cleared.duplicate()
	game.s.stage = 3
	game.s.frontier = 4
	game.s.cleared = [true,true,true,false,false,false,false,false,false,false]
	app.pages.refresh()
	expect(find_button("Zone0").get_node("Medallion").cleared and find_button("Zone3").get_node("Medallion").current and not find_button("Zone4").get_node("Medallion").locked and find_button("Zone5").get_node("Medallion").locked,"map distinguishes cleared, current, available and locked stages")
	await capture("map-progress-states.png")
	game.s.stage = saved_map_stage
	game.s.frontier = saved_map_frontier
	game.s.cleared = saved_map_cleared
	app.pages.refresh()
	expect(find_button("Zone0").get_node("Medallion").cleared == game.s.cleared[0] and find_button("Zone3").get_node("Medallion").locked == (game.s.frontier < 3),"map progress markers follow the restored campaign state")
	for zone in range(10):
		var emblem := find_button("Zone%d" % zone)
		var motion := InputEventMouseMotion.new()
		motion.position = emblem.get_global_rect().get_center()
		motion.global_position = motion.position
		root.push_input(motion,true)
		await process_frame
		expect(emblem.is_hovered(),"map emblem %d responds to hover" % (zone+1))
		await click("Zone%d" % zone)
		expect(app.pages.viewed == zone,"map emblem %d selects its own stage" % (zone+1))
	await click("Zone0")
	await click("Difficulty")
	expect(app.pages.travel_button.disabled and find_button("HardcoreOption").disabled,"map initial guards")
	await click("Difficulty")
	await click("Zone9")
	expect(app.pages.viewed == 9 and app.pages.travel_button.disabled,"locked area preview")
	await click("ZoneLoot")
	var loot_table := app.find_child("LootTable",true,false) as Panel
	expect(loot_table != null,"loot opens even when previewing a locked zone")
	var legendary := loot_table.get_node("LootRarity3") as Button
	var common := loot_table.get_node("LootRarity0") as Button
	expect(legendary.position.y < common.position.y and legendary.get_node("MobOdds").text == "0 %" and legendary.get_node("BossOdds").text == "8 %","final-stage loot lists only boss odds")
	expect(loot_table.has_node("LootRarity4") and loot_table.has_node("LootRarity5") and not loot_table.has_node("LootRarity6"),"location loot shows both public new tiers and hides Void")
	expect(common.get_node("BossOdds").text == "0 %","common is last and absent from boss drops")
	await capture("19-loot-popup.png")
	await click("LootRarity3")
	var items := app.find_child("LootItems",true,false) as ScrollContainer
	var dagger := items.find_child("Item0_3",true,false) as Panel
	var shell := items.find_child("Item2_0",true,false) as Panel
	var expected_catalog: int = Game.C.WEAPON_SLOTS*Game.C.HERO_IDS.size()+Game.C.EQUIPMENT_SLOTS-Game.C.WEAPON_SLOTS
	expect(items.get_child(0).get_child_count() == expected_catalog and dagger.get_child(0).texture != null and items.find_child("Item1_8",true,false) != null and items.find_child("Item1_9",true,false) != null,"expanded rarity includes the archer and swordsman weapons")
	var class_odds := app.pages.odds_text(.08/(Game.C.EQUIPMENT_SLOTS*Game.C.HERO_IDS.size()),"%.5f") as String
	expect(dagger.get_node("MobOdds").text == "0 %" and dagger.get_node("BossOdds").text == class_odds and shell.get_node("BossOdds").text == "1 %","final boss weapon and shared item odds retain their different weights")
	await capture("25-loot-expanded.png")
	await wheel_on(items,MOUSE_BUTTON_WHEEL_DOWN,8)
	expect(items.scroll_vertical > 0,"expanded item list scrolls without moving the map")
	await click("LootRarity0")
	items = app.find_child("LootItems",true,false) as ScrollContainer
	expect(items.find_child("Item0_3",true,false).get_node("BossOdds").text == "0 %","choosing another rarity replaces the detail list")
	await click("LootRarity0")
	expect(app.find_child("LootItems",true,false) == null,"clicking again collapses item details")
	await click("LootRarity3")
	await click("CloseDetail")
	expect(not is_instance_valid(app.pages.detail_popup) and app.pages.viewed == 9,"closing loot keeps the same map selection")
	game.s.frontier = 2
	app.paint()
	await click("Zone2")
	expect(app.pages.travel_button.visible and not app.pages.travel_button.disabled,"travel is visible and enabled")
	expect(Rect2(Vector2.ZERO,Vector2(app.frame_size)).encloses(app.pages.travel_button.get_global_rect()),"map action inside viewport, no scroll")
	var map_art := app.find_child("WorldMapArt",true,false) as TextureRect
	var map_size := map_art.get_global_rect().size
	expect(is_equal_approx(map_size.aspect(),map_art.texture.get_size().aspect()) and map_size.x <= app.arena.size.x,"map retains ratio inside the same column")
	expect(app.pages.travel_button.get_global_rect().position.y > map_art.get_global_rect().end.y and app.pages.difficulty.get_global_rect().position.x > map_art.get_global_rect().get_center().x,"travel below map and difficulty bottom right")
	await capture("01-map.png")
	await click("Travel")
	expect(game.s.stage == 2,"native click travels")
	game.s.hardcoreUnlocked = true
	app.paint()
	await click("Difficulty")
	expect(find_button("HardcoreOption").visible,"native difficulty menu opens above selector")
	await capture("02-difficulty.png")
	await click("HardcoreOption")
	expect(game.s.hardcore,"native difficulty menu changes campaign")
	expect(app.find_child("HardcoreCorruption",true,false) != null,"hardcore gets its own map overlay")
	await capture("27-hardcore-map.png")
	await click("Difficulty")
	await click("NormalOption")
	expect(not game.s.hardcore and game.s.stage == 2 and app.find_child("HardcoreCorruption",true,false) == null,"normal map is restored")
	await click("Tab5")
	game.s.gold = 10000
	app.paint()
	await process_frame
	var legacy_scroll: ScrollContainer = app.pages.legacy_scroll
	await wheel_on(legacy_scroll,MOUSE_BUTTON_WHEEL_DOWN,10)
	expect(legacy_scroll.scroll_vertical > 300 and find_button("Legacyslots2") != null and find_button("Legacyslots3") != null,"wheel reveals tiers III and IV")
	await capture("16-legacy-upper.png")
	await click("Legacyslots3")
	expect(app.pages.legacy_popup.visible and find_button("LegacyConfirm").disabled,"tier IV opens its locked dialog after scrolling")
	expect(app.find_child("LegacyPrice",true,false).text == "240 000 зол." and "Требуется ранг" in app.find_child("LegacyPriceNote",true,false).text,"locked legacy upgrade still displays next price and requirement separately")
	await click("LegacyCancel")
	await wheel_on(legacy_scroll,MOUSE_BUTTON_WHEEL_UP,10)
	var upgrade := find_button("Legacyslots0")
	expect(upgrade.size.x == upgrade.size.y and find_button("BuyLegacy") == null,"legacy upgrades are square with no inline purchase panel")
	await capture("11-legacy.png")
	await click("Legacyluck0")
	expect(app.find_child("LegacyPrice",true,false).text == "550 зол." and not find_button("LegacyConfirm").disabled,"loot price remains visible beside the full description")
	await capture("42-legacy-loot-price.png")
	await click("LegacyCancel")
	await click("Legacyslots1")
	expect(app.pages.legacy_popup.visible and find_button("LegacyConfirm").disabled,"locked legacy upgrade opens explained dialog")
	await click("LegacyCancel")
	for _rank in range(2):
		var before_slots: int = game.s.meta.slots
		await click("Legacyslots0")
		expect(app.pages.legacy_popup.visible and game.s.meta.slots == before_slots,"upgrade requires confirmation")
		if _rank == 0:
			await capture("14-legacy-popup.png")
		await click("LegacyConfirm")
	expect(game.s.meta.slots == 3,"legacy purchase via UI")
	await click("Tab4")
	expect(app.find_child("HeroChoices",true,false).text.ends_with("2"),"roster displays the two unspent hero choices")
	await click("RecruitHero1")
	await click("ConfirmRecruitHero")
	await click("RecruitHero2")
	await click("ConfirmRecruitHero")
	expect(find_button("PartySlot0") != null and find_button("PartySlot2") != null and find_button("PartySlot3") == null,"roster has exactly three positions")
	expect(find_button("PartySlot2").get_global_rect().position.x < find_button("PartySlot1").get_global_rect().position.x and find_button("PartySlot1").get_global_rect().position.x < find_button("PartySlot0").get_global_rect().position.x,"party lines display from III to I")
	await click("PartySlot2")
	var party_scroller := app.find_child("PartyPickerRoster",true,false) as ScrollContainer
	var picker_footer := find_button("EmptyPartySlot")
	await wheel_on(party_scroller,MOUSE_BUTTON_WHEEL_DOWN,3)
	expect(party_scroller.scroll_vertical > 0 and picker_footer.get_global_rect().position.y > party_scroller.get_global_rect().end.y,"party roster scrolls above a separate fixed footer")
	await click("EmptyPartySlot")
	expect(not game.active(2),"gunner moved to reserve via UI")
	game.select_hero(2)
	await click("Tab1")
	expect(game.selected == 0 and find_button("Hero0") != null and find_button("Hero1") != null and find_button("Hero2") == null,
		"talents select an active hero and omit the reserve")
	var original_rank: int = game.s.skills[0]
	game.s.skills[0] = 5
	app.paint()
	var mastered := find_button("Talent0")
	var mastery_badge := mastered.find_child("TalentMasteredBadge",true,false) as Control
	var mastery_rank := mastered.find_child("TalentRank",true,false) as Label
	expect(mastery_rank.text == "5/5" and mastery_badge.get_rect().end.y < mastery_rank.position.y,"the max-rank star leaves the full rank visible")
	await capture("66-talent-star.png")
	game.s.skills[0] = original_rank
	app.paint()
	await click("Tab0")
	expect(find_button("Hero0") != null and find_button("Hero1") != null and find_button("Hero2") == null and find_button("Hero3") == null,"equipment picker displays only the currently fielded heroes")
	await click("Tab4")
	await click("PartySlot2")
	await click("AssignHero2")
	expect(game.party_position(2) == 2,"gunner reassigned to the chosen position")
	await click("InfoHero1")
	expect(app.find_child("HeroInfoPortrait",true,false) != null and app.find_child("HeroInfoSkill2",true,false) != null and app.find_child("HeroInfoRole",true,false).text.contains("целитель"),"hero info shows portrait, role and three skills")
	await capture("41-hero-info.png")
	await click("CloseDetail")
	await click("SelectHero1")
	await click("Tab0")
	await click("HeroStats")
	var role := app.find_child("SquadClass",true,false) as Label
	expect(role != null and role.text.contains("целитель"),"priest role and stats")
	await click("Hero2")
	role = app.find_child("SquadClass",true,false) as Label
	expect(role != null and role.text.contains("ДД"),"gunner stats switch from character sheet")
	expect(app.frame_size == full_window,"characteristics match squad window size")
	var saved_gunner_hp: float = game.s.gunnerHP
	game.s.gunnerHP = 123456789.0
	app.pages.refresh()
	var health: Label = app.pages.hero_health
	expect(health.text.begins_with("123 456 789 / ") and health.get_theme_font("font").get_string_size(health.text,HORIZONTAL_ALIGNMENT_LEFT,-1,health.get_theme_font_size("font_size")).x < health.size.x,"long health values stay visible during live refresh")
	game.s.gunnerHP = saved_gunner_hp
	app.pages.refresh()
	await capture("12-characteristics.png")
	await click("BackToEquipment")
	expect(not app.pages.advanced and find_button("HeroStats") != null,"larger Back button returns to the squad equipment")
	await click("Tab4")
	await click("SelectHero0")
	await click("SelectHero2")
	expect(game.active(2) and game.selected == 2,"gunner selected via roster")
	game.s.cycle = 1
	roll_pack(game,3)
	var initial_enemy_x: float = game.enemy_x(game.s.enemy)
	reach_contact(game)
	game.s.cool.fill(10.0)
	game.s.gunnerCD.fill(10.0)
	app.paint()
	game.s.cool[2] = .05
	game.update_cooldowns(.10)
	game.s.cool[2] = 24.0
	app.paint()
	await create_timer(.11).timeout
	expect(app.skill_flares[2].modulate.a > .2 and app.skill_flares[2].modulate.a < .72,"cooldown triggers a short tinted flare while skill is already cooling again")
	await create_timer(.34).timeout
	expect(is_zero_approx(app.skill_flares[2].modulate.a),"ready flare fades without continuous flashing")
	for group in range(3):
		for offset in range(3):
			var skill := find_button("Skill%d" % (group*3+offset))
			var style := skill.get_theme_stylebox("disabled") as StyleBoxTexture
			expect(style != null and style.texture.get_image().get_pixel(0,0).to_html(false) == game.C.HERO_COLORS[group].to_html(false),"colored cooldown border by hero")
	expect(initial_enemy_x > 320 and game.has_enemy_target(game.s.enemy),"enemies start off the right edge and reach the party")
	await process_frame
	await capture("03-party.png")
	await click("Tab1")
	await click("Hero1")
	expect(game.selected == 1 and app.find_child("TalentPoints",true,false).text == str(game.points(1)),"talents switch heroes directly")
	await click("Hero2")
	await click("Talent0")
	expect(game.rank(2,0) == 1 and game.rank(0,0) == 0,"selected hero talent via UI")
	await click("Tab5")
	game.s.gold = 40000
	app.paint()
	await click("Legacyslots0")
	await click("LegacyConfirm")
	await click("Tab4")
	await click("RecruitHero3")
	await click("ConfirmRecruitHero")
	await click("PartySlot2")
	expect(not find_button("AssignHero3").disabled,"assassin can be assigned after using a hero choice")
	await capture("20-party-picker.png")
	await click("AssignHero3")
	await click("PartySlot0")
	await click("AssignHero3")
	expect(game.s.partySlots == [3,1,0] and not find_button("Skill6").visible and find_button("Skill0").position.x < find_button("Skill3").position.x and find_button("Skill3").position.x < find_button("Skill9").position.x,"cooldown groups read left to right as lines III, II, I, like the party panel")
	game.s.partySlots = [3,-1,0]
	app.paint()
	expect(not find_button("Skill3").visible and is_equal_approx(find_button("Skill9").position.x-find_button("Skill0").position.x,202.0),"empty formation slots do not leave a gap between cooldown groups")
	game.s.partySlots = [3,1,0]
	app.paint()
	reach_contact(game)
	app.battle.update_positions(1.0)
	await capture("21-assassin-party.png")
	await click("InfoHero3")
	expect(app.find_child("HeroInfoRole",true,false).text.contains("Ближний бой"),"assassin info shows his role")
	await click("CloseDetail")
	await click("SelectHero3")
	await click("Tab0")
	await click("HeroStats")
	expect(game.selected == 3 and app.find_child("SquadClass",true,false).text.contains("Ближний бой"),"assassin character sheet shows his class")
	expect(app.find_child("AttackRange",true,false).text.contains("27"),"assassin character sheet exposes the attack range stat")
	expect(weapons.assassin(0,true,0,0,0,0,-1,-1) != weapons.assassin(.12,true,0,0,0,0,-1,-1),"assassin has distinct running steps")
	game.assign_party(2,3)
	game.s.assassinCD[1] = 0
	expect(game.can_cast(10),"assassin can thrust from slot III after closing to melee range")
	game.cast_skill(10)
	if DisplayServer.get_name() != "headless":
		await create_timer(.16).timeout
	await capture("26-assassin-thrust.png")
	game.end_shadow()
	game.assign_party(0,3)
	await capture("22-assassin-stats.png")
	await click("Tab1")
	await click("Talent0")
	expect(game.rank(3,0) == 1 and game.rank(2,0) == 1,"assassin talents are bought from a separate pool")
	await capture("23-assassin-talents.png")
	await click("Tab0")
	expect(app.find_child("Gear0",true,false).get_child(1).text == "Правый кинжал","assassin equipment displays independent dagger slots")
	await capture("24-assassin-equipment.png")
	await click("Tab4")
	await click("PartySlot0")
	await click("AssignHero0")
	await click("PartySlot2")
	await click("AssignHero2")
	await click("SelectHero2")
	await click("Tab2")
	await click("AutoEquip")
	expect(not game.s.auto,"auto toggle via UI")
	game.s.bag = [item("ammo",1,"gunner",20),item("priest",0,"priest",15)]
	game.s.bag[0]["new"] = true
	game.s.bag[1]["new"] = true
	app.paint()
	var unread_cell := app.find_child("Bag0",true,false) as Control
	expect(unread_cell.has_node("NewItemBadge") and unread_cell.mouse_default_cursor_shape == Control.CURSOR_ARROW,"new items appear with a badge and an arrow cursor")
	var item_hover := InputEventMouseMotion.new()
	item_hover.position = unread_cell.get_global_rect().get_center()
	item_hover.global_position = item_hover.position
	root.push_input(item_hover,true)
	await process_frame
	expect(not game.bag_item_by_id("ammo").has("new") and game.bag_item_by_id("priest").get("new",false),"hover acknowledges only the item under the cursor")
	await click("Bag0")
	var ammo_cell = app.find_child("Bag0",true,false)
	var item_art := ammo_cell.get_node("ItemArt") as TextureRect
	var empty_cell := app.find_child("EmptyBag2",true,false) as Control
	expect(ammo_cell.size.x == ammo_cell.size.y and empty_cell.size.x == empty_cell.size.y,"occupied and empty bag cells are square")
	expect(app.pages.slot < 0 and game.gear(2)[1] == null and app.find_child("ItemDetails",true,false) == null,"normal bag click does not open or equip item")
	var tooltip := ammo_cell._make_custom_tooltip("") as Panel
	expect(tooltip != null and tooltip.custom_minimum_size.x >= 350 and tooltip.find_child("Statdamage",true,false) != null and item_art.size.x >= ammo_cell.size.x-6,"hover builds a large item card while art fills the cell")
	expect(tooltip.get_theme_stylebox("panel") is StyleBoxEmpty,"the item tooltip uses only the popup's outer frame")
	tooltip.free()
	await click("Tab0")
	expect(not game.bag_item_by_id("priest").has("new"),"leaving the viewed bag page still acknowledges unseen items")
	await click("Gear1")
	await click("Candidate0")
	var details := app.find_child("ItemDetails",true,false) as Panel
	var damage := details.find_child("Statdamage",true,false) as Label
	var crit := details.find_child("Statcrit",true,false) as Label
	var sale_value := details.find_child("SalePrice",true,false) as Label
	expect(damage.get_theme_color("font_color") == Game.C.COLORS.damage and crit.get_theme_color("font_color") == Game.C.COLORS.crit,"physical damage and critical chance keep distinct colors")
	expect(sale_value.get_global_rect().get_center().x > details.get_global_rect().get_center().x and sale_value.position.y > details.size.y*.80,"sale value is anchored at the lower right")
	await capture("04-item-details.png")
	await click("Equip")
	expect(game.gear(2)[1].id == "ammo" and game.s.bag.size() == 1,"item equips by native click")
	await click("Tab2")
	var priest_cell = app.find_child("Bag1",true,false)
	tooltip = priest_cell._make_custom_tooltip("")
	expect(tooltip.find_child("Statdamage",true,false).get_theme_color("font_color") == Game.C.COLORS.magic,"priest weapon uses blue magic value")
	tooltip.free()
	var sellable := item("sellable",3,"shared",9)
	sellable.q = 1
	game.s.bag.append(sellable)
	game.s.seals = 2
	app.paint()
	await drag_cell("SealCell","EmptyBag6")
	expect(game.seal_cell() == 6,"native drag moves seal to another cell")
	var seal_control := app.find_child("SealCell",true,false) as Control
	expect(seal_control.size.x == seal_control.size.y,"seal cell fits same square grid")
	await drag_cell("SealCell","Bag1")
	expect(game.seal_cell() == 1 and game.bag_cells().has(6) and game.bag_cells()[6].id == "priest","native drag swaps seal and item")
	await drag_cell("Bag6","EmptyBag7")
	expect(game.bag_cells().has(7) and game.bag_cells()[7].id == "priest","native drag places item in chosen cell")
	await drag_cell("SealCell","EmptyBag6")
	expect(game.seal_cell() == 6,"seal remains movable in the bag")
	expect(find_button("SellSelected") == null and find_button("SaleRail") != null,"sale has moved out of the bag into the side rail")
	await click("SaleRail")
	await click("SaleQuick1")
	expect(not find_button("SellSelected").disabled and app.pages.sale_selection.size() == 1,"sale quick selection marks rare gear")
	expect(app.find_child("SaleItem_sellable",true,false).has_node("SaleOverlay") and app.find_child("SealCell",true,false) == null,"sale grid uses a cell overlay and excludes seals")
	await capture("09-select-sale.png")
	await click("SellSelected")
	var sale_frame := app.find_child("SaleConfirmation",true,false) as Panel
	var cancel_sale := find_button("CancelSale")
	var accept_sale := find_button("ConfirmSale")
	expect(sale_frame != null and sale_frame.size.x == 530 and cancel_sale.size == accept_sale.size,"sale has a large panel with matching buttons")
	expect(is_equal_approx((cancel_sale.position.x+accept_sale.position.x+accept_sale.size.x)*.5,sale_frame.size.x*.5),"sale action buttons are centered")
	expect(sale_frame.find_child("SaleTotal",true,false).text == "%d зол." % game.sale_price(game.bag_item_by_id("sellable")),"sale shows the exact amount before confirming")
	await capture("30-sale-confirmation.png")
	await click("ConfirmSale")
	await process_frame
	expect(game.s.bag.size() == 1 and game.s.bag[0].id == "priest","selected sale leaves unmarked item")
	await click("QuickSell")
	expect(find_button("ConfirmSale") != null and game.s.bag.size() == 1,"quick sale asks before selling remaining items")
	await click("CancelSale")
	expect(find_button("ConfirmSale") == null and game.s.bag.size() == 1,"cancel leaves the bag untouched")
	await click("WorkshopReturn")
	await click_button(app.find_child("Bag7",true,false),null,MOUSE_BUTTON_RIGHT)
	expect(find_button("BagSellItem") != null and find_button("BagPinItem") != null,"right click opens the gear context menu")
	await click("BagPinItem")
	expect(app.find_child("Bag7",true,false).has_node("PinnedOutline"),"pin shows a gold outline")
	await click("SaleRail")
	expect(find_button("QuickSell").disabled and find_button("SaleItem_priest").disabled and app.pages.sale_selection.is_empty(),"sale grid protects pinned gear")
	await click("WorkshopReturn")
	var pin_gold: int = game.s.gold
	expect(game.sell_bag() == 0 and game.sell_bag(["priest"]) == 0 and game.s.gold == pin_gold,"both quick and explicit sale protect pinned gear")
	var restored := Game.new()
	var pin_save := Save.new()
	pin_save.path = "user://ironbound_pin_%d.json" % Time.get_ticks_usec()
	expect(pin_save.write_game(game) == OK and pin_save.load_game(restored) and restored.item_pinned(restored.bag_item_by_id("priest")),"item pin survives saving and loading")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pin_save.path))
	await click_button(app.find_child("Bag7",true,false),null,MOUSE_BUTTON_RIGHT)
	expect(find_button("BagSellItem").disabled,"context sale disabled while pinned")
	await capture("42-item-context.png")
	await click("BagEquipMenu")
	var priest_choice := find_button("BagEquipHero1")
	expect(priest_choice != null and priest_choice.get_node("CurrentGear").text != "" and find_button("BagEquipHero2") == null,"equip menu shows slot contents and filters out incompatible heroes")
	await capture("43-item-equip.png")
	await click("BagEquipHero1")
	expect(game.gear(1)[0].id == "priest" and game.item_pinned(game.gear(1)[0]),"equipping from context retains the pin")
	var extra := item("context-sale",3,"shared",12)
	extra.cell = 7
	game.s.bag.append(extra)
	app.paint()
	await click_button(app.find_child("Bag7",true,false),null,MOUSE_BUTTON_RIGHT)
	await click("BagSellItem")
	expect(find_button("ConfirmSale") != null and not game.bag_item_by_id("context-sale").is_empty(),"context sale asks before selling one item")
	await click("ConfirmSale")
	expect(game.bag_item_by_id("context-sale").is_empty() and game.gear(1)[0].id == "priest","context sale removes only the chosen item")
	await click("Tab3")
	await click_button(app.farm)
	expect(game.s.farmLock,"farm toggle via UI")
	await click_button(app.pause)
	expect(game.s.paused,"pause via UI")
	await click_button(app.pause)
	await click_button(app.farm)
	expect(not game.s.paused and not game.s.farmLock,"pause and farm toggled off")
	game.s.kills = Game.route_goal(game.s.stage,game.s.hardcore)
	game.s.cycle = 1.0
	game.spawn_enemy()
	reach_contact(game)
	game.s.enemy.moves = 2
	game.s.enemy.attackIn = .35
	app.paint()
	expect(game.boss_alert(game.s.enemy) == game.enemy_profile(game.s.enemy)[3]+"!" and not app.objective.text.contains(game.enemy_profile(game.s.enemy)[3]),"unique boss warning is kept out of the route timer")
	await process_frame
	await capture("13-boss-warning.png")
	game.effects.swing = .27
	await capture("31-hero-effects.png")
	game.s.gunnerKind = 2
	game.s.gunnerAnim = .37
	await capture("32-gunner-projectile.png")
	game.s.gunnerAnim = .16
	await capture("33-gunner-impact.png")
	await click("Settings")
	expect(app.pages.page == 7,"settings open above battle from in-game controls")
	var initial_zoom: int = app.zoom
	var before_zoom := root.size
	var slider = app.find_child("ZoomSlider",true,false)
	slider.value = initial_zoom+10
	expect(app.zoom == initial_zoom+10,"zoom slider updates window scale")
	if DisplayServer.get_name() != "headless":
		expect(root.size.x > before_zoom.x and app.screen_area().encloses(Rect2i(root.position,root.size)),"zoom resizes and clamps Windows frame")
	await click("ZoomReset")
	expect(app.zoom == app.DEFAULT_ZOOM,"reset zoom button")
	expect(app.find_child("WindowsAutostart",true,false) is CheckBox and app.grouped_gold(1234567) == "1 234 567","settings includes startup and gold uses grouped digits")
	expect(app.show_dialogue and app.battle.show_dialogue,"hero dialogue defaults to enabled")
	var hero_dialogue := app.find_child("SettingHeroDialogue",true,false) as CheckBox
	var battle_notices := app.find_child("SettingBattleNotices",true,false) as CheckBox
	var notification_settings := app.find_child("NotificationSettings",true,false) as Panel
	expect(hero_dialogue.size.x == battle_notices.size.x and notification_settings.get_global_rect().end.y-hero_dialogue.get_global_rect().end.y >= 8,"dialogue checkbox matches the battle notice width and leaves bottom padding")
	var dialogue_slider := app.find_child("DialogueScaleSlider",true,false) as HSlider
	var tab_alerts := app.find_child("SettingTabAlerts",true,false) as CheckBox
	expect(tab_alerts.position.y > battle_notices.position.y and tab_alerts.position.x == battle_notices.position.x and dialogue_slider.position.y >= hero_dialogue.get_rect().end.y and dialogue_slider.position.x > hero_dialogue.position.x,"the dialogue slider sits directly below its checkbox and tab alerts moved to the left column")
	expect(dialogue_slider.value == 100,"dialogue scale defaults to 100 percent")
	dialogue_slider.value = 80
	expect(app.dialogue_scale == 80 and is_equal_approx(app.battle.dialogue_scale,.8),"the dialogue slider immediately updates bubble size")
	dialogue_slider.value = 100
	await click("SettingHeroDialogue")
	expect(not app.show_dialogue and not app.battle.show_dialogue,"hero dialogue can be disabled")
	await click("SettingHeroDialogue")
	expect(app.show_dialogue and app.battle.show_dialogue,"hero dialogue can be enabled again")
	await click("SettingBattleNotices")
	game.log_entry("Отряд отступил.")
	app.paint()
	expect(not app.notice_panel.visible,"battle notices can be hidden from settings")
	await click("SettingBattleNotices")
	expect(app.notice_panel.visible,"battle notices return on a shaded panel")
	await capture("07-settings.png")
	await click("DiscordSettings")
	expect(find_button("DiscordPresenceToggle") != null and app.find_child("DiscordPresenceStatus",true,false).text == "Выключено","Automated test mode keeps Discord off with its settings toggle available")
	var activity: Dictionary = app.discord_presence.activity()
	expect(activity.details.contains(game.difficulty_name()) and activity.state.contains("Профиль") and activity.state.contains("Этап") and not activity.state.contains("Отряд"),"Discord payload uses profile level and campaign progress")
	expect(activity.assets.large_image == "priestess","Discord presence names the square priestess asset")
	expect(not app.social.profile_summary().has("level") and app.social.profile_summary().has("profile_level"),"public profiles expose profile level alongside per-hero levels")
	await capture("59-discord-settings.png")
	await click("CloseDetail")
	await click("OpenDebug")
	var profile_xp: int = game.s.profileXp
	game.s.profileXp = 0
	app.paint()
	expect(find_button("DebugProfileDown").disabled,"profile level cannot be lowered below one")
	await click("DebugProfileUp")
	expect(game.profile_level() == 2 and is_instance_valid(app.find_child("ProfileUnlocks",true,false)),"raising profile level in debug replays an acknowledged milestone guide")
	await click("ProfileUnlockContinue")
	await click("DebugProfileDown")
	expect(game.profile_level() == 1 and game.s.profileTutorialSeen == 2,"lowering profile level preserves acknowledged guides")
	game.s.profileXp = profile_xp
	app.paint()
	var gold: int = game.s.gold
	await click("Debug1")
	expect(game.s.gold == gold+1000,"debug button works")
	var damage_slider := app.find_child("DebugMultiplier0",true,false) as HSlider
	damage_slider.value = 3.0
	expect(game.s.debugModifiers[0] == 3.0,"debug slider sets incoming damage")
	await capture("51-debug.png")
	await click("OpenProgressReset")
	var reset_dialog := app.find_child("ProgressResetConfirmation",true,false) as Panel
	expect(is_instance_valid(reset_dialog) and root.gui_get_focus_owner() == find_button("CancelProgressReset"),"progress reset opens a styled confirmation focused on cancel")
	await capture("62-progress-reset.png")
	await click("CancelProgressReset")
	expect(not is_instance_valid(app.find_child("ProgressResetConfirmation",true,false)) and game.s.gold == gold+1000,"cancel closes the progress reset without changing the save")
	damage_slider.value = 1.0
	await click_button(app.collapse)
	expect(app.compact and not app.pages.visible,"compact hides detailed panels")
	await capture("05-compact.png")
	await click_button(app.collapse)
	expect(not app.compact and app.pages.visible,"compact expands")
	if DisplayServer.get_name() != "headless":
		app.set_zoom(55)
		await process_frame
		await process_frame
		await click("Tab3")
		await click("Zone1")
		await capture("06-small-map.png")
		expect(app.screen_area().encloses(Rect2i(root.position,root.size)) and not app.pages.travel_button.disabled,"reduced scale keeps route action available on screen")
		await click("Travel")
		expect(game.s.stage == 1,"map travel in minimum window")
		game.clear_encounter()
		game.s.cycle = 2.85
		app.testing = false
		await create_timer(.8).timeout
		app.testing = true
		expect(game.s.enemy != null and game.s.activeTime >= .5,"live graphical frame loop advances battle")
		if app.tray.supported():
			for _frame in range(90):
				if not OS.is_process_running(app.tray.taskbar_helper_pid):
					break
				await process_frame
			expect(app.tray.taskbar_button_is_hidden() and app.tray.indicator.visible,"Windows taskbar entry is removed with a persistent tray icon")
			await click("CloseGame")
			await create_timer(.20).timeout
			expect(app.tray.in_tray and app.tray.native_window_is("hidden") and app.tray.indicator.visible,"tray hides the real native window without a minimized caption")
			expect(app.tray.popup.is_native_menu() and app.tray.popup.get_item_text(0) == "Открыть" and app.tray.popup.get_item_text(3) == "Выйти","Windows tray has native Open and Exit actions")
			var time_in_tray: float = game.s.activeTime
			app.testing = false
			await create_timer(.45).timeout
			app.testing = true
			expect(game.s.activeTime > time_in_tray,"battle continues while minimized")
			expect(app.tray.taskbar_button_is_hidden(),"minimized Windows game has no taskbar button")
			app.tray.popup.id_pressed.emit(app.tray.PAUSE)
			expect(game.s.paused and app.tray.popup.get_item_text(1) == "Продолжить","pause action works from tray menu")
			app.tray.popup.id_pressed.emit(app.tray.PAUSE)
			app.tray.popup.id_pressed.emit(app.tray.OPEN)
			await create_timer(.20).timeout
			expect(app.tray.native_window_is("visible") and not app.tray.in_tray and app.tray.indicator.visible,"open restores visible native window with tray icon available")
			expect(app.tray.taskbar_button_is_hidden(),"restoring does not recreate a Windows taskbar entry")
			await click("CloseGame")
			await create_timer(.20).timeout
			expect(app.tray.native_window_is("hidden"),"repeated close has no minimized caption")
			app.tray.indicator.pressed.emit(MOUSE_BUTTON_LEFT,Vector2i.ZERO)
			await create_timer(.20).timeout
			expect(app.tray.native_window_is("visible"),"left click restores the same window from the tray")
	if DisplayServer.get_name() != "headless":
		for zone in [0,2,4,6,8,9]:
			game.s.stage = zone
			game.s.attempt = true
			game.spawn_enemy()
			game.s.enemy.x = 206.0
			app.paint()
			await process_frame
			await capture("biome-%d.png" % (zone+1))
	fixture_roster(game,6)
	game.s.partySlots = [Game.C.SUCCUBUS,Game.C.RUNEMAGE,Game.C.KNIGHT]
	game.s.heroX = Game.filled(Game.C.HERO_IDS.size(),-1.0)
	game.selected = Game.C.SUCCUBUS
	app.switch_page(0)
	app.paint()
	await process_frame
	expect(find_button("Hero4") != null and find_button("Hero5") != null,"new heroes appear in equipment")
	await capture("36-lilith.png")
	app.switch_page(1)
	app.paint()
	await process_frame
	expect(find_button("Hero5") != null and find_button("Skill17").visible,"new hero picker and active rune icons fit the HUD")
	expect(find_button("Hero0") != null and find_button("Hero2") == null and find_button("Hero4").text.begins_with("Суккуб") and find_button("Hero5").text.begins_with("Руновед"),"talent picker displays only the three fielded heroes and retains class names")
	game.selected = Game.C.RUNEMAGE
	app.switch_page(0)
	app.paint()
	await process_frame
	await capture("37-kael.png")
	app.switch_page(4)
	app.pages.select_party_slot(0)
	await process_frame
	expect(find_button("AssignHero5") != null and not find_button("AssignHero5").disabled,"six-hero picker allows assigning the rune mage")
	await click("Tab6")
	var profile := app.find_child("ProfileNick",true,false) as LineEdit
	expect(profile != null and find_button("FriendsNetwork") != null,"friends tab shows the editable profile and network control")
	var side_profile := find_button("SocialRail0")
	var side_friends := find_button("SocialRail1")
	var side_chats := find_button("SocialRail2")
	expect(side_profile.get_parent().position.x >= 620 and side_profile.get_parent().name == "FriendsRailFrame" and side_profile.position.y < side_friends.position.y and side_friends.position.y < side_chats.position.y,
		"profile, friends and chats form an external right rail")
	expect(app.frame_size.x == app.FULL_WIDTH+app.SIDE_RAIL_WIDTH and app.arena.position.x == 4,"rail widens only the window and battle stays aligned")
	var summary := app.find_child("ProfileStats",true,false) as RichTextLabel
	expect(summary.bbcode_enabled and "ПРОГРЕСС" in summary.text and "РЕКОРДЫ БОССОВ" in summary.text and "Отступлений" not in summary.text,"profile shows colored progression and record sections")
	var friend_id := "0123456789abcdef0123456789abcdef"
	app.social.flag("direct",friend_id)
	app.social.flag("invites",friend_id)
	expect(app.tab_alerts.back().text == "2" and app.tab_alerts.back().get_parent().visible,"friends tab badge sums unread messages and invites")
	app.social.acknowledge("direct",friend_id)
	app.social.acknowledge("invites",friend_id)
	await capture("38-friends-profile.png")
	await click("SocialRail1")
	expect(app.find_child("FriendCode",true,false) != null and find_button("OpenDirectChat").disabled,"green rail opens the friends list and invitation")
	await capture("39-friends-list.png")
	await click("SocialSub4")
	expect(find_button("OfferTrade").disabled and find_button("AcceptTrade").disabled,"trade is nested under friends and disabled without an online contact")
	await click("SocialRail2")
	expect(app.find_child("DirectChat",true,false) != null and find_button("SendChat").disabled,"blue rail opens the personal chat")
	var compose := app.find_child("ChatCompose",true,false) as LineEdit
	compose.text = "Привет!"
	compose.caret_column = 6
	await click("ChatEmoji")
	await capture("44-chat-emoji.png")
	await click("ChatEmoji16")
	expect(compose.text == "Привет🔥!" and compose.has_focus(),"emoji inserts at the caret and restores focus without sending")
	await click("SocialSub3")
	await click("ChatEmoji")
	await click("ChatEmoji17")
	expect(app.find_child("ChatCompose",true,false).text == "❤️","group chat shares the emoji picker")
	expect(app.find_child("GroupInvites",true,false) != null,"group chat can select members")
	await capture("40-group-chat.png")
	var room_id := "0123456789abcdef0123456789abcdef"
	app.social.data.groups[room_id] = {"id":room_id,"host":app.social.data.id,"title":"Удаляемая группа","members":[app.social.data.id],"presence":{}}
	var friend_page: Control = app.find_child("FriendsPage",true,false)
	friend_page.selected_group = room_id
	friend_page.refresh_data()
	await click("DeleteGroup")
	expect(find_button("ConfirmDeleteGroup") != null and app.social.data.groups.has(room_id),"group deletion asks for confirmation")
	await click("ConfirmDeleteGroup")
	expect(not app.social.data.groups.has(room_id),"creator can delete the selected group from the chat screen")
	await click("SocialRail0")
	expect(app.find_child("ProfileNick",true,false) != null,"red rail reopens the profile")
	await click("Tab0")
	expect(app.frame_size.x == app.FULL_WIDTH,"leaving friends restores the original window width")
	game.s.bag = [
		item("work-a",3,"shared",23),item("work-b",4,"shared",19),item("work-c",5,"shared",14),
		{"id":"work-lock","name":"Закреплённое кольцо","slot":6,"owner":"shared","power":22,"q":1,"pinned":true}]
	for entry in game.s.bag.slice(0,3):
		entry.q = 0
	game.s.meta.tier3.bag = 3
	var remote_common := item("work-other-tab",6,"shared",18)
	remote_common.q = 0
	remote_common.cell = 73
	var remote_rare := item("work-rare-other-tab",7,"shared",19)
	remote_rare.q = 1
	remote_rare.cell = 75
	game.s.bag.append_array([remote_common,remote_rare])
	game.bag_cells()
	game.s.gold = 1_000_000
	game.s.auto = false
	await click("Tab2")
	expect(app.frame_size.x == app.FULL_WIDTH+app.SIDE_RAIL_WIDTH and find_button("WorkshopRail0") != null,"bag opens three accessible workshop shortcuts without shifting the battle")
	await click("WorkshopRail0")
	expect(find_button("SalvageItem_work-lock").disabled,"pinned gear cannot be selected in the dismantle grid")
	await click("SalvageQuick0")
	expect(app.pages.salvage_selection.size() == 4 and app.pages.salvage_selection.has("work-other-tab"),"common quick select reaches equipment on another bag tab")
	await click("SalvageQuick1")
	expect(app.pages.salvage_selection.size() == 5 and app.pages.salvage_selection.has("work-rare-other-tab") and not app.pages.salvage_selection.has("work-lock"),"rare quick select keeps the existing selection and skips pinned gear across tabs")
	await capture("47-workshop-salvage.png")
	await click("Tab2")
	expect(app.pages.workshop_mode < 0 and find_button("BagTab") != null and app.pages.salvage_selection.is_empty(),"top bag tab closes dismantling and clears its selection")
	await click("WorkshopRail0")
	await click("SalvageQuick0")
	await click("SalvageQuick1")
	await click("SalvageSubmit")
	expect(find_button("WorkshopConfirm") != null and game.s.bag.size() == 6,"dismantle asks for confirmation before charging")
	await click("WorkshopConfirm")
	expect(game.s.fragments[0] >= 6 and game.s.bag.size() == 1 and app.find_child("WorkshopEffect",true,false) != null,"dismantle grants fragments and shows effect")
	await click("WorkshopRail1")
	await capture("48-workshop-market.png")
	await click("Tab2")
	expect(app.pages.workshop_mode < 0 and find_button("BagTab") != null,"top bag tab closes the shop")
	await click("WorkshopRail1")
	await click("BuyCatalyst0")
	await click("WorkshopConfirm")
	expect(game.s.catalysts[0] == 1,"buying catalyst works through the shop")
	await click("WorkshopRail2")
	await capture("49-workshop-craft.png")
	await click("Tab2")
	expect(app.pages.workshop_mode < 0 and find_button("BagTab") != null,"top bag tab closes crafting")
	await click("WorkshopRail2")
	var picker := app.find_child("WorkshopType",true,false) as OptionButton
	picker.select(picker.get_item_index(3))
	picker.item_selected.emit(picker.get_item_index(3))
	await process_frame
	await click("CraftSubmit")
	await click("WorkshopConfirm")
	var forged: Array = game.s.bag.filter(func(entry): return entry.get("origin","") == "craft")
	expect(forged.size() == 1 and forged[0].slot == 3 and game.s.catalysts[0] == 0,"craft UI respects chosen equipment type and spends the purchased catalyst")
	await click("WorkshopRail1")
	await click("MarketGear")
	expect(find_button("BuyWorkshopGear") != null,"market opens its equipment catalog")
	var shop_picker := app.find_child("WorkshopType",true,false) as OptionButton
	shop_picker.select(shop_picker.get_item_index(100))
	shop_picker.item_selected.emit(shop_picker.get_item_index(100))
	await process_frame
	await click("BuyWorkshopGear")
	await click("WorkshopConfirm")
	expect(game.s.bag.any(func(entry): return entry.get("origin","") == "shop"),"shop purchase with random type arrives in the bag")
	await click("WorkshopReturn")
	expect(find_button("BagTab") != null,"workshop returns to regular bag")
	expect(app.find_child("WorkshopRailFrame",true,false) != null,"the three workshop shortcuts share a decorated frame")
	game.s.fragments[0] = 100
	app.paint()
	await click("InventorySort")
	await click("SortByPower")
	var sorted_cells: Dictionary = game.bag_cells()
	var large_stack_visible := false
	for index: int in sorted_cells:
		var entry: Dictionary = sorted_cells[index]
		if entry.get("kind") == "fragments" and entry.count == 99:
			var cell: Node = app.find_child("SupplyCell%d" % index,true,false)
			large_stack_visible = cell != null and cell.get_node("StackCount").text == "×99"
	expect(sorted_cells[0].has("kind") and large_stack_visible,"bag sorts material stacks first and displays their stack count")
	await capture("50-bag-stacks.png")
	await click("InventorySort")
	expect(find_button("SortByType") != null,"sorting can switch between strength and type")
	await click("SortByType")
	fixture_roster(game,Game.C.HERO_IDS.size())
	game.s.partySlots = [Game.C.KLIN,Game.C.KNIGHT,Game.C.LINA]
	game.selected = Game.C.LINA
	game.restore_party()
	game.s.stage = 1
	game.spawn_enemy()
	game.s.cycle = 1.0
	reach_contact(game)
	app.switch_page(0)
	app.paint()
	await process_frame
	expect(find_button("Hero6") != null and find_button("Hero7") != null and find_button("Skill18").visible and find_button("Skill23").visible,"Lina and Klin display alongside the knight with working HUD slots")
	await capture("52-lina-and-klin.png")
	game.select_hero(Game.C.KLIN)
	app.pages.refresh(true)
	await process_frame
	await capture("53-klin.png")
	game.s.hardcore = true
	game.s.hardcoreUnlocked = true
	game.s.cleared[9] = true
	await click("Tab3")
	await click("Difficulty")
	expect(not find_button("AbyssOption").disabled,"Abyss is visible after the hardcore campaign")
	expect(not find_button("HellOption").disabled,"Hell unlocks after the hardcore campaign")
	await click("HellOption")
	expect(game.s.hell and game.s.stage == 0 and app.stage.text.begins_with("Ад") and app.find_child("HellCorruption",true,false) != null,"Hell has a separate route and a distinct map overlay")
	await capture("hell-map.png")
	await click("Difficulty")
	await click("AbyssOption")
	game.tick(2.0)
	app.paint()
	await process_frame
	expect(game.s.abyss and game.s.enemy.b and app.stage.text.begins_with("Бездна") and app.stage_effect.art == app.ABYSS_ART,"Abyss map switches to a purple boss-only HUD")
	await capture("55-abyss.png")
	var abyss_activity: Dictionary = app.discord_presence.activity()
	expect(abyss_activity.details.contains("Бездна") and abyss_activity.state.contains("Боссов"),"Discord shows Abyss boss statistics")
	await click_button(app.farm)
	expect(not game.s.abyssActive and not app.summon.disabled,"stopping an Abyss run makes the next attempt available")
	await click("Tab6")
	expect("Бездна" in app.find_child("ProfileStats",true,false).text and "Профиль · Ур." in app.find_child("ProfileStats",true,false).text,"profile shows independent level and Abyss record")
	await capture("56-profile.png")
	game.set_difficulty(true)
	game.s.worldEventHour = floori(Time.get_unix_time_from_system()/3600.0)
	game.s.worldEventZone = 2
	game.s.worldEventKind = 1
	app.paint()
	await click("Tab3")
	expect(app.find_child("WorldEventRibbon",true,false) != null and app.pages.map_buttons[2].find_child("WorldEventMarker",true,false) != null,"map shows the event timer and marks its location")
	await capture("57-map-event.png")
	game.s.partySlots = [Game.C.KLIN,Game.C.RUNEMAGE,Game.C.LINA]
	game.restore_party()
	game.s.klinHP = 0.0
	game.s.linaHP = 0.0
	game.s.runemageHP = 0.0
	game.s.rest = 3.0
	app.battle.down_age.fill(.65)
	app.paint()
	await capture("58-rest-poses.png")
	game.reset()
	game.prepare_starter_selection()
	app.begin_starter_selection()
	app.paint()
	expect(app.pages.page == 4 and is_instance_valid(find_button("StarterGuideContinue")),"starter selection opens the hero roster and the centered guide")
	await capture("63-first-hero-guide.png")
	await click("StarterGuideContinue")
	await click("RecruitHero10")
	await click("ConfirmRecruitHero")
	expect(game.s.partySlots == [Game.C.NOON,-1,-1] and app.pages.page == 0 and find_button("Tab4").disabled,"choosing Noon starts the campaign and locks the extra hero tab")
	game.s.profileXp = 300
	app.paint()
	expect(not find_button("Tab4").disabled,"the roster opens again at profile level three")
	ui_finished = true

func test_new_heroes() -> void:
	var game := Game.new()
	fixture_roster(game,6)
	game.s.partySlots = [Game.C.SUCCUBUS,Game.C.RUNEMAGE,-1]
	game.s.stage = 2
	game.s.attempt = true
	game.spawn_enemy()
	var archer: Dictionary = game.s.enemy
	archer.b = false
	archer.x = 175.0
	var guard: Dictionary = archer.duplicate()
	guard.species = 0
	guard.ordinal = 1
	guard.x = 126.0
	game.s.enemies.append(guard)
	game.sync_enemies()
	game.s.heroX[Game.C.SUCCUBUS] = 100.0
	game.s.heroX[Game.C.RUNEMAGE] = 40.0
	game.s.cycle = 1.0
	expect(game.can_cast(12),"succubus can reach ranged enemy with whip")
	game.cast_skill(12)
	expect(archer.x == 125 and archer.stun > 0,"hook moves and stuns the archer")
	game.cast_skill(13)
	expect(game.s.enemies.size() == 1 and not game.charmed.is_empty() and game.charmed.max < archer.max and game.charmed.atk < archer.atk,"charm converts an enemy with reduced health and damage")
	var initial: float = guard.hp
	game.cast_skill(14)
	expect(game.charmed.buff > 0 and guard.hp < initial,"whip harms hostile enemies and buffs the converted ally")
	game.s.succubusHP = 200
	game.cast_skill(16)
	var shield: float = game.rune_guard.get("amount",0)
	game.take_hit(Game.C.SUCCUBUS,90.0/Game.C.ENEMY_DAMAGE_SCALE,false,false)
	expect(shield > game.rune_guard.amount and game.s.succubusHP == 200,"protection absorbs damage to the weakest ally")
	game.cast_skill(15)
	game.cast_skill(17)
	initial = guard.hp
	game.hit_target(guard,100,true,false,Game.C.SUCCUBUS,0.0)
	expect(is_equal_approx(initial-guard.hp,118) and game.s.succubusHP > 200,"hunt amplifies hits and blood heals the attacker")
	initial = guard.hp
	game.hit_target(guard,100,true,false,Game.C.SUCCUBUS,0.0)
	expect(is_equal_approx(initial-guard.hp,100),"hunt has a shared proc cooldown")
	var restored := Game.new()
	expect(Save.new().install(restored,game.s.duplicate(true)) and restored.s.partySlots == game.s.partySlots and restored.s.succubusCD[0] > 0,"both new heroes and their cooldowns survive save import")
func test_loot_and_upper_talents() -> void:
	var game := Game.new()
	fixture_roster(game,Game.C.HERO_IDS.size())
	game.s.gold = 3_000_000
	for hero in range(Game.C.HERO_IDS.size()):
		game.s[Game.POINT_KEYS[hero]] = 28
		expect(not game.can_rank(hero,8),"tier IV starts locked")
		for node in [0,3,5,8]:
			for _rank in range(5):
				expect(game.buy_talent(hero,node),"buy ranks through five-tier tree")
		var definition: Array = Game.C.UPPER_TALENTS[hero][3]
		var before: float = game.stats(hero)[definition[1]]
		expect(game.buy_talent(hero,11) and game.stats(hero)[definition[1]] > before,"tier V modifies stats for every hero")
	var restored := Game.new()
	expect(Save.new().install(restored,game.s.duplicate(true)) and restored.rank(Game.C.RUNEMAGE,11) == 1 and restored.talent_refund(Game.C.RUNEMAGE) == 129412,"new ranks and actual talent costs survive save reload")
	expect(restored.points(Game.C.RUNEMAGE) == 0 and restored.spent_talent_points(Game.C.RUNEMAGE) == 28 and restored.respec(Game.C.RUNEMAGE) and restored.points(Game.C.RUNEMAGE) == 28,"upper ranks cost additional points and refund only the points paid")
	var old := Game.new()
	expect(Save.new().install(old,{"skills":[2,0,0,0,0],"knightExtra":[1,0,0],"gold":0}) and old.talent_refund(0) == 6840,"older builds estimate talent spend from stored ranks")
	expect(old.respec(0) and old.s.gold == 6840 and old.spent_talent_points(0) == 0,"older save can reset with empty wallet")

	game = Game.new()
	game.s.auto = false
	game.s.cleared.fill(true)
	game.s.stage = 9
	for _attempt in range(6):
		game.loot(true)
	expect(game.s.bag.size() == 6,"six repeat boss kills yield six items with bag space")
	var normal_power := game.item_power_scale(9,1)
	game.s.hardcore = true
	game.s.stage = 0
	game.s.bag.clear()
	for _attempt in range(20):
		game.loot(false,1.0)
	expect(game.loot_odds(false,0) == 0 and game.item_power_bounds(0,1).x > normal_power,"hardcore starts at late-normal power and excludes common gear")
	expect(game.s.bag.size() == 20 and game.s.bag.all(func(item): return item.q >= 1 and item.power >= game.item_power_bounds(0,item.q).x),"hardcore drop generator matches preview bounds")

func test_skill_copy() -> void:
	var game := Game.new()
	fixture_roster(game,3)
	game.s.partySlots = [Game.C.KNIGHT,Game.C.GUNNER,Game.C.PRIEST]
	game.s.hp = 0.0
	game.spawn_enemy()
	game.s.hp = 0.0
	game.s.cycle = 1.0
	game.cast_skill(4)
	expect(game.s.blessTarget == Game.C.GUNNER and is_equal_approx(game.blessing(Game.C.GUNNER),1.25),"blessing selects the living hero on the front occupied line")
	expect(is_equal_approx(game.priest_healing(),71.5) and "15%" in Game.C.skill_description(3) and "85%" in Game.C.skill_description(3),"healing text and combat use the same coefficients")
	expect("самой передней занятой линии" in Game.C.skill_description(4),"blessing tooltip names the actual target")
	for index in range(Game.C.ACTIVE.size()):
		if index in Game.C.PASSIVE_SKILLS:
			expect(Game.C.skill_description(index).begins_with("Пассивно"),"passive skill descriptions omit a cooldown")
		else:
			expect(Game.C.skill_description(index).ends_with("· %d сек." % Game.C.COOLDOWNS[index]),"skill descriptions get cooldowns from combat data")
	expect("10% → 11,3%" in Game.C.talent(Game.C.KNIGHT,13)[1] and "12% → 14%" in Game.C.talent(Game.C.ASSASSIN,0)[1],"flat chances show a before-and-after example")

func test_workshop() -> void:
	var game := Game.new()
	fixture_roster(game,6)
	game.s.gold = 10_000_000
	var epic := item("epic-test",3,"shared",41)
	epic.q = 2
	var pinned := item("pinned-test",4,"shared",22)
	pinned.pinned = true
	var common := item("plain-test",3,"shared",11)
	common.q = 0
	game.s.bag = [common,epic,pinned]
	var quote := game.salvage_quote(["plain-test","epic-test","plain-test","pinned-test"])
	expect(quote.ids.size() == 2 and quote.fragments == [2,0,4,0],"dismantling uses rarity and excludes pinned gear and duplicate IDs")
	var stale := quote.duplicate(true)
	stale.gold += 1
	var before: int = game.s.gold
	expect(not game.salvage_equipment(stale) and game.s.bag.size() == 3 and game.s.gold == before,"stale dismantle cannot remove items or spend gold")
	expect(game.salvage_equipment(quote) and game.s.bag.size() == 1 and game.s.bag[0].id == "pinned-test" and game.s.gold == before-quote.gold,"bulk dismantle charges exact gold and preserves pinned gear")
	expect(not game.salvage_equipment(quote) and game.s.fragments == [2,0,4,0],"completed dismantle cannot be charged twice")
	var hero := Game.C.SUCCUBUS
	var craft_price := game.workshop_price("craft",2)
	expect(game.workshop_equipment("craft",hero,0,2,craft_price,0).is_empty(),"craft requires resources")
	game.s.fragments[2] = game.FRAGMENTS_TO_CRAFT[2]
	var catalyst := game.workshop_price("catalyst",2)
	expect(game.market_buy_supply("catalyst",2,catalyst),"merchant sells matching rarity catalyst")
	before = game.s.gold
	var crafted := game.workshop_equipment("craft",hero,0,2,craft_price,0)
	expect(not crafted.is_empty() and crafted.origin == "craft" and crafted.owner == "succubus" and crafted.slot == 0 and crafted.q == 2,"crafting makes the chosen hero weapon and rarity")
	expect(game.s.gold == before-craft_price and game.s.fragments[2] == 0 and game.s.catalysts[2] == 0,"craft consumes gold, fragments and one catalyst exactly")
	var store := Save.new()
	var copy := Game.new()
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	expect(store.install(copy,loaded) and copy.s.fragments[0] == 2 and copy.bag_item_by_id(crafted.id).origin == "craft","old save schema round-trips workshop balances and provenance")
	expect(store.install(copy,{"v":1,"gear":[],"bag":[]}) and copy.s.fragments == [0,0,0,0] and copy.s.catalysts == [0,0,0,0],"old saves get empty workshop materials")
	expect(game.market_buy_supply("seal",0,game.workshop_price("seal")) and game.s.seals == 1 and game.seal_cell() >= 0,"first bought boss seal reserves an inventory cell")
	var market := game.workshop_equipment("gear",0,-1,1,game.workshop_price("gear",1),0)
	expect(not market.is_empty() and market.origin == "shop" and market.q == 1,"merchant random equipment rolls in the selected rarity")
	before = game.s.gold
	while game.used() < game.capacity():
		game.s.bag.append(item("fill%d" % game.used(),3,"shared",3))
	expect(game.workshop_equipment("gear",0,3,1,game.workshop_price("gear",1),0).is_empty() and game.s.gold == before,"full bag rejects a purchase without charging it")
	expect(game.market_buy_supply("seal",0,game.workshop_price("seal")) and game.s.seals == 2,"existing seals stack even with a full bag")

func test_inventory_stacks_and_sort() -> void:
	var game := Game.new()
	game.s.gold = 10_000_000
	game.s.fragments[0] = 100
	game.s.catalysts[2] = 99
	game.s.seals = 100
	var helmet := item("helmet",3,"shared",89)
	var weapon := item("weapon",0,"knight",34)
	weapon.pinned = true
	game.s.bag = [weapon,helmet]
	var cells := game.bag_cells()
	expect(game.used() == 7 and cells.size() == 7,"resources and seal stacks each occupy real inventory cells")
	var fragment_stacks: Array = cells.values().filter(func(entry): return entry.get("kind") == "fragments")
	expect(fragment_stacks.size() == 2 and fragment_stacks[0].count == 99 and fragment_stacks[1].count == 1,"100 fragments appear as stacks of 99 and one")
	var seals: Array = cells.values().filter(func(entry): return entry.get("kind") == "seal")
	expect(seals.size() == 2 and seals[0].count + seals[1].count == 100 and seals[0].count <= 99 and seals[1].count <= 99,"seal stacks are capped at 99")
	var from: int = fragment_stacks[0].cell
	expect(game.move_inventory_stack(from,20,"fragments") and game.bag_cells()[20].count == 99,"physical stack can be moved without losing its quantity")
	var store := Save.new()
	var copy := Game.new()
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	expect(store.install(copy,loaded) and copy.bag_cells()[20].count == 99 and copy.used() == 7,"resource stack positions survive save and load")
	loaded.erase("supplySlots")
	expect(store.install(copy,loaded) and copy.used() == 7 and copy.s.fragments[0] == 100,"existing material counters migrate into stacks without losing counts")
	game.sort_inventory(false)
	cells = game.bag_cells()
	expect(cells[0].has("kind") and cells[5].id == "helmet" and cells[6].id == "weapon","strength sort places all supplies first, then strongest gear")
	game.sort_inventory(true)
	cells = game.bag_cells()
	expect(cells[5].id == "weapon" and cells[6].id == "helmet" and cells[5].pinned,"type sort groups slot types and preserves pinned items")
	while game.used() < game.capacity():
		game.s.bag.append(item("stack-fill-%d" % game.used(),4,"shared",5))
	var before: int = game.s.gold
	expect(not game.market_buy_supply("catalyst",2,game.workshop_price("catalyst",2)) and game.s.gold == before and game.s.catalysts[2] == 99,"full bag rejects purchase crossing a stack boundary without charging")
	expect(game.market_buy_supply("seal",0,game.workshop_price("seal")) and game.s.seals == 101,"a full bag can add to an existing partial stack")
	var zone := game.workshop_zone()
	game.s.fragments[0] = game.FRAGMENTS_TO_CRAFT[0]
	game.s.catalysts[0] = 1
	expect(not game.workshop_equipment("craft",0,3,0,game.workshop_price("craft",0),zone).is_empty(),"craft can use the space freed by consumed ingredients")

func test_archer_formation() -> void:
	var game := Game.new()
	var archer := Game.C.ARCHER
	var priest := Game.C.PRIEST
	fixture_roster(game,Game.C.HERO_IDS.size())
	game.s.partySlots = [0,priest,archer]
	roll_pack(game,1)
	game.s.enemy.x = 250.0
	game.s.enemy.stun = 1.0
	game.s.heroX[archer] = 45.0
	game.s.heroX[priest] = 45.0
	for _step in range(25):
		game.advance_positions(.1,game.living_party())
	expect(game.hero_in_range(archer) and game.hero_in_range(priest) and
		game.hero_x(archer)-game.hero_x(priest) >= 24.0,"archer engages in front of the priest with a visible gap")

func test_archer_and_swordsman() -> void:
	var game := Game.new()
	var archer := Game.C.ARCHER
	var swordsman := Game.C.SWORDSMAN
	var store := Save.new()
	var old := Game.fresh()
	old.heroUnlocked = old.heroUnlocked.slice(0,8)
	old.upperTalents = old.upperTalents.slice(0,8)
	old.meta.slots = 8
	expect(store.install(game,old) and game.s.heroUnlocked.size() == Game.C.HERO_IDS.size() and not game.available(archer),"old saves preserve their roster and gain locked hero slots")
	game.s.gold = 200000
	expect(game.buy_legacy("slots",0) and game.buy_legacy("slots",0) and game.legacy_price("slots",0) > 0,"legacy lets a full ten-hero roster unlock more heroes")
	expect(game.recruit_hero(archer) and game.recruit_hero(swordsman) and game.s.partySlots == [0,archer,swordsman],"both new heroes can occupy the normal battle slots")
	game.s.auto = false
	for hero in [archer,swordsman]:
		game.s.fragments[2] = game.FRAGMENTS_TO_CRAFT[2]
		game.s.catalysts[2] = 1
		var weapon := game.workshop_equipment("craft",hero,0,2,game.workshop_price("craft",2),game.workshop_zone())
		expect(weapon.get("owner") == Game.C.HERO_IDS[hero] and game.equip(weapon.id,hero),"new weapon crafts and equips for its intended hero")
		expect(Game.C.talent(hero,13).size() == 3 and game.buy_talent(hero,0),"new hero has all talent tiers and can learn a first talent")
	var seen := {}
	game.rng.seed = 88210
	for _drop in range(500):
		game.loot(true,1.0)
		var rolled: Dictionary = game.s.bag.pop_back()
		seen[rolled.owner] = true
	expect(seen.has("archer") and seen.has("swordsman"),"boss drop pool contains both new weapon families")
	roll_pack(game,2)
	game.s.cycle = 1.0
	for enemy: Dictionary in game.s.enemies:
		enemy.x = 170.0
		enemy.hp = 100000.0
		enemy.max = 100000.0
	game.s.heroX[archer] = 170.0-Game.C.ATTACK_RANGES[archer]+1.0
	game.s.heroX[swordsman] = 140.0
	var front: Dictionary = game.s.enemies[0]
	var back: Dictionary = game.s.enemies[1]
	var before: float = front.hp+back.hp
	for skill in range(24,30):
		expect(game.can_cast(skill),"new skill %d uses its correct cooldown bank and range" % skill)
		game.cast_skill(skill)
		expect(game.cooldown(skill) > 0,"new skill starts its cooldown")
	expect(front.hp < 100000 and back.hp < 100000 and front.hp+back.hp < before and front.stun > 0,"new heroes deal real area damage and the archer stuns enemies")
	expect(game.sword_guard > 0,"swordsman stance is active after casting")
	var starting_hp: float = game.s.swordsmanHP
	game.take_hit(swordsman,50,false,false)
	var guarded: float = starting_hp-game.s.swordsmanHP
	game.s.swordsmanHP = starting_hp
	game.tick_new_hero_effects(5.0)
	game.take_hit(swordsman,50,false,false)
	expect(guarded < starting_hp-game.s.swordsmanHP and game.sword_guard == 0,"stance reduces damage and wears off")
	var restored := Game.new()
	expect(store.install(restored,JSON.parse_string(JSON.stringify(game.s))) and restored.s.partySlots == [0,archer,swordsman] and restored.gear(swordsman)[0] != null,"new heroes, equipment and cooldown data survive save round-trip")

func test_noon_and_ren() -> void:
	var game := Game.new()
	var noon := Game.C.NOON
	var ren := Game.C.SAMURAI
	fixture_roster(game,Game.C.HERO_IDS.size())
	game.s.partySlots = [ren,noon,-1]
	game.s.auto = false
	roll_pack(game,2)
	game.s.cycle = 1.0
	game.s.heroX[ren] = 45.0
	game.s.heroX[noon] = 30.0
	for foe: Dictionary in game.s.enemies:
		foe.hp = 10000.0
		foe.max = 10000.0
		foe.x = 280.0+10.0*foe.ordinal
	var front: Dictionary = game.s.enemies[0]
	var back: Dictionary = game.s.enemies[1]
	expect(game.can_cast(30) and game.can_cast(32) and not game.can_cast(35),"the beam and rage work from range and bleeding is passive")
	var damage: float = game.stats(noon).damage
	game.cast_skill(32)
	expect(game.stats(noon).damage > damage and game.noon_rage > 0,"rage increases damage and keeps a status timer")
	game.cast_skill(30)
	game.tick_strike_sequences(.20)
	expect(front.hp == 10000 and back.hp == 10000 and game.hero_channeling(noon),"the beam has a real windup")
	game.tick_strike_sequences(.10)
	var first_tick: float = front.hp
	expect(first_tick < 10000 and back.hp < 10000 and front.burn_time == 3.0,"the beam damages and ignites the full pack")
	game.tick_strike_sequences(1.35)
	expect(front.hp < first_tick and game.noon_beam.is_empty() and not game.can_cast(31),"the remaining pulses hit during the channel")
	var scorched: float = front.hp
	game.tick_burns(3.0)
	expect(front.burn_time == 0.0 and is_equal_approx(scorched-front.hp,front.burn_power*3),"the burn deals three timed ticks")
	game.cast_skill(33)
	for turn in range(4):
		game.tick_strike_sequences(.16)
	expect(front.bleed_stacks == 2 and back.bleed_stacks == 2,"Ren strikes twice on each target")
	game.tick_strike_sequences(.16)
	game.cast_skill(34)
	game.tick_strike_sequences(.16)
	expect(front.bleed_stacks == 2 and back.bleed_stacks == 2,"Ren winds up before hitting")
	game.tick_strike_sequences(.68)
	expect(front.bleed_stacks == 3 and back.bleed_stacks == 3 and is_equal_approx(game.hero_x(ren),45.0),"the dash adds a wound per enemy and keeps Ren's formation slot")
	var remaining: float = front.hp
	game.tick_bleeds(1.0)
	expect(front.hp < remaining and front.bleed_stacks == 3,"bleeding ticks without applying a new stack")
	var store := Save.new()
	var copy := Game.new()
	var equipment := game.roll_equipment(noon,0,3,2)
	game.s.bag.append(equipment)
	expect(store.install(copy,JSON.parse_string(JSON.stringify(game.s))) and copy.s.partySlots == [ren,noon,-1] and copy.s.bag[0].new,"new heroes and the unread flag survive saving")
	var blast := Game.new()
	fixture_roster(blast,Game.C.HERO_IDS.size())
	blast.s.partySlots = [noon,-1,-1]
	blast.s.stage = 4
	roll_pack(blast,3)
	blast.s.cycle = 1.0
	blast.s.heroX[noon] = 110.0
	var pack: Array = blast.s.enemies.duplicate()
	for index in range(pack.size()):
		pack[index].hp = 10000.0
		pack[index].x = [180.0,215.0,242.0][index]
	blast.cast_skill(31)
	blast.tick_strike_sequences(.30)
	expect(pack[0].hp < pack[1].hp and pack[1].hp < 10000.0 and pack[2].hp == 10000.0,"fireball damages nearby enemies and respects its area radius")

func test_starter_choice() -> void:
	var game := Game.new()
	var store := Save.new()
	game.prepare_starter_selection()
	game.tick(600.0)
	expect(game.living_party().is_empty() and game.hero_choices() == 1 and game.s.profileXp == 0 and game.s.enemy == null,"the new run waits until the starter is picked")
	var restored := Game.new()
	expect(store.install(restored,JSON.parse_string(JSON.stringify(game.s))) and restored.s.starterPending and not restored.available(Game.C.KNIGHT),"a pending starter survives reload without injecting a knight")
	expect(restored.recruit_hero(Game.C.SAMURAI) and restored.selected == Game.C.SAMURAI and restored.hero_choices() == 0 and not restored.s.starterPending,"the first choice is spent on exactly one hero")
	expect(store.install(game,JSON.parse_string(JSON.stringify(restored.s))) and game.s.partySlots == [Game.C.SAMURAI,-1,-1] and not game.available(Game.C.KNIGHT),"a non-knight starter survives save and load")
	game.s.meta.slots += 1
	expect(game.recruit_hero(Game.C.KNIGHT),"a player may recruit the knight later")

func test_lina_klin_and_recruitment() -> void:
	var game := Game.new()
	var lina := Game.C.LINA
	var klin := Game.C.KLIN
	game.s.gold = 10_000_000
	expect(game.buy_legacy("slots",0) and game.buy_legacy("slots",0) and game.hero_choices() == 2 and game.party_capacity() == 1,"legacy grants points without preselecting a hero")
	expect(game.recruit_hero(klin) and game.recruit_hero(lina) and not game.recruit_hero(1) and game.hero_choices() == 0,"any two heroes can be picked before the priest")
	expect(game.s.partySlots == [0,klin,lina],"new recruits can fill at most three party positions")
	var restored := Game.new()
	expect(Save.new().install(restored,JSON.parse_string(JSON.stringify(game.s))) and restored.available(lina) and restored.available(klin) and not restored.available(1),"nonsequential recruits survive saving and loading")
	var historical := Game.fresh()
	historical.erase("heroUnlocked")
	historical.meta.slots = 6
	historical.partySlots = [5,4,0]
	expect(Save.new().install(restored,historical) and restored.available(5) and not restored.available(lina) and restored.s.partySlots == [5,4,0],"legacy migration preserves old unlocked heroes and lineup")
	game.spawn_enemy()
	game.s.cycle = 1.0
	game.s.klinHP = 100.0
	var total: float = game.s.hp+game.s.linaHP+game.s.klinHP
	expect(game.can_cast(18),"Lina can link the whole living party")
	game.cast_skill(18)
	game.take_hit(0,40.0,false,false)
	var loss: float = total-game.s.hp-game.s.klinHP-game.s.linaHP
	expect(game.lina_link_members().size() == 3 and loss > 0 and is_equal_approx(loss/3.0,100.0-game.s.klinHP) and loss < 24.0*Game.C.ENEMY_DAMAGE_SCALE,"linked damage is split after mitigation with 40% group reduction")
	game.tick_new_hero_effects(5.1)
	expect(game.lina_link_members().is_empty(),"the thread expires after five seconds")
	game.s.hp = 150.0
	game.s.klinHP = game.stats(klin).health
	game.cast_skill(19)
	game.take_hit(0,120.0/Game.C.ENEMY_DAMAGE_SCALE,false,false)
	var hurt: float = game.s.hp
	game.tick_support_and_shield(2.05,game.living_party())
	expect(game.s.hp > hurt and game.lina_echo.is_empty(),"delayed heal restores a fraction of actual health lost")
	game.tick_support_and_shield(2.6,game.living_party())
	expect(game.meter.rates(game.meter_time)[game.Meter.HEALING] > 0,"Lina passive and echo are credited in the healing meter")
	game.restore_party()
	var hull: float = game.s.klinHP
	var maximum := game.klin_shield_max()
	game.take_hit(klin,45.0/Game.C.ENEMY_DAMAGE_SCALE,false,false)
	expect(game.s.klinHP == hull and game.klin_shield() < maximum,"active energy field absorbs hits before the hull")
	game.take_hit(klin,250.0/Game.C.ENEMY_DAMAGE_SCALE,false,false)
	expect(game.klin_shield() == 0 and game.s.klinHP < hull and game.s.klinReboot > 0,"shield break passes excess damage and triggers the armor frame")
	game.tick_support_and_shield(3.0,game.living_party())
	expect(game.klin_shield() > 0 and game.s.klinReboot == 0,"emergency frame reboots part of broken field")
	var after_reboot := game.klin_shield()
	game.cast_skill(21)
	expect(game.klin_shield() > after_reboot and game.s.klinGuard > 0,"defensive skill restores and reinforces the shield")
	reach_contact(game)
	game.s.klinCD[1] = 0.0
	var enemy_hp: float = game.s.enemy.hp
	game.cast_skill(22)
	expect(game.s.enemy == null or game.s.enemy.hp < enemy_hp,"Klin's wave uses normal battle damage path")
	game.set_debug_multiplier(0,2.0)
	game.set_debug_multiplier(1,0.0)
	game.set_debug_multiplier(2,3.0)
	expect(game.s.debugModifiers == [2.0,0.0,3.0] and game.equipment_drop_chance(true) == 0,"debug sliders scale independent combat systems")
	game.restore_party()
	var hp: float = game.s.hp
	game.take_hit(0,40.0,false,false)
	var doubled: float = hp-game.s.hp
	game.restore_party()
	game.set_debug_multiplier(0,1.0)
	game.take_hit(0,40.0,false,false)
	expect(is_equal_approx(doubled,2*(hp-game.s.hp)),"incoming modifier actually doubles damage after stable mitigation")
	var price := game.workshop_price("craft",0)
	game.s.fragments[0] = game.FRAGMENTS_TO_CRAFT[0]
	game.s.catalysts[0] = 1
	var spindle := game.workshop_equipment("craft",lina,0,0,price,game.workshop_zone())
	expect(spindle.get("owner") == "lina" and Game.C.item_icon(klin,1) == "klin_projector","new weapons use the shared craft and item catalog")
	game.set_debug_multiplier(1,1.0)
	game.s.auto = false
	game.rng.seed = 18172
	var owners := {}
	for index in range(200):
		game.s.bag.clear()
		game.loot(true,1.0)
		owners[game.s.bag[0].owner] = true
	expect(owners.has("lina") and owners.has("klin"),"both weapon families can roll in boss loot")
	var standalone := Game.new()
	standalone.set_debug_multiplier(1,0.0)
	standalone.win_battle(false)
	var base_reward: int = standalone.s.gold
	standalone.s.gold = 0
	standalone.set_debug_multiplier(2,3.0)
	standalone.win_battle(false)
	expect(standalone.s.gold == base_reward*3,"gold modifier scales battle rewards")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(standalone.s))
	expect(Save.new().install(restored,saved) and restored.s.debugModifiers == [1.0,0.0,3.0],"debug modifiers survive reload")
	# Let the new party advance through contact, casts and enemy attacks through the normal tick.
	game.restore_party()
	game.s.stage = 1
	game.s.kills = 0
	game.spawn_enemy()
	var elapsed: float = game.s.time
	for step in range(160):
		game.tick(Game.STEP)
	expect(game.s.time > elapsed+10 and (game.cooldown(20) > 0 or game.cooldown(22) > 0 or game.s.total > 0),"new party fights through the normal combat tick")

func test_abyss_and_profile() -> void:
	var game := Game.new()
	expect(game.profile_level() == 1 and not game.enter_abyss(),"fresh profile starts at level one and Abyss is locked")
	var timed := Game.new()
	for level in range(1,12):
		var duration := 60.0*(level+4)
		timed.advance_profile(duration-.1)
		expect(timed.profile_level() == level,"profile %d keeps the whole scheduled interval" % level)
		timed.advance_profile(.1)
		expect(timed.profile_level() == level+1,"profile %d advances at the scheduled time" % (level+1))
	var partial := Game.new()
	partial.s.paused = true
	partial.tick(Game.STEP)
	expect(partial.s.profileXpFraction == 0.0,"paused gameplay earns no profile experience")
	partial.s.paused = false
	partial.tick(Game.STEP)
	var profile_save := Save.new()
	var reloaded := Game.new()
	expect(profile_save.install(reloaded,partial.s.duplicate(true)) and is_equal_approx(reloaded.s.profileXpFraction,partial.s.profileXpFraction) and partial.s.profileXpFraction > 0,"sub-point profile experience survives save and load")
	profile_save.simulate_offline(reloaded,1200.0)
	expect(reloaded.profile_level() == 2 and is_equal_approx(reloaded.s.profileXpFraction,200.0/360.0*Game.STEP),"twenty offline minutes grant five minutes of profile experience")
	game.s.profileXp = 100
	expect(game.profile_level() == 2 and game.profile_level_progress() == 0 and game.hero_level(0) == 1,"profile threshold advances independently from heroes")
	game.s.hardcore = true
	game.s.hardcoreUnlocked = true
	game.s.stage = 9
	game.s.frontier = 9
	game.s.cleared[9] = true
	game.s.done = true
	game.s.seals = 2
	game.s.auto = false
	expect(game.enter_abyss() and game.s.abyssActive and game.s.seals == 2,"completed hardcore opens a boss run without a seal")
	game.tick(1.3)
	var first: Dictionary = game.s.enemy.duplicate()
	expect(first.b and first.max > Game.C.encounter_health(9,true,true) and game.s.enemies.size() == 1,"Abyss starts above hardcore and only spawns a boss")
	game.strike(first.hp*3,0,1,true,true)
	expect(game.s.abyssWave == 1 and game.s.profileXp == 100 and game.s.profileXpFraction > 0 and game.s.kills == 0 and game.s.seals == 2,"Abyss victory advances the wave while profile experience tracks active time")
	var hell := Game.new()
	hell.s.hardcore = true
	hell.s.hell = true
	var first_drop: Dictionary = game.s.bag[0]
	var first_bounds := hell.item_power_bounds(8,first_drop.q)
	expect(first_drop.origin == "abyss" and first_drop.zone == 9 and first_drop.power >= first_bounds.x and first_drop.power <= first_bounds.y,"first Abyss boss drops Hell stage 9 equipment")
	game.tick(1.3)
	expect(game.s.enemy.b and game.s.enemy.atk > first.atk and game.s.enemy.max > first.max,"following Abyss boss gains health and attack")
	var elapsed: float = game.s.abyssElapsed
	var store := Save.new()
	var copy := Game.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game.s))
	expect(store.install(copy,saved) and copy.s.abyssActive and copy.s.abyssWave == 1 and is_equal_approx(copy.s.enemy.max,game.s.enemy.max),"ongoing Abyss encounter survives reload")
	expect(copy.s.bag[0].origin == "abyss","Abyss provenance survives reload")
	copy.strike(copy.s.enemy.hp*3,0,1,true,true)
	var second_drop: Dictionary = copy.s.bag[1]
	var second_bounds := hell.item_power_bounds(9,second_drop.q)
	expect(second_drop.origin == "abyss" and second_drop.zone == 10 and second_drop.power >= second_bounds.x and second_drop.power <= second_bounds.y,"second Abyss boss drops Hell stage 10 equipment")
	store.simulate_offline(copy,300.0)
	expect(is_equal_approx(copy.s.abyssElapsed,elapsed),"offline time does not inflate the Abyss record")
	game.s.hp = 0.0
	game.tick(.1)
	expect(not game.s.abyssActive and game.s.abyssBest > 0 and game.s.abyssBestBosses == 1,"wipe records duration and win count")
	expect(game.set_difficulty(true) and not game.s.abyss and game.s.done and game.s.stage == 9 and game.s.cleared[9],"leaving Abyss restores the completed hardcore campaign")
	var legacy := Game.fresh()
	legacy.erase("profileXp")
	legacy.total = 125
	expect(store.install(copy,legacy) and copy.profile_level() >= 2,"old wins seed profile experience during save migration")

func test_world_events() -> void:
	var game := Game.new()
	game.s.frontier = 5
	game.s.worldEventSeed = 42
	expect(game.update_world_event(50*3600.0) and game.s.worldEventZone <= game.s.frontier,"hourly event rolls an available location")
	var zone: int = game.s.worldEventZone
	var kind: int = game.s.worldEventKind
	expect(not game.update_world_event(50*3600.0+1800) and game.s.worldEventZone == zone and game.s.worldEventKind == kind and game.event_minutes_left(50*3600.0+1800) == 30,"the hourly choice and expiry stay stable within the hour")
	expect(game.update_world_event(51*3600.0) and game.s.worldEventZone != zone,"new hour selects a different accessible location")
	game.s.worldEventZone = 0
	game.s.worldEventKind = 1
	var boosted := game.equipment_drop_chance(false,0)
	game.s.worldEventKind = 0
	expect(is_equal_approx(boosted,2*game.equipment_drop_chance(false,0)) and game.equipment_drop_chance(true,0) == 1,"loot event doubles only applicable ordinary odds")
	var base := Game.new()
	game.win_battle(false)
	base.win_battle(false)
	expect(game.s.gold == roundi(base.s.gold*1.75),"gold event pays the promised bonus")
	var copy := Game.new()
	expect(Save.new().install(copy,JSON.parse_string(JSON.stringify(game.s))) and copy.s.worldEventHour == game.s.worldEventHour and copy.s.worldEventKind == game.s.worldEventKind,"current event survives save reload")

func test_auto_progress() -> void:
	var game := Game.new()
	game.rng.seed = 88421
	var bot := AutoProgress.new()
	var path := "user://ironbound_auto_test_%d.jsonl" % Time.get_ticks_usec()
	bot.start(game,path)
	game.s.paused = true
	expect(not bot.tick(60.0),"auto progress waits while the game is paused")
	game.s.paused = false
	for _step in range(24000):
		game.tick(Game.STEP)
		bot.tick(Game.STEP)
	expect(game.s.total >= 25 and game.s.profileXp >= 600 and game.spent_talent_points(0) > 0,"unattended combat earns experience, clears fights and buys talents")
	var streamed := FileAccess.get_file_as_string(path)
	expect(streamed.contains('"event":"talent"') and streamed.contains('"event":"legacy"') and streamed.contains('"reason"'),"robot writes reasons for talent and legacy decisions to its own file")
	expect(streamed.contains('"timer":"00:') and AutoProgress.timer_stamp(3697.0) == "01:01:37","robot journal includes the visible game timer")
	bot.stop()
	expect(not bot.tick(60.0) and FileAccess.get_file_as_string(path).contains('"event":"disabled"'),"disabled robot makes no further decisions and logs the stop")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var market := Game.new()
	market.rng.seed = 77
	market.s.profileUnlockFloor = 12
	market.s.gold = 5000000
	market.s.auto = false
	market.s.fragments[3] = 15
	bot.start(market,"")
	expect(bot.manage_workshop(0.0) and market.s.catalysts[3] == 0 and market.s.fragments[3] == 0 and market.s.bag.size() == 1,"robot buys a catalyst and crafts an upgrade through the workshop")
	expect(bot.equip_upgrades() and not market.s.auto,"robot equips gear without overwriting the player preference")
	market.gear(0)[7] = item("strong_amulet",7,"shared",90)
	market.s.bag.clear()
	for i in range(27):
		var spare := item("spare%d" % i,7,"shared",1)
		spare.q = 0
		spare.pinned = i == 0
		market.s.bag.append(spare)
	expect(bot.manage_bag() and market.s.fragments[0] > 0 and not market.bag_item_by_id("spare0").is_empty(),"robot salvages weak surplus and protects pinned items")
	market.s.fragments[0] = 99
	expect(bot.manage_bag() and not market.bag_item_by_id("spare0").is_empty(),"robot can sell weak surplus after reserving crafting materials")
	bot.observe(0.0)
	market.s.activeTime = 310.0
	market.s.friend_records.wipes += 2
	expect(bot.observe(310.0) and bot.strategy == 1,"repeated defeats switch the robot to a survival plan")
	market.s.stage = 1
	market.s.frontier = 1
	bot.recover_until_total = int(market.s.total)+10
	expect(not bot.manage_route(310.0) and market.s.stage == 1,"robot completes its recovery quota before trying the route")
	var cleanup := Game.new()
	cleanup.s.bag = [item("obsolete",7,"shared",1)]
	cleanup.s.bag[0].q = 0
	cleanup.gear(0)[7] = item("armor",7,"shared",30)
	bot.stop()
	bot.start(cleanup,"")
	expect(bot.manage_bag(35.0) and cleanup.s.bag.is_empty(),"robot cleans obsolete gear without waiting for a full bag")
	fixture_roster(cleanup,3)
	cleanup.gear(1)[7] = item("upgrade",7,"shared",80)
	expect(cleanup.transfer_upgrade(1,0,7) and cleanup.gear(0)[7].id == "upgrade" and cleanup.gear(1)[7].id == "armor","robot can move upgrades between heroes without needing a bag slot")
	bot.set_mode(AutoProgress.MODE_GOLD)
	cleanup.s.frontier = 3
	expect(bot.manage_gold_route(0.0) and cleanup.s.farmLock and cleanup.s.stage == 1,"gold mode begins a measured farm sample")
	cleanup.earned_combat_gold = 1500
	expect(bot.manage_gold_route(120.0) and bot.farm_rates[1] == 750.0 and cleanup.s.stage == 2,"gold mode records actual combat gold per minute and samples the next stage")
	bot.stop()
	var trial_game := Game.new()
	fixture_roster(trial_game,4)
	trial_game.s.partySlots = [0,1,2]
	trial_game.s.gunnerLevel = 42
	bot.set_mode(AutoProgress.MODE_CAMPAIGN)
	bot.start(trial_game,"")
	trial_game.s.activeTime = 110.0
	expect(not bot.manage_party() and bot.trial.is_empty(),"campaign keeps a healthy roster while progressing")
	bot.observe(110.0)
	trial_game.s.activeTime = 420.0
	expect(bot.observe(420.0) and bot.trial_pending,"stalled campaign schedules a new lineup trial")
	bot.strategy = 3
	var locked_slots: Array = trial_game.s.partySlots.duplicate()
	bot.set_party_locked(true)
	expect(not bot.manage_party() and trial_game.s.partySlots == locked_slots and bot.trial.is_empty(),"party lock prevents lineup changes and cancels trials")
	bot.set_party_locked(false)
	bot.trial_pending = true
	expect(bot.manage_party() and trial_game.active(3) and trial_game.hero_level(3) == 1,"bot tries a level-one damage dealer even during a double-support plan")
	trial_game.s.points = 12
	trial_game.s.gold = 5000
	expect(bot.spend_talents(8,0) and trial_game.spent_talent_points(0) > 1,"bot buys several talent ranks in one planning step")
	bot.stop()
	var recruiting := Game.new()
	fixture_roster(recruiting,3)
	recruiting.s.partySlots = [0,1,2]
	recruiting.s.profileUnlockFloor = 3
	recruiting.s.gold = 15000
	bot.start(recruiting,"")
	bot.observe(0.0)
	recruiting.s.activeTime = 310.0
	recruiting.s.friend_records.wipes = 2
	expect(bot.observe(310.0) and bot.trial_pending,"campaign seeks a recruit when defeats reveal a weak lineup and its bench is empty")
	expect(bot.manage_party() and bot.manage_party() and recruiting.s.heroUnlocked.count(true) == 4 and recruiting.party_capacity() == 3,"bot buys and spends a hero choice while keeping three battle slots")
	bot.stop()
	var budget := Game.new()
	fixture_roster(budget,3)
	budget.s.partySlots = [0,1,2]
	budget.s.profileUnlockFloor = 12
	budget.s.points = 3
	budget.s.priestPoints = 3
	budget.s.gunnerPoints = 3
	budget.s.gold = 5000000
	budget.s.fragments[3] = 15
	bot.start(budget,"")
	expect(bot.decide() and budget.points(0) == 0 and budget.points(1) == 0 and budget.points(2) == 0 and budget.s.fragments[3] == 15,"the bot buys active hero talents before a ready workshop recipe")
	expect(bot.decide() and budget.s.fragments[3] == 0,"crafting resumes after the active talents have been bought")
	budget.s.points = 1
	budget.s.gold = 1
	expect(bot.gold_after_talents() == 0,"the bot preserves gold when its next legal talent is temporarily unaffordable")

func test_hell_and_movement() -> void:
	var game := Game.new()
	expect(not game.set_difficulty(true,true),"Hell is locked before the hardcore clear")
	game.s.hardcoreUnlocked = true
	game.set_difficulty(true)
	game.s.frontier = 9
	game.s.stage = 8
	game.s.cleared[9] = true
	var hard_gold := game.gold_multiplier()
	var hard_xp := game.xp_multiplier()
	var item_power := game.item_power_scale(0,2)
	var drop := game.equipment_drop_chance(false,0)
	var legendary := game.loot_odds(true,3,0)
	var travel_speed := game.hero_move_speed(0)
	game.s.gold = 10000
	expect(game.buy_legacy("travel",0) and is_equal_approx(game.hero_move_speed(0),travel_speed*1.04),"movement legacy boosts actual approach speed")
	expect(game.set_difficulty(true,true) and game.s.stage == 0 and game.s.frontier == 0,"Hell starts with independent progress")
	expect(game.gold_multiplier() > hard_gold and game.xp_multiplier() > hard_xp and game.item_power_scale(0,2) > item_power and game.equipment_drop_chance(false,0) > drop and game.loot_odds(true,3,0) > legendary,"Hell yields better loot, gold and experience")
	game.s.kills = Game.route_goal(0,true)
	game.spawn_enemy()
	expect(game.s.enemy.b and game.s.enemy.max == roundf(Game.C.encounter_health(0,true,true)*6.0) and game.s.enemy.atk == roundf(Game.C.encounter_attack(0,true,true)*3.3),"Hell raises boss health and attack")
	var copy := Game.new()
	expect(Save.new().install(copy,JSON.parse_string(JSON.stringify(game.s))) and copy.s.hell and copy.s.enemy.max == game.s.enemy.max and copy.legacy_rank("travel",0) == 1,"Hell encounter and movement survive a save round-trip")
	expect(copy.set_difficulty(true) and not copy.s.hell and copy.s.stage == 8 and copy.s.cleared[9],"returning to hardcore restores its old route")
	for zone in [7,8,9]:
		game.clear_encounter()
		game.s.stage = zone
		game.s.frontier = zone
		game.s.kills = Game.route_goal(zone,true)
		game.s.seals = 1
		game.spawn_enemy()
		var attack: float = Game.C.encounter_attack(zone,true,true)
		expect(game.s.enemy.atk == roundf(attack*(3.3 if zone == 9 else 2.64)),"Hell boss %d uses its own damage scale" % (zone+1))
		var older: Dictionary = game.s.duplicate(true)
		older.enemies[0].balanceRevision = 10
		older.enemies[0].atk = roundf(attack*3.3)
		expect(Save.new().install(copy,older) and absf(copy.s.enemy.atk-game.s.enemy.atk) <= 1.0,"an in-progress Hell boss gets the right attack after updating")
	var raw := Game.fresh()
	raw.erase("wipeMarkerVersion")
	raw.wipeMarksNormal[5] = .12
	expect(Save.new().install(copy,raw) and copy.s.wipeMarksNormal[5] < 0,"legacy saves drop stale defeat markers")

func test_affixes_and_dialogue() -> void:
	var game := Game.new()
	for quality in range(4):
		var gear := game.roll_equipment(0,0,quality,2)
		var bonuses := game.item_affixes(gear)
		expect(bonuses.size() == quality+1,"gear rarity grants its full number of unique extra stats")
		var persisted: Dictionary = Save.new().clean_item(JSON.parse_string(JSON.stringify(gear)),-1)
		expect(Game.new().item_affixes(persisted) == bonuses,"gear bonuses survive save and restore")
		var total := game.item_stats(gear,0)
		var base := game.base_item_stats(gear,0)
		for key: String in bonuses:
			expect(is_equal_approx(total[key],base[key]+bonuses[key]),"extra gear stat contributes to combat stats")
	var speech = game.dialogue
	speech.timer = 20.0
	speech.react("boss",[0,1],0,1.0)
	expect(speech.line.hero == 0 and not speech.line.text.is_empty(),"boss encounter can produce a hero-specific reaction")
	var before: String = speech.line.text
	speech.react("heal",[0,1],1,1.0)
	expect(speech.line.text == before and not speech.ready(),"speech cooldown blocks overlapping lines")
	speech.tick(10.0,[1],false)
	expect(speech.line.is_empty(),"a departed or fallen speaker clears their bubble")
	speech.react("boss",[0],0,1.0)
	expect(speech.line.is_empty(),"a lone hero does not react with dialogue")

func test_short_routes_and_whip() -> void:
	var game := Game.new()
	game.s.stage = 7
	game.s.frontier = 7
	game.s.kills = 14
	game.s.activeTime = 420.0
	game.tick(.1)
	expect(game.s.stage == 7 and not game.s.has("retrySeconds") and game.s.kills == 14,"an ongoing route continues past five minutes")
	var migrated := Game.fresh()
	migrated.erase("routeVersion")
	migrated.stage = 7
	migrated.frontier = 7
	migrated.kills = 300
	expect(Save.new().install(game,migrated) and game.s.kills == 22,"an old long route preserves halfway progress after updating")
	migrated.routeVersion = 1
	migrated.stage = 6
	migrated.retryStage = 7
	migrated.retryKills = 0
	migrated.retrySeconds = 710.0
	migrated.farmLock = true
	migrated.logs = ["Время вышло · этап 8 · 15 мин фарма на этапе 7"]
	expect(Save.new().install(game,migrated) and game.s.stage == 7 and not game.s.has("retrySeconds") and not game.s.farmLock,"old timed-out routes resume without a countdown")
	game.s.farmLock = true
	roll_pack(game,4)
	expect(Save.new().install(game,JSON.parse_string(JSON.stringify(game.s))) and game.s.enemies.size() == 4 and game.s.enemies[3].ordinal == 3,"strong four-enemy waves survive a save round-trip")
	var early := Game.new()
	early.s.stage = 3
	early.win_battle(false)
	var late := Game.new()
	late.s.stage = 4
	late.win_battle(false)
	expect(late.s.gold == early.s.gold*3 and late.s.debugModifiers[2] == 1.0,"battle gold triples from stage five with the default debug multiplier")
	expect(Game.route_gold_percent(18,30) == 15 and Game.route_gold_percent(30,30) == 20,"route gold bonus increases at checkpoints and caps at 20 percent")

	game = Game.new()
	fixture_roster(game,5)
	game.s.partySlots = [4,1,2]
	game.restore_party()
	game.spawn_enemy()
	game.s.enemies.resize(1)
	game.sync_enemies()
	game.s.heroX[4] = 100.0
	game.s.cycle = 2.0
	var mob: Dictionary = game.s.enemy
	mob.species = 0
	mob.x = 195.0
	mob.hp = 15000.0
	mob.max = mob.hp
	expect(game.can_cast(12),"whip hook auto-casts on ordinary melee enemies outside melee range")
	game.cast_skill(12)
	var hp: float = mob.hp
	game.hit_target(mob,100.0,true,false,4,0.0)
	expect(mob.whip_mark > 0.0 and is_equal_approx(hp-mob.hp,120.0),"whip mark increases subsequent incoming damage by 20 percent")
	expect(game.can_cast(13),"a lone ordinary enemy can be charmed")
	game.cast_skill(13)
	expect(game.s.enemy == null and not game.charmed.is_empty(),"charming the last mob finishes the encounter while retaining the ally")
	game.spawn_enemy()
	expect(not game.charmed.is_empty() and is_equal_approx(game.charmed.time,60.0),"converted ally survives into the next fight with its original timer")
	game.s.enemy.x = game.charmed.x+13.0
	game.s.enemy.atk = 1.0
	hp = game.charmed.hp
	var lilith_hp: float = game.s.succubusHP
	game.enemy_strike()
	expect(game.charmed.hp < hp and game.s.succubusHP == lilith_hp,"the charmed ally intercepts attacks before Lilith")
	game.tick_new_hero_effects(60.0)
	expect(game.charmed.is_empty(),"the charmed ally expires after one minute")

func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		push_error("Pass -- --ironbound-test to isolate saves before running this suite.")
		quit(2)
		return
	test_systems()
	test_damage_migration()
	test_new_rules()
	test_cooldowns_and_legacy_tiers()
	test_assassin_and_loot()
	test_new_heroes()
	test_lina_klin_and_recruitment()
	test_archer_formation()
	test_archer_and_swordsman()
	test_noon_and_ren()
	test_starter_choice()
	test_abyss_and_profile()
	test_world_events()
	test_skill_copy()
	test_loot_and_upper_talents()
	test_attack_ranges()
	test_farm_continuity()
	test_meter_economy_and_enemies()
	test_team_auto_equip()
	test_offline_farming()
	test_playtest_features()
	test_compact_fight_reports()
	test_workshop()
	test_inventory_stacks_and_sort()
	test_auto_progress()
	test_hell_and_movement()
	test_affixes_and_dialogue()
	test_short_routes_and_whip()
	await test_ui()
	expect(ui_finished,"UI test reached end")
	print("IRONBOUND · %d checks · %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
