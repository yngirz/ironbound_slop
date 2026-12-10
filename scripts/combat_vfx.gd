extends RefCounted

const C = preload("res://scripts/catalog.gd")
const PALETTES := [
	Color("#f2ad3e"), Color("#ffe39a"), Color("#ff8c35"), Color("#b874ff"),
	Color("#ff4f9e"), Color("#50dfef"), Color("#b3a5ff"), Color("#56c4ff"),
	Color("#a7e85a"), Color("#e3112a"), Color("#ff9a43"), Color("#6aafff"),
]
const WARM := Color("#fff1cc")
const COOL := Color("#ebf7ff")
const SUPPORT_SKILLS := [2, 3, 4, 9, 16, 18, 19, 21, 23, 29]


static func ink(hero: int) -> Color:
	return PALETTES[hero] if hero >= 0 and hero < PALETTES.size() else WARM


static func ribbon(view: CanvasItem, points: PackedVector2Array, tint: Color, strength: float, width: float) -> void:
	if strength < .015:
		return
	view.draw_polyline(points, Color(tint, strength * .17), width * 2.5, true)
	view.draw_polyline(points, Color(tint, strength * .78), width, true)
	view.draw_polyline(points, Color(tint.lerp(COOL, .64), strength), maxf(.7, width * .30), true)


static func orbit(view: CanvasItem, center: Vector2, radius: Vector2, start: float, sweep: float, sides: int, tint: Color, alpha: float, width: float) -> void:
	var points := PackedVector2Array()
	for step in range(sides + 1):
		points.append(center + Vector2.from_angle(start + sweep * step / sides) * radius)
	ribbon(view, points, tint, alpha, width)


static func streak(view: CanvasItem, from: Vector2, to: Vector2, tint: Color, alpha: float, width: float) -> void:
	ribbon(view, PackedVector2Array([from, to]), tint, alpha, width)


static func sparks(view: CanvasItem, center: Vector2, t: float, tint: Color, strong: bool, seed_angle: float) -> void:
	var count := 8 if strong else 4
	var alpha := pow(1.0 - t, 1.2)
	for i in range(count):
		var direction := Vector2.from_angle(seed_angle + i * 2.399963)
		var distance := (9.0 + (i % 4) * 4.0) * (1.4 if strong else 1.0)
		var head := center + direction * (4.0 + distance * t) + Vector2(0, 5.0 * t * t)
		view.draw_line(head - direction * (1.5 + 2.8 * (1.0 - t)), head, Color(tint, alpha), 1.2, true)
		view.draw_circle(head, .85, Color(tint.lerp(WARM, .65), alpha))


static func impact(view: CanvasItem, hero: int, center: Vector2, age: float, strong: bool, bleed: bool) -> void:
	var t := age / (.54 if strong else .30)
	if t >= 1.0 or hero < 0 or hero == C.NOON:
		return
	var tint := ink(hero)
	var strength := minf(1.0, (1.0 - t) * 1.28) * (1.0 if strong else .52)
	var radius := (9.0 + 15.0 * sqrt(t)) * (1.0 if strong else .62)
	if bleed:
		for i in range(3):
			var offset := Vector2((i - 1) * 5, 14 * t - i * 3)
			streak(view, center + offset, center + offset + Vector2(0, 4), Color("#e04769"), strength, 1.4)
		return
	var ghost := Color(tint, strength * .13)
	view.draw_circle(center, radius * .55, ghost, true, -1.0, true)
	sparks(view, center, t, tint, strong, hero * .62)
	match hero:
		C.KNIGHT:
			orbit(view, center + Vector2(0, 12), Vector2(radius, radius * .28), PI, PI, 14, tint, strength, 2.1)
			streak(view, center + Vector2(-radius, -radius * .65), center + Vector2(radius * .6, 5), tint, strength, 2.3)
		C.PRIEST:
			orbit(view, center, Vector2(radius * .62, radius), -PI * .5, TAU, 12, tint, strength, 1.5)
			streak(view, center - Vector2(0, radius * 1.35), center + Vector2(0, 8), tint, strength, 2.5)
		C.GUNNER:
			orbit(view, center, Vector2(radius, radius * .86), t * 1.6, TAU, 10, tint, strength, 2.1)
			streak(view, center - Vector2(radius * 1.25, 1), center + Vector2(radius * .77, 0), tint, strength, 2.4)
		C.ASSASSIN:
			for side in [-1, 1]:
				streak(view, center + Vector2(-radius, side * radius * .58), center + Vector2(radius * .85, -side * radius * .6), tint, strength, 2.0)
		C.SUCCUBUS:
			orbit(view, center + Vector2(-6, 3), Vector2(radius, radius * .67), PI * 1.03, PI * 1.36, 16, tint, strength, 2.3)
			orbit(view, center + Vector2(7, -3), Vector2(radius * .68, radius * .46), -.72, PI * 1.18, 13, tint, strength * .68, 1.3)
		C.RUNEMAGE, C.KLIN:
			var sides := 4 if hero == C.RUNEMAGE else 6
			orbit(view, center, Vector2(radius, radius * .73), -PI * .5 + t * .6, TAU, sides, tint, strength, 2.0)
			orbit(view, center, Vector2(radius * .64, radius * .49), PI * .5 - t, TAU, sides, tint, strength * .65, 1.2)
		C.LINA:
			orbit(view, center, Vector2(radius, radius * .46), -.7 + t, TAU, 16, tint, strength, 1.6)
			orbit(view, center, Vector2(radius * .60, radius * .80), -1.8 - t, PI * 1.5, 14, tint, strength, 1.4)
		C.ARCHER:
			for side in [-1, 1]:
				streak(view, center + Vector2(-radius * 1.18, side * radius * .7), center + Vector2(radius * .8, side * 2), tint, strength, 1.5)
		C.SWORDSMAN:
			orbit(view, center + Vector2(-8, 2), Vector2(radius * 1.28, radius), -1.25, PI * 1.24, 18, tint, strength, 3.2)
		C.SAMURAI:
			streak(view, center + Vector2(-radius * 1.65, radius * .45), center + Vector2(radius * 1.50, -radius * .6), tint, strength, 2.5)
			streak(view, center + Vector2(-radius * 1.10, -radius * .4), center + Vector2(radius * 1.30, radius * .34), tint, strength * .74, 1.65)


