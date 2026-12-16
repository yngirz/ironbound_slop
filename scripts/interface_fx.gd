extends Node2D

const CombatVFX = preload("res://scripts/combat_vfx.gd")
const Catalog = preload("res://scripts/catalog.gd")
const GOLD := Color("#e7bb72")
var frame: Control
var hovered: Control
var hover_age := 0.0
var clock := 0.0
var bursts: Array[Dictionary] = []
var orders: Array[Dictionary] = []
var suspended := false
var talent_lights: Array[WeakRef] = []


func _ready() -> void:
	z_as_relative = false
	z_index = 102
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _input(event: InputEvent) -> void:
	if suspended or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var control := active_control()
	var is_action: bool = (control is BaseButton and not control.disabled) or control is Slider
	burst(event.position,accent(control) if is_instance_valid(control) else GOLD,8 if is_action else 5,.36)


func active_control() -> Control:
	var node := get_viewport().gui_get_hovered_control()
	while is_instance_valid(node):
		if node is BaseButton or node is Range or node.has_meta("interface_fx"):
			return node
		node = node.get_parent_control()
	return null


func accent(control: Control) -> Color:
	if control.has_meta("interface_fx"):
		return control.get_meta("interface_fx")
	if control is CheckBox or control is CheckButton:
		return Color("#85dfae")
	if control is Range:
		return Color("#7bccff")
	return GOLD


func watch_talent(node: Control) -> void:
	talent_lights.append(weakref(node))

func _process(delta: float) -> void:
	if suspended:
		return
	clock += delta
	if talent_lights.size() > 0:
		talent_lights = talent_lights.filter(func(link): return is_instance_valid(link.get_ref()))
	var target := active_control()
	if hovered != target:
		hovered = target
		hover_age = 0.0
	else:
		hover_age += delta
	for event in bursts:
		event.age += delta
	while not bursts.is_empty() and bursts.front().age > 1.0:
		bursts.pop_front()
	for entry in orders:
		entry.age += delta
	while not orders.is_empty() and orders.front().age > 2.2:
		orders.pop_front()
	if is_instance_valid(frame) or is_instance_valid(hovered) or not bursts.is_empty() or not orders.is_empty() or get_meta("had_ink",false):
		queue_redraw()
		set_meta("had_ink",is_instance_valid(hovered) or not bursts.is_empty() or not orders.is_empty())


func set_suspended(value: bool) -> void:
	if value == suspended:
		return
	suspended = value
	if value:
		bursts.clear()
		orders.clear()
		hovered = null
		queue_redraw()


func burst(point: Vector2, tint: Color, count: int, duration: float, skill := -1, rect := Rect2()) -> void:
	if suspended:
		return
	if bursts.size() >= 26:
		bursts.pop_front()
	bursts.append({"point":point,"tint":tint,"count":count,"duration":duration,"age":0.0,"skill":skill,"rect":rect})


static func trade_delay(index: int, count: int) -> float:
	return index * minf(.043,1.05/maxi(1,count-1))

func trade(items: Array[Dictionary], coin: Texture2D, salvage: bool) -> void:
	if suspended or items.is_empty():
		return
	if orders.size() >= 4:
		orders.pop_front()
	orders.append({"items":items,"age":0.0,"coin":coin,"salvage":salvage})


func _draw() -> void:
	if suspended:
		return
	if is_instance_valid(frame) and frame.is_visible_in_tree():
		draw_frame_glint(frame.get_global_rect())
	if is_instance_valid(hovered) and hovered.is_visible_in_tree() and not hovered.has_meta("own_hover_fx"):
		draw_hover(clipped_rect(hovered),accent(hovered),hovered is BaseButton and hovered.disabled)
	for link in talent_lights:
		var talent := link.get_ref() as Control
		if is_instance_valid(talent) and talent.is_visible_in_tree() and visible_area(talent):
			draw_talent(talent.get_global_rect(),int(talent.get_meta("talent_fx")))
	for event in bursts:
		draw_burst(event)
	for entry in orders:
		draw_trade(entry)


func clipped_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var ancestor := control.get_parent_control()
	while ancestor != null:
		if ancestor.clip_contents or ancestor is ScrollContainer:
			rect = rect.intersection(ancestor.get_global_rect())
		ancestor = ancestor.get_parent_control()
	return rect

