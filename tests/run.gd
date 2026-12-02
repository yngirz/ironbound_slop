extends SceneTree

const Game = preload("res://scripts/combat.gd")
const Save = preload("res://scripts/save_store.gd")
const Scene = preload("res://scenes/main.tscn")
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
	expect(game.active(1) and game.active(2),"three active heroes")
	expect(game.toggle_party(1) and not game.active(1) and game.toggle_party(1),"reserve toggle")
	expect(not game.buy_legacy("bag",1),"locked tier two")
	for _i in range(3):
		expect(game.buy_legacy("bag",0),"bag legacy tier one")
	expect(game.buy_legacy("bag",1) and game.capacity() == 56,"bag legacy tier two")
	game.s.bag = [item("knight",0,"knight"),item("priest",0,"priest"),item("gunner",0,"gunner"),item("ammo",1,"gunner"),item("armor",2,"shared")]
	expect(not game.equip("priest",2),"incompatible gear rejected")
	expect(game.select_hero(2) and game.gear(2)[0].id == "gunner" and game.gear(2)[1].id == "ammo","gunner auto-equip with compatible ammo")
	expect(game.gear(0)[0] == null and game.s.bag.size() == 2,"auto-equip leaves other heroes alone")
	expect(game.select_hero(1) and game.gear(1)[0].id == "priest","priest auto-equip")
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
	expect(game.respec(2) and game.points(2) == 11 and game.rank(2,7) == 0,"respec refunds points")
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
	expect(not game.can_summon(),"final boss waits for the full route")
	game.s.kills = Game.route_goal(9,false)
	expect(game.summon() and game.s.seals == 1 and not game.summon(),"final boss consumes one seal")
	expect(game.travel_to(8) and game.s.seals == 2,"refund unspawned summon on travel")
	game.travel_to(9)
	game.s.kills = Game.route_goal(9,false)
	game.summon()
	game.tick(.25)
	expect(game.s.enemy.b,"final boss spawn")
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
	expect(restored.s.activeTime == elapsed and restored.s.time >= 32,"offline advancement excludes active timer")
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
	game.s.meta.slots = 3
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
	game.s.meta.slots = 3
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
	for tier in range(4):
		sum_mobs += game.loot_odds(false,tier)
		sum_bosses += game.loot_odds(true,tier)
	expect(is_equal_approx(sum_mobs,.18) and is_equal_approx(sum_bosses,1.0),"exclusive drop odds add up to actual starter item chance")
	expect(is_equal_approx(game.loot_odds(false,3),.18*.012) and is_equal_approx(game.loot_odds(true,3),.08) and game.loot_odds(true,0) == 0,"legendary and boss rarity thresholds are exact")
	game.s.cleared[8] = true
	expect(is_equal_approx(game.equipment_drop_chance(false,8),.04) and is_equal_approx(game.equipment_drop_chance(true,8),1.0/3),"late zone previews use the base odds")
	var normal_power := game.item_power_bounds(0,0)
	expect(game.item_power_bounds(4,0).x > normal_power.x,"zone controls equipment power")
	game.s.hardcore = true
	expect(game.item_power_bounds(0,0).y > normal_power.y,"hardcore preview uses hardcore item scaling")
	game.s.hardcore = false
	game.s.auto = false
	var daggers := [false,false]
	var mob_rolls := [0,0,0,0]
	var boss_rolls := [0,0,0,0]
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
	for tier in range(4):
		expect(absf(float(mob_rolls[tier])/1500-game.loot_odds(false,tier)) < .023 and absf(float(boss_rolls[tier])/1500-game.loot_odds(true,tier)) < .035,"sampled loot matches displayed odds for tier %d" % tier)
	game.s.gold = 100000
	expect(not game.assign_party(0,assassin) and not game.assign_party(1,0) and not game.assign_party(0,-1),"locked heroes, locked slots and empty squad are rejected")
	for _rank in range(3):
		expect(game.buy_legacy("slots",0),"squad legacy can recruit all four")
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
	game.s.meta.slots = 4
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
	game.s.meta.slots = 3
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
	gate.win_battle(true)
	expect(gate.s.stage == 9 and gate.s.seals == 1 and not gate.can_summon(),"first zone nine boss grants the seal for the final route")
	gate.s.kills = Game.route_goal(9,false)
	expect(gate.summon(),"the seal becomes usable when the final route is cleared")
	gate.spawn_enemy()
	gate.retreat(true)
	expect(gate.s.seals == 1 and float(gate.s.kills)/Game.route_goal(9,false) >= .94,"final boss defeat refunds the seal and preserves most route progress")
	var hard := Game.new()
	hard.s.hardcore = true
	hard.win_battle(false)
	expect(hard.s.gold == 96,"first hardcore mob pays 96 base gold")
	hard.s.stage = 9
	var before_reward: int = hard.s.gold
	hard.win_battle(false)
	expect(hard.s.gold-before_reward == 312,"late hardcore mob gold scales by zone")
	var game := Game.new()
	var price := game.talent_price(0,0)
	game.s.gold = price-1
	expect(not game.buy_talent(0,0) and game.points(0) == 1 and game.s.gold == price-1,"unaffordable talents consume no points or gold")
	game.s.gold = price
	expect(game.buy_talent(0,0) and game.s.gold == 0 and game.talent_price(0,0) == price,"talent charges fixed gold for each rank in its tier")
	expect(game.legacy_price("slots",0) == 240 and game.respec_price(0) > 100,"starter recruitment is affordable while respec remains a gold sink")
	game.track_metric(Game.Meter.DAMAGE,120)
	game.s.hp = 575
	game.credit_heal(0,210,600)
	game.s.ward = 1
	game.take_hit(0,240,false,false)
	var rates := game.meter.rates(59.99)
	expect(is_equal_approx(rates[0],2.0) and is_equal_approx(rates[1],25.0/60) and is_equal_approx(rates[2],4.0),"meter counts effective healing and blocked damage in a one-minute window")
	expect(rates[Game.Meter.TAKEN] == 0,"shielded damage does not count as incoming HP loss")
	expect(game.meter.rates(60)[0] == 0,"meter drops events after exactly 60 seconds")
	var evasion := Game.new()
	evasion.rng.seed = 44
	var avoided := 0
	for _hit in range(120):
		var before: float = evasion.s.assassinHP
		evasion.take_hit(3,1.0,false,false)
		avoided += int(evasion.s.assassinHP == before)
	expect(avoided > 0 and evasion.meter.dodge_count(0) == avoided and is_equal_approx(evasion.meter.rates(0)[Game.Meter.DODGED],avoided/60.0),"actual assassin dodges count both avoided hits and damage")
	expect(evasion.meter.dodge_count(60) == 0,"dodge count expires with avoided damage")
	game.s.meta.slots = 3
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
	expect(game.s.gunnerHP < gunner_hp and game.s.hp == hp,"rear hunter selects the last reachable hero")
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

