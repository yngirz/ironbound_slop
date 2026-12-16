extends RefCounted

const GOLD := Color("#f4d28a")
const TEXT := Color("#f3e2c2")
const DIM := Color("#c9b5a2")
const BORDER := Color("#aa814b")
const INK := Color("#171016")
const SOFT_INK := Color("#23151de6")
const PANEL := Color("#321a23")
const WINE := Color("#681f35")
const STONE = preload("res://assets/gothic_stone_tile.png")
const CORNER = preload("res://assets/gothic_corner.png")
const WINDOW_FRAME = preload("res://assets/gothic_window_frame.png")
const WINDOW_CORNER := 42
const SLATE = preload("res://assets/gothic_slate.png")
const METAL = preload("res://assets/gothic_metal.png")
const GLOW = preload("res://assets/gothic_glow.png")
const SMALL_CORNER = preload("res://assets/gothic_slot_corner.png")
const RAIL = preload("res://assets/gothic_rail.png")
const CREST = preload("res://assets/gothic_crest.png")
const MATERIAL_SHADER = preload("res://shaders/panel_fog.gdshader")
const GEAR_RARITY_SHADER = preload("res://shaders/gear_rarity.gdshader")
const GEAR_RARITY_TINTS := [Color("#abbacf"),Color("#0f8bff"),Color("#a82aee"),Color("#e6a530"),Color("#0baea3"),Color("#e6e9f2"),Color("#08070b")]
const GEAR_RARITY_HIGHLIGHTS := [Color("#f0f7ff"),Color("#c1e6ff"),Color("#e6bcff"),Color("#ffe3a2"),Color("#b2fff2"),Color("#ffffff"),Color("#868093")]
const GEAR_RARITY_TEXTURES := [
	preload("res://assets/progress_level.png"),preload("res://assets/progress_level.png"),
	preload("res://assets/progress_abyss.png"),preload("res://assets/progress_stage.png"),
	preload("res://assets/progress_level.png"),preload("res://assets/progress_level.png"),preload("res://assets/progress_abyss.png")
]
const GEAR_ART_SHADER = preload("res://shaders/gear_art.gdshader")
const BUTTONS = [
	preload("res://assets/gothic_button_normal.png"),
	preload("res://assets/gothic_button_hover.png"),
	preload("res://assets/gothic_button_pressed.png"),
	preload("res://assets/gothic_button_disabled.png")]
const BUTTON_STATES := ["normal","hover","pressed","disabled"]
const GOLD_EDGE := Color("#d6aa66")
static var body: SystemFont
static var bold: SystemFont
static var titles: SystemFont
static var emoji: SystemFont
static var gradients := {}
static var gear_rarity_materials := {}
static var gear_art_materials := {}
static var gear_art_mattes := {}
static var materials := {}
static var corner_images := {}
static var rail_sample: Image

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
		emoji = system_font(PackedStringArray(["Segoe UI Emoji","Noto Color Emoji"]),400)
		body.fallbacks = [emoji]
		bold.fallbacks = [emoji]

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

static func texture_box(texture: Texture2D, inset: int, tile := true) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if tile else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = style.axis_stretch_horizontal
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_texture_margin(side,inset)
		style.set_content_margin(side,6 if side in [SIDE_LEFT,SIDE_RIGHT] else 2)
	return style

static func gradient_box(top: Color, bottom: Color, edge: Color, border := 2, trim := 0, material: Texture2D = null) -> StyleBoxTexture:
	if material == null:
		material = SLATE if absf(top.r-top.g) < .045 else METAL
	var key := str([top,bottom,edge,border,trim,material.resource_path])
	if not gradients.has(key):
		gradients[key] = render_surface(top,bottom,edge,border,trim,material)
	return texture_box(gradients[key],maxi(border,trim),false)

static func material_sample(material: Texture2D) -> Dictionary:
	if not materials.has(material):
		var image := material.get_image()
		image.resize(112,72,Image.INTERPOLATE_LANCZOS)
		var total := 0.0
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				total += image.get_pixel(x,y).get_luminance()
		materials[material] = {"image":image,"average":total/(image.get_width()*image.get_height())}
	return materials[material]