static func ward(view: CanvasItem, hero: int, center: Vector2, age: float, strength := 1.0) -> void:
	var t := age / .78
	if t >= 1.0:
		return
	var tint := ink(hero)
	var alpha := pow(1.0 - t, .85) * strength
	var radius := 10.0 + 11.0 * sqrt(t)
	var sides := 6 if hero in [C.KLIN, C.RUNEMAGE] else 22
	orbit(view, center, Vector2(radius * .78, radius), -PI * .5 + t * .45, TAU, sides, tint, alpha, 2.2)
	orbit(view, center + Vector2(0, 16), Vector2(radius, radius * .25), 0, TAU, 16, tint, alpha * .65, 1.5)
	for i in range(5):
		var rune := center + Vector2((i - 2) * 6.5 + sin(i + t * 4) * 2, 14.0 - t * (25 + i % 3 * 7))
		streak(view, rune, rune + Vector2(0, -3), tint, alpha, 1.15)


static func cast(view: CanvasItem, hero: int, skill: int, origin: Vector2, target: Vector2, age: float) -> void:
	if hero == C.NOON or age >= .82:
		return
	var tint := ink(hero)
	var t := age / .82
	var alpha := pow(1.0 - t, 1.1)
	if skill in SUPPORT_SKILLS:
		ward(view, hero, target, age)
		if origin.distance_to(target) < 14:
			return
	if skill == 13:
		var heart := PackedVector2Array()
		var center := target - Vector2(0, 9.0 + 13.0 * t)
		for i in range(25):
			var angle := i * TAU / 24.0
			var x := 16.0 * pow(sin(angle), 3)
			var y := 13.0 * cos(angle) - 5.0 * cos(2 * angle) - 2.0 * cos(3 * angle) - cos(4 * angle)
			heart.append(center + Vector2(x, -y) * (.58 + .17 * t))
		ribbon(view, heart, tint, alpha, 2.0)
	elif skill in [15, 17, 20, 26]:
		var radius := 8.0 + 7.0 * t
		orbit(view, target, Vector2(radius, radius), -PI * .5 + t, TAU, 4 if skill != 26 else 8, tint, alpha, 2.1)
		sparks(view, target, t, tint, true, skill * .71)
	var distance := origin.distance_to(target)
	var crest := origin + Vector2(0, 10)
	orbit(view, crest, Vector2(8 + 14 * t, 3 + 3 * t), t, TAU, 18, tint, alpha * .8, 1.8)
	sparks(view, origin, t, tint, true, skill * .71)
	if distance < 15 or skill not in [3, 4, 5, 10, 12, 13, 15, 16, 17, 18, 19, 20, 33, 34]:
		return
	var curve := PackedVector2Array()
	for i in range(12):
		var u := i / 11.0
		var point := origin.lerp(target, u)
		point.y -= sin(u * PI) * (11.0 if skill != 34 else 4.0)
		point.y += sin(u * TAU * 2.0 + t * 9.0) * sin(u * PI) * 3.5
		curve.append(point)
	ribbon(view, curve, tint, alpha * .86, 2.3 if skill != 34 else 3.8)
	view.draw_circle(curve[mini(11, floori(t * 21))], 2.5, Color(tint.lerp(COOL, .75), alpha), true, -1.0, true)

