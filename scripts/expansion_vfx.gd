extends RefCounted

const N = preload("res://scripts/expansion_catalog.gd")
const SPRITES = preload("res://assets/expansion_battle.png")
const Rig = preload("res://scripts/expansion_rig.gd")
const BURSTS = preload("res://assets/expansion_bursts.png")
const BURST_SIZE := [69.0,72.0,99.0,68.0,63.0,74.0,77.0]
static var halo: GradientTexture2D
static var veil: ImageTexture

# A tapered feather with a bright spine and translucent, split barbs.
static func plume(canvas: CanvasItem, at: Vector2, axis: Vector2, width: float, tint: Color) -> void:
	if veil == null:
		var texture := Image.create(32,64,false,Image.FORMAT_RGBA8)
		for y in range(64):
			var u := y/63.0
			var envelope := pow(sin(PI*u),.72)
			for x in range(32):
				var v := (x-15.5)/15.5
				var distance := absf(v+.28*sin(TAU*u))
				var edge := distance/maxf(.001,envelope*.68)
				var thread := .76+.24*cos(48*u+edge*6)
				var alpha := (1.0-smoothstep(.15,1.0,edge))*thread*envelope
				var core := 1.0-smoothstep(.0,.14,distance)
				texture.set_pixel(x,y,Color(1,1,1,alpha+core*envelope*.34))
		veil = ImageTexture.create_from_image(texture)
	var side := axis.orthogonal().normalized()*width*.5
	var mid := at+axis
	canvas.draw_polygon(PackedVector2Array([at-side,at+side,mid+side,mid-side]),PackedColorArray([tint]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),veil)

static func soul(canvas: CanvasItem, at: Vector2, clock: float, size: float, alpha: float) -> void:
	var aqua := Color("#3ffadf",alpha)
	glow(canvas,at,Vector2(27,30)*size,aqua,alpha*.8)
	for i in range(3):
		var sway := sin(clock*5+i*2.1)*5.0
		var tail := Vector2(sway+(i-1)*3,-13.0-i*2.5)*size
		plume(canvas,at+Vector2(0,4)*size,tail,11*size,Color("#70ffe9",alpha*.87))
	glow(canvas,at,Vector2(10,14)*size,Color("#e2ffff"),alpha)
	glow(canvas,at,Vector2(6,9)*size,Color.WHITE,alpha)
	for i in range(3):
		var u := fposmod(clock*.72+i*.333,1.0)
		var mote := at+Vector2(sin(i*4+u*5)*7,-19*u)*size
		glow(canvas,mote,Vector2(4,5)*size,Color("#cbffff"),alpha*sin(u*PI))

static func mantle(canvas: CanvasItem, point: Vector2, owner: int, clock: float, alpha: float) -> void:
	var tint: Color = N.COLORS[owner-N.FIRST]
	var silk := owner == N.MOTH
	glow(canvas,point+Vector2(0,15),Vector2(48,22),tint,alpha*.48)
	for sign_x in [-1,1]:
		for i in range(3):
			var phase := clock*3.4+i*.84
			var base := point+Vector2(sign_x*(5+i*3),24-i*3)
			var reach := 14.0+sin(phase)*2.8
			var axis := Vector2(sign_x*(reach-i*3),-31-i*4+cos(phase)*3)
			if silk:
				axis.x += sign_x*(4+sin(clock*5)*3)
			plume(canvas,base,axis,15.0-i,Color(tint,alpha*.81))
			plume(canvas,base,axis*.93,5.0,Color(tint.lightened(.72),alpha*.9))
			var u := fposmod(clock*.55+i*.333,1.0)
			glow(canvas,base+axis*u,Vector2(5,7),tint.lightened(.68),alpha*sin(PI*u))
	if silk:
		burst(canvas,N.MOTH,point+Vector2(0,15),19+sin(clock*4)*2,.52,alpha)


