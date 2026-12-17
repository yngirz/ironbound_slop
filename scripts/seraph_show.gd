extends Node

const Art = preload("res://scripts/seraph_art.gd")
var view
var native_handle := 0
var pane: Window
var ink: Node2D
var clock := 0.0
var last := -1
var field := Rect2()
var bounds := Rect2()
var unit := 1.0
var eyes := PackedVector2Array()
var rng := RandomNumberGenerator.new()

func battle_rect() -> Rect2:
	# Strip combat is composited through a TextureRect in a separate viewport.
	var xf: Transform2D = view.get_global_transform_with_canvas()
	if view.taskbar_mode:
		var strip = view.get_viewport().get_parent()
		xf = strip.get_global_transform_with_canvas()*xf
	var host := get_window()
	xf = host.get_final_transform()*xf
	return Rect2(Vector2(host.position)+xf.origin,view.size*xf.get_scale())

func scatter():
	eyes.clear()
	for i in 10:
		var best := Vector2.ZERO
		var distance := -1.0
		for trial in 24:
			var candidate := Vector2(rng.randf_range(.045,.955),rng.randf_range(.1,.9))
			var nearest := 1.0
			for other in eyes:
				nearest = minf(nearest,((candidate-other)*Vector2(1,.46)).length())
			if nearest > distance:
				distance = nearest
				best = candidate
		eyes.append(best)

func _ready():
	view = get_parent()

func _process(delta: float):
	if not view.game: return
	var spell = view.game.seraph
	var active: int = spell.skill
	var host := get_window()
	if not view.is_visible_in_tree() or not host.visible or host.mode == Window.MODE_MINIMIZED:
		active = -1
	if active < 0:
		if pane and pane.visible: pane.hide()
		native_handle = 0
		last = -1
		return
	if not pane:
		pane = Window.new()
		pane.visible = false
		pane.force_native = true
		pane.borderless = true
		pane.transparent = true
		pane.transparent_bg = true
		pane.unfocusable = true
		pane.transient = true
		pane.unresizable = true
		pane.mouse_passthrough = true
		add_child(pane)
		ink = Node2D.new()
		pane.add_child(ink)
		ink.draw.connect(render)
	if active != last:
		clock = spell.age
		last = active
		scatter()
	if not view.game.s.paused:
		clock = clampf(clock+delta,spell.age,spell.age+.1)
	var work := DisplayServer.screen_get_usable_rect(host.current_screen)
	var rect := battle_rect()
	unit = rect.size.x/616.0
	var area := Rect2i(rect.grow_individual(160*unit,310*unit,160*unit,90*unit)).intersection(work)
	if area.size.x <= 0 or area.size.y <= 0:
		pane.hide()
		native_handle = 0
		return
	if pane.size != area.size: pane.size = area.size
	if pane.position != area.position: pane.position = area.position
	field = Rect2(rect.position-Vector2(area.position),rect.size)
	bounds = Rect2(Vector2.ZERO,Vector2(area.size))
	if not pane.visible:
		pane.show()
		pane.position = area.position
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,pane.get_window_id())
	if handle != native_handle:
		native_handle = handle
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH,true,pane.get_window_id())
		var app = view.find_parent("Ironbound")
		if app and app.tray:
			app.tray.send_input_mode(str(handle))
	ink.queue_redraw()

func target(i: int) -> Vector2:
	var foes: Array = view.game.s.enemies
	var x: float = view.game.seraph.target_x
	if not foes.is_empty(): x = view.enemy_x(foes[i%foes.size()])
	return field.position + field.size*Vector2(clampf(x/320.0,.05,.97),.69)

func beam(a: Vector2,b: Vector2,strength: float,seed: int):
	var normal := a.direction_to(b).orthogonal()
	for n in 4:
		var points := PackedVector2Array()
		for j in 21:
			var u := j/20.0
			points.append(a.lerp(b,u)+normal*unit*sin(u*PI)*sin(u*19+clock*17+n+seed)*(n*3))
		ink.draw_polyline(points,Color(1,.025,.095,strength*(.75 if n==0 else .44)),unit*(4 if n==0 else 1),true)
	ink.draw_line(a,b,Color(1,.93,.91,strength),unit*1.6,true)
	Art.stamp(ink,8,b,61*unit,strength,clock*2)