func visible_area(talent: Control) -> bool:
	var ancestor := talent.get_parent_control()
	while ancestor != null:
		if ancestor.clip_contents and not ancestor.get_global_rect().encloses(talent.get_global_rect()):
			return false
		ancestor = ancestor.get_parent_control()
	return true

func draw_talent(rect: Rect2, mastery: int) -> void:
	var tint := Color("#ffc85a") if mastery == 2 else Color("#81ff9b")
	var pulse := .64+.23*sin(clock*4.3+rect.position.x*.021)
	draw_rect(rect.grow(-1),Color(tint,pulse*.29),false,4,true)
	draw_rect(rect.grow(-2),Color(tint,pulse*.92),false,1.6,true)
	var corners := [rect.position+Vector2(4,4),rect.end-Vector2(4,4)]
	for i in range(corners.size()):
		var point: Vector2 = corners[i]
		var direction := 1.0 if i == 0 else -1.0
		draw_line(point,point+Vector2(11*direction,0),Color(tint,pulse),2,true)
		draw_line(point,point+Vector2(0,11*direction),Color(tint,pulse),2,true)
	if mastery == 2:
		var x := lerpf(rect.position.x+9,rect.end.x-9,fposmod(clock*.53+rect.position.x*.002,1))
		var point := Vector2(x,rect.position.y+2)
		draw_circle(point,5,Color(tint,pulse*.25),true,-1.0,true)
		draw_line(point-Vector2(5,0),point+Vector2(5,0),Color("#fff0b0",pulse),1.25,true)
	else:
		var point := rect.position+Vector2(14,14)
		draw_circle(point,5,Color(tint,pulse*.30),true,-1.0,true)
		draw_circle(point,2.1,Color(tint,pulse),true,-1.0,true)

func draw_frame_glint(rect: Rect2) -> void:
	var inset := rect.grow(-3.0)
	var corners := [inset.position,Vector2(inset.end.x,inset.position.y),
		inset.end,Vector2(inset.position.x,inset.end.y)]
	for edge in range(4):
		var start: Vector2 = corners[edge]
		var finish: Vector2 = corners[(edge+1)%4]
		var axis := start.direction_to(finish)
		var normal := axis.orthogonal()
		# Two independent reflections per side, with a new position at each low point.
		for band in range(2):
			var seed := edge*19.0+band*7.0
			var wave := clock/(1.77+edge*.29+band*.49)+fposmod(seed*.173,1.0)
			var cycle := floorf(wave)
			var phase := fposmod(wave,1.0)
			var offset := gold_noise(seed+cycle*13.7)
			var length_px := 14.0+28.0*gold_noise(seed+cycle*7.3+4.0)
			var strength := pow(sin(phase*PI),2.6)*(.25+.35*offset)
			var position := start.lerp(finish,.08+.84*offset)+axis*(phase-.5)*8.0
			for i in range(-5,6):
				var t := i/5.0
				var fade := pow(maxf(0,1.0-absf(t)),1.6)*strength
				var point := position+axis*(t*length_px)
				var tint := Color("#b26529").lerp(Color("#ffe0a0"),1.0-absf(t))
				draw_line(point-axis*2.7+normal,point+axis*2.7+normal,Color(tint,fade*.65),2.1,true)
				draw_line(point-axis*2.2,point+axis*2.2,Color("#fff0bf",fade*.74),.85,true)
		var flicker := clock/(1.15+edge*.31)+edge*.37
		var cycle := floorf(flicker)
		var phase := fposmod(flicker,1.0)
		var locus := gold_noise(cycle*23.9+edge*15.3)
		var point := start.lerp(finish, .035+.93*locus)
		var alpha := pow(sin(phase*PI),8.0)
		if alpha > .025:
			var size_px := (4.0+4.0*locus)*sqrt(alpha)
			draw_circle(point,5.0,Color("#f9a442",alpha*.24),true,-1.0,true)
			draw_line(point-axis*size_px,point+axis*size_px,Color("#fff3c9",alpha),1.25,true)
			draw_line(point-normal*size_px*.56,point+normal*size_px*.56,Color("#ffe290",alpha*.83),1.05,true)
			for i in range(2):
				var mote := point+axis*(i*2-1)*(3.0+6.0*phase)+normal*(2.0+5.0*phase)
				draw_circle(mote,.7,Color("#ffce78",alpha*.65),true,-1.0,true)