static func draw_effect(canvas: CanvasItem, event: Dictionary) -> void:
	var hero: int = event.hero
	var t := clampf(event.age/maxf(.05,event.lifetime),0.0,1.0)
	var slot: int = event.slot
	var tint: Color = N.COLORS[hero-N.FIRST]
	var at := Vector2(clampf(event.x,5,315),96)
	var follow: int = event.get("follow",-1)
	if follow >= 0 and not event.has("fade"):
		at = canvas.aura_center(follow)+Vector2(0,23)
		event.x=at.x
	var opacity := smoothstep(0,.15,t)*(1-smoothstep(.55,1.0,t))
	if hero>=19:
		spectacle(canvas,event,at,t,opacity*event.get("fade",1.0),tint)
		return
	var radius := (9.0+25.0*t)*(1.25 if slot == 2 else 1.0)
	if event.phase == "charge":
		mist(canvas,at,t,tint,opacity*.62,18.0)
		return
	var punch := 1.0-smoothstep(.2,.52,t)
	var size: float = BURST_SIZE[hero-N.FIRST]
	if slot < 0:
		size *= .44
	elif slot == 2:
		size *= 1.16
	elif event.phase == "blessing":
		size *= .67
	var center := at-Vector2(0,minf(41,size*.38)+t*5)
	if hero == N.ARCHIVIST and slot == 2:
		center.x = clampf(center.x,49,271)
		size *= 1.12
	glow(canvas,center,Vector2(size,size*.84),tint,opacity*(.39+.32*punch))
	if hero == N.GUIDE:
		for i in range(3 if slot == 2 else 1):
			var drift := Vector2(sin(t*TAU+i*2.1)*12,19-32*t)
			soul(canvas,center+drift,t*3+i,size/42.0,opacity)
	else:
		burst(canvas,hero,center,size,t,opacity)
	match hero:
		N.WITCH:
			if slot in [0,2]:
				for side in [-1,1]:
					var hand_size := size*.61
					var ground := at+Vector2(side*size*.28,-hand_size*.36)
					burst(canvas,hero,ground,hand_size,clampf(t*1.25-.09,0,1),opacity*.91)
			var crack := PackedVector2Array([at-Vector2(radius,0),at-Vector2(12,2),at-Vector2(6,-2),at,at+Vector2(8,-4),at+Vector2(15,1),at+Vector2(radius,0)])
			canvas.draw_polyline(crack,Color("#310b43",opacity),4.4,true)
			canvas.draw_polyline(crack,Color("#f475ff",opacity),2.0,true)
			canvas.draw_polyline(crack,Color("#fff0ff",opacity*punch),.75,true)
			wisps(canvas,at-Vector2(0,12),t,radius,tint,opacity,7)
		N.GUIDE:
			mist(canvas,at,t,tint,opacity,size*.53)
		N.ARCHIVIST:
			for i in range(7):
				var u := fposmod(t+i*.316,1.0)
				var feather := center+Vector2(sin(i*2.7+u)*size*.48,(u-.5)*size*.78)
				var tip := Vector2.from_angle(i+u*5.0)*5.0
				var side := tip.orthogonal()*.33
				canvas.draw_colored_polygon(PackedVector2Array([feather-tip,feather+side,feather+tip,feather-side]),Color("#d78bff",opacity*sin(u*PI)))
		N.EXECUTIONER:
			glow(canvas,at,Vector2(size*1.6,15),Color("#ff6929"),opacity*.9)
			for i in range(11):
				var spark := at+Vector2((i-5)*size*.13*t,-absf(sin(i*7.1))*size*.60*4*t*(1-t))
				canvas.draw_circle(spark,1.6-t,Color("#ffc175",opacity))
		N.HARLEQUIN:
			if slot == 2:
				ghost(canvas,at.x-10+16*t,opacity*.72,9)
			for i in range(5 if slot == 2 else 3):
				var air := at-Vector2(0,16)+Vector2.from_angle(i*2.39+t*4.1)*radius
				var card := PackedVector2Array([air+Vector2(-2,-4),air+Vector2(3,-3),air+Vector2(2,4),air+Vector2(-3,3)])
				canvas.draw_colored_polygon(card,Color(tint,opacity*.82))
				canvas.draw_line(air-Vector2(0,2),air+Vector2(0,2),Color("#ffe9f4",opacity*.77),.8)
		N.QUEEN:
			mist(canvas,at,t,Color("#ffb347"),opacity*.65,size*.4)
			wisps(canvas,center,t,radius,tint,opacity,7)
		N.MOTH:
			for side in [-1,1]:
				var flutter := center+Vector2(side*size*.43*t,-t*21+sin(t*12)*4)
				burst(canvas,hero,flutter,18+sin(t*PI)*8,.53,opacity*.85)
			wisps(canvas,center,t,radius,tint,opacity,10)