static func render_surface(top: Color, bottom: Color, edge: Color, border: int, trim: int, material: Texture2D) -> ImageTexture:
	const WIDTH := 112
	const HEIGHT := 72
	var sample := material_sample(material)
	var stone: Image = sample.image
	var data := Image.create_empty(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8)
	for y in range(border,HEIGHT-border):
		var base := top.lerp(bottom,float(y-border)/(HEIGHT-1-2*border))
		for x in range(border,WIDTH-border):
			var grain := stone.get_pixel(x,y)
			var variation := (grain.get_luminance()-float(sample.average))*.76
			data.set_pixel(x,y,Color(
				maxf(0,base.r+variation+(grain.r-grain.g)*.19),
				maxf(0,base.g+variation*.88),
				maxf(0,base.b+variation*.85),base.a))
	if border > 0:
		apply_rails(data,border,edge)
	if trim > 0:
		apply_corners(data,trim)
	return ImageTexture.create_from_image(data)

static func apply_rails(surface: Image, border: int, tint: Color) -> void:
	if rail_sample == null:
		rail_sample = RAIL.get_image()
	var width := surface.get_width()
	var height := surface.get_height()
	for side in range(4):
		var horizontal := side < 2
		var length := width if horizontal else height
		for depth in range(border):
			for along in range(length):
				var color := rail_sample.get_pixel(floori(along*float(rail_sample.get_width())/length),floori(depth*float(rail_sample.get_height())/border))
				var bevel := tint.lerp(Color(color.get_luminance(),color.get_luminance(),color.get_luminance()),.26)
				bevel = tint if depth == 0 else bevel.darkened(.43) if depth == 1 else bevel.lightened(.13)
				bevel.a = tint.a
				var offset := depth if side%2 == 0 else (height if horizontal else width)-depth-1
				surface.set_pixel(along if horizontal else offset, offset if horizontal else along,bevel)

static func apply_corners(surface: Image, size: int) -> void:
	if not corner_images.has(size):
		var art := (SMALL_CORNER if size <= 14 else CORNER).get_image()
		art.resize(size,size,Image.INTERPOLATE_LANCZOS)
		var variants: Array[Image] = [art]
		for variant in range(1,4):
			var flipped := art.duplicate() as Image
			if variant & 1:
				flipped.flip_x()
			if variant & 2:
				flipped.flip_y()
			variants.append(flipped)
		corner_images[size] = variants
	for variant in range(4):
		var x := surface.get_width()-size if variant & 1 else 0
		var y := surface.get_height()-size if variant & 2 else 0
		surface.blend_rect(corner_images[size][variant],Rect2i(0,0,size,size),Vector2i(x,y))

static func stone_box(fill: Color, edge: Color = BORDER, border := 2) -> StyleBoxTexture:
	return gradient_box(fill.lightened(.025),fill.darkened(.24),edge,border)

static func slate_box(edge := GOLD_EDGE) -> StyleBoxTexture:
	return gradient_box(Color("#262629"),Color("#101014"),edge,3,0,SLATE)

static func ornate_box(fill: Color = PANEL, edge: Color = BORDER) -> StyleBoxTexture:
	return gradient_box(fill.lightened(.025),fill.darkened(.28),edge,3,26,STONE)

static func red_bar() -> StyleBoxTexture:
	return gradient_box(Color("#581d2a"),Color("#200d16"),GOLD_EDGE,3,0,GLOW)

static func gear_button(button: Button, rarity: Color, equipped: bool) -> void:
	if not equipped:
		button.add_theme_stylebox_override("normal",gradient_box(Color("#1a1518"),Color("#100d11"),Color("#624939"),3,9,METAL))
		button.add_theme_stylebox_override("hover",gradient_box(Color("#322126"),Color("#191017"),Color("#997750"),3,9,METAL))
		button.add_theme_stylebox_override("pressed",gradient_box(Color("#46222b"),Color("#221219"),GOLD_EDGE,3,9,GLOW))
		return
	button.add_theme_stylebox_override("normal",gradient_box(Color("#261817"),Color("#110b10"),GOLD_EDGE,3,9,METAL))
	button.add_theme_stylebox_override("hover",gradient_box(Color("#522119"),Color("#211017"),GOLD,3,9,GLOW))
	button.add_theme_stylebox_override("pressed",gradient_box(Color("#682634"),Color("#211018"),rarity,3,9,GLOW))

static func bag_background(rarity: Color, border: int) -> StyleBoxTexture:
	return gradient_box(rarity.darkened(.72),Color("#090710"),rarity,border,0,SLATE)

static func bag_hover(cell: Control) -> void:
	var rim := Panel.new()
	rim.name = "HoverRim"
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.z_index = 1
	rim.add_theme_stylebox_override("panel",box(Color.TRANSPARENT,Color("#ffe09b"),2))
	rim.hide()
	put(cell,rim,Rect2(Vector2.ZERO,cell.size))
	cell.mouse_entered.connect(rim.show)
	cell.mouse_exited.connect(rim.hide)