func test_playtest_features() -> void:
	var game := Game.new()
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
	expect(game.s.stage == 8 and not game.s.farmLock and not game.s.done,"last seal returns automatically to world location nine")
	var prior_gold: int = game.s.gold
	game.spawn_enemy()
	var attacker: Dictionary = game.s.enemy
	game.take_hit(0,20000000,false,false,attacker)
	game.retreat(false)
	expect(game.s.gold == prior_gold,"defeats no longer take gold")
	game.s.auto = false
	game.loot(true,1.0)
	expect(game.s.bag.size() > 0 and game.s.bag.back().zone == 9,"dropped equipment records the numbered source zone")
	expect(game.playtest.flush() == OK,"separate playtest file flushes")
	var rows: Array = []
	for line in FileAccess.get_file_as_string(log_path).split("\n",false):
		rows.append(JSON.parse_string(line))
	var death: Array = rows.filter(func(row): return row.event == "hero_died")
	var clears: Array = rows.filter(func(row): return row.event == "boss_defeated")
	expect(death.size() == 1 and death[0].data.cause == game.C.MOBS[attacker.species] and death[0].game_seconds >= 29 and death[0].party[0].talents.size() == 8 and clears.size() == 2,"journal records killer, global clock, party build and boss victories")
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
	expect(store.install(copy,store.read_file(export_path)) and copy.bag_cells()[76].id == found.id and copy.bag_cells()[76].zone == 9,"export and import preserve item location and origin")
	expect(store.export_game(game,store.path) == ERR_INVALID_PARAMETER,"export cannot overwrite the live save file")
	var test_sale := copy.sale_price(copy.bag_cells()[76])
	var before_sale: int = copy.s.gold
	expect(copy.sell_bag([found.id]) == 1 and copy.s.gold-before_sale == test_sale,"sale uses the exact price shown in the tooltip")
	for filename in [export_path,log_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(filename))

