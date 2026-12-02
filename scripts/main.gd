extends Control

const C = preload("res://scripts/catalog.gd")
const Combat = preload("res://scripts/combat.gd")
const Store = preload("res://scripts/save_store.gd")
const Battle = preload("res://scripts/battle_view.gd")
const Pages = preload("res://scripts/pages.gd")
const UI = preload("res://scripts/ui_style.gd")
const TipButton = preload("res://scripts/tip_button.gd")
const Tray = preload("res://scripts/tray.gd")
const XpEffect = preload("res://scripts/xp_effect.gd")
const TabSheen = preload("res://shaders/tab_sheen.gdshader")
const WindowsStartup = preload("res://scripts/windows_startup.gd")
const TAB_NAMES = ["ОТРЯД","ТАЛАНТЫ","СУМКА","КАРТА","ГЕРОИ","НАСЛЕДИЕ"]
const TAB_ICONS = ["item1","newtalent0"]
const TAB_ART := [Rect2(71,108,512,456),Rect2(647,109,532,448),Rect2(32,696,580,481),Rect2(637,678,565,479)]
const BATTLE_SIZE := Vector2i(620,444)
const FULL_WIDTH := BATTLE_SIZE.x+8
const PANEL_TOP := 78
const DEFAULT_ZOOM := 71
const MIN_ZOOM := 50
const MAX_ZOOM := 150
const WINDOW_PREFS := "user://ironbound_window.cfg"
const NORMAL_DIFFICULTY_COLOR := Color("#f6d893")
const HARDCORE_DIFFICULTY_COLOR := Color("#ff876f")
const BOSS_SKULL = preload("res://assets/boss_skull.svg")
var game := Combat.new()
var store := Store.new()
var pages: Control
var battle: Control
var arena: Control
var tab_buttons: Array[Button] = []
var tab_sheens: Array[ColorRect] = []
var tab_alerts: Array[Label] = []
var spells: Array[Button] = []
var skill_flares: Array[Panel] = []
var flare_tweens: Array[Tween] = []
var seen_ready_counts := Combat.filled(C.ACTIVE.size(),0)
var skill_cooldown_frames: Array[StyleBox] = []
var skill_idle_frames: Array[StyleBox] = []
var textures := {}
var gold: Label
var gold_icon: TextureRect
var place: Label
var enemy: Label
var stage: Label
var objective: Label
var stage_bar: ProgressBar
var stage_bar_target := 0.0
var stage_bar_route := -1
var boss_badge: Panel
var boss_badge_style: StyleBoxFlat
var clock: Label
var level_tag: Label
var xp: Label
var notice: Label
var notice_panel: Panel
var xp_bar: ProgressBar
var summon: Button
var farm: Button
var pause: Button
var collapse: Button
var settings: Button
var tabs: Control
var compact := false
var zoom := DEFAULT_ZOOM
var frame_size := Vector2i.ZERO
var tick_time := 0.0
var paint_time := 0.0
var save_time := 0.0
var testing := false
var tray: Node
var pinned := false
var show_notices := true
var show_tab_alerts := true
var autostart := false
var pin_button: Button
var meter_panel: Panel
var meter_values: Array[Label] = []
var meter_fills: Array[Panel] = []
var meter_dodges: Label
const METER_COLORS := [Color("#fa7779"),Color("#7bdd98"),Color("#81b9ff"),Color("#d4a0f4"),Color("#f5b168")]
const METER_ROWS := [0,4,1,2,3]