static func gear_rarity_glow(button: Control, dimensions: Vector2, rank: int) -> void:
	var overlay := ColorRect.new()
	overlay.name = "GearRarityGlow"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := Vector3(dimensions.x,dimensions.y,rank)
	if not gear_rarity_materials.has(key):
		var effect := ShaderMaterial.new()
		effect.shader = GEAR_RARITY_SHADER
		effect.set_shader_parameter("slot_size",dimensions)
		effect.set_shader_parameter("fade_width",6.9+rank*.32)
		effect.set_shader_parameter("ink",GEAR_RARITY_TINTS[rank])
		effect.set_shader_parameter("highlight",GEAR_RARITY_HIGHLIGHTS[rank])
		effect.set_shader_parameter("gem",GEAR_RARITY_TEXTURES[rank])
		gear_rarity_materials[key] = effect
	overlay.material = gear_rarity_materials[key]
	put(button,overlay,Rect2(Vector2.ZERO,dimensions))

static func gear_art(parent: Control, art: Texture2D, area: Rect2, equipped: bool) -> TextureRect:
	var icon := picture(parent,art,area)
	icon.name = "GearArt"
	if not gear_art_mattes.has(art):
		var source := art.get_image()
		gear_art_mattes[art] = source != null and source.detect_alpha() == Image.ALPHA_NONE
	var opaque: bool = gear_art_mattes[art]
	var key := Vector2i(int(opaque),int(equipped))
	if not gear_art_materials.has(key):
		var effect := ShaderMaterial.new()
		effect.shader = GEAR_ART_SHADER
		effect.set_shader_parameter("opaque_matte",opaque)
		effect.set_shader_parameter("placeholder",not equipped)
		gear_art_materials[key] = effect
	icon.material = gear_art_materials[key]
	return icon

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
	result.set_color("font_disabled_color","Button",Color("#ac9487"))
	for control in ["Button","OptionButton","MenuButton","CheckButton","CheckBox"]:
		for index in range(BUTTONS.size()):
			result.set_stylebox(BUTTON_STATES[index],control,texture_box(BUTTONS[index],8,false))
		result.set_stylebox("hover_pressed",control,texture_box(BUTTONS[2],8,false))
		result.set_stylebox("focus",control,box(Color.TRANSPARENT,GOLD,1))
	result.set_stylebox("panel","Panel",stone_box(PANEL))
	result.set_stylebox("panel","PanelContainer",stone_box(PANEL))
	var tooltip_panel := ornate_box(INK,GOLD)
	for side in [SIDE_LEFT,SIDE_RIGHT]:
		tooltip_panel.set_content_margin(side,21)
	for side in [SIDE_TOP,SIDE_BOTTOM]:
		tooltip_panel.set_content_margin(side,13)
	result.set_stylebox("panel","TooltipPanel",tooltip_panel)
	result.set_stylebox("panel","AcceptDialog",ornate_box(PANEL,GOLD))
	result.set_stylebox("panel","FileDialog",ornate_box(PANEL,GOLD))
	result.set_stylebox("panel","PopupPanel",ornate_box(PANEL,GOLD))
	result.set_stylebox("panel","PopupMenu",stone_box(INK,GOLD,3))
	result.set_stylebox("hover","PopupMenu",texture_box(BUTTONS[1],6,false))
	result.set_stylebox("selected","ItemList",texture_box(BUTTONS[2],6,false))
	result.set_stylebox("selected_focus","ItemList",texture_box(BUTTONS[2],6,false))
	result.set_stylebox("hovered","ItemList",texture_box(BUTTONS[1],6,false))
	for control in ["LineEdit","TextEdit","ItemList","Tree"]:
		result.set_stylebox("normal" if control in ["LineEdit","TextEdit"] else "panel",control,stone_box(INK))
		result.set_color("font_color",control,TEXT)
	result.set_color("font_placeholder_color","LineEdit",DIM)
	result.set_stylebox("focus","LineEdit",box(Color.TRANSPARENT,GOLD,1))
	for control in ["VScrollBar","HScrollBar"]:
		result.set_stylebox("scroll",control,stone_box(INK,Color("#694734"),1))
		result.set_stylebox("grabber",control,stone_box(Color("#835237"),BORDER,2))
		result.set_stylebox("grabber_highlight",control,stone_box(Color("#a47148"),GOLD,2))
		result.set_stylebox("grabber_pressed",control,stone_box(Color("#af794f"),GOLD,2))
	result.set_color("font_color","TooltipLabel",TEXT)
	result.set_font_size("font_size","TooltipLabel",16)
	result.set_constant("line_spacing","TooltipLabel",5)
	return result