func test_compact_fight_reports() -> void:
	var game := Game.new()
	var path := "user://ironbound_compact_fights_%d.jsonl" % Time.get_ticks_usec()
	game.playtest.start(path)
	game.s.meta.slots = 4
	game.s.partySlots = [0,1,3]
	game.s.farmLock = true
	game.s.auto = false
	game.rng.seed = 13
	var expected_gold := 0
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
		expected_gold += game.s.enemies.size()*16
		game.strike(1_000_000,1_000_000,3,true,false,0)
	game.s.stage = 9
	game.s.attempt = true
	game.spawn_enemy()
	var boss: Dictionary = game.s.enemy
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
	expect(count == 120 and rewards == expected_gold+48,"batches preserve every normal fight, including the four route milestone bonuses")
	var summary: Dictionary = batches[0].data
	expect(summary.heroes.knight.damage_dealt > 0 and summary.heroes.knight.damage_taken > 0 and summary.heroes.knight.min_hp < 600 and summary.heroes.knight.armor_absorbed > 0,"hero summary records outgoing damage, health loss, low point and armor")
	expect(summary.heroes.knight.shield_absorbed == 5000 and summary.heroes.priest.healing_done == 1000 and summary.heroes.knight.healing_received == 1000 and summary.heroes.assassin.dodges > 0,"hero summary separates shields, healing source and target, and dodge count")
	expect(summary.enemies["0"].max_hp.min < summary.enemies["0"].max_hp.max and summary.enemies["0"].armor.has("mean") and summary.enemies["0"].attack.min > 0,"ordinary enemy ranges include real rolled HP, armor and attack")
	expect(detailed[0].schema == 2 and detailed[0].data.enemies[0].max_hp == boss.max and detailed[0].data.enemies[0].attack == boss.atk and detailed[0].data.enemies[0].armor == boss.armor,"boss record retains exact starting stats")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func find_button(id: String) -> Button:
	return app.find_child(id,true,false) as Button

func click(id: String) -> void:
	await click_button(app.find_child(id,true,false) as Control)

func click_button(button: Control, viewport: Viewport = null) -> void:
	if not is_instance_valid(button):
		expect(false,"control missing")
		return
	var point := button.get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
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
	combat.s.meta.slots = 4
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