func _ready() -> void:
	testing = "--ironbound-test" in OS.get_cmdline_user_args()
	if testing:
		store.path = "user://ironbound_ui_test.json"
	else:
		var loaded := store.load_game(game)
		game.playtest.start(game.Playtest.DEFAULT_PATH)
		game.record_progress("session_started",{"loaded":loaded,"balance_revision":C.BALANCE_REVISION,
			"version":ProjectSettings.get_setting("application/config/version")},true)
		if loaded:
			var elapsed := Time.get_unix_time_from_system()-float(game.s.stamp)/1000.0
			store.simulate_offline(game,elapsed)
		save_now()
	theme = UI.skin()
	if not testing:
		var config := ConfigFile.new()
		if config.load(WINDOW_PREFS) == OK:
			zoom = clampi(int(config.get_value("window","scale",DEFAULT_ZOOM)),MIN_ZOOM,MAX_ZOOM)
			pinned = config.get_value("window","pinned",false) == true
			show_notices = config.get_value("window","notices",true) == true
			show_tab_alerts = config.get_value("window","tab_alerts",true) == true
		if supports_autostart():
			autostart = WindowsStartup.enabled()
	construct()
	tray = Tray.new()
	tray.app = self
	add_child(tray)
	switch_page(0)
	paint()

func icon(file: String) -> Texture2D:
	if not textures.has(file):
		var extension := ".jpg" if file == "worldmap" else ".png"
		if file in C.ASSASSIN_ICONS or file in ["pin_window","meter_icon"]:
			extension = ".svg"
		textures[file] = load("res://assets/" + file + extension)
	return textures[file]

func tab_icon(index: int) -> Texture2D:
	if index < TAB_ICONS.size():
		return icon(TAB_ICONS[index])
	var atlas := icon("ui_tabs_atlas")
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = TAB_ART[index-TAB_ICONS.size()]
	texture.filter_clip = true
	return texture

