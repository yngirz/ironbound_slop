extends Button

const UI = preload("res://scripts/ui_style.gd")
var talent_card := {}
var talent_layer: CanvasLayer

func make_talent_tooltip() -> Control:
	const WIDTH := 350
	var frame := PanelContainer.new()
	frame.theme = UI.skin()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size.x = WIDTH
	var tint: Color = talent_card.color
	var style := UI.stone_box(Color("#291b28"),tint.darkened(.17),2)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	frame.add_theme_stylebox_override("panel",style)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",7)
	frame.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	content.add_child(header)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(36,36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = talent_card.icon
	header.add_child(icon)
	var title := Label.new()
	title.text = talent_card.name
	title.custom_minimum_size.x = WIDTH-84
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_color",UI.GOLD)
	title.add_theme_font_size_override("font_size",20)
	header.add_child(UI.strong(title))
	var bevel := ColorRect.new()
	bevel.color = Color(tint,.65)
	bevel.custom_minimum_size.y = 2
	content.add_child(bevel)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size.x = WIDTH-28
	body.add_theme_font_size_override("normal_font_size",16)
	body.add_theme_constant_override("line_separation",3)
	body.text = talent_card.description
	content.add_child(body)
	var rank := Label.new()
	rank.text = talent_card.rank
	rank.add_theme_color_override("font_color",tint.lightened(.3))
	rank.add_theme_font_size_override("font_size",14)
	content.add_child(UI.strong(rank))
	if talent_card.locked:
		var requirement := Label.new()
		requirement.text = "Открывается после 5 рангов в каждом предыдущем ряду."
		requirement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		requirement.add_theme_color_override("font_color",Color("#e0a681"))
		requirement.add_theme_font_size_override("font_size",14)
		content.add_child(requirement)
	return frame


func enable_talent_hover() -> void:
	mouse_entered.connect(func():
		if get_window().has_focus():
			show_talent_card())
	mouse_exited.connect(hide_talent_card)
	visibility_changed.connect(hide_talent_card)
	get_window().focus_exited.connect(hide_talent_card)

func hide_talent_card() -> void:
	if is_instance_valid(talent_layer):
		talent_layer.hide()
		talent_layer.queue_free()
		talent_layer = null

func show_talent_card() -> void:
	hide_talent_card()
	if talent_card.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	talent_layer = layer
	var card := make_talent_tooltip()
	layer.add_child(card)
	card.modulate.a = 0
	ignore_pointer(card)
	for i in range(3):
		await get_tree().process_frame
		if not is_instance_valid(layer) or layer != talent_layer:
			return
		card.reset_size()
	var bounds := get_viewport_rect().grow(-8)
	var button := get_global_transform_with_canvas() * Rect2(Vector2.ZERO,size)
	var pos := Vector2(button.get_center().x-card.size.x*.5,button.end.y+8)
	if pos.y+card.size.y > bounds.end.y:
		pos.y = button.position.y-card.size.y-8
	card.position = pos.clamp(bounds.position,bounds.end-card.size).round()
	card.modulate.a = 1

func ignore_pointer(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_pointer(child)