func gaze(t: float, ultimate: bool):
	var above := minf(field.position.y-24*unit,(16 if view.taskbar_mode else 155)*unit)
	for i in eyes.size():
		var p := field.position+eyes[i]*Vector2(field.size.x,field.size.y*.91+above)-Vector2(0,above)
		p.y += sin(t*2.7+i)*3*unit
		var aim := target(i)
		var fire := (.95+i*.125 if ultimate else .83+i*.30)
		var a := smoothstep(.025*i,.025*i+.28,t)*(1-smoothstep(fire+.14,fire+.45,t))
		if a <= 0: continue
		var size := unit*(44+4*sin(5*t+i))
		Art.stamp(ink,i%4,p,size,a)
		var pupil := p+p.direction_to(aim)*size*.092*smoothstep(fire-.5,fire-.06,t)
		ink.draw_circle(pupil,size*.082,Color(.15,0,.01,a))
		ink.draw_circle(pupil,size*.053,Color(1,.015,.04,a))
		ink.draw_circle(pupil,size*.027,Color(1,.98,.89,a))
		var heat := smoothstep(fire-.05,fire+.02,t)*(1-smoothstep(fire+.09,fire+.29,t))
		if heat>0: beam(pupil,aim,heat,i)

func shock(origin: Vector2, age: float):
	if age < 0: return
	var fade := 1.0-smoothstep(.62,1.16,age)
	var rise := 1.0-exp(-age*26)
	var flare := exp(-age*6)
	Art.stamp(ink,8,origin,unit*(94+122*rise),flare)
	# A pair of travelling crests kick up individual feathers as they pass.
	for side in [-1,1]:
		var limit := origin.x-field.position.x if side < 0 else field.end.x-origin.x
		# Give even the shorter crest time to rise when the impact is near an edge.
		limit += minf(54*unit,(origin.x if side < 0 else bounds.size.x-origin.x)-limit)
		var travel := .37+.39*limit/field.size.x
		var speed := limit/travel
		var distance := minf(limit,age*speed)
		var strength := fade*(1-smoothstep(travel,travel+.22,age))
		var front := origin+Vector2(side*distance,0)
		for layer in 3:
			var band := PackedVector2Array()
			for k in 21:
				var u := k/20.0
				var h: float = (82-layer*24)*rise*pow(1-u,1.65)*(1+sin(u*9+age*19)*.18)
				band.append(front-Vector2(side*(minf(distance,unit*158)*u+unit*h*.27),unit*h))
			band.append(front+Vector2(0,unit*2))
			if distance > 1 and strength > .01:
				ink.draw_colored_polygon(band,[Color(1,.02,.1,.58*strength),Color(1,.21,.16,.84*strength),Color(1,.95,.87,strength)][layer])
		Art.stamp(ink,8,front-Vector2(0,14)*unit,unit*104,strength)
		for j in 5:
			var lift := (j+1)*rise
			var feather := front-Vector2(side*(lift*6+sin(j+age*14)*4),lift*13)*unit
			Art.stamp(ink,13,feather,unit*(42-j*3),strength,(.33 if side > 0 else -1.90))
		if distance > 1:
			ink.draw_line(origin,front,Color(1,.11,.08,.54*strength),8*unit,true)
			ink.draw_line(origin,front,Color(1,.95,.85,strength),3*unit,true)
		for i in 16:
			var d := (i+.35)*unit*24
			var a := age-d/maxf(speed,1)
			if d > limit or a < 0 or a > .52: continue
			var q := origin+Vector2(side*(d/unit+54*a),a*(320*a-175-i%4*29))*unit
			Art.stamp(ink,13,q,(12+i%4*4)*unit,fade*(1-smoothstep(.2,.52,a)),side*(a*6+i))
	for i in 20:
		var v := Vector2.from_angle(PI*(1.07+.86*i/19.0))
		var star := origin+v*(36+i%5*20)*rise*unit
		Art.stamp(ink,8,star,unit*(11+i%4*5),flare)

func gather(p: Vector2,t: float):
	var strength := smoothstep(.54,1.66,t)*(1-smoothstep(3.43,3.68,t))
	for i in 26:
		var u := fposmod(t*(.66+.055*(i%5))+i*.618,1)
		var a := i*2.4+u*2.6
		var radius := (1-u*u)*unit*(77+16*(i%4))
		var q := p+Vector2.from_angle(a)*radius*Vector2(1,.72)
		Art.stamp(ink,13 if i%3==0 else 8,q,(10+i%6*2)*unit,strength*sin(u*PI),a+.7)
	Art.stamp(ink,8,p,unit*(24+65*smoothstep(1.7,3.5,t)),strength)