static func burst(canvas: CanvasItem, hero: int, center: Vector2, width: float, t: float, alpha: float) -> void:
	var phase := clampf(t*3.65,0,3)
	var frame := floori(phase)
	var blend := smoothstep(.0,1.0,phase-frame)
	var extent := Vector2.ONE*width*(.69+.31*smoothstep(0,.52,t))
	var dest := Rect2(center-extent*.5,extent)
	for i in range(2):
		var weight := blend if i == 1 else 1.0-blend
		if weight > .001:
			var source := Rect2((frame+i)*160,(hero-N.FIRST)*160,160,160)
			canvas.draw_texture_rect_region(BURSTS,dest,source,Color(1,1,1,alpha*sqrt(weight)))

static func mist(canvas: CanvasItem, base: Vector2, t: float, tint: Color, strength: float, radius: float) -> void:
	for i in range(7):
		var age := fposmod(t+i*.381,1.0)
		var offset := Vector2(sin(i*3.7+age*2.4)*radius*.75,-age*radius)
		var dimensions := Vector2(1.35,.78)*radius*(.54+age)
		glow(canvas,base+offset,dimensions,tint.lightened(age*.48),strength*sin(age*PI)*.64)

static func glow(canvas: CanvasItem, at: Vector2, dimensions: Vector2, tint: Color, strength: float) -> void:
	if halo == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0,.18,.52,1.0])
		gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.65),Color(1,1,1,.19),Color(1,1,1,0)])
		halo = GradientTexture2D.new()
		halo.gradient = gradient
		halo.width = 96
		halo.height = 96
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(.5,.5)
		halo.fill_to = Vector2(.99,.5)
	canvas.draw_texture_rect(halo,Rect2(at-dimensions*.5,dimensions),false,Color(tint,strength))

static func floor_ring(canvas: CanvasItem, at: Vector2, radius: float, tint: Color, alpha: float, turn: float) -> void:
	for segment in range(3):
		var ring := PackedVector2Array()
		for i in range(11):
			var angle := segment*TAU/3+i*.16+turn
			ring.append(at+Vector2(cos(angle)*radius,sin(angle)*radius*.28))
		canvas.draw_polyline(ring,Color(tint,alpha*.3),3.2,true)
		canvas.draw_polyline(ring,Color(tint.lightened(.4),alpha),.8,true)

