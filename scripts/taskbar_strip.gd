extends Control

const UI = preload("res://scripts/ui_style.gd")
const HEIGHT := 244
const WIDTH := 706
var field := SubViewport.new()
var app
var bar: Panel
var menu: Button
var gear: Button
var coins: Label
var pause_button: Button
var dragging := false
var mouse_start := 0
var window_start := 0
var check_time := 0.0
var work_area := Rect2i()

func setup(owner_app) -> void:
	app = owner_app
	name = "TaskbarStrip"
	size = Vector2(WIDTH,HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Composite scenery and every combat effect together, behind the controls.
	field.size = Vector2i(WIDTH,HEIGHT)
	field.transparent_bg = true
	field.disable_3d = true
	field.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(field)
	var surface := UI.picture(self,field.get_texture(),Rect2(Vector2.ZERO,size),TextureRect.STRETCH_SCALE)
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := ShaderMaterial.new()
	fade.shader = preload("res://shaders/strip_edges.gdshader")
	surface.material = fade
	bar = UI.plate(self,Rect2(4,0,620,42),UI.INK,UI.GOLD)
	UI.banner(bar,Rect2(0,0,620,42),true)
	UI.heading(bar,"IRONBOUND",Rect2(6,1,145,40),18)
	UI.picture(bar,app.icon("coin"),Rect2(155,9,24,24))
	coins = UI.strong(UI.label(bar,"",Rect2(182,1,108,40),16,UI.GOLD))
	pause_button = UI.button(bar,"Пауза",Rect2(290,6,95,30),app.toggle_pause,14)
	UI.button(bar,"Бот",Rect2(390,6,64,30),app.open_auto_progress,14)
	UI.button(bar,"Полный бой",Rect2(459,6,122,30),app.expand_battle,14)
	UI.button(bar,"−",Rect2(585,6,29,30),app.toggle_compact,19)
	var handle := Control.new()
	UI.put(self,handle,Rect2(4,44,WIDTH-8,HEIGHT-44))
	handle.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	handle.gui_input.connect(drag_input)
	menu = UI.button(self,"Меню",Rect2(574,HEIGHT-55,77,33),app.toggle_compact,15)
	menu.z_index = 1
	menu.add_theme_stylebox_override("normal",UI.texture_box(UI.BUTTONS[1],8,false))
	menu.add_theme_stylebox_override("hover",UI.gradient_box(Color("#b32932"),Color("#510e20"),Color("#ffdd89"),2,9,UI.GLOW))
	menu.add_theme_color_override("font_hover_color",Color("#fff6d8"))
	gear = UI.button(self,"",Rect2(655,HEIGHT-55,33,33),func(): app.switch_page(7))
	gear.add_theme_stylebox_override("normal",UI.ornate_box(UI.INK,UI.GOLD))
	gear.name = "StripSettings"
	gear.z_index = 1
	gear.draw.connect(func():
		var ink := Color("#fff1ac") if gear.is_hovered() else UI.GOLD
		for i in 8:
			var dir := Vector2.from_angle(i*PI/4)
			gear.draw_line(gear.size*.5+dir*7,gear.size*.5+dir*11,ink,4,true)
		gear.draw_circle(gear.size*.5,6.5,ink,false,4,true))
	hide()

func drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		dragging = true
		mouse_start = DisplayServer.mouse_get_position().x
		window_start = get_window().position.x

func _process(delta: float) -> void:
	if not app.taskbar_mode or DisplayServer.get_name() == "headless":
		return
	if visible:
		coins.text = app.gold.text
		pause_button.text = app.pause.text
	if dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not get_window().has_focus():
			dragging = false
			app.save_window_preferences()
		else:
			drag_to(DisplayServer.mouse_get_position().x)
	check_time -= delta
	if check_time <= 0 and not dragging:
		check_time = .5
		if app.screen_area() != work_area:
			app.resize_game_window()

func drag_to(mouse_x: int) -> void:
	var area: Rect2i = app.screen_area()
	var window := get_window()
	var limits := limits_x(area)
	var x := window_start+mouse_x-mouse_start
	window.position = Vector2i(clampi(x,limits.x,limits.y),area.end.y-window.size.y)
	app.strip_anchor = inverse_lerp(float(limits.x),float(limits.y),float(window.position.x)) if limits.x < limits.y else .5

func limits_x(area: Rect2i) -> Vector2i:
	var w := get_window()
	var margin := roundi(app.position.x*w.size.x/w.content_scale_size.x)
	var left := area.position.x if app.inbox_open else area.position.x-margin
	return Vector2i(left,maxi(left,area.end.x-w.size.x))

func snap(area: Rect2i) -> void:
	work_area = area
	var limits := limits_x(area)
	get_window().position = Vector2i(roundi(lerpf(limits.x,limits.y,app.strip_anchor)),area.end.y-get_window().size.y)