func render():
	if not view.game or last < 0: return
	var t := clock
	if last == 0:
		gaze(t,false)
		return
	if last == 1:
		# Feather seals fold inward before the echoed damage lands.
		var alpha := smoothstep(0,.52,t)*(1-smoothstep(3.7,4,t))
		for j in mini(3,view.game.s.enemies.size()):
			var center := target(j)
			var collapse := smoothstep(3.08,3.74,t)
			for k in 9:
				var angle := TAU*k/9+t*.87+collapse*1.9
				var radius := (52+7*sin(3*t+k))*unit*(1-collapse)
				var feather := center+Vector2.from_angle(angle)*radius
				Art.stamp(ink,13,feather,unit*28,alpha,angle+.35)
			Art.stamp(ink,8,center,unit*(38+124*collapse),alpha,.7*t)
		return
	var alpha := smoothstep(0,.36,t)*(1-smoothstep(4.55,5,t))
	var start := field.position+field.size*Vector2((view.hero_x(22)+view.hero_recoil(22))/320.0,69.0/120)
	var end := Vector2(target(0).x,field.position.y+field.size.y*99.0/120)
	var facing := 1 if end.x >= field.get_center().x else -1
	var flight := Vector2(clampf(start.x-facing*62*unit,97*unit,bounds.size.x-97*unit),maxf(106*unit,field.position.y-116*unit))
	var push := clampf((t-.3)/.54,0,1)
	var fall := clampf((t-4.33)/.39,0,1)
	var arc: float = (1-pow(1-push,3))*(1-fall*fall)
	var crouch := smoothstep(0,.28,t)*(1-smoothstep(.3,.4,t))+smoothstep(4.63,4.73,t)*(1-smoothstep(4.73,5,t))
	var beat := (t-.84)*5.5
	var recoil := smoothstep(3.55,3.67,t)*(1-smoothstep(3.67,4.15,t))
	var drift := Vector2(5*sin(beat*.52)-facing*12*recoil,-8*cos(beat)-recoil*8)
	var p := start.lerp(flight,arc)+(drift*arc+Vector2(0,10*crouch))*unit
	var body := field.size.x/320.0*71*(1+.2*arc)
	var wings := smoothstep(.44,.77,t)*(1-smoothstep(4.33,4.66,t))
	var throwing := smoothstep(2.58,2.88,t)*(1-smoothstep(3.71,3.8,t))
	Art.stamp(ink,12,p,body*1.21,alpha*.5,t*.21)
	if wings < .5:
		Art.pose(ink,Art.ACTION,18+maxf(crouch*2,5*arc),p,body,Color.WHITE)
	elif throwing < .5:
		Art.pose(ink,Art.WINGS,3.65+2.35*sin(beat),p,body*1.62,Color.WHITE)
	else:
		Art.wing_pair(ink,3.65+2.35*sin(beat),p+Vector2(0,9*unit),body*1.62,1.0)
		ink.draw_set_transform(p,0,Vector2(facing,1))
		var pose := 30+1.6*smoothstep(2.75,3.48,t)+3.4*smoothstep(3.48,3.7,t)
		Art.pose(ink,Art.ACTION,pose,Vector2.ZERO,body,Color.WHITE)
		ink.draw_set_transform(Vector2.ZERO)
	gaze(t,true)
	gather(p+Vector2(facing*40,-24)*unit,t)
	if t >= 3.54:
		var launch := flight+Vector2(facing*42,-5)*unit
		var cast := clampf((t-3.54)/.14,0,1)
		var dir := (end-launch).normalized()
		var angle := dir.angle()-PI*.5
		var length := minf(196*unit,launch.distance_to(end)*.83)
		var tip := (launch+dir*length*.38).lerp(end,cast)
		var opacity := 1-smoothstep(3.84,4.22,t)
		Art.stamp(ink,14,tip-dir*length*.47,length*.49,opacity,angle,2.04)
		Art.stamp(ink,8,tip,unit*76,opacity,3*t)
		shock(end,t-3.68)
