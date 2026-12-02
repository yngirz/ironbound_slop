extends RefCounted

const GOLD := Color("#f4d28a")
const TEXT := Color("#f3e2c2")
const DIM := Color("#c9b5a2")
const BORDER := Color("#ad8950")
const INK := Color("#160d16")
const SOFT_INK := Color("#180e18d6")
const PANEL := Color("#21121c")
const WINE := Color("#641b32")
static var body: SystemFont
static var bold: SystemFont
static var titles: SystemFont
static var gradients := {}

static func system_font(names: PackedStringArray, weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = names
	font.font_weight = weight
	return font

static func ensure_fonts() -> void:
	if body == null:
		body = system_font(PackedStringArray(["Segoe UI","Tahoma","Arial","DejaVu Sans"]),500)
		bold = system_font(PackedStringArray(["Segoe UI","Tahoma","Arial","DejaVu Sans"]),600)
		titles = system_font(PackedStringArray(["Georgia","Times New Roman","DejaVu Serif"]),700)

static func box(fill: Color, edge: Color = BORDER, border := 2) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(border)
	result.content_margin_left = 5
	result.content_margin_right = 5
	result.content_margin_top = 2
	result.content_margin_bottom = 2
	return result

static func gradient_box(top: Color, bottom: Color, edge: Color, border := 2) -> StyleBoxTexture:
	var key := str([top,bottom,edge,border])
	if not gradients.has(key):
		var data := Image.create_empty(512,48,false,Image.FORMAT_RGBA8)
		data.fill(edge)
		for y in range(border,data.get_height()-border):
			var fill := top.lerp(bottom,float(y-border)/(data.get_height()-1-2*border))
			data.fill_rect(Rect2i(border,y,data.get_width()-2*border,1),fill)
		gradients[key] = ImageTexture.create_from_image(data)
	var result := StyleBoxTexture.new()
	result.texture = gradients[key]
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		result.set_texture_margin(side,border)
		result.set_content_margin(side,4 if side in [SIDE_LEFT,SIDE_RIGHT] else 2)
	return result

static func red_bar() -> StyleBoxTexture:
	return gradient_box(Color("#881f3b"),Color("#300b1b"),Color("#d0aa61"),3)

static func skin() -> Theme:
	ensure_fonts()
	var result := Theme.new()
	result.default_font = body
	result.default_font_size = 14
	result.set_font("font","Button",bold)
	result.set_font("normal_font","RichTextLabel",body)
	result.set_font("bold_font","RichTextLabel",bold)
	result.set_color("font_color","Label",TEXT)
	result.set_color("font_color","Button",GOLD)
	result.set_color("font_pressed_color","Button",Color("#fff0c1"))
	result.set_color("font_hover_color","Button",Color("#fff0c1"))
	result.set_color("font_disabled_color","Button",Color("#917c78"))
	result.set_stylebox("normal","Button",gradient_box(Color("#591b34"),Color("#22101b"),BORDER,3))
	result.set_stylebox("hover","Button",gradient_box(Color("#8d2948"),Color("#3b1125"),GOLD,3))
	result.set_stylebox("pressed","Button",gradient_box(Color("#831f3f"),Color("#3f1022"),GOLD,3))
	result.set_stylebox("disabled","Button",box(Color("#231720"),Color("#513a34"),3))
	result.set_stylebox("focus","Button",box(Color.TRANSPARENT,Color("#f8ce79"),2))
	result.set_stylebox("panel","Panel",box(PANEL))
	result.set_stylebox("panel","PanelContainer",box(PANEL))
	result.set_stylebox("panel","TooltipPanel",box(Color("#1c101b"),GOLD))
	result.set_color("font_color","TooltipLabel",TEXT)
	return result

static func put(parent: Node, child: Control, area: Rect2) -> Control:
	parent.add_child(child)
	child.position = area.position
	child.size = area.size
	return child

static func plate(parent: Node, area: Rect2, fill: Color = PANEL, edge: Color = BORDER, border := 2) -> Panel:
	var node := Panel.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel",box(fill,edge,border))
	put(parent,node,area)
	return node

static func banner(parent: Node, area: Rect2) -> Panel:
	var node := plate(parent,area)
	node.add_theme_stylebox_override("panel",red_bar())
	return node

static func shade(parent: Node, area: Rect2, shader: Shader) -> ColorRect:
	var node := ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var effect := ShaderMaterial.new()
	effect.shader = shader
	node.material = effect
	put(parent,node,area)
	return node

static func heading(parent: Node, value: String, area: Rect2, font_size := 21, alignment := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	ensure_fonts()
	var node := label(parent,value,area,font_size,GOLD,alignment)
	node.add_theme_font_override("font",titles)
	return node

static func strong(node: Label) -> Label:
	ensure_fonts()
	node.add_theme_font_override("font",bold)
	return node

static func tooltip(markup: String) -> Control:
	var panel := PanelContainer.new()
	panel.theme = skin()
	panel.add_theme_stylebox_override("panel",box(Color("#1c101b"),GOLD))
	var margin := MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,7)
	panel.add_child(margin)
	var rich := RichTextLabel.new()
	rich.custom_minimum_size.x = 280
	rich.scroll_active = false
	rich.fit_content = true
	rich.bbcode_enabled = true
	rich.text = markup
	margin.add_child(rich)
	return panel
static func label(parent: Node, value: String, area: Rect2, font_size := 14, color: Color = TEXT, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	node.text = value
	node.clip_text = true
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.horizontal_alignment = alignment
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	put(parent,node,area)
	return node

static func button(parent: Node, value: String, area: Rect2, action: Callable, size := 13, icon: Texture2D = null) -> Button:
	var node := Button.new()
	node.text = value
	node.icon = icon
	node.clip_text = true
	node.expand_icon = true
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_constant_override("icon_max_width",20)
	node.pressed.connect(action)
	put(parent,node,area)
	return node

static func picture(parent: Node, tex: Texture2D, area: Rect2, mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = mode
	node.texture = tex
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(parent,node,area)
	return node

static func text(parent: Node, markup: String, area: Rect2, font_size := 14) -> RichTextLabel:
	var node := RichTextLabel.new()
	node.bbcode_enabled = true
	node.scroll_active = false
	node.add_theme_color_override("default_color",TEXT)
	node.add_theme_font_size_override("normal_font_size",font_size)
	node.add_theme_font_size_override("bold_font_size",font_size)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.text = markup
	put(parent,node,area)
	return node

static func colored(value: String, tint: Color) -> String:
	return "[color=#%s]%s[/color]" % [tint.to_html(false),value]

static func safe(value: String) -> String:
	return value.replace("[","［").replace("]","］")

static func description(value: String, tint: Color) -> String:
	var result := ""
	var pattern := RegEx.create_from_string("[+−-]?[0-9]+(?:[.,][0-9]+)?(?:%| п\\.п\\.)?")
	var pos := 0
	for number in pattern.search_all(value):
		result += value.substr(pos,number.get_start()-pos) + colored(number.get_string(),tint)
		pos = number.get_end()
	return result + value.substr(pos)
