extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	if not "--ironbound-test" in OS.get_cmdline_user_args(): quit(2); return
	var app = preload("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var g = app.game
	g.s.starterPending = false
	g.s.profileXp = 100000
	g.s.meta.slots = 3
	assert(not g.recruit_hero(22))
	g.s.meta.slots = 4
	assert(g.recruit_hero(22) and g.hero_choices()==0)
	g.s.heroUnlocked[1] = true
	g.s.partySlots = [0,1,22]
	g.selected = 22
	g.s.paused = false
	g.restore_party()
	g.spawn_enemy()
	for i in [4,1,0]:
		app.switch_page(i)
		await process_frame
		await process_frame
	app.pages.open_hero_info(22)
	await process_frame
	app.pages.close_detail_popup()
	for e in g.s.enemies:
		e.hp = 1000000.0
		e.max = e.hp
	app.set_process(false)
	var saved := false
	for i in 1800:
		g.tick(.025)
		if i%50 == 0: await process_frame
		if g.seraph.skill==2 and g.seraph.age >= 1.7 and not saved:
			saved = true
			var overlay = app.battle.get_child(0)
			await process_frame
			await RenderingServer.frame_post_draw
			print("FX: ",overlay.pane.size," ",overlay.field," host ",root.position," native ",not overlay.pane.is_embedded())
			assert(overlay.pane.visible and overlay.field.has_area())
			assert(g.seraph.shots > 0)
			var center = app.battle.get_global_rect().get_center()
			assert(not app.pass_battle_at(center))
			app.battle_passthrough = true
			assert(app.pass_battle_at(center))
			assert(not app.pass_battle_at(app.auto_button.get_global_rect().get_center()))
			assert(overlay.battle_rect().get_center().distance_to(Vector2(root.position)+root.get_final_transform()*center)<1.0)
			app.set_taskbar_mode(true)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			app.battle_passthrough = true
			var base = app.strip.global_position
			print("strip ",overlay.battle_rect()," root ",root.position," size ",root.size," pass ",app.pass_battle_at(base+Vector2(310,158)))
			assert(app.pass_battle_at(base+Vector2(310,158)))
			assert(not app.pass_battle_at(app.strip.menu.get_global_rect().get_center()))
			assert(not app.pass_battle_at(app.strip.gear.get_global_rect().get_center()))
			assert(overlay.battle_rect().get_center().distance_to(Vector2(root.position)+root.get_final_transform()*(base+Vector2(306,157)))<1.0)
			var now = g.s.time
			g.tick(.025)
			assert(g.s.time==now)
		if g.seraph.skill == 2 and g.seraph.age >= 3.91 and g.seraph.age < 3.935:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(app.battle.get_child(0).pane.visible)
		if g.seraph.skill == 2 and g.seraph.age >= 3.35 and g.seraph.age < 3.375:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(app.battle.get_child(0).pane.visible)
	print("CAST ",g.skill_cast_counts.slice(66)," ",g.seraph.eyes)
	assert(saved)
	g.restore_party()
	g.spawn_enemy()
	var boss = g.s.enemies[0]
	boss.b = true
	boss.max = 1000000.0
	boss.hp = boss.max
	g.seraph.start(g,2,10.0)
	g.seraph.update(g,5.1)
	assert(boss.hp < boss.max and boss.hp > 0)
	assert(g.seraph.victims.size()==2)
	g.s.time += 15.1
	g.seraph.update(g,.01)
	assert(g.living_party().size()==3)
	boss.b = false
	boss.x = 220.0
	g.s.heroX[0] = 45.0
	g.s.heroX[1] = 155.0
	var right = boss.duplicate(true)
	right.ordinal = 1
	right.x = 270.0
	g.s.enemies = [boss,right]
	g.sync_enemies()
	g.seraph.start(g,2,10.0)
	g.seraph.update(g,3.679)
	assert(boss.hp > 0 and right.hp > 0 and g.living_party().size()==3)
	g.seraph.update(g,.002)
	assert(boss.hp <= 0 and right.hp > 0 and g.living_party().size()==3)
	g.seraph.update(g,.18)
	assert(g.s[g.hp_key(1)] == 0 and g.s[g.hp_key(0)] > 0)
	g.seraph.update(g,.09)
	assert(g.s.enemies.is_empty() and g.s[g.hp_key(0)] > 0)
	g.seraph.update(g,.24)
	assert(g.seraph.victims.size()==2 and g.seraph.skill==2)
	g.seraph.update(g,.9)
	assert(g.seraph.skill==-1)
	app.toggle_compact()
	await process_frame
	app.show_offline_summary({"elapsed":7200.0,"covered":7200.0,"simulated":1800.0,"zone":3,"difficulty":"Обычная",
		"gold":4200,"profile":9,"before_profile":8,"profile_xp":260,"defeated":260,"items":19,"seals":2,
		"heroes":[{"hero":0,"before":4,"level":6,"before_progress":.2,"progress":.6,"xp":110,"goal":183},
			{"hero":1,"before":4,"level":5,"before_progress":.1,"progress":.5,"xp":91,"goal":182},
			{"hero":2,"before":3,"level":5,"before_progress":.9,"progress":.3,"xp":73,"goal":240}],
		"drops":[{"owner":"knight","name":"Меч стража","slot":0,"q":3,"power":330,"zone":4},
			{"owner":"shared","name":"Перстень дозора","slot":6,"q":2,"power":145,"zone":4}]})
	await process_frame
	var summary = app.get_node("OfflineSummary")
	assert(summary.get_child(0).get_rect() == app.game_frame.get_rect())
	assert(summary.get_child(0).get_global_rect().end.y <= app.strip.global_position.y+42)
	print("SERAPH OK")
	app.queue_free()
	await process_frame
	quit()
