extends Control

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")
const VFX = preload("res://scripts/combat_vfx.gd")
const STARS = preload("res://assets/legacy_starfield.png")
const NEBULA = preload("res://shaders/legacy_nebula.gdshader")
const BRANCH_NAMES := ["Золото","Опыт","Добыча","Сумка","Отряд","Скорость"]
const TIERS := ["I","II","III","IV","Галоп","Вихрь","Буря"]
const BRANCH_ANGLES := [-150.0,-90.0,-30.0,30.0,90.0,150.0]
const BADGE_SIZE := 60.0
const BADGE_CENTER := Vector2(39,30)
const MIN_ZOOM := .70
const DRAG_DISTANCE := 5.0
const NODE_SPACING := 1.76
var pages: Control
var camera := Vector2.ZERO
var zoom := .74
var clock := 0.0
var ink: Node2D
var highlights: Node2D
var core_art: Texture2D
var nodes: Array[Dictionary] = []
var contour: PackedVector2Array
var drag_button := MOUSE_BUTTON_NONE
var drag_origin := Vector2.ZERO
var drag_camera := Vector2.ZERO
var drag_moved := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	zoom = clampf(zoom,MIN_ZOOM,1.65)
	var sky := UI.picture(self,STARS,Rect2(Vector2.ZERO,size),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.shade(self,Rect2(Vector2.ZERO,size),NEBULA)
	ink = Node2D.new()
	add_child(ink)
	ink.draw.connect(draw_tree)
	highlights = Node2D.new()
	highlights.z_index = 1
	add_child(highlights)
	highlights.draw.connect(draw_highlights)
	core_art = pages.legacy_jewel(7)
	contour = PackedVector2Array(pages.LEGACY_PENTAGON)
	for branch in range(BRANCH_NAMES.size()):
		var key: String = C.LEGACY.keys()[branch]
		var tint := Color(C.LEGACY[key][7])
		var direction := Vector2.from_angle(deg_to_rad(BRANCH_ANGLES[branch]))
		var first := nodes.size()
		for index in range(11 if key == "slots" else (7 if key == "travel" else 5)):
			var segment := maxi(0,index-4) if key == "slots" else 0
			var tier := 0 if segment > 0 else index
			var start_rank := 0 if segment == 0 else 1+segment*3
			var title: String = BRANCH_NAMES[branch] if tier == 0 else (C.SPECIAL[key][0] if tier == 4 else TIERS[tier])
			if segment > 0:
				title = "Набор %d" % (segment+1)
			var rank: int = pages.game.legacy_rank(key,tier)
			var limit := C.legacy_limit(key,tier)
			var parent := C.legacy_parent(tier)
			var locked: bool = tier > 0 and pages.game.legacy_rank(key,parent) < C.legacy_required(key,tier)
			if key == "slots" and tier == 0:
				locked = rank < start_rank
				limit = mini(limit,start_rank+(4 if segment == 0 else 3))-start_rank
				rank = clampi(rank-start_rank,0,limit)
			var button := UI.button(self,"",Rect2(Vector2.ZERO,Vector2(78,96)),func():
				if not drag_moved:
					pages.confirm_legacy(key,tier,segment))
			button.name = "Legacy%s%d" % [key,index]
			button.mouse_filter = Control.MOUSE_FILTER_PASS
			button.set_meta("own_hover_fx",true)
			button.accessibility_name = "%s %s" % [BRANCH_NAMES[branch],title]
			button.tooltip_text = "%s · %s · %d/%d" % [BRANCH_NAMES[branch],title,rank,limit]
			for state in ["normal","hover","pressed","focus","disabled"]:
				button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			var art := UI.picture(button,pages.legacy_icon(key),Rect2(9,0,BADGE_SIZE,BADGE_SIZE))
			if locked:
				art.modulate = Color("#a18691")
			UI.strong(UI.label(button,title,Rect2(-7,58,92,20),17,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
			UI.strong(UI.label(button,"%d/%d" % [rank,limit],Rect2(0,77,78,18),15,Color("#e1c4b1") if locked else tint.lightened(.50),HORIZONTAL_ALIGNMENT_CENTER))
			var radial: float = [86,166,245,325,248,323,405][tier]
			var lateral: float = [0,0,-43,-63,49,81,62][tier]
			var predecessor := -1 if tier == 0 else first+parent
			if key == "slots":
				if tier == 0 and segment > 0:
					predecessor = first if segment == 1 else nodes.size()-1
					radial = 90+segment*70
					lateral = 37+segment*9
				elif tier > 0:
					lateral -= 73
			var at := (direction*radial+direction.orthogonal()*lateral)*Vector2(1.20,.95)*NODE_SPACING
			nodes.append({"at":at,"parent":predecessor,"button":button,"tint":tint,"locked":locked,"rank":rank,"limit":limit})
	layout_camera()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or get_window().mode == Window.MODE_MINIMIZED:
		return
	clock += delta
	ink.queue_redraw()
	highlights.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_instance_valid(pages.legacy_popup) or is_instance_valid(pages.detail_popup):
		drag_button = MOUSE_BUTTON_NONE
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
		if not event.pressed:
			if drag_button == event.button_index:
				drag_button = MOUSE_BUTTON_NONE
				set_deferred("drag_moved",false)
			return
		var point := get_global_transform_with_canvas().affine_inverse()*Vector2(event.position)
		if Rect2(Vector2.ZERO,size).has_point(point):
			drag_button = event.button_index
			drag_origin = point
			drag_camera = camera
			drag_moved = false
	elif event is InputEventMouseMotion and drag_button != MOUSE_BUTTON_NONE:
		if event.button_mask & (1 << (drag_button-1)) == 0:
			drag_button = MOUSE_BUTTON_NONE
			drag_moved = false
			return
		var point := get_global_transform_with_canvas().affine_inverse()*Vector2(event.position)
		var offset := point-drag_origin
		if drag_moved or offset.length() >= DRAG_DISTANCE:
			drag_moved = true
			camera = drag_camera+offset
			layout_camera()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var origin := size*.5
		var map_point: Vector2 = (event.position-origin-camera)/zoom
		zoom = clampf(zoom*(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.15),MIN_ZOOM,1.65)
		camera = event.position-origin-map_point*zoom
		layout_camera()
		accept_event()


func layout_camera() -> void:
	camera = camera.clamp(-Vector2(530,530)*zoom*NODE_SPACING,Vector2(530,530)*zoom*NODE_SPACING)
	pages.legacy_camera = camera
	pages.legacy_zoom = zoom
	for node in nodes:
		var button: Button = node.button
		button.scale = Vector2.ONE*zoom
		button.position = screen(node.at)-BADGE_CENTER*zoom
	ink.queue_redraw()
	highlights.queue_redraw()


func screen(point: Vector2) -> Vector2:
	return size*.5+camera+point*zoom


func badge_outline(center: Vector2, width: float, padding: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for point in contour:
		polygon.append(center+(point/128.0-Vector2(.5,.5))*(width+2.0*padding))
	return polygon


func draw_tree() -> void:
	var core := screen(Vector2.ZERO)
	for i in range(nodes.size()):
		var node := nodes[i]
		var destination := screen(node.at)
		var origin := core if node.parent == -1 else screen(nodes[node.parent].at)
		var direction := origin.direction_to(destination)
		var start := origin+direction*24.0*zoom
		var finish := destination-direction*24.0*zoom
		var tint: Color = node.tint
		var strength := .30 if node.locked else .84
		VFX.streak(ink,start,finish,tint,strength,2.4*zoom)
		var phase := fposmod(clock*.35+i*.163,1)
		if not node.locked:
			var star := start.lerp(finish,phase)
			ink.draw_circle(star,4*zoom,Color(tint,.21),true,-1.0,true)
			ink.draw_circle(star,1.5*zoom,Color(tint.lightened(.65),.9),true,-1.0,true)
	ink.draw_texture_rect(core_art,Rect2(core-Vector2(26,26)*zoom,Vector2(52,52)*zoom),false)
	for i in range(24):
		var travel := fposmod(clock*(.055+i%4*.011)+i*.173,1.0)
		var center := Vector2(fposmod(i*.618,1.0)*size.x+sin(clock+i)*8,size.y*(1-travel))
		var alpha := sin(travel*PI)*.37
		ink.draw_circle(center,1.1,Color("#ff8e69",alpha),true,-1.0,true)


func draw_highlights() -> void:
	draw_badge_highlight(screen(Vector2.ZERO),52*zoom,Color("#fb633f"),.87,false)
	for node in nodes:
		var hover: bool = not drag_moved and node.button.is_hovered()
		if not Rect2(Vector2(-90,-90),size+Vector2(180,180)).has_point(screen(node.at)):
			continue
		var strength := .30 if node.locked else (.92 if node.rank >= node.limit else .70)
		draw_badge_highlight(screen(node.at),BADGE_SIZE*zoom,node.tint,strength if not hover else 1.0,hover)


func draw_badge_highlight(center: Vector2, width: float, tint: Color, strength: float, hover: bool) -> void:
	var pulse := .92+.08*sin(clock*3.1+center.x*.037+center.y*.029)
	if hover:
		highlights.draw_colored_polygon(badge_outline(center,width,0),Color(tint,.13+.07*pulse))
	var outline := badge_outline(center,width,2.1*zoom)
	outline.append(outline[0])
	VFX.ribbon(highlights,outline,tint,strength*pulse,(2.25 if hover else 1.45)*zoom)
	if hover or strength == .92:
		var progress := fposmod(clock*(2.7 if hover else .93)+center.x*.01,5.0)
		var edge := floori(progress)
		var point := outline[edge].lerp(outline[edge+1],progress-edge)
		highlights.draw_circle(point,4*zoom,Color(tint,.28),true,-1.0,true)
		highlights.draw_circle(point,1.35*zoom,Color(tint.lightened(.62)),true,-1.0,true)