func construct() -> void:
	arena = Control.new()
	arena.name = "BattleBlock"
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.size = Vector2(BATTLE_SIZE)
	add_child(arena)
	var outline := UI.plate(arena,Rect2(Vector2.ZERO,Vector2(BATTLE_SIZE)),UI.PANEL,UI.GOLD)
	outline.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.BORDER,3))
	UI.banner(arena,Rect2(1,1,618,42))
	var drag_handle := Control.new()
	drag_handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	drag_handle.gui_input.connect(drag_battle)
	UI.put(arena,drag_handle,Rect2(1,1,618,42))
	var title := UI.heading(arena,"✦ IRONBOUND",Rect2(10,1,172,42),21,HORIZONTAL_ALIGNMENT_LEFT)
	var title_width := title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var version := UI.label(arena,"v"+str(ProjectSettings.get_setting("application/config/version")),
		Rect2(roundf(title.position.x+title_width)+8,1,46,42),13,UI.DIM)
	version.name = "GameVersion"
	gold_icon = UI.picture(arena,icon("coin"),Rect2(190,7,28,28))
	gold = UI.strong(UI.label(arena,"",Rect2(259,1,66,42),17,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	pause = UI.button(arena,"Пауза",Rect2(332,6,63,29),toggle_pause,15)
	collapse = UI.button(arena,"Меню",Rect2(399,6,62,29),toggle_compact,15)
	settings = UI.button(arena,"Настройки",Rect2(465,6,87,29),func(): switch_page(7),14)
	settings.name = "Settings"
	var minimize := UI.button(arena,"−",Rect2(556,6,27,29),func(): tray.minimize(),18)
	minimize.name = "MinimizeGame"
	minimize.tooltip_text = "Свернуть в трей"
	var close := UI.button(arena,"×",Rect2(587,6,27,29),close_game,18)
	close.name = "CloseGame"
	close.tooltip_text = "Свернуть в трей. Для выхода используй меню значка."
	UI.plate(arena,Rect2(1,43,618,233),UI.INK,UI.GOLD)
	battle = Battle.new()
	battle.game = game
	UI.put(arena,battle,Rect2(2,44,616,231))
	place = UI.strong(UI.label(arena,"",Rect2(10,47,298,24),15,UI.TEXT))
	enemy = UI.strong(UI.label(arena,"",Rect2(311,47,298,24),15,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT))
	for label in [place,enemy]:
		label.add_theme_color_override("font_shadow_color",Color("#160d16"))
		label.add_theme_constant_override("shadow_offset_x",1)
		label.add_theme_constant_override("shadow_offset_y",2)
	pin_button = UI.button(arena,"",Rect2(548,74,27,26),toggle_pin)
	pin_button.name = "PinWindow"
	pin_button.toggle_mode = true
	pin_button.tooltip_text = "Закрепить поверх остальных окон"
	UI.picture(pin_button,icon("pin_window"),Rect2(4,3,19,19))
	pin_button.set_pressed_no_signal(pinned)
	var meter_button := UI.button(arena,"",Rect2(581,74,27,26),toggle_meter)
	meter_button.name = "BattleMeter"
	meter_button.tooltip_text = "Сводка боя за последние 60 секунд"
	meter_button.add_theme_stylebox_override("normal",UI.box(Color("#471a2777"),Color("#a44a4d99")))
	UI.picture(meter_button,icon("meter_icon"),Rect2(4,3,19,19))
	build_meter()
	notice_panel = UI.plate(arena,Rect2(25,243,570,26),Color("#1a101ae0"),Color("#bd8954b3"),1)
	notice_panel.name = "BattleNotice"
	notice = UI.strong(UI.label(notice_panel,"",Rect2(5,0,560,26),14,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	notice_panel.hide()
	UI.plate(arena,Rect2(1,276,618,167),UI.PANEL,UI.BORDER)
	stage = UI.strong(UI.label(arena,"",Rect2(9,323,233,24),18,UI.TEXT))
	build_stage_progress()
	objective = UI.label(arena,"",Rect2(232,323,245,24),16,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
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
		button.add_theme_stylebox_override("pressed",UI.box(color.darkened(.60),color.lightened(.25),3))
		button.add_theme_color_override("font_disabled_color",color.lightened(.36))
		skill_cooldown_frames.append(UI.gradient_box(color.darkened(.73),UI.INK,color,3))
		skill_idle_frames.append(UI.box(Color("#241720"),dim,3))
		var flare := UI.plate(button,Rect2(1,1,60,34),Color(color,.20),Color(color.lightened(.55),.78))
		flare.name = "ReadyFlare"
		flare.modulate.a = 0
		skill_flares.append(flare)
		flare_tweens.append(null)
		button.tip = "[b]%s[/b]\n%s\n%s" % [item[0],UI.colored(C.SHORT[hero]+" · "+C.HERO_CLASSES[hero],color),UI.description(item[1],C.COLORS[item[3]])]
		button.tooltip_text = item[0]
		spells.append(button)
	farm = UI.button(arena,"ЗАЦИКЛИТЬ",Rect2(482,398,129,39),toggle_farm,17)
	farm.tooltip_text = "Остаться в области и фармить без автоматического вызова босса."
	farm.toggle_mode = true
	farm.add_theme_stylebox_override("normal",UI.gradient_box(Color("#52505a"),Color("#2c2b32"),Color("#777681"),2))
	farm.add_theme_stylebox_override("pressed",UI.gradient_box(Color("#347fac"),Color("#174c79"),Color("#81d1ff"),2))
	summon = UI.button(arena,"Босс автоматически",Rect2(9,398,211,39),summon_boss,16,icon("seal"))
	summon.tooltip_text = "Печать открывает бой с Пустым королём на десятом этапе."
	xp_bar = make_bar(Rect2(65,369,546,23),Color("#79a6c5"),Color("#36566c"))
	xp_bar.name = "LevelProgress"
	xp_bar.add_theme_stylebox_override("fill",StyleBoxEmpty.new())
	var xp_effect := XpEffect.new()
	xp_effect.name = "XpGlow"
	xp_effect.target = xp_bar
	UI.put(arena,xp_effect,Rect2(65,369,546,23))
	level_tag = UI.strong(UI.label(arena,"",Rect2(9,369,55,23),15,UI.TEXT))
	xp = UI.strong(UI.label(arena,"",Rect2(65,369,546,23),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	xp.add_theme_color_override("font_shadow_color",Color("#120d14"))
	xp.add_theme_constant_override("shadow_offset_y",1)
	tabs = Control.new()
	UI.put(self,tabs,Rect2(4,4,620,72))
	var tab_frame := UI.plate(tabs,Rect2(0,0,620,72),UI.INK,UI.GOLD)
	tab_frame.add_theme_stylebox_override("panel",UI.box(UI.INK,UI.BORDER,3))
	for index in range(6):
		var button := UI.button(tabs,"",Rect2(5+index*102,5,98,62),func(): switch_page(index))
		button.name = "Tab%d" % index
		button.toggle_mode = true
		button.tooltip_text = TAB_NAMES[index]
		var sheen := UI.shade(button,Rect2(2,2,94,58),TabSheen)
		sheen.visible = false
		tab_sheens.append(sheen)
		UI.picture(button,tab_icon(index),Rect2(29,3,40,36))
		UI.strong(UI.label(button,TAB_NAMES[index],Rect2(3,39,92,18),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
		tab_buttons.append(button)
		var badge := UI.plate(button,Rect2(69,3,25,18),Color("#862837"),Color("#ffb37d"),1)
		badge.name = "TabAlert"
		tab_alerts.append(UI.strong(UI.label(badge,"",Rect2(0,0,25,18),12,Color("#fff0d6"),HORIZONTAL_ALIGNMENT_CENTER)))
	pages = Pages.new()
	pages.app = self
	pages.game = game
	UI.put(self,pages,Rect2(4,PANEL_TOP,620,255))
	var window := get_window()
	window.borderless = true
	window.unresizable = true
	window.transparent = true
	window.transparent_bg = true
	window.always_on_top = pinned
	window.close_requested.connect(close_game)

func build_meter() -> void:
	meter_panel = UI.plate(arena,Rect2(289,104,319,151),Color("#21111bef"),Color("#a8525e"))
	meter_panel.name = "MeterPanel"
	UI.heading(meter_panel,"СВОДКА БОЯ · 60 СЕКУНД",Rect2(9,4,300,24),14)
	var labels := ["Урон / сек.","Лечение / сек.","Поглощение / сек.","Уклонение / сек.","Входящий урон / сек."]
	meter_fills.resize(labels.size())
	meter_values.resize(labels.size())
	for row in range(METER_ROWS.size()):
		var metric: int = METER_ROWS[row]
		var y := 28+23*row
		var caption := UI.label(meter_panel,labels[metric],Rect2(10,y,150,22),13,METER_COLORS[metric])
		if metric == game.Meter.DODGED:
			meter_dodges = caption
		UI.plate(meter_panel,Rect2(161,y+7,83,8),Color("#392735"),Color.TRANSPARENT,0)
		meter_fills[metric] = UI.plate(meter_panel,Rect2(161,y+7,0,8),METER_COLORS[metric],Color.TRANSPARENT,0)
		meter_values[metric] = UI.strong(UI.label(meter_panel,"0,0",Rect2(248,y,61,22),14,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT))
	meter_panel.hide()

func toggle_meter() -> void:
	meter_panel.visible = not meter_panel.visible
	update_meter()

func update_meter() -> void:
	if not is_instance_valid(meter_panel) or not meter_panel.visible:
		return
	var values := game.meter.rates(game.meter_time)
	var largest := 1.0
	for value in values:
		largest = maxf(largest,value*1.35)
	meter_dodges.text = "Уклонения · %d" % game.meter.dodge_count(game.meter_time)
	for row in range(values.size()):
		meter_values[row].text = ("%.1f" % values[row]).replace(".",",")
		meter_fills[row].size.x = 83*values[row]/largest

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
	meter.add_theme_stylebox_override("background",UI.box(Color("#110d15"),Color("#9c8050")))
	meter.add_theme_stylebox_override("fill",UI.gradient_box(top,bottom,Color("#d5b16a"),1))
	UI.put(arena,meter,area)
	return meter

func build_stage_progress() -> void:
	var track := Rect2(9,349,569,13)
	stage_bar = make_bar(track,Color("#f4d28a"),Color("#956328"))
	stage_bar.name = "StageProgress"
	stage_bar.step = 0.0
	stage_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	for mark in range(1,Combat.ROUTE_SECTIONS):
		var line := ColorRect.new()
		line.color = Color("#24131cae")
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var x := roundf(track.size.x*mark/float(Combat.ROUTE_SECTIONS))
		UI.put(stage_bar,line,Rect2(x-1,2,2,track.size.y-4))
	boss_badge = UI.plate(arena,Rect2(track.end.x,343,33,24),UI.INK,UI.BORDER)
	boss_badge.name = "StageBoss"
	boss_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	boss_badge_style = boss_badge.get_theme_stylebox("panel")
	var skull := UI.picture(boss_badge,BOSS_SKULL,Rect2(2,2,29,20))
	skull.name = "BossSkull"

func paint_stage_progress(data: Dictionary) -> void:
	var zone: int = data.stage
	var color := HARDCORE_DIFFICULTY_COLOR if data.hardcore else NORMAL_DIFFICULTY_COLOR
	stage.text = "%s · %d" % ["Хардкор" if data.hardcore else "Обычный",zone+1]
	stage.add_theme_color_override("font_color",color)
	var goal := Combat.route_goal(zone,data.hardcore)
	var kills := maxi(0,data.kills)
	var cleared: bool = data.cleared[zone]
	var repeats: bool = cleared or (data.farmLock and zone < 9)
	# Keep a completed route visible until the next kill starts the next pass.
	var killed := 1+posmod(kills-1,goal) if repeats and kills > 0 else mini(kills,goal)
	var fighting: bool = data.enemy != null and data.enemy.b
	var route := zone + (C.ZONES.size() if data.hardcore else 0)
	var progress := 1.0 if fighting or data.done else float(killed)/goal
	if route != stage_bar_route:
		stage_bar.value = progress
		stage_bar_route = route
	elif progress < stage_bar_target:
		stage_bar.value = 0.0
	stage_bar_target = progress
	stage_bar.tooltip_text = "Маршрут локации · %d из %d мобов" % [killed,goal]
	var ready: bool = game.can_summon() or data.attempt or (zone < 9 and not repeats and kills >= goal)
	var status := "Нужна печать призыва" if zone == 9 and kills >= goal else "Зачистите локацию"
	var badge_color := UI.BORDER
	if fighting:
		status = "В бою"
		badge_color = HARDCORE_DIFFICULTY_COLOR
	elif ready:
		status = "Призван" if data.attempt else "Доступен"
		badge_color = color
	elif cleared:
		status = "Побеждён"
		badge_color = Color("#89bd83")
	elif kills >= goal and zone < 9:
		status = "Доступен после отключения зацикливания"
	boss_badge_style.border_color = badge_color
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
	if compact:
		compact = false
		pages.show()
		tabs.show()
	for i in range(tab_buttons.size()):
		tab_buttons[i].set_pressed_no_signal(i == index)
		tab_sheens[i].visible = i == index
	pages.move_to(index)

func toggle_compact() -> void:
	compact = not compact
	pages.visible = not compact
	tabs.visible = not compact
	reflow()

func reflow() -> void:
	var top := 4 if compact else PANEL_TOP+int(pages.layout_height())+2
	var width := FULL_WIDTH
	arena.position = Vector2((width-BATTLE_SIZE.x)*.5,top)
	var next := Vector2i(width,top+BATTLE_SIZE.y+4)
	if next != frame_size:
		var first_layout := frame_size == Vector2i.ZERO
		frame_size = next
		resize_game_window(first_layout)

func zoom_by(delta: int) -> void:
	set_zoom(zoom+delta)

func set_zoom(percent: int) -> void:
	zoom = clampi(percent,MIN_ZOOM,MAX_ZOOM)
	save_window_preferences()
	resize_game_window()

func save_window_preferences() -> void:
	if not testing:
		var config := ConfigFile.new()
		config.set_value("window","scale",zoom)
		config.set_value("window","pinned",pinned)
		config.set_value("window","notices",show_notices)
		config.set_value("window","tab_alerts",show_tab_alerts)
		config.save(WINDOW_PREFS)

func supports_autostart() -> bool:
	return OS.get_name() == "Windows" and not OS.has_feature("editor") and not testing

func set_autostart(enabled: bool) -> bool:
	if not supports_autostart():
		return false
	if not WindowsStartup.update(enabled,OS.get_executable_path()):
		return false
	autostart = enabled
	return true

func screen_area() -> Rect2i:
	if DisplayServer.get_name() == "headless":
		return Rect2i(0,0,1920,1080)
	return DisplayServer.screen_get_usable_rect(get_window().current_screen)

func applied_zoom() -> float:
	var screen := screen_area().size-Vector2i(8,8)
	return minf(zoom/100.0,minf(float(screen.x)/frame_size.x,float(screen.y)/frame_size.y))

func resize_game_window(center := false) -> void:
	var window := get_window()
	window.content_scale_size = frame_size
	if DisplayServer.get_name() == "headless":
		return
	var area := screen_area()
	var previous_size := window.size
	var proposed := Vector2i(Vector2(frame_size)*applied_zoom())
	var anchor := window.position + Vector2i(roundi((previous_size.x-proposed.x)*.5),previous_size.y-proposed.y)
	if center:
		anchor = area.position+((area.size-proposed)/2)
	window.size = proposed
	window.position = anchor.clamp(area.position,area.end-proposed)

func drag_battle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_window().start_drag()
		arena.get_viewport().set_input_as_handled()

func close_game() -> void:
	if tray.indicator != null:
		tray.minimize()
		return
	exit_game()

func exit_game() -> void:
	game.finish_fight_report("session_end")
	game.flush_fight_reports()
	game.record_progress("session_ended",{},true)
	save_now()
	get_tree().quit()

func toggle_pause() -> void:
	game.s.paused = not game.s.paused
	commit()

func toggle_farm() -> void:
	game.s.farmLock = not game.s.farmLock
	if game.s.stage == 9:
		if game.s.farmLock:
			game.s.done = false
		elif game.s.attempt and game.s.enemy == null:
			game.refund_queued_seal()
			game.s.attempt = false
	commit()

func summon_boss() -> void:
	if game.summon():
		commit()

func cast_manual(index: int) -> void:
	if game.can_cast(index):
		game.cast_skill(index)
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

func _process(delta: float) -> void:
	update_stage_bar(delta)
	if testing:
		return
	tick_time += minf(.25,delta)
	paint_time += delta
	save_time += delta
	game.notice_time = maxf(0,game.notice_time-delta)
	while tick_time >= Combat.STEP:
		game.tick(Combat.STEP)
		tick_time -= Combat.STEP
	if paint_time >= .15:
		paint_time = 0.0
		if not tray.in_tray:
			paint()
		else:
			seen_ready_counts = game.skill_ready_counts.duplicate()
	if save_time >= 10:
		save_time = 0.0
		save_now()

func paint() -> void:
	var data: Dictionary = game.s
	update_meter()
	gold.text = grouped_gold(int(data.gold))
	var font_size := 17
	while font_size > 9 and UI.bold.get_string_size(gold.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > gold.size.x:
		font_size -= 1
	gold.add_theme_font_size_override("font_size",font_size)
	var gold_width := UI.bold.get_string_size(gold.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	gold_icon.position.x = roundf(gold.position.x+gold.size.x-gold_width-gold_icon.size.x-4)
	place.text = C.ZONES[data.stage]
	if data.rest > 0:
		enemy.text = "Отдых · %d с" % ceili(data.rest)
	elif data.done:
		enemy.text = "ПОБЕДА"
	elif data.enemy == null:
		enemy.text = "Поход…"
	else:
		enemy.text = "БОСС · " + C.BOSSES[data.stage] if data.enemy.b else C.MOBS[data.enemy.get("species",data.stage)]
	paint_stage_progress(data)
	objective.text = "Кампания завершена" if data.done else ("Печатей: %d" % data.seals if data.stage == 9 else "")
	var seconds := floori(data.activeTime)
	clock.text = "%02d:%02d:%02d" % [floori(seconds/3600.0),floori(seconds/60.0)%60,seconds%60]
	var hero := game.selected
	level_tag.text = "Ур. %d" % game.hero_level(hero)
	xp.text = "XP %d / %d" % [game.experience(hero),game.need_xp(hero)]
	xp.tooltip_text = C.HEROES[hero]
	xp_bar.value = float(game.experience(hero))/game.need_xp(hero)
	notice.text = game.last_notice if game.notice_time > 0 else ""
	notice_panel.visible = show_notices and not notice.text.is_empty()
	pause.text = "Играть" if data.paused else "Пауза"
	farm.set_pressed_no_signal(data.farmLock)
	farm.tooltip_text = "Тратит по одной печати на бой. По окончании печатей отряд возвращается на локацию 9." if data.stage == 9 else "Остаться в области и фармить без автоматического вызова босса."
	summon.disabled = not game.can_summon()
	summon.tooltip_text = "Сначала пройдите маршрут Пустого короля." if data.stage == 9 and not data.cleared[9] and data.kills < Combat.route_goal(9,data.hardcore) else "Печать открывает бой с Пустым королём на десятом этапе."
	summon.text = "Призвать короля · %d" % data.seals if data.stage == 9 else "Босс автоматически"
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
		button.text = "%dс" % remaining if remaining > 0 else ""
		button.disabled = not game.can_cast(i)
		var frame := skill_cooldown_frames[i] if remaining > 0 else skill_idle_frames[i]
		if button.get_theme_stylebox("disabled") != frame:
			button.add_theme_stylebox_override("disabled",frame)
		if seen_ready_counts[i] != game.skill_ready_counts[i]:
			seen_ready_counts[i] = game.skill_ready_counts[i]
			if button.visible and not tray.in_tray:
				pulse_skill(i)
	update_tab_alerts()
	pages.refresh()

func grouped_gold(amount: int) -> String:
	var digits := str(amount)
	for index in range(digits.length()-3,0,-3):
		digits = digits.insert(index," ")
	return digits

func update_tab_alerts() -> void:
	var points := 0
	for hero in range(C.HERO_IDS.size()):
		for talent in range(8):
			if game.can_rank(hero,talent):
				points += game.points(hero)
				break
	var recruit: int = game.legacy_price("slots",0)
	var alerts := ["",str(points) if points > 0 else "","!" if game.used() >= game.capacity()-3 else "","","","!" if recruit > 0 and game.s.gold >= recruit else ""]
	for index in range(alerts.size()):
		tab_alerts[index].get_parent().visible = show_tab_alerts and not alerts[index].is_empty()
		tab_alerts[index].text = alerts[index]

func pulse_skill(index: int) -> void:
	if flare_tweens[index] != null and flare_tweens[index].is_valid():
		flare_tweens[index].kill()
	var flare := skill_flares[index]
	flare.modulate.a = 0.0
	var tween := create_tween()
	flare_tweens[index] = tween
	tween.tween_property(flare,"modulate:a",.68,.085).set_trans(Tween.TRANS_SINE)
	tween.tween_property(flare,"modulate:a",0.0,.29).set_trans(Tween.TRANS_SINE)
