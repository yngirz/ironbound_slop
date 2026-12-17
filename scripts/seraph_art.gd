extends RefCounted

const ACTION := preload("res://assets/seraph_actions.png")
const WINGS := preload("res://assets/seraph_wings.png")
const FX := preload("res://assets/seraph_fx.png")

static func region(tex: Texture2D, index: int) -> Rect2:
	var grid := 6 if tex == ACTION else 4
	var cell := tex.get_size()/grid
	var rect := Rect2(Vector2(index%grid,floori(float(index)/grid))*cell,cell)
	if tex == ACTION and index == 23: rect.position.y -= 6
	if tex == ACTION and index >= 30:
		rect.position.y -= 16
		rect.size.y += 16
	return rect

static func stamp(c: CanvasItem, index: int, p: Vector2, width: float, alpha := 1.0, angle := 0.0, ratio := 1.0):
	var dims := Vector2(width,width*ratio)
	c.draw_set_transform(p,angle)
	c.draw_texture_rect_region(FX,Rect2(-dims*.5,dims),region(FX,index),Color(1,1,1,clampf(alpha,0,1)))
	c.draw_set_transform(Vector2.ZERO)

static func pose(c: CanvasItem, sheet: Texture2D, frame: float, center: Vector2, width: float, tint: Color):
	var dims := Vector2(width,width*sheet.get_height()/sheet.get_width())
	# One opaque cel per pose. Stacking two half-alpha cels leaks 25% of the background.
	var cell := roundi(frame)
	var offset := Vector2.ZERO
	if sheet == WINGS:
		if cell >= 8: offset = Vector2(-.127,.023)*dims
		else: offset = Vector2(-.041,0)*dims
	elif cell < 18:
		offset.x = -.062*width
	c.draw_texture_rect_region(sheet,Rect2(center-dims*.5+offset,dims),region(sheet,cell),tint)

static func ground(c, x: float, walking: bool, down: bool, tint: Color):
	var t: float = c.visual_time
	var p := Vector2(x,69)
	var state = c.game.seraph
	if state.skill == 2: return
	var act: Dictionary = c.game.new_action.get(22,{})
	if down:
		pose(c,ACTION,20,Vector2(x,79),60,tint)
	elif not act.is_empty():
		var progress := clampf(1.0-act.time/act.duration,0,1)
		pose(c,ACTION,12+5*sin(progress*PI),p,71,tint)
		var aim := Vector2(act.x,77)
		var bolt := (p+Vector2(17,-6)).lerp(aim,smoothstep(.22,.78,progress))
		c.draw_texture_rect_region(FX,Rect2(bolt-Vector2(16,16),Vector2(32,32)),region(FX,8),Color(1,1,1,sin(progress*PI)))
	elif walking:
		var cycle := fposmod(t*11,8)
		var step := 8+floorf(cycle)
		# Separate the feather silhouette from bright terrain and overlapping allies.
		pose(c,WINGS,step,p+Vector2(-1,1),108,Color(.11,.025,.08,tint.a*.9))
		pose(c,WINGS,step,p,108,tint)
	else:
		pose(c,ACTION,2.4+2.4*sin(t*2.35),p,71,tint)
	for i in state.eyes:
		var dot := p+Vector2.from_angle(PI*1.1+i*.36)*32
		c.draw_texture_rect_region(FX,Rect2(dot-Vector2(5,5),Vector2(10,10)),region(FX,4))

# Sample the feather fan only. The casting frames supply the body and spear.
static func wing_pair(c: CanvasItem, frame: float, center: Vector2, width: float, opacity: float):
	var dims := Vector2(width,width*WINGS.get_height()/WINGS.get_width())
	var mask := PackedVector2Array([Vector2(0,0),Vector2(.476,0),Vector2(.476,.24),
		Vector2(.438,.32),Vector2(.34,.405),Vector2(.277,.55),Vector2(.27,.96),Vector2(0,.96)])
	var cell := region(WINGS,roundi(frame))
	var uv := PackedVector2Array()
	for coord in mask:
		uv.append((cell.position+cell.size*coord)/WINGS.get_size())
	for side in [-1,1]:
		var points := PackedVector2Array()
		for coord in mask:
			points.append(center+Vector2((.505-coord.x)*side,coord.y-.5)*dims)
		c.draw_colored_polygon(points,Color(1,1,1,opacity),uv,WINGS)