static func draw_shot(canvas: CanvasItem, event: Dictionary, target: Vector2, t: float) -> void:
	var origin: Vector2 = event.origin
	var line := (target-origin).normalized()
	var tint: Color = N.COLORS[int(event.hero)-N.FIRST]
	if event.hero==N.GOLD and canvas.chain_time()>0:tint=Gold.SCARLET
	var arc := 11.0 if event.hero == N.HARLEQUIN else float(event.get("arc",0.0))
	var at := origin.lerp(target,t)-Vector2.DOWN*sin(t*PI)*arc
	var prev := maxf(0.0,t-.27)
	var trail := origin.lerp(target,prev)-Vector2.DOWN*sin(prev*PI)*arc
	if event.hero == N.GOLD and arc > 0:
		line = (target-origin-Vector2.DOWN*cos(t*PI)*PI*arc).normalized()
	glow(canvas,at,Vector2(19,15),tint,.94)
	for i in range(5):
		var u := i*.2
		glow(canvas,trail.lerp(at,u),Vector2(6,6)*(1+u),tint,.2+.55*u)
	if event.hero == N.GUIDE:
		soul(canvas,at,t,.76,1)
		return
	if event.hero>=19:
		stamp(canvas,16 if event.hero==20 else 28,at,17,17,1,line.angle()+.8)
		return
	burst(canvas,event.hero,at,18,.48,.94)
	if event.hero == N.HARLEQUIN:
		var side := line.orthogonal()
		var card := PackedVector2Array([at+line*4+side*2.6,at+line*4-side*2.6,at-line*4-side*2.6,at-line*4+side*2.6])
		canvas.draw_colored_polygon(card,[Color("#ef7091"),Color("#e7bdff"),Color("#ffb773")][int(event.style)])
		canvas.draw_line(at-side,at+side,Color("#fff2dd"),1.0,true)
	else:
		canvas.draw_circle(at,2.7,tint.lightened(.42),true,-1,true)
		canvas.draw_circle(at+line*.6,1.4,Color("#fff2ff"),true,-1,true)

static func wisps(canvas: CanvasItem, center: Vector2, t: float, radius: float, tint: Color, alpha: float, count: int) -> void:
	for i in range(count):
		var direction := Vector2.from_angle(i*TAU/count+t)
		var point := center+direction*radius*.95+Vector2(0,-8*t)
		canvas.draw_circle(point,1.2+1.4*(1-t),Color(tint,alpha*.8),true,-1,true)

static func sustain(canvas: CanvasItem, g, clock: float) -> void:
	var state = g.expansion
	var time: float = g.s.time
	var breathe := .72+.20*sin(clock*4.0)
	if state.iron_until > time and state.alive(g,N.EXECUTIONER):
		var anchor: Vector2 = canvas.aura_center(N.EXECUTIONER)+Vector2(0,22)
		glow(canvas,anchor-Vector2(0,23),Vector2(65,70),Color("#ff492e"),breathe*.57)
		floor_ring(canvas,anchor,24.0,Color("#ffaa72"),breathe,clock*2)
		for i in range(5):
			var start := anchor+Vector2(-13+i*6,-34+sin(clock*3+i*8)*7)
			var crack := PackedVector2Array([start,start+Vector2(3,5),start+Vector2(1,8),start+Vector2(4,12)])
			canvas.draw_polyline(crack,Color("#f2472e",breathe*.8),2.1,true)
			canvas.draw_polyline(crack,Color("#ffe5a0",breathe*.7),.7,true)
	for hero: int in g.living_party():
		var effects: Dictionary = state.hero_effects.get(hero,{})
		var point: Vector2 = canvas.aura_center(hero)
		if canvas.chain_time()>0 and hero!=21:Gold.chains(canvas,canvas.ExpansionVFX,point,clock,canvas.chain_time())
		if hero>=19:trio_aura(canvas,g,hero,point,clock)
		if effects.get("cocoon",0.0) > time:
			glow(canvas,point,Vector2(49,62),Color("#ff9cd8"),breathe*.50)
			burst(canvas,N.MOTH,point,56,.52,breathe*.60)
		elif effects.get("shield",0.0) > 0.0 and effects.get("shield_until",0.0) > time:
			var owner: int = effects.get("owner",N.GUIDE)
			mantle(canvas,point,owner,clock,breathe*smoothstep(0,.35,effects.shield_until-time))
		if state.blessing_until > time:
			mist(canvas,point+Vector2(0,24),clock*.42,Color("#62ffdf"),breathe*.74,16.0)
	if not state.decoy.is_empty():
		var remaining: float = state.decoy.until-g.s.time
		var alpha := minf(1.0,remaining*3.0)*(.49+.12*sin(clock*7.0))
		ghost(canvas,float(state.decoy.x),alpha,0)
	if state.link.size() == 2 and state.link_until > g.s.time:
		var left: Vector2 = canvas.aura_center(state.link[0])+Vector2(0,6)
		var right: Vector2 = canvas.aura_center(state.link[1])+Vector2(0,6)
		var points := PackedVector2Array()
		for i in range(13):
			var phase := i/12.0
			points.append(left.lerp(right,phase)+Vector2(0,sin(phase*PI)*sin(phase*7+clock*5)*5))
		for i in range(0,points.size(),2):
			glow(canvas,points[i],Vector2(18,12),Color("#78e2d5"),.42+.2*sin(clock*4+i))
	if state.guardian_until > time and canvas.guardian_position != Vector2.ZERO:
		soul(canvas,canvas.guardian_position,clock,1.07,smoothstep(0,.32,state.guardian_until-time))

	if state.throne > 0.0 and state.throne_until > time:
		var crown: Vector2 = canvas.aura_center(N.QUEEN)+Vector2(0,-14+sin(clock*2)*2)
		burst(canvas,N.QUEEN,crown,58,.55,breathe*.64)