func test_ui() -> void:
	app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	var game = app.game
	expect(app.pages.page == 0 and find_button("Gear0") != null,"main scene launches")
	var version := app.arena.find_child("GameVersion",true,false) as Label
	expect(version != null and version.text == "v"+str(ProjectSettings.get_setting("application/config/version")) and version.position.x < app.gold_icon.position.x,"build version is shown before the right-aligned currency")
	var animation = app.battle.KnightAnimation
	var atlas: Texture2D = app.battle.texture("knight_atlas")
	expect(atlas != null and Rect2(Vector2.ZERO,atlas.get_size()).encloses(animation.atlas_region(15,atlas.get_size())),"knight atlas includes the final pose")
	expect(animation.frame(0,true,0,0,0,0,-1,-1) != animation.frame(.12,true,0,0,0,0,-1,-1),"running advances distinct foot poses")
	expect(animation.frame(0,false,.46,0,0,0,-1,-1) == 4 and animation.frame(0,false,.24,0,0,0,-1,-1) == 6,"sword timeline has both windup and contact")
	expect(animation.frame(0,false,.24,0,0,0,-1,-1,animation.BASH) == 10 and animation.frame(0,false,.46,0,0,0,-1,-1,animation.LUNGE) == 1,"bash and lunge use their own key poses")
	expect(animation.frame(0,false,0,0,1,.13,-1,-1) == 11 and animation.frame(0,false,0,0,0,0,.4,-1) == 15 and animation.frame(0,false,0,0,0,0,-1,.27) == 8,"shield, collapse and rise select their own frames")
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
	game.s.meta.slots = 4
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
	game.s.meta.slots = 2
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
	game.s.meta.slots = 1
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
		game.s.meta.slots = 2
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
		game.s.meta.slots = 4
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
		game.s.meta.slots = 1
		game.s.partySlots = [0,-1,-1]
	game.track_metric(Game.Meter.DAMAGE,180)
	await click("BattleMeter")
	expect(app.meter_panel.visible and app.meter_values[0].text == "3,0" and app.meter_fills[0].size.x > 0,"meter icon opens a flowing minute summary")
	var small_fill: float = app.meter_fills[0].size.x
	game.track_metric(Game.Meter.DAMAGE,17820)
	app.update_meter()
	expect(app.meter_values[0].text == "300,0" and app.meter_fills[0].size.x < 83 and is_equal_approx(app.meter_fills[0].size.x,small_fill),"shared meter scale leaves headroom at both low and high DPS")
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
		expect(app.frame_size == full_window and app.pages.size.y == app.pages.GEAR_HEIGHT,"tab %d matches squad window size" % index)
	await click("Tab4")
	var roster = app.find_child("HeroRoster",true,false)
	roster.scroll_vertical = 350
	await process_frame
	expect(roster.scroll_vertical > 300 and roster.find_child("FutureHero3",true,false) != null,"roster scroll reaches three future hero cards")
	await capture("35-future-heroes.png")
	roster.scroll_vertical = 0
	await click("Tab2")
	await click("LogTab")
	expect(app.frame_size == full_window,"journal matches squad window size")
	await capture("10-journal.png")
	await click("BagTab")
	await click("Tab0")
	expect(ProjectSettings.get_setting("display/window/size/borderless") and ProjectSettings.get_setting("display/window/size/transparent") and root.transparent_bg,"frameless transparent window configuration")
	if DisplayServer.get_name() != "headless":
		expect(root.borderless and root.transparent,"Windows window is frameless and transparent")
	expect(app.pages.get_global_rect().size.x == app.arena.size.x and app.pages.position.x == app.arena.position.x and app.pages.get_global_rect().end.y < app.arena.position.y,"vertical column with aligned panel and battle borders")
	var bars: Array[Node] = app.arena.find_children("*","ProgressBar",true,false)
	expect(bars.size() == 2 and app.stage_bar.name == "StageProgress" and app.xp_bar.name == "LevelProgress","only stage and experience bars in footer")
	game.s.kills = 4
	game.s.xp = 100
	app.paint()
	var prior_fill: float = app.stage_bar.value
	app.update_stage_bar(.05)
	expect(app.stage_bar.value > prior_fill and app.stage_bar.value < app.stage_bar_target,"zone route visibly eases toward a new kill total")
	app.update_stage_bar(1.0)
	expect(is_equal_approx(app.stage_bar.value,4.0/Game.route_goal(0,false)) and app.xp_bar.value > .7 and app.stage_bar.position.y < app.xp_bar.position.y,"progress bars show current stage and level")
	expect(app.stage.text == "Обычный · 1" and app.stage.get_theme_color("font_color") == app.NORMAL_DIFFICULTY_COLOR,"normal footer shows the zone number in the normal difficulty color")
	var skull = app.boss_badge.find_child("BossSkull",false,false)
	expect(app.stage_bar.tooltip_text.contains("4 из %d" % Game.route_goal(0,false)) and app.boss_badge.position.x == app.stage_bar.get_rect().end.x and skull.texture == app.BOSS_SKULL,"mob count ends at the red boss skull")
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
	await capture("00-equipment.png")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var background := root.get_texture().get_image()
		expect(background.get_pixel(0,background.get_height()-15).a < .05,"exposed window margin is transparent")
	await click("Tab1")
	var lower := find_button("Talent0")
	var upper := find_button("Talent7")
	expect(upper.get_global_rect().position.y < lower.get_global_rect().position.y,"talent tiers ordered III to I")
	expect(find_button("Hero0").icon == null and app.find_child("TalentPoints",true,false).text == str(game.points(0)),"talent quick select has no portrait and points are highlighted")
	await capture("08-talents.png")
	await click("Tab3")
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
	expect(legendary.position.y < common.position.y and legendary.get_node("MobOdds").text == "0,05 %" and legendary.get_node("BossOdds").text == "8 %","loot lists legendary first with exact percentages in separate columns")
	expect(common.get_node("BossOdds").text == "0 %","common is last and absent from boss drops")
	await capture("19-loot-popup.png")
	await click("LootRarity3")
	var items := app.find_child("LootItems",true,false) as ScrollContainer
	var dagger := items.find_child("Item0_3",true,false) as Panel
	var shell := items.find_child("Item2_0",true,false) as Panel
	expect(items.get_child(0).get_child_count() == 14 and dagger.get_child(0).texture != null,"expanded rarity displays all fourteen named item variants and icons")
	expect(dagger.get_node("MobOdds").text == "0,0015 %" and dagger.get_node("BossOdds").text == "0,25 %" and shell.get_node("BossOdds").text == "1 %","individual weapon and shared item odds retain their different weights")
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
	await click("LegacyCancel")
	await wheel_on(legacy_scroll,MOUSE_BUTTON_WHEEL_UP,10)
	var upgrade := find_button("Legacyslots0")
	expect(upgrade.size.x == upgrade.size.y and find_button("BuyLegacy") == null,"legacy upgrades are square with no inline purchase panel")
	await capture("11-legacy.png")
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
	expect(find_button("PartySlot0") != null and find_button("PartySlot2") != null and find_button("PartySlot3") == null,"roster has exactly three positions")
	expect(find_button("PartySlot2").get_global_rect().position.x < find_button("PartySlot1").get_global_rect().position.x and find_button("PartySlot1").get_global_rect().position.x < find_button("PartySlot0").get_global_rect().position.x,"party lines display from III to I")
	await click("PartySlot2")
	await click("EmptyPartySlot")
	expect(not game.active(2),"gunner moved to reserve via UI")
	await click("Tab0")
	expect(find_button("Hero0") != null and find_button("Hero1") != null and find_button("Hero2") == null and find_button("Hero3") == null,"equipment picker displays only the currently fielded heroes")
	await click("Tab4")
	await click("PartySlot2")
	await click("AssignHero2")
	expect(game.party_position(2) == 2,"gunner reassigned to the chosen position")
	await click("StatsHero1")
	var role := app.find_child("SquadClass",true,false) as Label
	expect(role != null and role.text.contains("целитель"),"priest role and stats")
	await click("Hero2")
	role = app.find_child("SquadClass",true,false) as Label
	expect(role != null and role.text.contains("ДД"),"gunner stats switch from character sheet")
	expect(app.frame_size == full_window,"characteristics match squad window size")
	await capture("12-characteristics.png")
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
	await click("PartySlot2")
	expect(not find_button("AssignHero3").disabled,"assassin can be assigned after legacy rank IV")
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
	await click("StatsHero3")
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
	app.paint()
	await click("Bag0")
	var ammo_cell = app.find_child("Bag0",true,false)
	var item_art := ammo_cell.get_node("ItemArt") as TextureRect
	var empty_cell := app.find_child("EmptyBag2",true,false) as Control
	expect(ammo_cell.size.x == ammo_cell.size.y and empty_cell.size.x == empty_cell.size.y,"occupied and empty bag cells are square")
	expect(app.pages.slot < 0 and game.gear(2)[1] == null and app.find_child("ItemDetails",true,false) == null,"normal bag click does not open or equip item")
	var tooltip := ammo_cell._make_custom_tooltip("") as Panel
	expect(tooltip != null and tooltip.custom_minimum_size.x >= 350 and tooltip.find_child("Statdamage",true,false) != null and item_art.size.x >= ammo_cell.size.x-6,"hover builds a large item card while art fills the cell")
	tooltip.free()
	await click("Tab0")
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
	game.s.bag.append(item("sellable",3,"shared",9))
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
	await click("SaleMode")
	await drag_cell("SealCell","EmptyBag6")
	expect(game.seal_cell() == 6,"seal also moves while marking sale items")
	await click("Bag0")
	expect(not find_button("SellSelected").disabled,"selected sale button enabled by marking")
	expect(app.find_child("Bag0",true,false).has_node("SaleOverlay") and not app.find_child("SealCell",true,false).has_node("SaleOverlay"),"marked item has full overlay and seal is not sellable")
	await drag_cell("Bag0","EmptyBag3")
	expect(app.find_child("Bag3",true,false).has_node("SaleOverlay") and app.pages.sale_selection.size() == 1,"moving a marked item keeps its overlay")
	await capture("09-select-sale.png")
	await click("SellSelected")
	var sale_frame := app.find_child("SaleConfirmation",true,false) as Panel
	var cancel_sale := find_button("CancelSale")
	var accept_sale := find_button("ConfirmSale")
	expect(sale_frame != null and sale_frame.size.x == 530 and cancel_sale.size == accept_sale.size,"sale has a large panel with matching buttons")
	expect(is_equal_approx((cancel_sale.position.x+accept_sale.position.x+accept_sale.size.x)*.5,sale_frame.size.x*.5),"sale action buttons are centered")
	expect(sale_frame.find_child("SaleTotal",true,false).text == "%d зол." % game.sale_price(game.bag_cells()[3]),"sale shows the exact amount before confirming")
	await capture("30-sale-confirmation.png")
	await click("ConfirmSale")
	await process_frame
	expect(game.s.bag.size() == 1 and game.s.bag[0].id == "priest","selected sale leaves unmarked item")
	await click("QuickSell")
	expect(find_button("ConfirmSale") != null and game.s.bag.size() == 1,"quick sale asks before selling remaining items")
	await click("CancelSale")
	expect(find_button("ConfirmSale") == null and game.s.bag.size() == 1,"cancel leaves the bag untouched")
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
	expect(game.boss_alert(game.s.enemy) == game.enemy_profile(game.s.enemy)[3]+"!" and app.objective.text.is_empty(),"unique boss warning is kept out of footer")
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
	await click("SettingBattleNotices")
	game.log_entry("Отряд отступил.")
	app.paint()
	expect(not app.notice_panel.visible,"battle notices can be hidden from settings")
	await click("SettingBattleNotices")
	expect(app.notice_panel.visible,"battle notices return on a shaded panel")
	await capture("07-settings.png")
	await click("OpenDebug")
	var gold: int = game.s.gold
	await click("Debug1")
	expect(game.s.gold == gold+1000,"debug button works")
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
	ui_finished = true

func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		push_error("Pass -- --ironbound-test to isolate saves before running this suite.")
		quit(2)
		return
	test_systems()
	test_new_rules()
	test_cooldowns_and_legacy_tiers()
	test_assassin_and_loot()
	test_attack_ranges()
	test_farm_continuity()
	test_meter_economy_and_enemies()
	test_playtest_features()
	test_compact_fight_reports()
	await test_ui()
	expect(ui_finished,"UI test reached end")
	print("IRONBOUND · %d checks · %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
