extends Control

const C = preload("res://scripts/catalog.gd")
const Combat = preload("res://scripts/combat.gd")
const Store = preload("res://scripts/save_store.gd")
const Battle = preload("res://scripts/battle_view.gd")
const Pages = preload("res://scripts/pages.gd")
const OfflineSummary = preload("res://scripts/offline_summary.gd")
const UI = preload("res://scripts/ui_style.gd")
const TipButton = preload("res://scripts/tip_button.gd")
const Tray = preload("res://scripts/tray.gd")
const XpEffect = preload("res://scripts/xp_effect.gd")
const DiscordPresence = preload("res://scripts/discord_presence.gd")
const TabSheen = preload("res://shaders/tab_sheen.gdshader")
const PanelStone = preload("res://shaders/panel_fog.gdshader")
const WindowsStartup = preload("res://scripts/windows_startup.gd")
const Friends = preload("res://scripts/friends.gd")
const InterfaceFX = preload("res://scripts/interface_fx.gd")
const AutoProgress = preload("res://scripts/auto_progress.gd")
const HeroInbox = preload("res://scripts/hero_dialogue_panel.gd")
const Bond = preload("res://scripts/hero_bond.gd")
const Camp = preload("res://scripts/camp_view.gd")
const FRIENDS_PAGE := 8
const TAB_NAMES = ["ОТРЯД","ТАЛАНТЫ","СУМКА","КАРТА","ГЕРОИ","ПИТОМЦЫ","НАСЛЕДИЕ","ДРУЗЬЯ"]
const TAB_DESTINATIONS := [0,1,2,3,4,9,5,8]
const PET_TAB_ICON = preload("res://assets/pet_tab.png")
const TAB_ICONS = ["item1","newtalent0"]
const TAB_ART := [Rect2(71,108,512,456),Rect2(647,109,532,448),Rect2(32,696,580,481),Rect2(637,678,565,479)]
const BATTLE_SIZE := Vector2i(620,444)
const FULL_WIDTH := BATTLE_SIZE.x+8
const SIDE_RAIL_WIDTH := 78
const PANEL_TOP := 78
const DEFAULT_ZOOM := 71
const MIN_ZOOM := 50
const MAX_ZOOM := 150
const WINDOW_PREFS := "user://ironbound_window.cfg"
const NORMAL_DIFFICULTY_COLOR := Color("#f6d893")
const HARDCORE_DIFFICULTY_COLOR := Color("#ff876f")
const HELL_DIFFICULTY_COLOR := Color("#ff532e")
const BOSS_SKULL = preload("res://assets/boss_skull.svg")
const AUTO_ROBOT = preload("res://assets/auto_robot.svg")
const STAGE_ART = preload("res://assets/progress_stage.png")
const XP_ART = preload("res://assets/progress_level.png")
const ABYSS_ART = preload("res://assets/progress_abyss.png")
const ABYSS_COLOR := Color("#d0a0ff")
var game := Combat.new()
var store := Store.new()
var social := Friends.new()
var pages: Control
var battle: Control
var battle_layer := 0
var arena: Control
var tab_buttons: Array[Button] = []
var tab_sheens: Array[ColorRect] = []
var tab_alerts: Array[Label] = []
var spells: Array[Button] = []
var skill_flares: Array[Panel] = []
var flare_tweens: Array[Tween] = []
var interface_fx: Node2D
var seen_cast_counts := Combat.filled(C.ACTIVE.size(),0)
var seen_ready_counts := Combat.filled(C.ACTIVE.size(),0)
var skill_cooldown_frames: Array[StyleBox] = []
var skill_idle_frames: Array[StyleBox] = []
var textures := {}
var equipment_art := {}
var gold: Label
var gold_icon: TextureRect
var place: Label
var enemy: Label
var stage: Label
var stage_bonus: Panel
var stage_bonus_text: Label
var synergy_badge: Panel
var synergy_hint: Panel
var synergy_body: Label
var synergy_badge_text: Label
var camp_view: Control
var camp_button: Button
var camp_badge: Panel
var camp_badge_text: Label
var objective: Label
var stage_bar: ProgressBar
var route_wipe_mark: TextureRect
var profile_popup: ColorRect
var auto_popup: ColorRect
var bot_hint: Panel
var bot_hint_text: Label
var auto_button: Button
var auto_log: RichTextLabel
var auto_status: Label
var auto_progress := AutoProgress.new()
var stage_bar_target := 0.0
var stage_bar_route := -1
var boss_badge: Panel
var stage_effect: Control
var boss_skull: TextureRect
var clock: Label
var xp: Label
var notice: Label
var notice_panel: Panel
var xp_bar: ProgressBar
var summon: Button
var summon_hint: Panel
var summon_hint_text: Label
var summon_hover_time := 0.0
var farm: Button
var portal: Button
var portal_title: Label
var portal_fx := ShaderMaterial.new()
var farm_icon: Control
var farm_stop: Label
var retry_card: Panel
var retry_caption: Label
var retry_clock: Label
var retry_fill: Panel
var pause: Button
var collapse: Button
var settings: Button
var tabs: Control
var game_frame: Panel
var taskbar_mode := false
var strip := preload("res://scripts/taskbar_strip.gd").new()
var strip_anchor := .5
var strip_zoom := DEFAULT_ZOOM
var expanded_battle := false
var normal_position := Vector2i.ZERO
var normal_saved := false
var compact := false
var compact_tween: Tween
var zoom := DEFAULT_ZOOM
var frame_size := Vector2i.ZERO
var hero_inbox: Panel
var inbox_track: Control
var inbox_button: Button
var inbox_badge: Label
var inbox_tween: Tween
var inbox_open := false
var tick_time := 0.0
var paint_time := 0.0
var save_time := 0.0
var camp_clock_ms := Time.get_ticks_msec()
var testing := false
var tray: Node
var discord_presence := DiscordPresence.new()
var pinned := false
var transparency := 0
var battle_passthrough := false
var opacity_pass := ColorRect.new()
var combat_fx := true
var synergy_fx := true
var show_notices := true
var show_dialogue := true
const DIALOGUE_SCALE_MIN := 75
const DIALOGUE_SCALE_MAX := 135
var dialogue_scale := 100
var show_tab_alerts := true
var autostart := false
var pin_button: Button
var meter_panel: Panel
var training_button: Button
var hover_hint := preload("res://scripts/hover_hint.gd").new()
var training: Control
var meter_values: Array[Label] = []
var meter_fills: Array[Panel] = []
var meter_dodges: Label
var hero_meter_rows: Array[Dictionary] = []
var profile_guide_level := 0
var profile_guide_wait := 0.0
const METER_COLORS := [Color("#fa7779"),Color("#7bdd98"),Color("#81b9ff"),Color("#d4a0f4"),Color("#f5b168")]
const METER_ROWS := [0,4,1,2,3]

func _ready() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 120
	add_child(overlay)
	opacity_pass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://shaders/window_opacity.gdshader")
	opacity_pass.material = shader
	overlay.add_child(opacity_pass)
	opacity_pass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	opacity_pass.hide()
	var offline_report := {}
	testing = "--ironbound-test" in OS.get_cmdline_user_args()
	setup_cursors()
	if testing:
		store.path = "user://ironbound_ui_test.json"
	else:
		var loaded := store.load_game(game)
		if not loaded:
			game.prepare_starter_selection()
		game.playtest.start(game.Playtest.DEFAULT_PATH)
		game.record_progress("session_started",{"loaded":loaded,"balance_revision":C.BALANCE_REVISION,
			"version":ProjectSettings.get_setting("application/config/version")},true)
		if loaded:
			game.auto_equip()
			var elapsed := Time.get_unix_time_from_system()-float(game.s.stamp)/1000.0
			offline_report = store.simulate_offline(game,elapsed)
		game.update_world_event()
		save_now()
	theme = UI.skin()
	if not testing:
		var config := ConfigFile.new()
		if config.load(WINDOW_PREFS) == OK:
			var monitor := int(config.get_value("window","monitor",-1))
			if monitor >= 0 and monitor < DisplayServer.get_screen_count():
				get_window().current_screen = monitor
			battle_passthrough = config.get_value("window","battle_passthrough",false) == true
			set_transparency(int(config.get_value("window","transparency",0)))
			combat_fx = config.get_value("window","combat_fx",true) == true
			synergy_fx = config.get_value("window","synergy_fx",true) == true
			zoom = clampi(int(config.get_value("window","scale",DEFAULT_ZOOM)),MIN_ZOOM,MAX_ZOOM)
			taskbar_mode = config.get_value("window","taskbar",false) == true
			strip_zoom = clampi(int(config.get_value("window","strip_zoom",DEFAULT_ZOOM)),MIN_ZOOM,MAX_ZOOM)
			strip_anchor = clampf(float(config.get_value("window","strip_anchor",.5)),0,1)
			pinned = config.get_value("window","pinned",false) == true
			show_notices = config.get_value("window","notices",true) == true
			show_dialogue = config.get_value("window","hero_dialogue",true) == true
			dialogue_scale = clampi(int(config.get_value("window","dialogue_scale",100)),DIALOGUE_SCALE_MIN,DIALOGUE_SCALE_MAX)
			show_tab_alerts = config.get_value("window","tab_alerts",true) == true
			auto_progress.prefer_new = config.get_value("bot","prefer_new",true) == true
			auto_progress.auto_camp = config.get_value("bot","auto_camp",true) == true
			auto_progress.party_locked = config.get_value("bot","party_locked",false) == true
		if supports_autostart():
			autostart = WindowsStartup.restore(autostart_executable())
	social.game = game
	social.store = store
	if testing:
		social.path = "user://ironbound_friends_ui_test.json"
	add_child(social)
	construct()
	var start_folded: bool = taskbar_mode and not game.s.starterPending and offline_report.get("elapsed",0.0) <= Store.OFFLINE_REPORT_SECONDS
	social.changed.connect(update_social_badge)
	social.unread_changed.connect(update_social_badge)
	tray = Tray.new()
	tray.app = self
	add_child(tray)
	discord_presence.game = game
	add_child(discord_presence)
	if game.s.starterPending:
		begin_starter_selection()
	else:
		switch_page(0)
	if start_folded:
		compact = true
		apply_strip_menu()
	if offline_report.get("elapsed",0.0) > Store.OFFLINE_REPORT_SECONDS:
		show_offline_summary(offline_report)
	paint()

func setup_cursors() -> void:
	var cursor := preload("res://scripts/animated_cursor.gd").new()
	add_child(cursor)
	cursor.add_shape(Input.CURSOR_ARROW,icon("cursor_arrow"),Vector2i(2,2))
	cursor.add_shape(Input.CURSOR_POINTING_HAND,icon("cursor_point"),Vector2i(14,3))
	for shape in [Input.CURSOR_DRAG,Input.CURSOR_CAN_DROP,Input.CURSOR_MOVE]:
		Input.set_custom_mouse_cursor(icon("cursor_drag"),shape,Vector2(16,16))
	Input.set_custom_mouse_cursor(icon("cursor_blocked"),Input.CURSOR_FORBIDDEN,Vector2(16,16))

func show_offline_summary(report: Dictionary) -> void:
	var summary := OfflineSummary.new()
	add_child(summary)
	summary.show_rewards(self,report)

func hero_portrait(hero: int, costume := -1) -> Texture2D:
	var base := icon(C.PORTRAITS[hero])
	var selected_costume := Pages.Wardrobe.selected_costume(game.s,hero) if costume < 0 else costume
	if hero==C.Expansion.MARTYR and selected_costume == 0:
		var closeup=AtlasTexture.new()
		closeup.atlas=base
		closeup.region=Rect2(75,0,936,1248)
		closeup.filter_clip=true
		return closeup
	return Pages.Wardrobe.portrait(hero,clampi(selected_costume,0,2),base)