static func ghost(canvas: CanvasItem, x: float, opacity: float, frame: int) -> void:
	var dimensions := Rig.CELL*Rig.scale_for(N.HARLEQUIN)
	canvas.draw_texture_rect_region(SPRITES,Rect2(x-dimensions.x*.5,101-dimensions.y,dimensions.x,dimensions.y),
		Rect2(Vector2(frame,N.HARLEQUIN-N.FIRST)*Rig.CELL,Rig.CELL),Color("#e79dff",opacity))

const Gold=preload("res://scripts/gold_fx.gd")
const ART=preload("res://assets/trio_fx.png")

static func stamp(c,id:int,p:Vector2,w:float,h:float,alpha:float,angle:=0.0):
	var tr=Transform2D(angle,p)
	var corners=PackedVector2Array()
	for q in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		corners.append(tr*(q*Vector2(w,h)*.5))
	var uv=PackedVector2Array()
	for q in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		uv.append((Vector2(id%6,id/6)+q)/6.)
	var tint:=Color(1,.13,.24,alpha) if id in [28,35] and c.chain_time()>0 else Color(1,1,1,alpha)
	c.draw_colored_polygon(corners,tint,uv,ART)

static func spectacle(c,e,p:Vector2,t:float,a:float,col:Color):
	var s:int=e.slot
	var h:int=e.hero
	if h==N.GOLD and c.chain_time()>0:col=Gold.SCARLET
	var center=p-Vector2(0,25)
	var r=sin(t*PI)
	if e.phase=="blessing":
		glow(c,center,Vector2(34,39),col,a*.55)
		stamp(c,6 if h==19 else 18,center+Vector2(0,12-7*t),19,19,a)
		return
	if e.phase=="blade":
		var elapsed=e.age-e.wait
		if elapsed>=0:
			for m in c.game.s.enemies:
				if not e.has("fade") and elapsed<.26 and m.ordinal==e.ordinal:
					e.x=c.enemy_x(m)
					break
			Gold.blade(c,c.ExpansionVFX,Vector2(e.x+(e.lane-1)*8,103),elapsed,e.get("fade",1.0))
		return
	if e.phase=="shatter":
		Gold.statue(c,c.ExpansionVFX,e.x,e.boss,e.model,0,t)
		return
	if e.phase=="chains":
		var source=c.aura_center(21)
		var pulse=center.lerp(source,t)-Vector2(0,19*r)
		plume(c,pulse,(center-source)*.3+Vector2(0,8),5,Color(Gold.fire(c),a))
		glow(c,pulse,Vector2(15,13),Gold.fire(c),a)
		return
	if e.phase=="charge":
		mist(c,p,t,col,a*.7,22)
		floor_ring(c,p,24-13*t,col,a,t*4)
		return
	if e.phase=="collect":
		var q=center+Vector2(-28*(1-t),sin(t*PI)*-16)
		stamp(c,15,q,13,13,a)
		glow(c,q,Vector2(13,10),[Color.RED,Color.SKY_BLUE,Color.PURPLE,Color.GOLD][s],a)
		return
	if s<0 or s>=4:
		glow(c,center,Vector2(31,30)*r,col,a)
		wisps(c,center,t,14,col,a,6)
		return
	if e.phase=="rebuild":
		stamp(c,15,center,41,41,a)
		return
	var code=h*3+s
	var big=e.phase=="impact"
	glow(c,center,Vector2(68,79)*r,col,a*.72)
	mist(c,p,t,col,a*.65,27)
	wisps(c,center,t,32,col,a,11)
	match code:
		57:
			stamp(c,0,p,48,17,a,t*.13)
		58:
			if not big:return
			var cross=p-Vector2(0,43*smoothstep(0,.1,t))
			stamp(c,0,cross,80,96,a)
			stamp(c,1,center,65,43,a)
		59:
			if big:
				var tip=p-Vector2(0,80*(1-smoothstep(0,.32,t)))
				plume(c,tip,Vector2(14,-76),10,Color(col,a))
				stamp(c,4,tip-Vector2(0,30),58,58,a,PI)
				floor_ring(c,p,39*t,col,a,t*3)
			else:stamp(c,2,center,69,76,a)
		65:
			wisps(c,center,t,38,Gold.fire(c),a,19)
		60:
			stamp(c,12,center,56,66,a)
			for i in 9:
				var u=t*12+i*2.4
				glow(c,p+Vector2(cos(u)*23*(1-t),-fposmod(t*54+i*6,54)),Vector2(7,6),col,a)
		61:
			stamp(c,13,center+Vector2(-19*(1-t),-26*r),29,29,a)
		62:
			for i in 3:
				stamp(c,14,center+Vector2.from_angle(i*TAU/3+t*4)*r*19,39,39,a,t*5)
		63:
			Gold.sparks(c,c.ExpansionVFX,center,t,14)
		64:
			for i in 12:
				stamp(c,28,center+Vector2.from_angle(i*2.4)*43*t,12,16,a,t*7+i)
		66:
			Gold.judgment(c,c.ExpansionVFX,p,t,a)

