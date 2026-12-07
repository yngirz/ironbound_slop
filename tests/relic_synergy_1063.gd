extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Store = preload("res://scripts/save_store.gd")
const Bot = preload("res://scripts/auto_progress.gd")
const MainScene = preload("res://scenes/main.tscn")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1
func run() -> void:
	var g := Game.new()
	g.offline = true
	g.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	g.s.partySlots = [Game.C.KNIGHT,Game.C.PRIEST,Game.C.SAMURAI]
	g.s.relics = Game.filled(Game.C.RELICS.size(),false)
	g.s.relicSlots = [-1,-1]
	var bag_before: int = g.s.bag.size()
	check(g.unlock_relic_for_stage(0)==0 and g.relic_unlocked(0),"first boss unlocks one unique relic")
	check(g.unlock_relic_for_stage(0)==-1 and g.s.bag.size()==bag_before,"relic cannot duplicate or enter normal bag")
	for stage in [2,4,6,8,9]:
		g.unlock_relic_for_stage(stage)
	check(g.s.relics.count(true)==6,"six account-bound relics")
	check(g.equip_relic(0,0) and g.equip_relic(1,1),"two squad-wide slots equip")
	check(g.equip_relic(1,0) and g.s.relicSlots==[1,0],"equipping same relic moves it without duplication")
	check(g.set_relic_loadout([2,2]) and g.s.relicSlots==[2,-1],"loadout rejects duplicate relic copies")
	var legacy := Game.fresh()
	legacy.cleared = Game.filled(10,false)
	legacy.difficultyProgress.normal = {"cleared":Game.filled(10,false)}
	legacy.difficultyProgress.normal.cleared[0] = true
	legacy.relicSlots = [0,0]
	g.s = legacy
	g.migrate_relics()
	check(g.relic_unlocked(0) and g.s.relicSlots==[0,-1],"old save migration unlocks earned relic and removes duplicate slot")
	g.s.partySlots = [Game.C.KNIGHT,Game.C.PRIEST,Game.C.SAMURAI]
	g.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	g.s.relics = Game.filled(Game.C.RELICS.size(),true)
	g.s.relicSlots = [-1,-1]
	var base_health: float = g.stats(Game.C.KNIGHT).health
	var base_armor: float = g.stats(Game.C.KNIGHT).armor
	g.set_relic_loadout([0,-1])
	check(is_equal_approx(g.stats(Game.C.KNIGHT).health,base_health*1.10),"Titan Heart increases party health")
	g.set_relic_loadout([1,-1])
	check(g.stats(Game.C.KNIGHT).crit > .05,"Hunter Eye increases critical chance")
	var target := {"hp":1000.0,"max":1000.0,"armor":0.0,"whip_mark":0.0,"ordinal":0,"b":true}
	g.hit_target(target,100.0,false,false,Game.C.KNIGHT,0.0)
	check(is_equal_approx(target.hp,890.0),"Hunter Eye increases boss damage")
	g.set_relic_loadout([2,-1])
	var max_hp: float = g.stats(Game.C.KNIGHT).health
	g.s[g.hp_key(Game.C.KNIGHT)] = max_hp*.50
	var hp_before: float = g.s[g.hp_key(Game.C.KNIGHT)]
	target = {"hp":1000.0,"max":1000.0,"armor":0.0,"whip_mark":0.0,"ordinal":0,"b":false}
	g.hit_target(target,100.0,false,false,Game.C.KNIGHT,0.0)
	check(g.s[g.hp_key(Game.C.KNIGHT)] > hp_before,"Blood Pact returns health on hit")
	g.set_relic_loadout([3,-1])
	check(g.stats(Game.C.KNIGHT).speed > 1.0,"Hourglass increases attack speed")
	g.set_relic_loadout([5,-1])
	check(is_equal_approx(g.stats(Game.C.KNIGHT).res,.10),"Void Mirror increases magic resistance")
	g.set_relic_loadout([4,-1])
	g.s.relicPhoenixUsed = false
	g.s[g.hp_key(Game.C.KNIGHT)] = 100.0
	g.apply_health_hit(Game.C.KNIGHT,1000.0,1000.0,false,false,{"species":0,"b":false},false)
	check(g.s[g.hp_key(Game.C.KNIGHT)] > 0 and is_equal_approx(g.s[g.hp_key(Game.C.KNIGHT)],g.stats(Game.C.KNIGHT).health*.25) and g.s.relicPhoenixUsed,"Phoenix Ash prevents first lethal hit")
	g.s[g.hp_key(Game.C.KNIGHT)] = 100.0
	g.apply_health_hit(Game.C.KNIGHT,1000.0,1000.0,false,false,{"species":0,"b":false},false)
	check(g.s[g.hp_key(Game.C.KNIGHT)]==0,"Phoenix Ash triggers only once per encounter")
	g.s.relicSlots = [-1,-1]
	g.s.partySlots = [Game.C.KNIGHT,Game.C.KLIN,Game.C.PRIEST]
	var tank_stats: Dictionary = g.stats(Game.C.KNIGHT)
	check(g.has_synergy("steel_line") and is_equal_approx(tank_stats.health,base_health*1.06) and tank_stats.armor>base_armor,"two tanks activate Steel Line")
	g.s.partySlots = [Game.C.ASSASSIN,Game.C.SWORDSMAN,Game.C.PRIEST]
	var melee_damage: float = g.stats(Game.C.ASSASSIN).damage
	check(g.has_synergy("melee_duet") and melee_damage>g.stats(Game.C.ASSASSIN).damage/1.08,"two melee heroes activate role synergy")
	g.s.partySlots = [Game.C.GUNNER,Game.C.ARCHER,Game.C.PRIEST]
	check(g.has_synergy("ranged_volley") and g.stats(Game.C.GUNNER).speed>1.0,"two ranged heroes activate role synergy")
	g.s.partySlots = [Game.C.PRIEST,Game.C.NOON,Game.C.KNIGHT]
	check(g.has_synergy("arcane_resonance") and Game.C.has_role(Game.C.NOON,"magic"),"magic synergy follows role tags")
	g.s.partySlots = [Game.C.PRIEST,Game.C.RUNEMAGE,Game.C.KNIGHT]
	g.s[g.hp_key(Game.C.KNIGHT)] = 100.0
	var heal_before: float = g.s[g.hp_key(Game.C.KNIGHT)]
	g.credit_heal(Game.C.KNIGHT,50.0,g.stats(Game.C.KNIGHT).health,Game.C.PRIEST)
	check(g.has_synergy("field_medic") and is_equal_approx(g.s[g.hp_key(Game.C.KNIGHT)]-heal_before,56.0),"support synergy increases healing")
	var bot := Bot.new()
	g.s.relics = Game.filled(Game.C.RELICS.size(),true)
	g.s.relicSlots = [-1,-1]
	g.s.hardcore = true
	g.s.attempt = true
	g.s.activeTime = 1000.0
	bot.start(g,"user://ironbound_relic_bot_test.jsonl")
	check(bot.manage_relics() and g.s.relicSlots[0]>=0 and g.s.relicSlots[1]>=0 and g.s.relicSlots[0]!=g.s.relicSlots[1],"bot equips two unique relics for boss context")
	check(is_equal_approx(bot.synergy_candidate_bonus(Game.C.KLIN,[Game.C.KNIGHT]),.14),"bot values role synergy completion")
	var app = MainScene.instantiate()
	root.add_child(app)
	await process_frame
	app.game.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	app.game.s.partySlots = [Game.C.KNIGHT,Game.C.KLIN,Game.C.PRIEST]
	app.game.s.relics[0] = true
	app.game.s.relicSlots = [0,-1]
	app.game.s.profileUnlockFloor = 12
	app.switch_page(0)
	await process_frame
	check(app.find_child("PartyRelicSlot0",true,false)!=null and app.find_child("PartyRelicSlot1",true,false)!=null,"two relic slots render in the Squad tab")
	app.switch_page(4)
	await process_frame
	var synergy_button = app.find_child("PartySynergies",true,false) as Button
	check(synergy_button!=null and synergy_button.tooltip_text!="","Heroes tab shows a clickable synergy compendium button")
	synergy_button.emit_signal("pressed")
	await process_frame
	var codex = app.find_child("SynergyCodex",true,false)
	check(codex!=null and app.find_child("SynergyCollection",true,false)!=null,"synergy button opens the full compendium")
	for index in range(Game.C.SYNERGIES.size()):
		check(app.find_child("SynergyEntry%d" % index,true,false)!=null,"synergy compendium includes entry %d" % index)
	var magic_roles = app.find_child("SynergyRequirement4",true,false) as Label
	check(magic_roles!=null and magic_roles.text.contains("Каэль") and magic_roles.text.contains("Нун"),"synergy compendium lists every eligible magic hero")
	app.pages.close_detail_popup()
	await process_frame
	app.paint()
	check(app.synergy_badge.visible and app.synergy_badge.position.x>app.stage_bonus.position.x+app.stage_bonus.size.x,"orange synergy badge sits right of gold buff")
	check(app.synergy_badge.size.x>=190 and app.synergy_badge_text.text=="+6% здоровья · +8% брони","expanded battlefield synergy box shows the exact active buff")
	check(not app.objective.visible,"synergy buff box replaces the objective label without overlapping")
	var field = app.find_child("BattleView",true,false)
	check(app.battle!=null and app.battle.has_method("draw_synergy_field") and not app.battle.has_method("draw_synergy_banner"),"battlefield shows a subtle synergy field link without the ARKANA text plate")
	app.switch_page(0)
	await process_frame
	app.game.s.relics = Game.filled(Game.C.RELICS.size(),true)
	app.pages.open_relic_picker(0)
	await process_frame
	var collection = app.find_child("RelicCollection",true,false)
	var relic_slot_button = app.find_child("PartyRelicSlot0",true,false) as Button
	check(app.pages.detail_popup.z_index==100 and not app.pages.detail_popup.z_as_relative and relic_slot_button!=null and app.pages.detail_popup.z_index>relic_slot_button.z_index,"relic picker is layered above equipped relic slots")
	var slot_tip = relic_slot_button.call("_make_custom_tooltip",relic_slot_button.tooltip_text) as Control
	check(slot_tip!=null and slot_tip.custom_minimum_size.x>=300 and slot_tip.find_child("GothicCorner0",true,false)!=null and contains_label_text(slot_tip,Game.C.RELICS[0].name),"relic slot hover tooltip is a centered gothic card")
	if slot_tip!=null:
		slot_tip.free()
	var long_desc = app.find_child("RelicDescription4",true,false) as Label
	var long_row = app.find_child("RelicEntry4",true,false) as Button
	check(collection!=null and long_desc!=null and long_desc.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART and not long_desc.clip_text and long_desc.size.x>=300,"relic descriptions wrap in the wider collection row")
	check(long_row!=null and long_row.mouse_entered.get_connections().size()>0 and long_row.mouse_exited.get_connections().size()>0 and long_row.has_method("_make_custom_tooltip") and long_row.get_theme_stylebox("hover")!=null,"relic cards have custom hover styling and themed tooltip")
	check(app.pages.detail_popup!=null and not contains_label_text(app.pages.detail_popup,"ОСОБАЯ КРАСНАЯ РЕДКОСТЬ"),"redundant special red rarity label is absent")
	check(app.icon("relic_empty")!=null,"empty relic socket icon loads")
	long_row.emit_signal("pressed")
	await process_frame
	check(app.game.s.relicSlots==[4,-1] and app.pages.detail_popup==null,"clicking a relic card equips it and closes the picker")
	var slot_button = app.find_child("PartyRelicSlot1",true,false) as Button
	slot_button.emit_signal("pressed")
	await process_frame
	check(app.find_child("RelicPicker",true,false)!=null,"clicking a squad relic slot opens its collection")
	print("TARGETED: %d checks, %d failed" % [checks,failures])
	quit(0 if failures==0 else 1)

func contains_label_text(node: Node, phrase: String) -> bool:
	if node is Label and phrase in node.text:
		return true
	for child in node.get_children():
		if contains_label_text(child,phrase):
			return true
	return false