static func reveal(card: Control) -> void:
	card.pivot_offset = card.size*.5
	card.scale = Vector2(.95,.95)
	card.modulate.a = .0
	var tween := card.create_tween().set_parallel()
	tween.tween_property(card,"modulate:a",1.0,.15).set_trans(Tween.TRANS_SINE)
	tween.tween_property(card,"scale",Vector2.ONE,.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func put(parent: Node, child: Control, area: Rect2) -> Control:
	if child is ProgressBar:
		child.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(child)
	child.position = area.position
	child.size = area.size
	return child

static func plate(parent: Node, area: Rect2, fill: Color = PANEL, edge: Color = BORDER, border := 2) -> Panel:
	var node := Panel.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var textured := border > 0 and fill.a > .45 and area.size.x >= 17 and area.size.y >= 12
	node.add_theme_stylebox_override("panel",stone_box(fill,edge,border) if textured else box(fill,edge,border))
	put(parent,node,area)
	return node

static func banner(parent: Node, area: Rect2, wine := false, framed := true) -> Panel:
	var node := plate(parent,area)
	node.add_theme_stylebox_override("panel",(red_bar() if wine else slate_box()) if framed else StyleBoxEmpty.new())
	if area.size.y >= 24 and area.size.x >= 170:
		var inset := Vector2(3,3) if framed else Vector2.ZERO
		var surface := shade(node,Rect2(inset,area.size-2*inset),MATERIAL_SHADER)
		surface.material.set_shader_parameter("stone_texture",GLOW if wine else SLATE)
		surface.material.set_shader_parameter("tile_size",240.0)
		surface.material.set_shader_parameter("exposure",.82 if wine else .67)
	return node

static func side_rail(parent: Node, title: String, height := 226) -> Panel:
	var frame := plate(parent,Rect2(620,0,74,height),PANEL,GOLD,3)
	frame.name = title
	frame.add_theme_stylebox_override("panel",ornate_box(WINE.darkened(.42),GOLD_EDGE))
	return frame

static func window_frame(parent: Node) -> Panel:
	var frame := Panel.new()
	frame.name = "WindowFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.z_index = 7
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var art := texture_box(WINDOW_FRAME,WINDOW_CORNER,false)
	art.draw_center = false
	frame.add_theme_stylebox_override("panel",art)
	parent.add_child(frame)
	return frame

static func trim(parent: Node, area: Rect2, size: int) -> void:
	for index in range(4):
		var right := (index & 1) != 0
		var bottom := (index & 2) != 0
		var origin := area.position+Vector2(area.size.x-size if right else 0,area.size.y-size if bottom else 0)
		var clasp := picture(parent,CORNER if size > 16 else SMALL_CORNER,Rect2(origin,Vector2(size,size)))
		clasp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		clasp.name = "GothicCorner%d" % index
		clasp.flip_h = right
		clasp.flip_v = bottom

static func crest(parent: Node, area: Rect2) -> TextureRect:
	var ornament := picture(parent,CREST,area)
	ornament.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return ornament

static func shade(parent: Node, area: Rect2, shader: Shader) -> ColorRect:
	var node := ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var effect := ShaderMaterial.new()
	effect.shader = shader
	if shader.resource_path.ends_with("panel_fog.gdshader"):
		effect.set_shader_parameter("stone_texture",STONE)
		effect.set_shader_parameter("surface_size",area.size)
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

static func profile_lock_hint(title: String, level: int) -> String:
	return "%s\nОткроется на уровне профиля %d" % [title,level]

static func new_item_badge(parent: Control, area: Rect2) -> void:
	var badge := plate(parent,area,Color("#9d1c37"),Color("#e37e80"),1)
	badge.name = "NewItemBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strong(label(badge,"N",Rect2(Vector2.ZERO,area.size),10,Color("#fff2df"),HORIZONTAL_ALIGNMENT_CENTER))

static func tooltip(markup: String) -> Control:
	var margin := MarginContainer.new()
	margin.theme = skin()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,0)
	var rich := RichTextLabel.new()
	rich.custom_minimum_size.x = 280
	rich.scroll_active = false
	rich.fit_content = true
	rich.bbcode_enabled = true
	rich.text = markup
	margin.add_child(rich)
	return margin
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
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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
	var pattern := RegEx.create_from_string("[+−-]?[0-9]+(?:[.,][0-9]+)?(?:%|с(?![А-Яа-яЁё]))?")
	var pos := 0
	for number in pattern.search_all(value):
		result += value.substr(pos,number.get_start()-pos) + colored(number.get_string(),tint)
		pos = number.get_end()
	return result + value.substr(pos)