static func trio_aura(c,g,h,p:Vector2,clock:float):
	var fade=c.trio_visibility
	if fade<=0:return
	var b=g.expansion.trio
	var now=g.s.time
	if h==19:
		var col=Color("#ff1639")
		glow(c,p,Vector2(54,73),col,fade*b.cup*.64)
		c.draw_rect(Rect2(p.x-14,99,28,2),Color("#351026",fade))
		c.draw_rect(Rect2(p.x-14,99,28*b.cup,2),Color(col,fade))
		if b.bond>now:
			for ally in g.living_party():
				if ally==h:continue
				var q=c.aura_center(ally)
				for i in 15:
					var f=fposmod(clock*.95+i/15.,1)
					var loc=q.lerp(p,f)+Vector2(0,9*sin(f*PI))
					glow(c,loc,Vector2(8,6) if i%5==0 else Vector2(4,3),col,.84*fade)
	if h==21:
		for i in b.coins:
			var ang=clock*1.6+i*TAU/12
			var coin=p+Vector2(cos(ang)*21,sin(ang)*10-19)
			glow(c,coin,Vector2(12,10),Gold.fire(c),.62*fade)
			stamp(c,35,coin,6,6,fade)
	if h==20:
		if b.vacuum>now:stamp(c,12,p+Vector2(25,2+sin(clock*9)*2),40,40,.74*fade)
		for i in b.total():
			var n=i
			var k=0
			while k<3 and n>=b.scrap[k]:
				n-=b.scrap[k]
				k+=1
			var col=[Color.RED,Color.SKY_BLUE,Color.MEDIUM_PURPLE,Color.GOLD][k]
			glow(c,p+Vector2(i*3-17,24+sin(clock*4+i)),Vector2(6,7),col,fade)
