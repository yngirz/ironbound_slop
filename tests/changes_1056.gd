extends SceneTree

const Game = preload("res://scripts/combat.gd")
const Bot = preload("res://scripts/auto_progress.gd")
const Store = preload("res://scripts/save_store.gd")
const Scene = preload("res://scenes/main.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL 1056: "+message)
	else:
		print("PASS 1056: "+message)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dest := OS.get_environment("IRONBOUND_TEST_CAPTURES")
	if dest.is_empty():
		return
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	expect(im != null and im.save_png(dest.path_join(name)) == OK,"capture "+name)

func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var game := Game.new()
	game.rng.seed = 123
	game.s.kills = game.route_goal(0,false)
	game.spawn_enemy()
	expect(game.s.enemy.b,"stage one boss fixture")
	game.s.hp = 0.0
	game.retreat(true)
	expect(game.s.kills == 0 and game.s.rest > 0.0,"first boss wipe resets route")
	game.s.rest = 0.0
	game.restore_party()
	game.spawn_enemy()
	expect(not game.s.enemy.b,"after wipe first encounter is normal monsters")
	var starter := Game.new()
	starter.s.profileUnlockFloor = 3
	starter.s.gold = 100000
	starter.s.points = 5
	var bot := Bot.new()
	bot.start(starter,"")
	for i in range(12):
		if starter.party_capacity() >= 3:
			break
		bot.decide()
	expect(starter.party_capacity() == 3 and starter.spent_talent_points(0) == 0,"recruit three before buying talents")
	expect(starter.s.partySlots[0] in Bot.TANKS,"tank on first line")
	bot.stop()
	var roster := Game.new()
	roster.s.profileUnlockFloor = 3
	roster.s.meta.slots = 4
	roster.s.heroUnlocked = [true,true,true,true]+Game.filled(Game.C.HERO_IDS.size()-4,false)
	roster.s.partySlots = [2,1,3]
	bot.start(roster,"")
	expect(bot.decide() and roster.s.partySlots[0] in Bot.TANKS,"bot restores available tank before talents or routing")
	bot.set_party_locked(true)
	roster.s.partySlots = [2,1,3]
	bot.decide()
	expect(roster.s.partySlots == [2,1,3],"tank priority respects party lock")
	bot.stop()
	game.meter.record(0.0,Game.Meter.DAMAGE,120.0,0)
	game.meter.record(0.0,Game.Meter.DAMAGE,60.0,2)
	game.meter.record(0.0,Game.Meter.HEALING,180.0,1)
	expect(is_equal_approx(game.meter.hero_rate(0,0,Game.Meter.DAMAGE),2.0) and is_equal_approx(game.meter.hero_rate(0,2,Game.Meter.DAMAGE),1.0),"damage is credited separately")
	expect(is_equal_approx(game.meter.hero_rate(0,1,Game.Meter.HEALING),3.0) and game.meter.hero_rate(0,0,Game.Meter.HEALING) == 0.0,"healing credited to source")
	expect(game.meter.hero_rate(60,0,Game.Meter.DAMAGE) == 0.0 and game.meter.hero_rate(60,1,Game.Meter.HEALING) == 0.0,"individual meters expire after sixty seconds")
	var pets := Game.new()
	pets.s.petMobKills = 299
	pets.win_battle(false)
	expect(pets.pet_unlocked(0),"bat unlocks after 300 normal first-stage kills")
	pets.s.cycle = 29.0
	pets.win_battle(true)
	expect(pets.pet_unlocked(1),"sword unlocks on fast boss")
	pets.s.hardcoreUnlocked = true
	expect(pets.pet_unlocked(2),"wisp unlocks on campaign completion")
	pets.s.profileUnlockFloor = 9
	expect(not pets.select_pet(0),"pet selection gated at profile level ten")
	pets.s.profileUnlockFloor = 10
	for pet in range(3):
		expect(pets.select_pet(pet) and pets.pet_active() == pet,"select pet "+str(pet))
		pets.spawn_enemy()
		pets.s.heroX[0] = 100.0
		pets.s.enemy.x = 130.0
		pets.s.enemy.hp = 99999.0
		var hp: float = pets.s.enemy.hp
		pets.tick_pet(.1,pets.living_party())
		expect(not pets.pet_pending.is_empty(),"pet launches attack "+str(pet))
		pets.s.time += 1.0
		pets.tick_pet(.1,pets.living_party())
		expect(pets.s.enemy.hp < hp,"pet deals damage "+str(pet))
		expect(pets.s.partySlots == [0,-1,-1] and pets.living_party() == [0],"pet not a target or party member "+str(pet))
		pets.s.hp = 0.0
		pets.pet_cooldown = 0.0
		hp = pets.s.enemy.hp
		pets.tick_pet(1.0,[])
		expect(pets.s.enemy.hp == hp and pets.pet_pending.is_empty(),"no pet damage after wipe "+str(pet))
		pets.retreat(false)
		pets.s.rest = 0.0
		pets.restore_party()
	var loaded := Game.new()
	var store := Store.new()
	expect(store.install(loaded,pets.s.duplicate(true)) and loaded.s.petMobKills == 300 and loaded.s.petFastBoss and loaded.s.petSelected == 2,"pet progress and selection survive save migration")
	var app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	var tab := app.find_child("TabPets",true,false) as Button
	expect(tab != null and tab.disabled,"pet tab is initially locked")
	app.game.s.profileUnlockFloor = 10
	app.game.s.petMobKills = 300
	app.game.s.petFastBoss = true
	app.game.s.hardcoreUnlocked = true
	app.paint()
	expect(not tab.disabled,"pet tab unlocks at level ten")
	app.switch_page(9)
	await process_frame
	expect(app.pages.page == 9 and app.find_child("Pet0",true,false) != null and app.find_child("Pet1",true,false) != null and app.find_child("Pet2",true,false) != null,"pet page has all three cards")
	app.game.select_pet(0)
	app.paint()
	await capture("1056-pets.png")
	# Guide should also close when bot starts after it was already opened.
	app.game.s.profileTutorialSeen = 0
	app.show_profile_unlocks(1)
	app.auto_progress.start(app.game,"")
	app._process(5.1)
	await process_frame
	expect(not is_instance_valid(app.profile_popup) and app.game.s.profileTutorialSeen >= 1,"bot acknowledges already-open guide")
	app.auto_progress.stop()
	# Meter rows use the actual hero sources.
	app.game.s.heroUnlocked = [true,true,true]+Game.filled(Game.C.HERO_IDS.size()-3,false)
	app.game.s.partySlots = [0,1,2]
	app.game.track_metric(Game.Meter.DAMAGE,600.0,0)
	app.game.track_metric(Game.Meter.DAMAGE,300.0,1)
	app.game.track_metric(Game.Meter.DAMAGE,1200.0,2)
	app.game.track_metric(Game.Meter.HEALING,300.0,1)
	app.toggle_meter()
	app.update_meter()
	expect(app.hero_meter_rows.size() == 6 and app.hero_meter_rows[0].value.text == "10,0" and app.hero_meter_rows[2].value.text == "20,0" and app.hero_meter_rows[4].value.text == "5,0","six UI rows display per-hero rates")
	await capture("1056-meter.png")
	app.toggle_meter()
	app.switch_page(0)
	app.game.s.bag.append({"id":"1056-test","name":"Test","slot":0,"owner":"knight","power":123,"q":3})
	app.pages.open_slot(0)
	await process_frame
	var candidate := app.find_child("Candidate0",true,false) as Button
	expect(candidate != null and candidate.size.x >= 88.0 and candidate.size.y >= 86.0,"larger candidate gear tiles")
	await capture("1056-gear.png")
	app.pages.close_slot()
	app.game.s.petSelected = 0
	app.game.spawn_enemy()
	app.game.s.heroX[0] = 110.0
	app.game.s.heroX[1] = 70.0
	app.game.s.heroX[2] = 40.0
	app.game.s.enemy.x = 150.0
	app.game.tick_pet(.1,app.game.living_party())
	app.game.s.time += .15
	app.battle.queue_redraw()
	await capture("1056-pet-battle.png")
	print("IRONBOUND 1056: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
