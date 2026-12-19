extends SceneTree
const Combat = preload("res://scripts/combat.gd")
const Bot = preload("res://scripts/auto_progress.gd")
const Store = preload("res://scripts/save_store.gd")

func _initialize():
	var g = Combat.new()
	var bot = Bot.new()
	g.s.starterPending = false
	g.s.profileUnlockFloor = 5
	g.s.meta.slots = 6
	for h in [19,1,18,2,7,8]: g.s.heroUnlocked[h] = true
	g.s.partySlots = [19,1,18]
	g.restore_party()
	for i in 5: g.earn_experience(1)
	assert(g.experience(19)==5 and g.experience(2)==2 and g.experience(3)==0)
	g.earn_experience(500)
	assert(g.hero_level(2)>1 and g.points(2)>0)
	var offline = Combat.new()
	offline.s = g.s.duplicate(true)
	offline.s.paused = false
	var previous = offline.experience(2)
	var report = Store.new().simulate_offline(offline,400)
	assert(report.defeated > 0)
	assert(offline.experience(2) != previous or offline.hero_level(2) > g.hero_level(2))
	bot.start(g,"")
	g.s.frontier = 5
	for i in 4:
		g.s.stage = 5
		g.s.farmLock = false
		g.cancel_recovery_retry()
		g.s.kills = g.route_goal(5,false)
		g.spawn_enemy()
		assert(g.s.enemy.b)
		g.expansion.trio.rescued = true
		g.apply_health_hit(19,1e9,1e9,true,true,g.s.enemy,false)
		g.retreat(true)
		assert(g.s.retryRemaining == (900 if i < 2 else 300))
		assert(g.boss_report.first.hero == "martyr")
		bot.party_locked = true
		assert(not bot.adapt_to_boss())
		bot.party_locked = false
		var old = g.s.partySlots.duplicate()
		assert(bot.adapt_to_boss() == (i>=2))
		if i >= 2:
			assert(g.s.partySlots[2] in [2,8] and old != g.s.partySlots)
			assert(not bot.adapt_to_boss())
		g.restore_party()
	var copy = Combat.new()
	assert(Store.new().install(copy,g.s.duplicate(true)))
	assert(copy.s.retryDuration==300 and copy.s.bossLosses==4)
	g.s.stage = 5
	g.win_battle(true)
	assert(g.s.bossLosses==0)
	print("BOSS RETRY OK")
	quit()
