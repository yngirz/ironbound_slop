extends Button

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")

var relic_title := ""
var relic_description := ""
var relic_icon: Texture2D
var relic_footer := ""

func set_relic_tip(title: String, description: String, emblem: Texture2D, footer: String) -> void:
	relic_title = title
	relic_description = description
	relic_icon = emblem
	relic_footer = footer
	tooltip_text = title

func _make_custom_tooltip(_placeholder: String) -> Object:
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(310,126)
	frame.size = frame.custom_minimum_size
	frame.theme = UI.skin()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UI.ornate_box(Color("#24131d"),C.RELIC_RED))
	UI.banner(frame,Rect2(8,8,294,34),true)
	if relic_icon != null:
		UI.picture(frame,relic_icon,Rect2(14,12,26,26))
	var heading := UI.heading(frame,relic_title,Rect2(43,9,255,32),15,HORIZONTAL_ALIGNMENT_CENTER)
	heading.add_theme_color_override("font_color",Color("#f08a91"))
	var divider := ColorRect.new()
	divider.color = Color("#a94c5b")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.put(frame,divider,Rect2(20,47,270,1))
	var description := UI.label(frame,relic_description,Rect2(17,51,276,43),13,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.clip_text = false
	var footer := UI.label(frame,relic_footer,Rect2(17,98,276,18),10,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	footer.add_theme_color_override("font_color",Color("#d49a83"))
	UI.trim(frame,Rect2(0,0,310,126),18)
	return frame