func hero_avatar(hero: int, costume := -1) -> AtlasTexture:
	var portrait := hero_portrait(hero,costume)
	var region := Rect2(Vector2.ZERO,portrait.get_size())
	var crop := AtlasTexture.new()
	crop.atlas = portrait
	if portrait is AtlasTexture:
		region = portrait.region
		crop.atlas = portrait.atlas
	var side := minf(region.size.x,region.size.y)
	crop.region = Rect2(region.position+Vector2((region.size.x-side)*.5,0),Vector2(side,side))
	crop.filter_clip = true
	return crop

func icon(file: String) -> Texture2D:
	if not textures.has(file):
		if file.begins_with("exp"):
			textures[file] = preload("res://scripts/expansion_icons.gd").texture(file)
			return textures[file]
		if file.begins_with("talent_duo_") and file != "talent_duo_atlas":
			var index := int(file.trim_prefix("talent_duo_"))
			var atlas := icon("talent_duo_atlas")
			var cell := atlas.get_size()/Vector2(4,2)
			var art := AtlasTexture.new()
			art.atlas = atlas
			art.region = Rect2(Vector2(index%4,floori(index/4.0))*cell,cell)
			art.filter_clip = true
			textures[file] = art
			return art
		var extension := ".webp" if file.begins_with("lilith_skill_") else (".jpg" if file == "worldmap" else ".png")
		if file.begins_with("legacy_") or file.begins_with("gunner_finish_icon_") or file in C.ASSASSIN_ICONS or ((file.begins_with("succubus_") or file.begins_with("runemage_")) and not file.ends_with("_portrait")) or file in ["pin_window","meter_icon"] or file.begins_with("relic_"):
			extension = ".svg"
		textures[file] = load("res://assets/" + file + extension)
	return textures[file]

func gear_icon(hero: int, slot: int, item: Variant = null) -> Texture2D:
	if hero == C.GUNNER and slot == 0 and int(game.s.gunnerCostume) in [1,2]:
		return icon("gunner_finish_icon_%d" % int(game.s.gunnerCostume))
	if hero != C.KNIGHT and slot < C.WEAPON_SLOTS:
		if hero >= C.PRIEST and hero <= C.LINA:
			return equipment_cell("class_equipment_icons",Vector2i((hero-C.PRIEST)*2+slot,0))
		return icon(C.item_icon(hero,slot))
	var variant := 0 if item == null else posmod(str(item.get("id","")).hash(),3)
	return equipment_cell("equipment_icons",Vector2i(slot,variant))

func equipment_cell(file: String, cell: Vector2i) -> Texture2D:
	var key := Vector3i(cell.x,cell.y,0 if file == "equipment_icons" else 1)
	if not equipment_art.has(key):
		var art := AtlasTexture.new()
		art.atlas = icon(file)
		art.region = Rect2(Vector2(cell)*72.0,Vector2(72,72))
		art.filter_clip = true
		equipment_art[key] = art
	return equipment_art[key]

func tab_icon(index: int) -> Texture2D:
	if TAB_DESTINATIONS[index] == 9:
		return PET_TAB_ICON
	if TAB_DESTINATIONS[index] == 8:
		return icon("ui_heroes")
	if index < TAB_ICONS.size():
		return icon(TAB_ICONS[index])
	var atlas := icon("ui_tabs_atlas")
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = TAB_ART[TAB_DESTINATIONS[index]-TAB_ICONS.size()]
	texture.filter_clip = true
	return texture