static func bolt_core(view: CanvasItem, tip: Vector2, direction: Vector2, tint: Color, age: float, rune: bool) -> void:
	var width := 5.2 if rune else 4.0
	for i in range(3):
		view.draw_circle(tip, width + i*2.0, Color(tint,.16/(i+1)),true,-1.0,true)
	var normal := direction.orthogonal()
	var edge := PackedVector2Array([tip+direction*5,tip+normal*3,tip-direction*4,tip-normal*3,tip+direction*5])
	view.draw_colored_polygon(edge,Color(tint.lerp(COOL,.75),.88))
	ribbon(view,edge,tint,.95,1.3)
	if rune:
		orbit(view,tip,Vector2(7,4),age*21,TAU,4,tint,.75,1.1)
	else:
		streak(view,tip-normal*5,tip+normal*5,tint,.75,1.1)
	for i in range(3):
		var trail := tip-direction*(5+i*4)+normal*sin(age*34+i*2)*(2+i)
		view.draw_circle(trail,1.15,Color(tint.lerp(COOL,.45),.78-i*.18),true,-1.0,true)


static func charm(view: CanvasItem, center: Vector2, t: float, alpha: float, scale := 1.0) -> void:
	if alpha <= .015:
		return
	var tint := ink(C.SUCCUBUS)
	var heart := PackedVector2Array()
	for i in range(25):
		var angle := i*TAU/24
		var point := Vector2(16.0*pow(sin(angle),3),
			-13*cos(angle)+5*cos(2*angle)+2*cos(3*angle)+cos(4*angle))
		heart.append(center+point*(.57+.10*sin(t*PI))*scale)
	view.draw_circle(center,11*scale,Color(tint,alpha*.19),true,-1.0,true)
	view.draw_colored_polygon(heart,Color("#a10d52",alpha*.65))
	ribbon(view,heart,tint,alpha,1.65*scale)
	streak(view,center+Vector2(-5,-4)*scale,center+Vector2(-2,-6)*scale,Color("#ffd5ec"),alpha,1.1)
	if scale >= 1.0:
		sparks(view,center,t,tint,true,.67)


static func exoframe(view: CanvasItem, center: Vector2, clock: float, remaining: float) -> void:
	var fade := minf(1.0,remaining*3.4)
	var bright := (.79+.14*sin(clock*7))*fade
	var tint := ink(C.KLIN)
	var phase := clock*1.7
	for i in range(3):
		var angle := phase + i*TAU/3
		orbit(view,center+Vector2(0,20-i*18),Vector2(24+i*2,8+i*2),angle,PI*1.65,14,tint,bright*.83,2)
		var a := center+Vector2.from_angle(angle)*Vector2(26,27)
		var b := center+Vector2.from_angle(angle+.66)*Vector2(19,31)
		var c := center+Vector2.from_angle(angle+1.26)*Vector2(26,27)
		ribbon(view,PackedVector2Array([a,b,c]),tint,bright*.64,2.4)
		view.draw_circle(b,2.1,Color(COOL,bright),true,-1.0,true)
	var scan_y := center.y+lerpf(-24,22,fposmod(clock*1.65,1))
	orbit(view,Vector2(center.x,scan_y),Vector2(23,5),0,TAU,16,Color("#91f5ff"),bright*.52,1.4)


static func sword_sweep(view: CanvasItem, center: Vector2, age: float, kind: int) -> void:
	var tint := ink(C.SWORDSMAN)
	if age < .28:
		var tip := center+Vector2(-15,14)
		streak(view,tip,tip+Vector2(11,-12),tint,age*3.1,2.0)
		return
	var t := clampf((age-.28)/.72,0,1)
	var alpha := pow(1.0-t,.7)
	var scale := 1.23 if kind >= 0 else 1.0
	var radius := (22+17*sqrt(t))*scale
	var tilt := -1.60+t*.85
	orbit(view,center,Vector2(radius,radius*.65),tilt,1.5+t*1.7,22,tint,alpha,3.8)
	orbit(view,center+Vector2(4,3),Vector2(radius*.83,radius*.51),tilt+.23,1.45+t*1.45,18,Color("#ff293b"),alpha*.78,1.6)
	var impact_center := center+Vector2(radius*.57,6)
	sparks(view,impact_center,t,tint,true,kind*.52)

