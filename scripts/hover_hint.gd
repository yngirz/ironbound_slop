extends Panel

const UI = preload("res://scripts/ui_style.gd")
var body: Label
var anchor: Control
var elapsed := 0.0
var last_rect := Rect2()
var last_area := Rect2()

# Plain HUD hints live outside clipped controls and native popup windows.
func bind_text(control: Control, message: String) -> void:
	control.set_meta("hover_text",message)
	control.tooltip_text = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_as_relative = false
	z_index = 4095
	add_theme_stylebox_override("panel",UI.ornate_box(UI.INK,UI.GOLD))
	body = UI.label(self,"",Rect2(14,10,310,0),16,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	body.clip_text = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hide()

func place(message: String, rect: Rect2, area: Rect2) -> void:
	if visible and message == body.text and last_rect == rect and last_area == area:
		return
	last_rect = rect
	last_area = area
	var bounds := area.grow(-8)
	body.text = message
	var font := body.get_theme_font("font")
	var width := 0.0
	for line in message.split("\n"):
		width = maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	body.size.x = minf(ceilf(width)+6,minf(318,bounds.size.x-28))
	body.size.y = body.get_minimum_size().y
	size = body.size+Vector2(28,20)
	var y := rect.position.y-size.y-6
	if y < bounds.position.y:
		y = rect.end.y+6
	position = Vector2(rect.get_center().x-size.x*.5,y).round().clamp(bounds.position,bounds.end-size)
	show()

func _process(delta: float) -> void:
	var target := get_viewport().gui_get_hovered_control()
	if not get_window().has_focus() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		target = null
	if target != null and (not target.is_visible_in_tree() or not target.has_meta("hover_text")):
		target = null
	if target == null or target != anchor:
		hide()
		anchor = target
		elapsed = 0.0
	if target == null:
		return
	elapsed += delta
	if elapsed < .32:
		return
	var root_control: Control = get_parent()
	var rect := Rect2(root_control.get_global_transform().affine_inverse()*target.global_position,target.size)
	place(target.get_meta("hover_text"),rect,root_control.popup_area())
