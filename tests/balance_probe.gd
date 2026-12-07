extends SceneTree

const Game = preload("res://scripts/combat.gd")

func _initialize() -> void:
	for seed_value in [15,32,93]:
		var game := Game.new()
		game.rng.seed = seed_value
		game.offline = true
		var defeated := 0
		var resting := false
		var first_boss := -1.0
		var first_talent := -1.0
		var first_loot := -1.0
		var level_two := -1.0
		var gold_at_level_two := 0
		for step in range(36000):
			game.tick(Game.STEP)
			var elapsed := (step+1)*Game.STEP
			if first_loot < 0 and (not game.s.bag.is_empty() or game.gear(0).any(func(item): return item != null)):
				first_loot = elapsed
			if level_two < 0 and game.hero_level(0) >= 2:
				level_two = elapsed
				gold_at_level_two = int(game.s.gold)
			if first_talent < 0 and game.buy_talent(0,0):
				first_talent = elapsed
			if game.s.rest > 0 and not resting:
				defeated += 1
			resting = game.s.rest > 0
			if first_boss < 0 and game.s.cleared[0]:
				first_boss = (step+1)*Game.STEP
			# Select the next recruit when enough starting gold is available.
			if game.s.meta.slots < 3 and game.legacy_price("slots",0) <= game.s.gold:
				game.buy_legacy("slots",0)
				game.recruit_hero(game.s.meta.slots-1)
				game.select_hero(game.s.meta.slots-1)
			elif game.s.bag.size() >= game.capacity()-3:
				game.sell_bag()
				game.select_hero(0)
		print("Seed %d · first talent %.1fs · first item %.1fs · level 2 %.1fs with %d gold · first boss %.1fs · frontier %d · wins %d · retreats %d" %
			[seed_value,first_talent,first_loot,level_two,gold_at_level_two,first_boss,game.s.frontier+1,game.s.total,defeated])
		if first_talent <= 0 or first_talent > level_two or gold_at_level_two < game.talent_price(0,0) or first_boss < 0:
			push_error("Early gold cannot fund the initial talent and the next point in time")
			quit(1)
			return
	quit(0)
