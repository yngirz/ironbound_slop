extends RefCounted

const UI = preload("res://scripts/ui_style.gd")
const Fog = preload("res://shaders/panel_fog.gdshader")

static func make_tooltip(data: Dictionary) -> Control:
	return make(data,360,0,false)

static func make(data: Dictionary, width := 360, fixed_height := 0, standalone := true) -> Panel:
	var groups: Array = data.groups
	var body_height := 0
	for group in groups:
		body_height += 25+group.rows.size()*27
	var height := maxi(fixed_height,186+body_height)
	var card := Panel.new()
	card.theme = UI.skin()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(width,height)
	card.size = card.custom_minimum_size
	if standalone:
		card.add_theme_stylebox_override("panel",UI.gradient_box(Color("#4b2031"),Color("#130d16"),data.color,3))
		UI.shade(card,Rect2(3,3,width-6,height-6),Fog)
		UI.trim(card,Rect2(0,0,width,height),34)
	else:
		card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())

	var rarity_color: Color = data.color
	var head := UI.plate(card,Rect2(8,8,width-16,96),Color("#341826"),rarity_color.darkened(.27),2)
	UI.plate(head,Rect2(8,22,52,52),UI.INK,rarity_color,2)
	UI.picture(head,data.icon,Rect2(11,25,46,46))
	var title := UI.heading(head,data.name,Rect2(67,2,width-92,50),18 if width < 300 else 21,HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible = 2
	title.clip_text = false
	title.add_theme_color_override("font_color",rarity_color.lightened(.15))
	UI.label(head,data.subtitle,Rect2(67,53,width-92,18),13,rarity_color)
	UI.label(head,data.equipment_slot,Rect2(67,72,width-92,18),13,UI.DIM)

	var position_y := 111
	for group in groups:
		var title_bar := UI.plate(card,Rect2(8,position_y,width-16,20),Color("#3c2631"),Color("#725240"),1)
		UI.strong(UI.label(title_bar,group.name,Rect2(8,0,width-32,20),13,UI.GOLD))
		position_y += 23
		for row in group.rows:
			var plate := UI.plate(card,Rect2(8,position_y,width-16,25),Color("#1c1320"),Color("#54363d"),1)
			if row.key == "rune":
				UI.strong(UI.label(plate,row.name+"   "+row.value,Rect2(7,0,width-30,25),13,row.color))
				position_y += 27
				continue
			UI.label(plate,row.name,Rect2(8,0,width-126,25),15,UI.TEXT)
			var value := UI.strong(UI.label(plate,row.value,Rect2(width-124,0,55,25),16,row.color,HORIZONTAL_ALIGNMENT_RIGHT))
			value.name = "Stat"+str(row.key)
			UI.strong(UI.label(plate,row.delta,Rect2(width-64,0,43,25),12,row.delta_color,HORIZONTAL_ALIGNMENT_RIGHT))
			position_y += 27
		position_y += 2
	if groups.is_empty():
		UI.label(card,"Характеристики совпадают",Rect2(16,114,width-32,20),14,UI.DIM)

	var footer_y := height-68
	var free_height := footer_y-position_y
	if fixed_height > 0 and free_height > 80:
		var crest := UI.picture(card,data.icon,Rect2(width*.5-29,position_y+(free_height-58)*.5,58,58))
		crest.modulate = Color(rarity_color,.13)
	UI.plate(card,Rect2(8,footer_y,width-16,59),UI.INK,Color("#805d4f"),1)
	UI.label(card,data.comparison,Rect2(16,footer_y+3,width-138,21),13,UI.DIM)
	var pinned: bool = data.get("pinned",false)
	UI.label(card,"★ ЗАКРЕПЛЕНО" if pinned else "ЦЕНА ПРОДАЖИ",Rect2(width-124,footer_y+4,110,21),11,UI.GOLD if pinned else UI.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	UI.label(card,data.source,Rect2(16,footer_y+29,mini(117,width-155),25),12,UI.TEXT)
	if not pinned:
		UI.picture(card,data.coin,Rect2(width-137,footer_y+31,16,16))
	var sale := UI.strong(UI.label(card,"Защита от продажи" if pinned else data.sale,Rect2(width-143,footer_y+26,129,28),12 if pinned else 16,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	sale.name = "SalePrice"
	return card