static func shield_dome(view: CanvasItem, center: Vector2, clock: float, ratio: float) -> void:
	var tint := Color("#39cfff")
	var alpha := .65+clampf(ratio,0,1)*.35
	for layer in range(7):
		var radius := 25.0+layer*1.35
		var ellipse := PackedVector2Array()
		for i in range(32):
			ellipse.append(center+Vector2.from_angle(i*TAU/32)*Vector2(radius,radius*1.13))
		view.draw_colored_polygon(ellipse,Color(tint,alpha*(.028-layer*.0026)))
	for i in range(10):
		var angle := clock*1.55 + i*TAU/10
		var stretch := Vector2(26.0,29.0)
		var point := center+Vector2.from_angle(angle)*stretch
		var light := (.32+.32*sin(angle*2.0+clock*2.0))*alpha
		view.draw_circle(point,4,Color(tint,light*.24),true,-1.0,true)
		view.draw_circle(point,1.3,Color("#bfedff",light),true,-1.0,true)
	for i in range(3):
		var angle := clock*.72+i*TAU/3
		orbit(view,center,Vector2(26,29),angle,.42,9,tint,alpha*.67,1.9)


static func enemy_charge(view: CanvasItem, origin: Vector2, target: Vector2, tint: Color, phase: float, species: int) -> void:
	var alpha := .20+phase*.75
	var radius := lerpf(30,13,phase)
	orbit(view,origin,Vector2(radius,radius*.68),phase*3,TAU,4+species%4,tint,alpha,2.2)
	orbit(view,target+Vector2(0,16),Vector2(20+phase*8,6+phase*3),-phase*3,TAU,18,tint,alpha*.86,2.0)
	for i in range(6):
		var ray := Vector2.from_angle(i*TAU/6+phase*1.8)
		streak(view,origin+ray*(radius+12),origin+ray*(radius+3),tint,alpha,2.25)


static func enemy_attack(view: CanvasItem, origin: Vector2, target: Vector2, kind: String, species: int, tint: Color, time: float, heavy: bool) -> void:
	var t := clampf(time,0,1)
	var weight := 1.55 if heavy else 1.0
	var alpha := pow(1-t,.80)
	var distance := origin.distance_to(target)
	var shot := kind == "ranged" or (kind == "rear" and distance > 36)
	var finish := clampf(distance/195.0,.07,.63) if shot and distance > 12 else 0.0
	if shot and t < finish:
		var u := t/finish
		var tip := origin.lerp(target,u)+Vector2(0,-sin(u*PI)*minf(13.0,distance*.15))
		var direction := origin.direction_to(target)
		streak(view,tip-direction*minf(23*weight,distance*u),tip,tint,.95,3.8*weight)
		bolt_core(view,tip,direction,tint,t*.42,species%3 == 2)
		return
	var burst := clampf((t-finish)/(1-finish),0,1)
	var radius := (9.0+26.0*sqrt(burst))*weight
	sparks(view,target,burst,tint,true,species*1.31)
	if kind == "splash" or heavy:
		orbit(view,target+Vector2(0,12),Vector2(radius,radius*.28),0,TAU,22,tint,alpha,2.8)
		orbit(view,target+Vector2(0,9),Vector2(radius*.76,radius*.51),PI,PI,16,tint,alpha*.87,2.35)
		for i in range(3):
			var shard := target+Vector2((i-1)*radius*.58,8)
			streak(view,shard,shard+Vector2((i-1)*7,-radius*.56),tint,alpha*.65,2.3)
	elif shot:
		orbit(view,target,Vector2(radius*.68,radius*.54),species*.6,TAU,5+species%4,tint,alpha,2.5)
	else:
		var center := origin.lerp(target,.42)
		var tilt := lerpf(2.4,4.2,t)
		orbit(view,center,Vector2(minf(radius,30),radius*.72),tilt,1.8,16,tint,alpha,3.3)
		orbit(view,center+Vector2(1,4),Vector2(radius*.68,radius*.52),tilt+.24,1.3,12,tint,alpha*.63,1.7)
