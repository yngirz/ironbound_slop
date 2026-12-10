extends Button

const UI = preload("res://scripts/ui_style.gd")
const ItemCard = preload("res://scripts/item_card.gd")
var tip := ""
var card_data := {}
var skill_card := {}

func _make_custom_tooltip(_placeholder: String) -> Object:
	if not skill_card.is_empty():
		return make_skill_tooltip()
	return UI.tooltip(tip) if card_data.is_empty() else ItemCard.make_tooltip(card_data)

func make_skill_tooltip() -> Control:
	const WIDTH := 324
	const INSET := 12
	const BODY_Y := 66
	var tint: Color = skill_card.color
	var frame := Panel.new()
	frame.theme = UI.skin()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel",UI.stone_box(Color("#271825"),tint.darkened(.21),2))
	UI.plate(frame,Rect2(12,9,43,43),UI.INK,tint,2)
	UI.picture(frame,skill_card.icon,Rect2(16,13,35,35))
	UI.strong(UI.label(frame,skill_card.name,Rect2(65,7,246,25),18,UI.GOLD))
	UI.label(frame,skill_card.role,Rect2(65,32,246,20),13,tint.lightened(.20))
	UI.plate(frame,Rect2(INSET,57,WIDTH-INSET*2,2),Color(tint,.60),Color.TRANSPARENT,0)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.scroll_active = false
	body.fit_content = false
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("normal_font_size",15)
	body.add_theme_color_override("default_color",Color("#f4e3d5"))
	body.add_theme_constant_override("line_separation",4)
	body.text = skill_card.description
	UI.put(frame,body,Rect2(INSET,BODY_Y,WIDTH-INSET*2,1))
	var layout := TextParagraph.new()
	layout.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	layout.width = WIDTH-INSET*2
	layout.add_string(skill_card.plain,UI.body,15)
	var body_height := maxi(25,layout.get_line_count()*(ceili(UI.body.get_height(15))+5))
	var footer_y := BODY_Y+body_height+9
	body.size.y = body_height+4
	var footer := "ПАССИВНЫЙ НАВЫК" if skill_card.passive else "ПЕРЕЗАРЯДКА  ·  %s с" % str(skill_card.cooldown)
	UI.strong(UI.label(frame,footer,Rect2(INSET,footer_y,WIDTH-INSET*2,21),13,UI.GOLD))
	frame.custom_minimum_size = Vector2(WIDTH,footer_y+28)
	frame.size = frame.custom_minimum_size
	return frame