func gold_noise(seed: float) -> float:
	return fposmod(sin(seed*12.9898+7.13)*43758.5453,1.0)


func draw_hover(rect: Rect2, tint: Color, disabled: bool) -> void:
	if rect.size.x < 6 or rect.size.y < 5:
		return
	rect = rect.grow(-2.0)
	var power := smoothstep(0,.15,hover_age)*(.35 if disabled else .72)
	var sweep := fposmod(hover_age*.66,1.2)-.10
	var center := rect.position.x+rect.size.x*sweep
	for i in range(11):
		var px := center+(i-5)*2.1
		var strength := power*(1-absf(i-5)/6.0)
		var a := Vector2(clampf(px,rect.position.x,rect.end.x),rect.position.y)
		var b := Vector2(clampf(px+rect.size.y*.32,rect.position.x,rect.end.x),rect.end.y)
		if a.x != b.x or px == a.x:
			draw_line(a,b,Color(tint,strength*.16),2,true)
	draw_rect(rect,Color(tint,power*.40),false,1,true)


func draw_burst(event: Dictionary) -> void:
	var t := float(event.age)/float(event.duration)
	if t >= 1:
		return
	var center: Vector2 = event.point
	var tint: Color = event.tint
	var alpha := pow(1-t,1.3)
	for i in range(event.count):
		var ray := Vector2.from_angle(i*2.399963)
		var radius := 5.0+sqrt(t)*(10+i%4*4)
		var point := center+ray*radius+Vector2(0,8*t*t)
		draw_line(point-ray*(3-2*t),point,Color(tint,alpha),1.25,true)
		draw_circle(point,1.15,Color(tint.lerp(Color.WHITE,.55),alpha),true,-1.0,true)
	if event.skill >= 0:
		var skill: int = event.skill
		var rect: Rect2 = event.rect
		draw_rect(rect.grow(1+5*t),Color(tint,alpha*.69),false,1.45,true)
		draw_rect(rect,Color(tint,alpha*.25))
		if skill == 35:
			CombatVFX.impact(self,Catalog.SAMURAI,center,t*.29,true,true)
		elif skill == 13:
			CombatVFX.charm(self,center,t,alpha,.82)
		elif skill in CombatVFX.SUPPORT_SKILLS or skill == 32:
			CombatVFX.ward(self,skill/3,center,t*.77,.80)
		elif skill in [30,31]:
			CombatVFX.streak(self,center-Vector2(23,0),center+Vector2(23,0),tint,alpha,3.8)
		else:
			CombatVFX.impact(self,skill/3,center,t*.53,true,false)


func draw_trade(order: Dictionary) -> void:
	for i in range(order.items.size()):
		var item: Dictionary = order.items[i]
		var time := float(order.age)-trade_delay(i,order.items.size())
		if time < 0 or time >= .68:
			continue
		var t := time/.68
		var center: Vector2 = item.center
		var tint: Color = item.tint
		if time < .11 and is_instance_valid(item.get("cell")):
			draw_circle(center,23,Color(tint,sin(time/.11*PI*.5)*.24),true,-1.0,true)
			continue
		if order.salvage:
			var size_px: Vector2 = item.art.get_size()/4
			for j in range(16):
				var tile := Vector2(j%4,j/4)
				var offset := (tile-Vector2(1.5,1.5))*11
				var scatter := (offset+Vector2.from_angle(j*2.399963)*9)*2.3*t
				var point := center+offset+scatter+Vector2(0,25*t*t)
				draw_texture_rect_region(item.art,Rect2(point-Vector2(5.5,5.5),Vector2(11,11)),
					Rect2(tile*size_px,size_px),Color(tint.lerp(Color.WHITE,.70),pow(1-t,1.05)))
		else:
			var fade := pow(1-t,1.1)
			draw_circle(center,14+11*t,Color(GOLD,fade*.20),true,-1.0,true)
			var coin: Texture2D = order.coin
			var dims := Vector2(8+17*absf(cos(t*TAU)),25)
			draw_texture_rect(coin,Rect2(center+Vector2(0,-38*t)-dims*.5,dims),false,Color(1,1,1,fade))
		CombatVFX.sparks(self,center,t,tint,true,i*.83)