func construct() -> void:
	arena = Control.new()
	arena.name = "BattleBlock"
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.size = Vector2(BATTLE_SIZE)
	add_child(arena)
	var outline := UI.plate(arena,Rect2(Vector2.ZERO,Vector2(BATTLE_SIZE)),UI.PANEL,UI.GOLD)
	outline.add_theme_stylebox_override("panel",UI.slate_box())
	UI.banner(arena,Rect2(1,1,618,42),true)
	add_window_drag_handle(arena,Rect2(1,1,618,42))
	var title := UI.heading(arena,"✦ IRONBOUND",Rect2(10,1,172,42),21,HORIZONTAL_ALIGNMENT_LEFT)
	var title_width := title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var version := UI.label(arena,"v"+str(ProjectSettings.get_setting("application/config/version")),
		Rect2(roundf(title.position.x+title_width)+8,1,46,42),13,UI.DIM)
	version.name = "GameVersion"
	gold_icon = UI.picture(arena,icon("coin"),Rect2(190,7,28,28))
	gold = UI.strong(UI.label(arena,"",Rect2(259,1,66,42),17,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	pause = UI.button(arena,"Пауза",Rect2(332,8,63,29),toggle_pause,15)
	collapse = UI.button(arena,"Меню",Rect2(399,8,62,29),toggle_compact,15)
	settings = UI.button(arena,"Настройки",Rect2(465,8,87,29),func(): switch_page(7),14)
	settings.name = "Settings"
	var minimize := UI.button(arena,"−",Rect2(556,8,27,29),minimize_to_strip,18)
	minimize.name = "MinimizeGame"
	hover_hint.bind_text(minimize,"Свернуть бой к панели задач")
	var close := UI.button(arena,"×",Rect2(587,8,27,29),close_game,18)
	close.name = "CloseGame"
	close.tooltip_text = "Свернуть в трей. Для выхода используй меню значка."
	UI.plate(arena,Rect2(1,43,618,233),UI.INK,UI.GOLD)
	battle = Battle.new()
	battle.combat_fx = combat_fx
	battle.synergy_fx = synergy_fx
	battle.game = game
	battle.show_dialogue = show_dialogue
	battle.dialogue_scale = dialogue_scale/100.0
	UI.put(arena,battle,Rect2(2,44,616,231))
	battle_layer = battle.get_index()
	place = UI.strong(UI.label(arena,"",Rect2(10,47,298,24),15,UI.TEXT))
	enemy = UI.strong(UI.label(arena,"",Rect2(311,47,298,24),15,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT))
	for label in [place,enemy]:
		label.add_theme_color_override("font_shadow_color",Color("#160d16"))
		label.add_theme_constant_override("shadow_offset_x",1)
		label.add_theme_constant_override("shadow_offset_y",2)
	auto_button = UI.button(arena,"",Rect2(10,74,27,26),open_auto_progress)
	auto_button.name = "AutoProgress"
	auto_button.toggle_mode = true
	auto_button.add_theme_stylebox_override("normal",UI.box(Color("#112d4577"),Color("#4787a699")))
	auto_button.add_theme_stylebox_override("hover",UI.box(Color("#204264"),Color("#9ad9ef"),2))
	auto_button.add_theme_stylebox_override("pressed",UI.box(Color("#285d79"),Color("#99e9ff"),2))
	UI.picture(auto_button,AUTO_ROBOT,Rect2(4,3,19,19))
	refresh_auto_button()
	camp_button = UI.button(arena,"",Rect2(569,234,39,35),open_camp)
	camp_button.name = "OpenCamp"
	camp_button.accessibility_name = "Разбить лагерь"
	camp_button.tooltip_text = "Разбить лагерь на 30 минут"
	camp_button.add_theme_stylebox_override("normal",UI.box(Color("#3a2627dd"),Color("#b87b55")))
	camp_button.add_theme_stylebox_override("hover",UI.box(Color("#664038"),Color("#ffce93")))
	camp_button.add_theme_stylebox_override("pressed",UI.box(Color("#4b2c25"),Color("#ffdcac")))
	camp_button.add_theme_stylebox_override("disabled",UI.box(Color("#2d2229dd"),Color("#785c4d")))
	UI.picture(camp_button,preload("res://assets/camp_icon.svg"),Rect2(6,4,27,27))
	pin_button = UI.button(arena,"",Rect2(548,74,27,26),toggle_pin)
	pin_button.name = "PinWindow"
	pin_button.toggle_mode = true
	pin_button.tooltip_text = "Закрепить поверх остальных окон"
	UI.picture(pin_button,icon("pin_window"),Rect2(4,3,19,19))
	pin_button.set_pressed_no_signal(pinned)
	var meter_button := UI.button(arena,"",Rect2(581,74,27,26),toggle_meter)
	meter_button.name = "BattleMeter"
	hover_hint.bind_text(meter_button, "Сводка боя за последние 60с")
	meter_button.add_theme_stylebox_override("normal",UI.box(Color("#471a2777"),Color("#a44a4d99")))
	UI.picture(meter_button,icon("meter_icon"),Rect2(4,3,19,19))
	build_meter()
	add_child(hover_hint)
	notice_panel = UI.plate(arena,Rect2(25,243,535,26),Color("#1a101ae0"),Color("#bd8954b3"),1)
	notice_panel.name = "BattleNotice"
	notice = UI.strong(UI.label(notice_panel,"",Rect2(5,0,525,26),14,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	notice_panel.hide()
	UI.plate(arena,Rect2(1,276,618,167),UI.PANEL,UI.BORDER)
	UI.shade(arena,Rect2(3,278,614,163),PanelStone)
	stage = UI.strong(UI.label(arena,"",Rect2(9,323,233,24),18,UI.TEXT))
	build_stage_progress()
	stage_bonus = UI.plate(arena,Rect2(151,324,120,22),Color("#482817"),Color("#bd8044"),1)
	stage_bonus.mouse_filter = Control.MOUSE_FILTER_PASS
	UI.picture(stage_bonus,icon("coin"),Rect2(5,3,16,16))
	stage_bonus_text = UI.strong(UI.label(stage_bonus,"",Rect2(22,0,94,22),12,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	synergy_badge = UI.plate(arena,Rect2(275,324,126,22),Color("#482817"),Color("#bd8044"),1)
	synergy_badge.name = "PartySynergy"
	synergy_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.strong(UI.label(synergy_badge,"✦",Rect2(3,0,18,22),13,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	synergy_badge_text = UI.strong(UI.label(synergy_badge,"",Rect2(21,0,101,22),12,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	synergy_badge_text.name = "PartySynergyEffect"
	synergy_badge.hide()
	synergy_hint = UI.plate(arena,Rect2(34,100,552,210),UI.INK,UI.GOLD,2)
	synergy_hint.add_theme_stylebox_override("panel",UI.ornate_box(UI.INK,UI.GOLD))
	synergy_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	synergy_hint.z_index = 350
	UI.heading(synergy_hint,"СИНЕРГИИ ОТРЯДА",Rect2(10,8,532,24),17)
	synergy_body = UI.label(synergy_hint,"",Rect2(18,38,516,0),16,UI.TEXT)
	synergy_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	synergy_body.clip_text = false
	synergy_hint.hide()
	camp_badge = UI.plate(arena,Rect2(405,324,114,22),Color("#4a2d23"),Color("#d49c66"),1)
	camp_badge.name = "CampBuff"
	camp_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	camp_badge_text = UI.strong(UI.label(camp_badge,"",Rect2(3,0,108,22),12,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	objective = UI.label(arena,"",Rect2(355,323,167,24),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	clock = UI.label(arena,"",Rect2(525,323,86,24),14,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
	clock.tooltip_text = "Активное игровое время"
	for index in range(C.ACTIVE.size()):
		var item: Array = C.ACTIVE[index]
		var hero := floori(index/3.0)
		var button := tip_button("",Rect2(9,283,62,36),func(): cast_manual(index),arena,icon(item[2]),15)
		button.name = "Skill%d" % index
		button.add_theme_constant_override("icon_max_width",23)
		var color: Color = C.HERO_COLORS[hero]
		var dim := color.lerp(UI.INK,.36)
		button.add_theme_stylebox_override("normal",UI.gradient_box(Color("#35202e"),UI.INK,color,3))
		button.add_theme_stylebox_override("hover",UI.gradient_box(color.darkened(.62),UI.INK,color.lightened(.20),3))
		button.add_theme_stylebox_override("pressed",UI.stone_box(color.darkened(.60),color.lightened(.25),3))
		button.add_theme_color_override("font_disabled_color",color.lightened(.36))
		skill_cooldown_frames.append(UI.gradient_box(color.darkened(.73),UI.INK,color,3))
		skill_idle_frames.append(UI.stone_box(Color("#241720"),dim,3))
		var flare := UI.plate(button,Rect2(1,1,60,34),Color(color,.20),Color(color.lightened(.55),.78))
		flare.name = "ReadyFlare"
		flare.modulate.a = 0
		skill_flares.append(flare)
		flare_tweens.append(null)
		button.skill_card = {"name":item[0],"role":C.SHORT[hero]+" · "+C.HERO_CLASSES[hero],
			"color":color,"plain":item[1],"description":UI.description(item[1],C.COLORS[item[3]]),
			"icon":icon(item[2]),"cooldown":float(C.COOLDOWNS[index]),"passive":index in C.PASSIVE_SKILLS}
		button.tooltip_text = item[0]
		spells.append(button)
	farm = UI.button(arena,"",Rect2(568,396,43,43),toggle_farm)
	farm.name = "RepeatRoute"
	hover_hint.bind_text(farm, "Остаться в области и фармить без автоматического вызова босса.")
	farm.toggle_mode = true
	for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var active_state: bool = state in ["pressed","hover_pressed"]
		var skin := UI.box(Color("#3a1c29") if active_state else Color("#211723"),
			Color("#f2c578") if active_state or state == "hover" else UI.BORDER,2)
		skin.set_corner_radius_all(23)
		if state == "focus":
			skin.bg_color = Color.TRANSPARENT
		farm.add_theme_stylebox_override(state,skin)
	farm_icon = preload("res://scripts/repeat_route_fx.gd").new()
	UI.put(farm,farm_icon,Rect2(0,0,43,43))
	farm_stop = UI.strong(UI.label(farm,"■",Rect2(0,0,43,43),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	retry_card = UI.plate(arena,Rect2(391,397,170,41),UI.INK,UI.GOLD,2)
	retry_card.name = "RecoveryRetry"
	retry_card.add_theme_stylebox_override("panel",UI.gradient_box(Color("#432334"),UI.INK,Color("#ce9e5e"),2))
	hover_hint.bind_text(retry_card, "Отряд фармит предыдущий этап. Когда время истечёт, он закончит текущий бой и повторит попытку. После трёх поражений на одном боссе ожидание сокращается до 5 мин. Выключение зацикливания отменяет повтор.")
	retry_card.mouse_filter = Control.MOUSE_FILTER_STOP
	retry_caption = UI.strong(UI.label(retry_card,"",Rect2(0,1,170,17),13,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	retry_clock = UI.strong(UI.label(retry_card,"",Rect2(0,16,170,21),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.plate(retry_card,Rect2(6,36,158,3),Color("#482c32"),Color.TRANSPARENT,0)
	retry_fill = UI.plate(retry_card,Rect2(6,36,158,3),Color("#d5a35b"),Color.TRANSPARENT,0)
	retry_card.hide()
	summon = UI.button(arena,"Босс автоматически",Rect2(9,398,211,39),summon_boss,16,icon("seal"))
	summon_hint = UI.plate(arena,Rect2(10,358,270,30),Color("#21131ef5"),UI.GOLD,2)
	summon_hint.z_index = 20
	summon_hint_text = UI.strong(UI.label(summon_hint,"",Rect2(6,0,258,30),13,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	summon_hint.hide()
	get_window().focus_exited.connect(func():
		summon_hover_time = 0.0
		summon_hint.hide())
	xp_bar = make_bar(Rect2(9,369,602,23),Color("#79a6c5"),Color("#36566c"))
	xp_bar.name = "ProfileProgress"
	xp_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	xp_bar.add_theme_stylebox_override("fill",StyleBoxEmpty.new())
	var xp_effect := XpEffect.new()
	xp_effect.name = "XpGlow"
	xp_effect.target = xp_bar
	xp_effect.art = XP_ART
	UI.put(arena,xp_effect,xp_bar.get_rect())
	xp = UI.strong(UI.label(arena,"",xp_bar.get_rect(),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	xp.position.y -= 1
	camp_view = Camp.new()
	camp_view.name = "CampView"
	camp_view.app = self
	camp_view.z_index = 35
	camp_view.hide()
	UI.put(arena,camp_view,Rect2(2,44,616,398))
	xp.add_theme_color_override("font_shadow_color",Color("#120d14"))
	xp.add_theme_constant_override("shadow_offset_y",1)
	tabs = Control.new()
	UI.put(self,tabs,Rect2(4,4,620,72))
	var tab_frame := UI.plate(tabs,Rect2(0,0,620,72),UI.INK,UI.GOLD)
	tab_frame.add_theme_stylebox_override("panel",UI.slate_box())
	var tab_width := 598.0/TAB_NAMES.size()
	for index in range(TAB_NAMES.size()):
		var destination: int = TAB_DESTINATIONS[index]
		var button := UI.button(tabs,"",Rect2(12+index*tab_width,8,tab_width-3,60),func(): switch_page(destination))
		button.name = "TabPets" if destination == 9 else "Tab%d" % (6 if destination == FRIENDS_PAGE else destination)
		button.toggle_mode = true
		button.tooltip_text = TAB_NAMES[index]
		var sheen := UI.shade(button,Rect2(2,2,tab_width-7,56),TabSheen)
		sheen.visible = false
		tab_sheens.append(sheen)
		UI.picture(button,tab_icon(index),Rect2((tab_width-42)/2,5,39,34))
		UI.strong(UI.label(button,TAB_NAMES[index],Rect2(2,38,tab_width-7,18),12,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
		tab_buttons.append(button)
		var badge := UI.plate(button,Rect2(tab_width-32,3,25,18),Color("#862837"),Color("#ffb37d"),1)
		badge.name = "TabAlert"
		tab_alerts.append(UI.strong(UI.label(badge,"",Rect2(0,0,25,18),12,Color("#fff0d6"),HORIZONTAL_ALIGNMENT_CENTER)))
	pages = Pages.new()
	pages.app = self
	pages.game = game
	UI.put(self,pages,Rect2(4,PANEL_TOP,620,255))
	game_frame = UI.window_frame(self)
	game_frame.z_index = 101
	interface_fx = InterfaceFX.new()
	interface_fx.frame = game_frame
	interface_fx.top_level = true
	add_child(interface_fx)
	build_hero_inbox()
	strip.setup(self)
	portal = UI.button(arena,"",Rect2(548,148,48,76),use_portal)
	portal.name = "FrontierPortal"
	for state in ["normal","hover","pressed","focus"]:
		portal.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var vortex := ColorRect.new()
	vortex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portal.set_meta("own_hover_fx",true)
	portal_fx.shader = preload("res://shaders/frontier.gdshader")
	vortex.material = portal_fx
	UI.put(portal,vortex,Rect2(-12,0,72,78))
	portal_title = UI.strong(UI.label(portal,"",Rect2(-20,-19,88,20),14,Color("#ffe1ac"),HORIZONTAL_ALIGNMENT_CENTER))
	portal_title.add_theme_color_override("font_outline_color",Color("#250614"))
	portal_title.add_theme_constant_override("outline_size",5)
	portal.mouse_entered.connect(func(): vortex.modulate = Color(1.3,1.3,1.3))
	portal.mouse_exited.connect(func(): vortex.modulate = Color.WHITE)
	add_child(strip)
	var window := get_window()
	window.borderless = true
	window.unresizable = true
	window.transparent = true
	window.transparent_bg = true
	window.always_on_top = pinned
	window.close_requested.connect(close_game)

func build_hero_inbox() -> void:
	inbox_track = Control.new()
	inbox_track.name = "HeroDialogueTrack"
	inbox_track.clip_contents = true
	inbox_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inbox_track.z_index = 45
	UI.put(self,inbox_track,Rect2(4-HeroInbox.SIZE.x,4,HeroInbox.SIZE.x,HeroInbox.SIZE.y))
	hero_inbox = HeroInbox.new()
	hero_inbox.name = "HeroDialoguePanel"
	hero_inbox.app = self
	hero_inbox.hide()
	inbox_track.add_child(hero_inbox)
	inbox_button = UI.button(self,"",Rect2(-23,105,27,74),toggle_hero_inbox)
	inbox_button.name = "HeroDialogueToggle"
	inbox_button.pivot_offset = Vector2(27,37)
	inbox_button.accessibility_name = "Диалоги отряда"
	inbox_button.z_index = 46
	inbox_button.tooltip_text = "Диалоги отряда"
	inbox_button.set_meta("interface_fx",HeroInbox.RED)
	inbox_button.add_theme_stylebox_override("normal",UI.gradient_box(Color("#452537"),Color("#1a111c"),Color("#90623f"),1))
	inbox_button.add_theme_stylebox_override("hover",UI.gradient_box(Color("#733349"),Color("#2b1728"),Color("#e5ad68"),1))
	inbox_button.add_theme_stylebox_override("pressed",UI.gradient_box(Color("#6d2c49"),Color("#221421"),Color("#ffcc85"),1))
	UI.trim(inbox_button,Rect2(1,1,25,72),8)
	var arrow := Polygon2D.new()
	arrow.position = Vector2(6,27)
	arrow.polygon = PackedVector2Array([Vector2(12,0),Vector2(0,10),Vector2(12,20),Vector2(14,17),Vector2(6,10),Vector2(14,3)])
	arrow.color = Color("#d69a58")
	arrow.antialiased = true
	inbox_button.add_child(arrow)
	var glint := Line2D.new()
	glint.points = PackedVector2Array([Vector2(12,1),Vector2(2,10),Vector2(12,18)])
	glint.width = 1.0
	glint.antialiased = true
	glint.default_color = Color("#ffe4a8")
	arrow.add_child(glint)
	inbox_badge = UI.strong(UI.label(inbox_button,"",Rect2(4,4,19,17),11,Color("#ffe3c3"),HORIZONTAL_ALIGNMENT_CENTER))
	var badge_style := UI.box(Color("#932d49"),Color("#e69786"),1)
	badge_style.set_corner_radius_all(3)
	inbox_badge.add_theme_stylebox_override("normal",badge_style)

func toggle_hero_inbox() -> void:
	if inbox_open:
		close_hero_inbox()
		return
	if compact or (is_instance_valid(compact_tween) and compact_tween.is_running()) or game.s.starterPending or not game.available(game.selected):
		return
	if is_instance_valid(inbox_tween):
		inbox_tween.kill()
	inbox_open = true
	if DisplayServer.get_name() != "headless":
		var window := get_window()
		if window.position.x < screen_area().position.x:
			window.position.x = screen_area().position.x
	update_window_hit_region()
	hero_inbox.position.x = HeroInbox.SIZE.x
	hero_inbox.modulate.a = .15
	hero_inbox.show()
	hero_inbox.open_for(game.selected)
	inbox_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	inbox_tween.tween_property(hero_inbox,"position:x",0.0,.29)
	inbox_tween.tween_property(hero_inbox,"modulate:a",1.0,.24)
	paint_hero_inbox()

func close_hero_inbox(immediate := false) -> void:
	if not is_instance_valid(hero_inbox) or not hero_inbox.visible:
		return
	if is_instance_valid(inbox_tween):
		inbox_tween.kill()
	if immediate:
		finish_close_hero_inbox()
		return
	inbox_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	inbox_tween.tween_property(hero_inbox,"position:x",HeroInbox.SIZE.x,.24)
	inbox_tween.tween_property(hero_inbox,"modulate:a",0.0,.24)
	inbox_tween.finished.connect(finish_close_hero_inbox)

func finish_close_hero_inbox() -> void:
	inbox_open = false
	if taskbar_mode and DisplayServer.get_name() != "headless":
		strip.snap(screen_area())
	hero_inbox.hide()
	update_window_hit_region()
	paint_hero_inbox()

func paint_hero_inbox() -> void:
	if game.s.starterPending and inbox_open:
		close_hero_inbox(true)
		return
	inbox_button.visible = not inbox_open and not compact and not game.s.starterPending
	var unread := 0
	for hero in game.weapon_loot_party():
		if Bond.pending(game,hero):
			unread += 1
	inbox_badge.visible = unread > 0
	inbox_badge.text = str(unread)
	inbox_button.tooltip_text = "Диалоги отряда · новых: %d" % unread if unread > 0 else "Диалоги отряда"
	if inbox_open:
		hero_inbox.refresh()

func debug_costumes(unlock: bool) -> void:
	game.s.bondCostumesDebug = unlock
	if not unlock:
		for hero in range(C.HERO_IDS.size()):
			var costume := Pages.Wardrobe.selected_costume(game.s,hero)
			if not Bond.costume_unlocked(game.s,hero,costume):
				Pages.Wardrobe.set_costume(game.s,hero,0)
	commit()
	social.broadcast_profile()

var meter_team_rows: Array[Dictionary] = []

func build_meter() -> void:
	meter_panel = UI.plate(arena,Rect2(289,102,319,173),Color("#21111bef"),Color("#a8525e"))
	meter_panel.name = "MeterPanel"
	meter_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	meter_panel.add_theme_stylebox_override("panel",UI.ornate_box(Color("#2a1720f8"),UI.GOLD))
	UI.heading(meter_panel,"СВОДКА БОЯ · ДО 60с",Rect2(32,1,278,22),14)
	training_button = UI.button(meter_panel,"",Rect2(5,3,23,23),open_training)
	training_button.name = "TrainingDummy"
	hover_hint.bind_text(training_button, "Тренировочная арена\nБосс или три противника")
	training_button.draw.connect(draw_dummy)
	hover_hint.bind_text(meter_panel, "Сводка за последние 60с\nЛечение учитывает только восстановленное здоровье. Поглощение включает броню, щиты и снижение урона. Входящий урон показывает потерю здоровья.")
	meter_fills.resize(5)
	meter_values.resize(5)
	var row := 0
	for metric: int in [game.Meter.DAMAGE,game.Meter.HEALING]:
		for slot in range(C.PARTY_LIMIT):
			var y := 23+row*16
			var label := UI.label(meter_panel,"",Rect2(10,y,148,16),12,METER_COLORS[metric])
			var track := UI.plate(meter_panel,Rect2(161,y+5,83,6),Color("#392735"),Color("#674658"),1)
			var fill := UI.plate(meter_panel,Rect2(161,y+5,0,6),METER_COLORS[metric],Color.TRANSPARENT,0)
			var value := UI.strong(UI.label(meter_panel,"0,0",Rect2(248,y,61,16),12,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT))
			hero_meter_rows.append({"metric":metric,"slot":slot,"label":label,"track":track,"fill":fill,"value":value})
			row += 1
	# Keep the original aggregate meter data available to other UI/test code.
		meter_fills[metric] = UI.plate(meter_panel,Rect2(161,0,0,6),METER_COLORS[metric],Color.TRANSPARENT,0)
		meter_values[metric] = UI.label(meter_panel,"",Rect2(248,0,61,16),12)
		meter_fills[metric].hide()
		meter_values[metric].hide()
	for metric: int in [game.Meter.TAKEN,game.Meter.ABSORBED,game.Meter.DODGED]:
		var y := 23+row*16
		var title: String = {game.Meter.TAKEN:"Входящий урон / сек.",game.Meter.ABSORBED:"Поглощение / сек.",game.Meter.DODGED:"Уклонения"}[metric]
		var caption := UI.label(meter_panel,title,Rect2(10,y,150,16),12,METER_COLORS[metric])
		if metric == game.Meter.DODGED:
			meter_dodges = caption
		var track := UI.plate(meter_panel,Rect2(161,y+5,83,6),Color("#392735"),Color("#674658"),1)
		meter_fills[metric] = UI.plate(meter_panel,Rect2(161,y+5,0,6),METER_COLORS[metric],Color.TRANSPARENT,0)
		meter_values[metric] = UI.strong(UI.label(meter_panel,"0,0",Rect2(248,y,61,16),12,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT))
		meter_team_rows.append({"label":caption,"track":track,"fill":meter_fills[metric],"value":meter_values[metric]})
		row += 1
	meter_panel.hide()

func toggle_meter() -> void:
	meter_panel.visible = not meter_panel.visible
	update_meter()

func meter_number(value: float) -> String:
	for unit in [[1.0e12," трлн"],[1.0e9," млрд"],[1.0e6," млн"],[1.0e3," тыс"]]:
		if value >= unit[0]:
			return ("%.1f" % (value/unit[0])).replace(".",",")+unit[1]
	return (("%.2f" if value > 0.0 and value < 1.0 else "%.1f") % value).replace(".",",")

func draw_dummy() -> void:
	var b := training_button
	var gold := Color("#ffe4a3") if b.is_hovered() else Color("#dcaa63")
	b.draw_rect(Rect2(10,4,3,17),Color("#935431"))
	b.draw_rect(Rect2(4,9,15,2),gold)
	b.draw_rect(Rect2(8,3,7,5),gold)
	b.draw_rect(Rect2(9,5,5,1),Color("#56252a"))
	b.draw_rect(Rect2(7,9,9,8),Color("#ab6736"))
	b.draw_circle(Vector2(11.5,13),4.5,gold)
	b.draw_circle(Vector2(11.5,13),3.3,Color("#a61326"))
	b.draw_circle(Vector2(11.5,13),1.6,Color("#fff6db"))

func open_training() -> void:
	if training != null or game.s.starterPending or game.s.campRemaining > 0:
		return
	close_hero_inbox(true)
	inbox_button.hide()
	training = preload("res://scripts/training.gd").new()
	UI.put(self,training,popup_area())
	battle.hide()
	training_button.hide()
	training.setup(self)

func close_training() -> void:
	meter_panel.reparent(arena,false)
	meter_panel.position = Vector2(289,102)
	training_button.show()
	meter_panel.show()
	paint_hero_inbox()
	training.queue_free()
	training = null
	battle.show()
	update_meter()

func update_meter(source: Combat = game) -> void:
	if not is_instance_valid(meter_panel) or not meter_panel.visible:
		return
	var values := source.meter.rates(source.meter_time)
	var support_peak := 0.0
	for metric: int in [source.Meter.TAKEN,source.Meter.HEALING,source.Meter.ABSORBED,source.Meter.DODGED]:
		support_peak = maxf(support_peak,values[metric])
	var outgoing_scale := meter_scale(values[source.Meter.DAMAGE])
	var support_scale := meter_scale(support_peak)
	meter_dodges.text = "Уклонения · %d" % source.meter.dodge_count(source.meter_time)
	for metric in range(values.size()):
		var value: float = values[metric]
		var scale := outgoing_scale if metric == source.Meter.DAMAGE else support_scale
		var share := clampf(value/scale,0.0,1.0)
		if metric != source.Meter.DAMAGE:
			share = pow(share,.68)
		meter_values[metric].text = meter_number(value)
		meter_fills[metric].size.x = maxf(2.0,83*share) if value > 0.0 else 0.0
	var row := 0
	for line: Dictionary in hero_meter_rows:
		var hero: int = source.s.partySlots[line.slot]
		var metric: int = line.metric
		var value := source.meter.hero_rate(source.meter_time,hero,metric) if source.available(hero) else 0.0
		var shown := source.available(hero) and (metric != source.Meter.HEALING or value > 0.0 or C.has_role(hero,"support"))
		for key in ["label","track","fill","value"]:
			line[key].visible = shown
		if not shown:
			continue
		var y := 27+row*16
		line.label.position.y = y
		line.track.position.y = y+5
		line.fill.position.y = y+5
		line.value.position.y = y
		row += 1
		var scale := outgoing_scale if metric == source.Meter.DAMAGE else support_scale
		var share := clampf(value/scale,0.0,1.0)
		if metric == source.Meter.HEALING:
			share = pow(share,.68)
		line.label.text = ("%s · %s" % ["Урон" if metric == source.Meter.DAMAGE else "Хил",C.SHORT[hero] if source.available(hero) else "—"])
		line.value.text = meter_number(value)
		hover_hint.bind_text(line.value, grouped_gold(roundi(value))+" / сек.")
		line.fill.size.x = maxf(2.0,83*share) if value > 0.0 else 0.0

	for line: Dictionary in meter_team_rows:
		var y := 27+row*16
		line.label.position.y = y
		line.track.position.y = y+5
		line.fill.position.y = y+5
		line.value.position.y = y
		row += 1
	meter_panel.size.y = 31+row*16

static func meter_scale(value: float) -> float:
	var target := maxf(.1,value*1.22)
	var unit := pow(10.0,floorf(log(target)/log(10.0)))
	for step: float in [1.0,2.0,3.0,5.0,7.0,10.0]:
		if target <= unit*step:
			return unit*step
	return unit*10.0

func toggle_pin() -> void:
	pinned = not pinned
	get_window().always_on_top = pinned
	if is_instance_valid(tray):
		tray.hide_taskbar_button()
	pin_button.set_pressed_no_signal(pinned)
	save_window_preferences()
	var check := pages.find_child("SettingPinned",true,false) as CheckBox
	if check != null:
		check.set_pressed_no_signal(pinned)

func make_bar(area: Rect2, top: Color, bottom: Color) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.max_value = 1.0
	meter.show_percentage = false
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("background",UI.stone_box(Color("#110d15"),Color("#9c8050")))
	meter.add_theme_stylebox_override("fill",UI.gradient_box(top,bottom,Color("#d5b16a"),1))
	UI.put(arena,meter,area)
	return meter

func build_stage_progress() -> void:
	var track := Rect2(9,349,602,13)
	stage_bar = make_bar(track,Color("#f4d28a"),Color("#956328"))
	stage_bar.name = "StageProgress"
	stage_bar.step = 0.0
	stage_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	stage_bar.set_meta("interface_fx",Color("#edb256"))
	stage_bar.add_theme_stylebox_override("fill",StyleBoxEmpty.new())
	stage_effect = XpEffect.new()
	stage_effect.target = stage_bar
	stage_effect.art = STAGE_ART
	UI.put(stage_bar,stage_effect,Rect2(Vector2.ZERO,track.size))
	route_wipe_mark = UI.picture(stage_bar,icon("route_wipe"),Rect2(0,-5,22,22))
	route_wipe_mark.name = "LastRouteWipe"
	route_wipe_mark.mouse_filter = Control.MOUSE_FILTER_PASS
	route_wipe_mark.z_index = 4
	route_wipe_mark.hide()
	for mark in range(1,Combat.ROUTE_SECTIONS):
		var line := ColorRect.new()
		line.color = Color("#24131cae")
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var x := roundf(track.size.x*mark/float(Combat.ROUTE_SECTIONS))
		UI.put(stage_bar,line,Rect2(x-1,2,2,track.size.y-4))
	boss_badge = UI.plate(arena,Rect2(track.end.x-24,343,24,24),Color.TRANSPARENT,Color.TRANSPARENT,0)
	boss_badge.name = "StageBoss"
	boss_badge.z_index = 1
	boss_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	boss_skull = UI.picture(boss_badge,BOSS_SKULL,Rect2(0,0,24,24))
	boss_skull.name = "BossSkull"

func synergy_effect_caption(active_synergies: Array) -> String:
	if active_synergies.size() > 1:
		return "Синергии ×%d" % active_synergies.size()
	var effects: Array[String] = []
	for synergy: Dictionary in active_synergies:
		match str(synergy.id):
			"steel_line": effects.append("+6% HP · +8% брони")
			"melee_duet": effects.append("+8% ближ. урон")
			"ranged_volley": effects.append("+8% темп дальн.")
			"field_medic": effects.append("+12% лечение")
			"arcane_resonance": effects.append("+8% маг. урона")
	return " · ".join(effects)

func paint_stage_progress(data: Dictionary) -> void:
	route_wipe_mark.hide()
	stage_bonus.hide()
	var active_synergies: Array = game.active_synergies()
	synergy_badge.visible = not active_synergies.is_empty()
	synergy_badge_text.text = synergy_effect_caption(active_synergies)
	camp_badge.visible = data.campBuff > 0.0
	var buff_seconds := ceili(data.campBuff)
	camp_badge_text.text = "Отдых · %d мин" % ceili(buff_seconds/60.0)
	if camp_badge.visible:
		camp_badge.tooltip_text = "+%d%% урона отряда\n+20%% золота за бой\nОсталось %02d:%02d:%02d боевого времени" % [game.camp_damage_percent(),buff_seconds/3600,(buff_seconds/60)%60,buff_seconds%60]
	if not active_synergies.is_empty():
		synergy_body.text = game.synergy_tooltip()
	stage_effect.art = ABYSS_ART if data.abyss else STAGE_ART
	if data.abyss:
		stage.text = "Бездна · Босс %d" % (data.abyssWave+1)
		stage.add_theme_color_override("font_color",ABYSS_COLOR)
		if stage_bar_route != 100+int(data.abyssWave):
			stage_bar_route = 100+int(data.abyssWave)
			stage_bar.value = 0.0
		stage_bar_target = 1.0-clampf(data.enemy.hp/data.enemy.max,0,1) if data.enemy != null else 0.0
		stage_bar.tooltip_text = "Сколько здоровья снято с текущего босса"
		boss_badge.tooltip_text = C.BOSSES[int(data.abyssWave)%C.BOSSES.size()]
		boss_skull.self_modulate.a = .95 if data.abyssActive else .60
		return
	var zone: int = data.stage
	var color := HELL_DIFFICULTY_COLOR if data.hell else (HARDCORE_DIFFICULTY_COLOR if data.hardcore else NORMAL_DIFFICULTY_COLOR)
	stage.text = "%s · %d" % ["Ад" if data.hell else ("Хардкор" if data.hardcore else "Обычный"),zone+1]
	stage.add_theme_color_override("font_color",color)
	var route := zone + C.ZONES.size()*(2 if data.hell else (1 if data.hardcore else 0))
	var marks: Array = data.wipeMarksHell if data.hell else (data.wipeMarksHardcore if data.hardcore else data.wipeMarksNormal)
	if zone == 9:
		var fighting: bool = data.enemy != null and data.enemy.b
		var target := 1.0-clampf(data.enemy.hp/data.enemy.max,0,1) if fighting else (1.0 if data.done else 0.0)
		if route != stage_bar_route or target < stage_bar_target:
			stage_bar.value = target
		stage_bar_route = route
		stage_bar_target = target
		stage_bar.tooltip_text = "Сколько здоровья снято с Пустого короля"
		var status := "Нужна печать призыва"
		if fighting:
			status = "В бою"
		elif data.attempt or game.can_summon():
			status = "Готов к бою"
		elif data.done:
			status = "Побеждён"
		boss_badge.tooltip_text = "%s · %s" % [C.BOSSES[zone],status]
		boss_skull.self_modulate.a = 1.0 if fighting or data.attempt or game.can_summon() else .77
		if marks[zone] >= 0:
			route_wipe_mark.position.x = stage_bar.size.x-22.0
			route_wipe_mark.tooltip_text = "Прошлое поражение на Пустом короле"
			route_wipe_mark.show()
		return
	var goal := Combat.route_goal(zone,data.hardcore)
	var kills := maxi(0,data.kills)
	var cleared: bool = data.cleared[zone]
	var repeats: bool = cleared or (data.farmLock and zone < 9)
	# Keep a completed route visible until the next kill starts the next pass.
	var killed := Combat.route_position(kills,goal,repeats)
	var fighting: bool = data.enemy != null and data.enemy.b
	var progress := 1.0 if fighting or data.done else float(killed)/goal
	if route != stage_bar_route:
		stage_bar.value = progress
		stage_bar_route = route
	elif progress < stage_bar_target:
		stage_bar.value = 0.0
	stage_bar_target = progress
	stage_bar.tooltip_text = "Маршрут локации · %d из %d мобов" % [killed,goal]
	var bonus := Combat.route_gold_percent(goal if fighting else killed,goal)
	if bonus > 0:
		var route_percent := 100 if fighting else floori(float(killed)*100.0/goal)
		stage_bonus_text.text = "%d%% · +%d%% зол." % [route_percent,bonus]
		hover_hint.bind_text(stage_bonus, "Каждые 20% маршрута дают +5% к золоту за бой. Максимум +20% на текущем круге.")
		stage_bar.tooltip_text += "\nНаграда за прогресс · +%d%% золота" % bonus
		stage_bonus.show()
	var wipe: float = marks[zone]
	if wipe >= 0:
		route_wipe_mark.position.x = clampf(wipe*stage_bar.size.x-11.0,0.0,stage_bar.size.x-22.0)
		route_wipe_mark.tooltip_text = "Прошлое поражение · %d%% маршрута" % roundi(wipe*100)
		route_wipe_mark.show()
	var ready: bool = game.can_summon() or data.attempt or (zone < 9 and not repeats and kills >= goal)
	var status := "Зачистите локацию"
	if fighting:
		status = "В бою"
	elif ready:
		status = "Призван" if data.attempt else "Доступен"
	elif cleared:
		status = "Побеждён"
	elif kills >= goal and zone < 9:
		status = "Доступен после отключения зацикливания"
	boss_skull.self_modulate.a = 1.0 if fighting or ready else .77
	boss_badge.tooltip_text = "%s · %s" % [C.BOSSES[zone],status]

func update_stage_bar(delta: float) -> void:
	var value := lerpf(stage_bar.value,stage_bar_target,1.0-exp(-11.0*delta))
	stage_bar.value = stage_bar_target if absf(value-stage_bar_target) < .001 else value

func tip_button(value: String, area: Rect2, action: Callable, parent: Control, image: Texture2D = null, font_size := 12) -> Button:
	var button := TipButton.new()
	button.text = value
	button.clip_text = true
	button.icon = image
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",24)
	button.add_theme_font_size_override("font_size",font_size)
	button.pressed.connect(action)
	UI.put(parent,button,area)
	return button

func switch_page(index: int) -> void:
	if not can_open_page(index):
		return
	if compact:
		toggle_compact()
	for i in range(tab_buttons.size()):
		var active_tab: bool = TAB_DESTINATIONS[i] == index
		tab_buttons[i].set_pressed_no_signal(active_tab)
		tab_sheens[i].visible = active_tab
	pages.move_to(index)

func can_open_page(index: int) -> bool:
	if game.s.starterPending:
		return index == 4
	return game.profile_access_level() >= int(game.TAB_UNLOCKS.get(index,1))

func begin_starter_selection() -> void:
	if is_instance_valid(profile_popup):
		profile_popup.queue_free()
		profile_popup = null
	pages.roster_offset = 0
	switch_page(4)
	pages.show_starter_guide()

func current_zoom() -> int:
	return strip_zoom if taskbar_mode else zoom

func minimize_to_strip() -> void:
	if game.s.starterPending or is_instance_valid(profile_popup) or is_instance_valid(auto_popup) or has_node("OfflineSummary"):
		return
	if not taskbar_mode:
		set_taskbar_mode(true)
	elif not compact:
		toggle_compact()
	else:
		expanded_battle = false
		apply_strip_menu()

func set_taskbar_mode(enabled: bool) -> void:
	if enabled == taskbar_mode or (compact_tween and compact_tween.is_running()):
		return
	close_hero_inbox(true)
	if enabled:
		normal_position = get_window().position
		normal_saved = true
	taskbar_mode = enabled
	expanded_battle = false
	compact = false
	if enabled and not game.s.starterPending:
		switch_page(0)
		compact = true
	apply_strip_menu()
	resize_game_window(not enabled and not normal_saved)
	if not enabled and normal_saved:
		var area := screen_area()
		get_window().position = normal_position.clamp(area.position,area.end-get_window().size)
	save_window_preferences()
	if not compact:
		pages.refresh(true)
	paint()

func apply_strip_menu() -> void:
	tabs.visible = not compact
	pages.visible = not compact
	strip.bar.visible = not compact
	strip.menu.text = "Меню" if compact else "Скрыть"
	paint_hero_inbox()
	reflow()
	update_window_hit_region()

func expand_battle() -> void:
	expanded_battle = true
	reflow()

func portal_available() -> bool:
	var s: Dictionary = game.s
	return training == null and not s.starterPending and not s.abyss and s.campRemaining <= 0 and s.stage < s.frontier

func use_portal() -> void:
	if portal_available() and game.travel_from_map(game.s.frontier):
		pages.viewed = game.s.stage
		commit()

func sync_strip(top: int) -> void:
	var use_strip: bool = taskbar_mode and not expanded_battle
	strip.position.y = top
	strip.visible = use_strip
	arena.visible = not use_strip
	if battle.taskbar_mode != use_strip:
		var controls: Control = strip if use_strip else arena
		for node: Control in [farm,portal,camp_view]:
			node.reparent(controls,false)
		farm.scale = Vector2.ONE*(.77 if use_strip else 1.0)
		farm.position = Vector2(536,201) if use_strip else Vector2(568,396)
		portal.position = Vector2(614,115) if use_strip else Vector2(548,148)
		camp_view.set_strip(use_strip)
		battle.moving_view = true
		battle.taskbar_mode = use_strip
		battle.clip_contents = not use_strip
		var parent: Node = strip.field if use_strip else arena
		battle.reparent(parent,false)
		parent.move_child(battle,0 if use_strip else battle_layer)
		battle.position = Vector2(18,49) if use_strip else Vector2(2,44)
		battle.size = Vector2(576,216) if use_strip else Vector2(616,231)
		if battle.speech_layer.is_inside_tree():
			battle.speech_layer.reparent(parent,false)
		else:
			sync_speech_layer.call_deferred()
		battle.moving_view = false
		battle.queue_redraw()

func sync_speech_layer() -> void:
	if battle.speech_layer.get_parent() != battle.get_parent():
		battle.speech_layer.reparent(battle.get_parent(),false)

func toggle_compact() -> void:
	if is_instance_valid(profile_popup) or is_instance_valid(auto_popup) or has_node("OfflineSummary"):
		return
	if game.s.starterPending or (is_instance_valid(compact_tween) and compact_tween.is_running()):
		return
	if taskbar_mode:
		if not compact:
			pages.ack_bag_view()
			close_hero_inbox(true)
		compact = not compact
		expanded_battle = false
		apply_strip_menu()
		if not compact:
			pages.refresh(true)
			var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			for panel: Control in [pages,tabs,strip.bar,game_frame]:
				reveal.tween_property(panel,"modulate:a",1.0,.18).from(0.0)
			reveal.tween_property(pages,"position:y",float(PANEL_TOP),.20).from(PANEL_TOP+14.0)
			reveal.tween_property(tabs,"position:y",4.0,.20).from(18.0)
		return
	if compact:
		compact = false
		update_window_hit_region()
		for panel in [pages,tabs]:
			panel.modulate.a = 0.0
			panel.show()
		animate_top_menu(true)
	else:
		pages.ack_bag_view()
		close_hero_inbox(true)
		animate_top_menu(false)

func animate_top_menu(opening: bool) -> void:
	compact_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	compact_tween.set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN_OUT)
	if opening:
		paint_hero_inbox()
	inbox_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compact_tween.tween_property(inbox_button,"scale",Vector2.ONE if opening else Vector2(.04,.48),.24)
	compact_tween.tween_property(inbox_button,"modulate:a",1.0 if opening else 0.0,.22)
	var compact_top := arena.position.y
	var frame_bottom := compact_top+BATTLE_SIZE.y
	compact_tween.tween_property(game_frame,"position:y",4.0 if opening else compact_top,.24)
	compact_tween.tween_property(game_frame,"size:y",frame_bottom-4.0 if opening else float(BATTLE_SIZE.y),.24)
	for panel: Control in [pages,tabs]:
		var resting_y := float(PANEL_TOP) if panel == pages else 4.0
		panel.position.y = resting_y-22 if opening else resting_y
		compact_tween.tween_property(panel,"position:y",resting_y if opening else resting_y-22,.24)
		compact_tween.tween_property(panel,"modulate:a",1.0 if opening else 0.0,.22)
	compact_tween.finished.connect(func():
		if not opening:
			compact = true
			pages.hide()
			tabs.hide()
		update_window_hit_region()
		paint_hero_inbox()
		pages.position.y = PANEL_TOP
		inbox_button.mouse_filter = Control.MOUSE_FILTER_STOP
		tabs.position.y = 4
		pages.modulate.a = 1.0
		tabs.modulate.a = 1.0)

func reflow() -> void:
	var top := PANEL_TOP+int(pages.layout_height())+2
	sync_strip(top)
	game_frame.visible = not strip.visible or not compact
	arena.position = Vector2(4,top)
	if not (is_instance_valid(compact_tween) and compact_tween.is_running()):
		var y := float(top) if compact else 4.0
		game_frame.position = Vector2(4,y)
		game_frame.size = Vector2(BATTLE_SIZE.x,top+BATTLE_SIZE.y-y)
	if strip.visible:
		game_frame.size.y = top+38
	var next := Vector2i(FULL_WIDTH+SIDE_RAIL_WIDTH,top+(strip.HEIGHT if strip.visible else BATTLE_SIZE.y+4))
	if next != frame_size:
		var first_layout := frame_size == Vector2i.ZERO
		frame_size = next
		resize_game_window(first_layout)
	elif strip.visible:
		strip.layout_menu()

func update_window_hit_region() -> void:
	var outline := PackedVector2Array()
	if frame_size.x > 0 and DisplayServer.get_name() != "headless":
		var scale_px := Vector2(get_window().size)/Vector2(get_window().content_scale_size)
		var left := position.x
		var right := float(frame_size.x+dock_offset())
		var bottom := float(frame_size.y)
		var points: Array[Vector2]
		if compact and strip.visible:
			left = strip.global_position.x
			var top := strip.position.y-2
			points.assign([Vector2(left,top),Vector2(right,top),Vector2(right,bottom),Vector2(left,bottom)])
		elif compact:
			var top := arena.position.y-2
			points.assign([Vector2(left,top),Vector2(left+FULL_WIDTH,top),Vector2(left+FULL_WIDTH,bottom),Vector2(left,bottom)])
		elif inbox_open:
			var panel_bottom := HeroInbox.SIZE.y+4
			points.assign([Vector2.ZERO,Vector2(right,0),Vector2(right,bottom),Vector2(left,bottom),Vector2(left,panel_bottom),Vector2(0,panel_bottom)])
		else:
			var top := inbox_button.position.y
			var end := top+inbox_button.size.y
			var lip := left+inbox_button.position.x
			points.assign([Vector2(left,0),Vector2(right,0),Vector2(right,bottom),Vector2(left,bottom),
				Vector2(left,end),Vector2(lip,end),Vector2(lip,top),Vector2(left,top)])
		if strip.visible and strip.position.x < 0:
			# The strip extends to the left of the right-aligned menu.
			points[3].x = strip.global_position.x
			if compact:
				points[0].x = strip.global_position.x
			else:
				points.insert(4,Vector2(strip.global_position.x,strip.position.y-2))
				points.insert(5,Vector2(left,strip.position.y-2))
		for point in points:
			outline.append(point*scale_px)
	get_window().mouse_passthrough_polygon = outline

func zoom_by(delta: int) -> void:
	set_zoom(current_zoom()+delta)

func set_zoom(percent: int) -> void:
	if taskbar_mode:
		strip_zoom = clampi(percent,MIN_ZOOM,MAX_ZOOM)
	else:
		zoom = clampi(percent,MIN_ZOOM,MAX_ZOOM)
	save_window_preferences()
	resize_game_window()

func save_window_preferences() -> void:
	if not testing:
		var config := ConfigFile.new()
		config.set_value("window","monitor",get_window().current_screen)
		config.set_value("window","transparency",transparency)
		config.set_value("window","battle_passthrough",battle_passthrough)
		config.set_value("window","combat_fx",combat_fx)
		config.set_value("window","synergy_fx",synergy_fx)
		config.set_value("window","scale",zoom)
		config.set_value("window","taskbar",taskbar_mode)
		config.set_value("window","strip_zoom",strip_zoom)
		config.set_value("window","strip_anchor",strip_anchor)
		config.set_value("window","pinned",pinned)
		config.set_value("window","notices",show_notices)
		config.set_value("window","hero_dialogue",show_dialogue)
		config.set_value("window","dialogue_scale",dialogue_scale)
		config.set_value("window","tab_alerts",show_tab_alerts)
		config.set_value("bot","prefer_new",auto_progress.prefer_new)
		config.set_value("bot","auto_camp",auto_progress.auto_camp)
		config.set_value("bot","party_locked",auto_progress.party_locked)
		config.save(WINDOW_PREFS)

func supports_autostart() -> bool:
	return OS.get_name() == "Windows" and not testing and FileAccess.file_exists(autostart_executable())

func autostart_executable() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://Сборка/IRONBOUND.exe")
	return OS.get_executable_path()

func set_hero_dialogue(enabled: bool) -> void:
	show_dialogue = enabled
	battle.show_dialogue = enabled
	if not enabled:
		game.dialogue.line.clear()
		game.dialogue.reply.clear()
	save_window_preferences()

func set_dialogue_scale(percent: int) -> void:
	dialogue_scale = clampi(percent,DIALOGUE_SCALE_MIN,DIALOGUE_SCALE_MAX)
	battle.dialogue_scale = dialogue_scale/100.0
	save_window_preferences()

func set_autostart(enabled: bool) -> bool:
	if not supports_autostart():
		return false
	if not WindowsStartup.update(enabled,autostart_executable()):
		return false
	autostart = enabled
	return true

func set_transparency(value: int) -> void:
	transparency = clampi(value,0,75)
	opacity_pass.visible = transparency > 0
	opacity_pass.material.set_shader_parameter("opacity",1.0-transparency*.01)

func choose_monitor(index: int) -> void:
	if index < 0 or index >= DisplayServer.get_screen_count():
		return
	get_window().current_screen = index
	resize_game_window(true)
	normal_position = get_window().position
	save_window_preferences()

func screen_area() -> Rect2i:
	if DisplayServer.get_name() == "headless":
		return Rect2i(0,0,1920,1080)
	return DisplayServer.screen_get_usable_rect(get_window().current_screen)

func applied_zoom() -> float:
	var screen := screen_area().size-Vector2i(8,8)
	if taskbar_mode:
		return minf(strip_zoom/100.0,minf(float(screen.x)/(frame_size.x+dock_offset()),float(screen.y)/frame_size.y))
	return minf(zoom/100.0,minf(float(screen.x)/(frame_size.x+dock_offset()),float(screen.y)/(PANEL_TOP+pages.layout_height()+BATTLE_SIZE.y+6)))

func dock_offset() -> int:
	return int(HeroInbox.SIZE.x)-4

func resize_game_window(center := false) -> void:
	var window := get_window()
	var offset := dock_offset()
	position.x = offset
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	window.content_scale_size = frame_size+Vector2i(offset,0)
	if DisplayServer.get_name() == "headless":
		return
	var area := screen_area()
	var previous_size := window.size
	var proposed := Vector2i((Vector2(window.content_scale_size)*applied_zoom()).round())
	var anchor := window.position+Vector2i(roundi((previous_size.x-proposed.x)*.5),previous_size.y-proposed.y)
	if center:
		var left_reserve := roundi(float(offset)*proposed.x/window.content_scale_size.x)
		anchor = area.position+((area.size-proposed)/2)-Vector2i(left_reserve/2,0)
	window.size = proposed
	if taskbar_mode:
		strip.snap(area)
	else:
		window.position = anchor.clamp(area.position,area.end-proposed)
	update_window_hit_region()

func add_window_drag_handle(parent: Control, area: Rect2) -> void:
	var handle := Control.new()
	handle.name = "WindowDragHandle"
	handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	handle.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if taskbar_mode:
				strip.drag_input(event)
			else:
				get_window().start_drag()
			handle.accept_event())
	UI.put(parent,handle,area)

func popup_area() -> Rect2:
	if compact or (is_instance_valid(compact_tween) and compact_tween.is_running()):
		return Rect2(arena.position,Vector2(BATTLE_SIZE))
	return Rect2(Vector2.ZERO,Vector2(FULL_WIDTH,frame_size.y))

func open_auto_progress() -> void:
	if game.s.starterPending:
		return
	refresh_auto_button()
	if is_instance_valid(auto_popup):
		return
	auto_popup = ColorRect.new()
	auto_popup.name = "AutoProgressDialog"
	auto_popup.color = Color("#0e0912de")
	auto_popup.z_index = 181
	UI.put(self,auto_popup,popup_area())
	var width := 596
	var height := mini(660,int(auto_popup.size.y)-12)
	var card := UI.plate(auto_popup,Rect2((auto_popup.size-Vector2(width,height))*.5,Vector2(width,height)),UI.PANEL,UI.GOLD,3)
	UI.reveal(card)
	card.add_theme_stylebox_override("panel",UI.ornate_box(UI.WINE.darkened(.42),UI.GOLD))
	UI.trim(card,Rect2(0,0,width,height),38)
	UI.banner(card,Rect2(15,14,width-30,55))
	UI.picture(card,AUTO_ROBOT,Rect2(41,25,32,32))
	UI.heading(card,"АВТО-ПРОГРЕСС",Rect2(18,14,width-36,55),25)
	var modes := OptionButton.new()
	modes.name = "AutoProgressMode"
	modes.alignment = HORIZONTAL_ALIGNMENT_CENTER
	modes.add_theme_font_size_override("font_size",17)
	for mode_name: String in AutoProgress.MODES:
		modes.add_item(mode_name)
	modes.select(auto_progress.mode)
	modes.item_selected.connect(func(index: int):
		auto_progress.set_mode(index)
		refresh_auto_log())
	UI.put(card,modes,Rect2(306,80,266,36))
	var party_lock := CheckBox.new()
	pages.style_setting_check(party_lock)
	party_lock.name = "AutoProgressPartyLock"
	party_lock.text = "Закрепить состав"
	party_lock.button_pressed = auto_progress.party_locked
	party_lock.tooltip_text = "Бот не меняет состав и расстановку героев."
	party_lock.toggled.connect(func(value: bool):
		auto_progress.set_party_locked(value)
		save_window_preferences()
		refresh_auto_log())
	UI.put(card,party_lock,Rect2(24,125,266,32))
	var prefer := CheckBox.new()
	pages.style_setting_check(prefer)
	prefer.text = "Приоритет новой тройки"
	prefer.tooltip_text = "Азраэль, Этта и Аврелия первыми получают места в отряде и приоритет при найме."
	prefer.button_pressed = auto_progress.prefer_new
	prefer.disabled = auto_progress.party_locked
	party_lock.toggled.connect(func(value): prefer.disabled = value)
	prefer.toggled.connect(func(value):
		auto_progress.prefer_new = value
		auto_progress.trial.clear()
		auto_progress.last_party_change = -AutoProgress.PARTY_CHANGE_COOLDOWN
		save_window_preferences())
	UI.put(card,prefer,Rect2(306,125,266,32))
	var camp := CheckBox.new()
	pages.style_setting_check(camp)
	camp.text = "Автоотдых"
	camp.tooltip_text = "Отправляться в лагерь, когда заканчивается бонус отдыха."
	camp.button_pressed = auto_progress.auto_camp
	camp.toggled.connect(func(value):
		auto_progress.auto_camp = value
		if auto_progress.enabled:
			auto_progress.note("camp_mode","Автоотдых включён" if value else "Автоотдых выключен","Настройка действует со следующего привала.")
			refresh_auto_log()
		save_window_preferences())
	UI.put(card,camp,Rect2(24,160,266,32))
	for field in [camp,prefer,party_lock]:
		field.set_meta("bot_help",field.tooltip_text)
		field.tooltip_text=""
	bot_hint=UI.plate(auto_popup,Rect2(0,0,354,90),UI.INK,UI.GOLD)
	bot_hint.add_theme_stylebox_override("panel",UI.ornate_box(UI.INK,UI.GOLD))
	bot_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bot_hint.z_as_relative=false
	bot_hint.z_index=4095
	bot_hint_text=UI.label(bot_hint,"",Rect2(15,10,324,0),16,UI.TEXT)
	bot_hint_text.clip_text=false
	bot_hint_text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bot_hint_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bot_hint.hide()
	UI.banner(card,Rect2(23,202,550,32))
	UI.heading(card,"ЖУРНАЛ  ·  40 ПОСЛЕДНИХ ДЕЙСТВИЙ" if auto_progress.enabled else "ДЕЙСТВИЯ БОТА",Rect2(23,202,550,32),15)
	var cancel := UI.button(card,"‹ Назад" if auto_progress.enabled else "Отмена",Rect2(24,height-62,266,40),close_auto_progress,17)
	cancel.name = "CancelAutoProgress"
	cancel.grab_focus()
	if auto_progress.enabled:
		auto_status = UI.heading(card,"",Rect2(17,79,283,36),15)
		var log_box := UI.plate(card,Rect2(24,236,width-48,height-310),UI.INK,UI.BORDER)
		auto_log = RichTextLabel.new()
		auto_log.bbcode_enabled = true
		auto_log.add_theme_constant_override("line_separation",3)
		auto_log.add_theme_font_size_override("normal_font_size",15)
		UI.put(log_box,auto_log,Rect2(13,8,width-74,height-326))
		refresh_auto_log()
		UI.button(card,"Папка журнала",Rect2(306,160,266,32),func(): OS.shell_open(ProjectSettings.globalize_path("user://")),15)
		UI.button(card,"Остановить",Rect2(306,height-62,266,40),func():
			stop_auto_progress()
			close_auto_progress(),17).name = "StopAutoProgress"
	else:
		UI.heading(card,"Передать отряд автопилоту?",Rect2(17,79,283,36),16)
		var summary := UI.plate(card,Rect2(24,236,width-48,height-310),UI.INK,UI.BORDER)
		var description := UI.label(summary,
			"Меняет состав, таланты и экипировку. Тратит золото, продаёт и разбирает лишние вещи.\n\nРаботает в запущенной игре. Кнопка робота открывает управление.",
			Rect2(15,7,width-80,height-324),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UI.button(card,"Включить",Rect2(306,height-62,266,40),func():
			auto_progress.start(game,"" if testing else AutoProgress.LOG_PATH)
			refresh_auto_button()
			close_auto_progress(),17).name = "StartAutoProgress"

func close_auto_progress() -> void:
	if is_instance_valid(auto_popup):
		var overlay := auto_popup
		auto_popup = null
		auto_log = null
		auto_status = null
		remove_child(overlay)
		overlay.queue_free()

func refresh_auto_button() -> void:
	auto_button.set_pressed_no_signal(auto_progress.enabled)
	hover_hint.bind_text(auto_button, "Авто-прогресс включён · журнал и управление" if auto_progress.enabled else "Авто-прогресс")

func refresh_auto_log() -> void:
	if not is_instance_valid(auto_log):
		return
	auto_status.text = "Стратегия · "+AutoProgress.STRATEGIES[auto_progress.strategy]
	var lines := auto_progress.recent.duplicate()
	lines.reverse()
	if auto_progress.log_error != OK:
		lines.insert(0,"Запись журнала временно недоступна.")
	for i in lines.size():
		var pair := lines[i].split("\n",true,1)
		lines[i] = UI.colored(UI.safe(pair[0]),UI.GOLD)+("\n"+UI.safe(pair[1]) if pair.size()>1 else "")
	var output := "\n\n".join(lines)
	if auto_log.text != output:
		auto_log.text = output

func stop_auto_progress(reason := "Управление передано игроку.") -> void:
	auto_progress.stop(reason)
	refresh_auto_button()

func _unhandled_key_input(event: InputEvent) -> void:
	if training != null:
		if event.is_action_pressed("ui_cancel"):
			close_training()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(auto_popup) and event.is_action_pressed("ui_cancel"):
		close_auto_progress()
		get_viewport().set_input_as_handled()

func close_game() -> void:
	if tray.indicator != null:
		tray.minimize()
		return
	exit_game()

func exit_game() -> void:
	stop_auto_progress("Игра закрыта.")
	discord_presence.stop_bridge()
	game.finish_fight_report("session_end")
	game.flush_fight_reports()
	game.record_progress("session_ended",{},true)
	save_now()
	get_tree().quit()

func toggle_pause() -> void:
	game.s.paused = not game.s.paused
	commit()

func toggle_farm() -> void:
	if game.s.campRemaining > 0.0:
		return
	if game.s.abyss:
		if game.finish_abyss("stopped"):
			commit()
		return
	game.s.farmLock = not game.s.farmLock
	if not game.s.farmLock:
		game.cancel_recovery_retry()
	auto_progress.hold_manual_route()
	if game.s.stage == 9:
		if game.s.farmLock:
			game.s.done = false
		elif game.s.attempt and (game.s.enemy == null or not game.s.enemy.b):
			game.refund_queued_seal()
			game.s.attempt = false
	commit()

func summon_boss() -> void:
	if (game.start_abyss() if game.s.abyss else game.summon()):
		commit()

func cast_manual(index: int) -> void:
	if index >= C.Expansion.FIRST*3:
		return
	if game.can_cast(index):
		game.cast_skill(index)
		commit()

func open_camp() -> void:
	if game.start_camp():
		camp_clock_ms = Time.get_ticks_msec()
		meter_panel.hide()
		commit()

func leave_camp() -> void:
	if game.leave_camp():
		commit()

func save_now() -> void:
	if testing:
		return
	game.fight_reports.flush_due(game.playtest,game.s.time)
	game.playtest.flush()
	var error := store.write_game(game)
	if error != OK:
		game.last_notice = "Сохранение недоступно · %s" % error_string(error)
		game.notice_time = 5.0

func commit() -> void:
	game.changed()
	save_now()
	paint()
	if is_instance_valid(pages.detail_popup):
		var wardrobe: Control = pages.detail_popup.find_child("Wardrobe",true,false)
		if is_instance_valid(wardrobe):
			wardrobe.refresh_access()

func update_summon_hint(delta: float) -> void:
	var hovering := get_window().has_focus() and summon.get_global_rect().has_point(get_global_mouse_position())
	hovering = hovering and summon.is_hovered() and summon.is_visible_in_tree()
	summon_hover_time = summon_hover_time+delta if hovering else 0.0
	summon_hint.visible = summon_hover_time >= .48
	if summon_hint.visible:
		summon_hint_text.text = "Бездна · без печатей" if game.s.abyss else (
			"Пустой король · 1 печать" if game.s.stage == 9 else "Босс появится после зачистки")

func update_bot_hint() -> void:
	if not is_instance_valid(auto_popup) or not is_instance_valid(bot_hint):return
	var target:=get_viewport().gui_get_hovered_control()
	if not get_window().has_focus() or not target or not target.has_meta("bot_help") or not auto_popup.is_ancestor_of(target):
		bot_hint.hide()
		return
	bot_hint_text.text=target.get_meta("bot_help")
	bot_hint_text.size.y=bot_hint_text.get_minimum_size().y
	bot_hint.size.y=bot_hint_text.size.y+20
	var pos:=target.global_position-auto_popup.global_position
	var y:=pos.y-bot_hint.size.y-6
	if y<6:y=pos.y+target.size.y+6
	bot_hint.position=Vector2(clampf(pos.x,6,auto_popup.size.x-360),clampf(y,6,auto_popup.size.y-bot_hint.size.y-6))
	bot_hint.show()

func pass_battle_at(point: Vector2) -> bool:
	if not battle_passthrough or training != null or not battle.is_visible_in_tree() or camp_view.visible:
		return false
	if is_instance_valid(profile_popup) or is_instance_valid(auto_popup) or is_instance_valid(pages.detail_popup) or has_node("OfflineSummary"):
		return false
	if is_instance_valid(meter_panel) and meter_panel.is_visible_in_tree() and meter_panel.get_global_rect().has_point(point):
		return false
	var controls: Control = strip if strip.visible else arena
	var area := Rect2(strip.global_position+Vector2(0,42),strip.size-Vector2(0,42)) if strip.visible else battle.get_global_rect()
	if not area.has_point(point): return false
	for child in controls.get_children():
		if child is BaseButton and child.is_visible_in_tree() and child.get_global_rect().grow(3).has_point(point):
			return false
	return true

func update_click_through():
	var host := get_window()
	if not battle_passthrough and not host.mouse_passthrough: return
	var pixel := DisplayServer.mouse_get_position()-host.position
	var point := host.get_final_transform().affine_inverse()*Vector2(pixel)
	var pass_click := pass_battle_at(point) and not strip.dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if host.mouse_passthrough != pass_click:
		host.mouse_passthrough = pass_click
		tray.send_input_mode("pass" if pass_click else "block")

func _process(delta: float) -> void:
	update_click_through()
	if training != null:
		return
	update_bot_hint()
	update_summon_hint(delta)
	synergy_hint.visible = get_window().has_focus() and synergy_badge.is_visible_in_tree() and get_viewport().gui_get_hovered_control() == synergy_badge
	if synergy_hint.visible:
		synergy_body.size.y = synergy_body.get_minimum_size().y
		synergy_hint.size.y = 54+synergy_body.size.y
		synergy_hint.position.y = synergy_badge.position.y-synergy_hint.size.y-6
	if auto_progress.enabled and is_instance_valid(profile_popup):
		profile_guide_wait += delta
		if profile_guide_wait >= 5.0:
			auto_progress.note("guide","Гайд закрыт","Продолжаю авто-прогресс после пояснения об открытии.",{"level":profile_guide_level})
			acknowledge_profile_guide(profile_guide_level)
	else:
		profile_guide_wait = 0.0
	var draw_active: bool = not tray.in_tray and not tray.rendering_suspended and get_window().mode != Window.MODE_MINIMIZED
	if is_instance_valid(interface_fx):
		interface_fx.set_suspended(not draw_active)
	if draw_active:
		update_stage_bar(delta)
	if draw_active and is_instance_valid(farm_icon) and farm_icon.visible:
		farm_icon.advance(delta,farm.button_pressed)
	if testing:
		return
	var now_ms := Time.get_ticks_msec()
	var camping: bool = game.s.campRemaining > 0.0
	if camping:
		game.advance_camp(float(now_ms-camp_clock_ms)/1000.0)
		tick_time = 0.0
		if game.s.campRemaining <= 0.0:
			if auto_progress.enabled:
				auto_progress.note("camp","Отряд отдохнул","Возвращаюсь на прежний маршрут с бонусом отдыха.")
			save_now()
	else:
		tick_time += minf(.25,delta)
	camp_clock_ms = now_ms
	paint_time += delta
	save_time += delta
	game.notice_time = maxf(0,game.notice_time-delta)
	while tick_time >= Combat.STEP:
		if game.update_world_event():
			save_now()
		game.tick(Combat.STEP)
		tick_time -= Combat.STEP
	# During time stop only the spear advances. Resolve crossings on the rendered frame.
	if game.seraph.skill == 2 and tick_time > 0.0:
		game.tick(tick_time)
		tick_time = 0.0
	if draw_active:
		battle.simulation_remainder = tick_time
	if auto_progress.enabled and not pages.inventory_animation and social.trades.pending().is_empty() and auto_progress.tick(minf(delta,.25)):
		refresh_auto_log()
		save_now()
	if paint_time >= .15:
		paint_time = 0.0
		if draw_active:
			paint()
		else:
			seen_ready_counts = game.skill_ready_counts.duplicate()
			seen_cast_counts = game.skill_cast_counts.duplicate()
			if auto_progress.enabled:
				show_profile_unlocks()
	if save_time >= 10:
		save_time = 0.0
		save_now()

func paint() -> void:
	portal.visible = portal_available()
	if portal.visible:
		portal_title.text = "Этап - %d" % (game.s.frontier+1)
		portal_fx.set_shader_parameter("difficulty",2 if game.s.hell else (1 if game.s.hardcore else 0))
	farm.visible = game.s.campRemaining <= 0
	var data: Dictionary = game.s
	camp_view.refresh()
	strip.layout_actions(data.campRemaining > 0)
	battle.visible = data.campRemaining <= 0.0
	camp_button.disabled = not game.can_camp()
	update_meter()
	gold.text = grouped_gold(int(data.gold))
	var font_size := 17
	while font_size > 9 and UI.bold.get_string_size(gold.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > gold.size.x:
		font_size -= 1
	gold.add_theme_font_size_override("font_size",font_size)
	var gold_width := UI.bold.get_string_size(gold.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	gold_icon.position.x = roundf(gold.position.x+gold.size.x-gold_width-gold_icon.size.x-4)
	place.text = "Бездна · цепочка боссов" if data.abyss else C.ZONES[data.stage]
	if data.starterPending:
		enemy.text = "Выбери героя"
	elif data.abyss:
		enemy.text = C.BOSSES[data.enemy.species] if data.enemy != null else ("Следующий босс…" if data.abyssActive else "Забег завершён")
	elif data.rest > 0:
		enemy.text = "Отдых · %dс" % ceili(data.rest)
	elif data.done:
		enemy.text = "ПОБЕДА"
	elif data.enemy == null:
		enemy.text = "Поход…"
	else:
		enemy.text = "БОСС · " + C.BOSSES[data.stage] if data.enemy.b else C.MOBS[data.enemy.get("species",data.stage)]
	paint_stage_progress(data)
	objective.text = "Побеждено: %d" % data.abyssWave if data.abyss else ("Кампания завершена" if data.done else ("Печатей: %d" % data.seals if data.stage == 9 else ""))
	objective.visible = not synergy_badge.visible and not camp_badge.visible
	if synergy_badge.visible and not objective.text.is_empty():
		synergy_body.text += "\n\n"+objective.text
	var seconds := floori(data.abyssElapsed if data.abyss else data.activeTime)
	clock.tooltip_text = "Время текущего забега" if data.abyss else "Активное игровое время"
	clock.text = "%02d:%02d:%02d" % [floori(seconds/3600.0),floori(seconds/60.0)%60,seconds%60]
	var profile_xp := game.profile_level_progress()
	var profile_goal := game.profile_level_goal()
	xp.text = "Профиль · Ур. %d     XP %d / %d" % [game.profile_level(),profile_xp,profile_goal]
	xp_bar.value = (profile_xp+float(data.profileXpFraction))/profile_goal
	notice.text = game.last_notice if game.notice_time > 0 else ""
	notice.add_theme_color_override("font_color",Color("#ff8586") if notice.text.begins_with("Отряд погиб") else UI.GOLD)
	notice_panel.visible = show_notices and not notice.text.is_empty()
	pause.text = "Играть" if data.paused else "Пауза"
	pause.disabled = data.starterPending
	auto_button.disabled = data.starterPending
	farm.disabled = data.starterPending or (data.abyss and not data.abyssActive)
	farm.set_pressed_no_signal(data.farmLock)
	hover_hint.bind_text(farm, "Автоповтор босса. По окончании печатей отряд возвращается на этап 9." if data.stage == 9 else "Фарм на текущем этапе без продвижения и лимита попытки.")
	if farm.button_pressed:
		hover_hint.bind_text(farm, "Зацикливание включено\n"+farm.get_meta("hover_text"))
	retry_card.visible = not data.abyss and data.retryZone >= 0
	if retry_card.visible:
		var remaining := ceili(data.retryRemaining)
		retry_caption.text = "Этап %d · повтор" % (data.retryZone+1)
		retry_clock.text = "%02d:%02d" % [remaining/60,remaining%60] if remaining > 0 else "После боя"
		retry_fill.size.x = 158.0*data.retryRemaining/data.retryDuration
	summon.disabled = not game.can_summon()
	summon.text = "Призвать короля · %d" % data.seals if data.stage == 9 else "Босс автоматически"
	farm_icon.visible = not data.abyss
	farm_stop.visible = data.abyss
	if data.abyss:
		farm.set_pressed_no_signal(false)
		hover_hint.bind_text(farm, "Завершить забег и записать результат.")
		summon.text = "Забег идёт" if data.abyssActive else "Начать забег"
		summon.disabled = data.abyssActive
	var cooldown_group := 0
	for position in range(game.party_capacity()-1,-1,-1):
		var member: int = data.partySlots[position]
		if not game.available(member):
			continue
		for slot in range(3):
			spells[member*3+slot].position.x = 9+cooldown_group*202+slot*66
		cooldown_group += 1
	for i in range(spells.size()):
		var button := spells[i]
		button.visible = game.active(floori(i/3.0))
		var remaining := ceili(game.cooldown(i))
		button.text = "∞" if i in C.PASSIVE_SKILLS else "%dс" % remaining if remaining > 0 else ""
		button.disabled = not game.can_cast(i)
		var frame := skill_cooldown_frames[i] if remaining > 0 else skill_idle_frames[i]
		if button.get_theme_stylebox("disabled") != frame:
			button.add_theme_stylebox_override("disabled",frame)
		if seen_cast_counts[i] != game.skill_cast_counts[i]:
			seen_cast_counts[i] = game.skill_cast_counts[i]
			if button.visible and is_instance_valid(interface_fx):
				var rect := button.get_global_rect()
				interface_fx.burst(rect.get_center(),InterfaceFX.CombatVFX.ink(floori(i/3.0)),10,.53,i,rect)
		if seen_ready_counts[i] != game.skill_ready_counts[i]:
			seen_ready_counts[i] = game.skill_ready_counts[i]
			if button.visible and not tray.in_tray:
				pulse_skill(i)
	for index in range(tab_buttons.size()):
		var destination: int = TAB_DESTINATIONS[index]
		var required: int = game.TAB_UNLOCKS.get(destination,1)
		var unlocked := can_open_page(destination)
		tab_buttons[index].disabled = not unlocked
		tab_buttons[index].tooltip_text = TAB_NAMES[index] if unlocked else ("Сначала выбери первого героя" if game.s.starterPending else UI.profile_lock_hint(TAB_NAMES[index],required))
	update_tab_alerts()
	paint_hero_inbox()
	pages.refresh()
	if not testing:
		show_profile_unlocks()

func show_profile_unlocks(preview_level := 0) -> void:
	if game.s.starterPending or is_instance_valid(profile_popup) or is_instance_valid(auto_popup) or has_node("OfflineSummary"):
		return
	var current := game.profile_level()
	var latest := 0
	var rows: Array[Array] = []
	for step: int in game.PROFILE_UNLOCKS:
		var should_show: bool = step == preview_level if preview_level > 0 else step > game.s.profileTutorialSeen and step <= current
		if should_show:
			latest = step
			for entry: Array in game.PROFILE_UNLOCKS[step]:
				rows.append([step,entry[0],entry[1]])
	if rows.is_empty():
		return

	if taskbar_mode and compact:
		toggle_compact()
	profile_guide_level = latest
	profile_guide_wait = 0.0
	profile_popup = ColorRect.new()
	profile_popup.name = "ProfileUnlocks"
	profile_popup.z_index = 180
	profile_popup.color = Color("#0e0912de")
	UI.put(self,profile_popup,popup_area())
	var row_height := 86
	var available_rows := clampi(floori((profile_popup.size.y-185.0)/row_height),1,4)
	var visible_rows := mini(available_rows,rows.size())
	var height := 173+visible_rows*row_height
	var width := 550
	var origin := (profile_popup.size-Vector2(width,height))*.5
	var card := UI.plate(profile_popup,Rect2(origin,Vector2(width,height)),UI.PANEL,UI.GOLD,3)
	UI.reveal(card)
	card.add_theme_stylebox_override("panel",UI.ornate_box(UI.WINE.darkened(.42),UI.GOLD))
	UI.trim(card,Rect2(0,0,width,height),38)
	UI.banner(card,Rect2(16,16,width-32,53))
	UI.heading(card,"УРОВЕНЬ ПРОФИЛЯ %d" % current,Rect2(25,16,width-50,53),26)
	UI.heading(card,"Новые возможности",Rect2(28,78,width-56,28),19)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(card,scroll,Rect2(22,112,width-44,visible_rows*row_height))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",4)
	scroll.add_child(list)
	for row: Array in rows:
		var tile := Panel.new()
		tile.custom_minimum_size = Vector2(0,row_height-4)
		tile.add_theme_stylebox_override("panel",UI.stone_box(UI.SOFT_INK,UI.BORDER))
		list.add_child(tile)
		var heading := UI.heading(tile,"Ур. %d  ·  %s" % [row[0],row[1]],Rect2(8,3,471,24),17)
		heading.anchor_right = 1.0
		heading.offset_right = -8
		var description := UI.label(tile,row[2],Rect2(14,26,459,48),16,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		description.anchor_right = 1.0
		description.offset_right = -14
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var button := UI.button(card,"Продолжить",Rect2((width-232)/2.0,height-49,232,36),func():
		acknowledge_profile_guide(latest),17)
	button.name = "ProfileUnlockContinue"
	button.grab_focus()

func acknowledge_profile_guide(level: int) -> void:
	if not is_instance_valid(profile_popup):
		return
	profile_guide_wait = 0.0
	game.s.profileTutorialSeen = maxi(game.s.profileTutorialSeen,level)
	profile_popup.queue_free()
	profile_popup = null
	save_now()

func grouped_gold(amount: int) -> String:
	var digits := str(amount)
	for index in range(digits.length()-3,0,-3):
		digits = digits.insert(index," ")
	return digits

func update_tab_alerts() -> void:
	var points := 0
	for hero: int in game.s.partySlots:
		if not game.active(hero):
			continue
		for talent in range(C.TALENT_COUNT):
			if game.can_rank(hero,talent):
				points += game.points(hero)
				break
	var recruit: int = game.legacy_price("slots",0)
	var alerts := ["",str(points) if points > 0 else "","N" if game.s.bag.any(func(item): return item.get("new",false)) else ("!" if game.used() >= game.capacity()-3 else ""),"","","","!" if recruit > 0 and game.s.gold >= recruit else ""]
	for index in range(alerts.size()):
		tab_alerts[index].get_parent().visible = show_tab_alerts and not alerts[index].is_empty()
		tab_alerts[index].text = alerts[index]
	update_social_badge()

func update_social_badge() -> void:
	var badge: Label = tab_alerts.back()
	var count := social.notification_count()
	badge.get_parent().visible = show_tab_alerts and count > 0
	badge.text = "9+" if count > 9 else str(count)

func pulse_skill(index: int) -> void:
	if flare_tweens[index] != null and flare_tweens[index].is_valid():
		flare_tweens[index].kill()
	var flare := skill_flares[index]
	flare.modulate.a = 0.0
	var tween := create_tween()
	flare_tweens[index] = tween
	tween.tween_property(flare,"modulate:a",.68,.085).set_trans(Tween.TRANS_SINE)
	tween.tween_property(flare,"modulate:a",0.0,.29).set_trans(Tween.TRANS_SINE)
