extends RefCounted

const HONEY=Color("#ffb322")
const WHITE=Color("#fff6bf")
const BRONZE=Color("#9a4108")


# Use the actual target silhouette. Bake relief highlights once per species.
static func casting(c, boss: bool, species: int) -> Texture2D:
	var castings=c.textures
	var red=c.chain_time()>0
	var id="gold_cast_%d_%d_%d" % [int(boss),species,int(red)]
	if not castings.has(id):
		var src=c.texture("boss_motion" if boss else "enemy_motion").get_image()
		if src.is_compressed():src.decompress()
		var tile=src.get_region(Rect2i(17*128,species*112,128,112))
		tile.convert(Image.FORMAT_RGBA8)
		var gold=tile.duplicate()
		var shades=[Color("#53230f"),Color("#99440a"),Color("#cd750c"),Color("#f9b72b"),Color("#ffe78a"),WHITE]
		if red:shades=[Color("#360415"),Color("#74051b"),Color("#af081d"),Color("#f51b26"),Color("#ff6654"),light(c)]
		for y in range(1,111):
			for x in range(1,127):
				var color=tile.get_pixel(x,y)
				if color.a<.02:continue
				var edge=tile.get_pixel(x-1,y-1)
				var light=.18+color.get_luminance()*.86+(color.v-edge.v)*.7+sin((x+y*.52)*.28)*.14
				var level=5 if edge.a<.3 else clampi(int(light*6),0,5)
				gold.set_pixel(x,y,Color(shades[level],color.a))
		castings[id]=ImageTexture.create_from_image(gold.get_region(gold.get_used_rect()))
	return castings[id]

static func statue(c,fx,x,boss,species,remaining,rupture=-1.0):
	var tex=casting(c,boss,species)
	var dim=tex.get_size()*minf(57./tex.get_height(),68./tex.get_width())
	var base=Vector2(clampf(x+27,44,288),89)
	var center=base-Vector2(0,dim.y*.5)
	var progress=clampf(1-remaining*.2,0,1)
	var a=smoothstep(0,.27,5-remaining)
	if rupture<0:
		var impact=5-remaining-.36
		var drop=clampf(1+impact/.36,0,1)
		var dy=-112*(1-drop*drop)
		if impact>=0 and impact<.54:
			var u=impact/.54
			dy=4*cos(impact*77)*pow(1-u,3)
			ground_hit(c,fx,base+Vector2(0,6),u,47)
		base.y+=dy
		center.y+=dy
		if impact<0:fx.plume(c,center,Vector2(0,-69),17,Color(fire(c),a*.8))
		fx.glow(c,center,Vector2(85,77),fire(c),a*(.48+.38*progress))
		for k in 3:
			var width=dim.x*.45+5-k*2
			c.draw_rect(Rect2(base.x-width,base.y+5-k*3,width*2,3),shadow(c))
			c.draw_line(base+Vector2(-width,5-k*3),base+Vector2(width,5-k*3),light(c),1)
		c.draw_texture_rect(tex,Rect2(center-dim*.5,dim),false,Color(1,1,1,a))
		var y=dim.y*fposmod(remaining*.72,1)
		var strip=Rect2(0,y,dim.x,minf(3,dim.y-y))
		c.draw_texture_rect_region(tex,Rect2(center-dim*.5+strip.position,strip.size),Rect2(strip.position*tex.get_size()/dim,strip.size*tex.get_size()/dim),Color(2,2,2,.8*a))
		for i in range(1+int(9*progress)):
			var q=center+Vector2(sin(i*13.4)*dim.x*.23,cos(i*2.7)*dim.y*.3)
			var crack=PackedVector2Array([q-Vector2(2,6),q,q+Vector2(4,1),q+Vector2(2,6)])
			c.draw_polyline(crack,Color(shadow(c),a),2,true)
			c.draw_polyline(crack,Color(light(c),a),.8,true)
			fx.glow(c,q,Vector2(11,10),fire(c),a*.8)
		return
	var t=rupture
	fx.glow(c,center,Vector2(114,104),light(c),1-smoothstep(0,.38,t))
	for i in 30:
		var uv=Vector2(i%5,i/5)/Vector2(5,6)
		var size=Vector2(.2,1./6)
		var dir=Vector2.from_angle(2.4*i)
		var offset=dir*(26+i%7*7)*t+Vector2(0,-85*t+139*t*t)
		var pivot=center+(uv+size*.5-Vector2(.5,.5))*dim+offset
		var corners=PackedVector2Array()
		var coords=PackedVector2Array()
		for q in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			corners.append(pivot+((q-Vector2(.5,.5))*size*dim).rotated(t*(i%9-4)*2))
			coords.append(uv+size*q)
		c.draw_colored_polygon(corners,Color(1,1,1,1-smoothstep(.35,1,t)),coords,tex)
	sparks(c,fx,center,t,28)

static func sparks(c,fx,p,t,count):
	for i in count:
		var v=Vector2(sin(i*2.4)*(22+i%5*11),-32-i%8*11)
		var q=p+v*t+Vector2(0,90*t*t)
		c.draw_line(q,q-(v+Vector2(0,180*t))*.066,Color(light(c),1-t),1,true)
		fx.glow(c,q,Vector2(8,7),fire(c),1-t)

static func ground_hit(c,fx,p,t,radius):
	var fade=1-smoothstep(.15,1,t)
	fx.glow(c,p,Vector2(radius*2,30),fire(c),fade)
	for side in [-1,1]:
		var edge=p+Vector2(side*radius*sqrt(t),0)
		fx.plume(c,edge,(p-edge)*.74,4,Color(light(c),fade))
		for j in 6:
			var q=p+Vector2(side*(12+j*5)*t,-(36+j*6)*t+78*t*t)
			c.draw_rect(Rect2(q,Vector2(3,2)),Color(shadow(c),fade))
	sparks(c,fx,p,t,12)

static func blade(c,fx,p,age,fade=1.0):
	var t=clampf(age/.26,0,1)
	var after=maxf(0,(age-.26)/.68)
	var tip=p-Vector2(0,110*(1-t*t))
	var a=fade*(1-smoothstep(.54,1,after))
	var grip=tip-Vector2(0,54)
	if age<.26:fx.plume(c,tip,Vector2(0,-98),7,Color(fire(c),a*.85))
	for side in [-1,1]:
		var edge=grip+Vector2(side*3.1,2)
		c.draw_colored_polygon(PackedVector2Array([tip,grip,edge]),Color(light(c) if side<0 else fire(c),a))
		c.draw_line(edge,tip,Color(light(c),a),.65,true)
		var wing=grip+Vector2(side*10,-6)
		c.draw_line(grip,wing,Color(shadow(c),a),3,true)
		c.draw_line(grip,wing,Color(light(c),a),1.3,true)
		c.draw_line(wing,wing+Vector2(-side*4,7),Color(fire(c),a),1.2,true)
	c.draw_line(grip,grip-Vector2(0,12),Color(fire(c),a),2.6,true)
	c.draw_circle(grip,3,Color(light(c),a))
	c.draw_circle(grip,1.8,Color("#d33119",a))
	if after>0:
		c.draw_line(p-Vector2(5,0),p+Vector2(5,0),Color(shadow(c),a),2,true)
		ground_hit(c,fx,p,maxf(after,1-fade),21)

static func judgment(c,fx,p,t,a):
	var fall=smoothstep(0,.39,t)
	for i in 7:
		var x=(i-3)*9
		var end=p+Vector2(x,-110*(1-fall))
		var height=55-abs(x)*.94
		fx.plume(c,end,Vector2(x*.36,-height),6,Color(fire(c),a))
		c.draw_line(end,end+Vector2(x*.36,-height),Color(light(c),a),1.6,true)
		fx.glow(c,end+Vector2(x*.36,-height),Vector2(13,16),light(c),a)
	if t>.39:ground_hit(c,fx,p,(t-.39)/.61,52)

static func seal(c,fx,foot:Vector2,time:float,remaining:float):
	var a=smoothstep(0,.35,remaining)*smoothstep(0,.18,preload("res://scripts/trio.gd").CURSE_DURATION-remaining)
	var fire=Color("#ff3220",a)
	fx.glow(c,foot,Vector2(62,21),Color("#d60018"),a*.93)
	var rim=PackedVector2Array()
	for i in 41:
		rim.append(foot+Vector2.from_angle(i*TAU/40)*Vector2(22,6))
	c.draw_colored_polygon(rim,Color("#20000a",a*.86))
	c.draw_polyline(rim,Color("#51000e",a),3,true)
	c.draw_polyline(rim,fire,1,true)
	var star=PackedVector2Array()
	for i in 6:
		star.append(foot+Vector2.from_angle(i*TAU*.4+time*.38)*Vector2(18,5))
	c.draw_polyline(star,fire,.85,true)
	for i in 16:
		var ray=Vector2.from_angle(i*TAU/16-time*.28)*Vector2(1,.29)
		c.draw_line(foot+ray*20,foot+ray*(24 if i%2 else 26),Color("#ff7540",a),1,true)

static func chains(c,fx,p,time,remaining):
	var a=smoothstep(0,.35,remaining)*smoothstep(0,.23,preload("res://scripts/trio.gd").CURSE_DURATION-remaining)
	var foot=Vector2(p.x,100)
	for side in [-1,1]:
		var pin=foot+Vector2(19*side,2)
		var cuff=foot+Vector2(4*side,-20*smoothstep(0,.32,preload("res://scripts/trio.gd").CURSE_DURATION-remaining))
		var angle=(cuff-pin).angle()
		for i in 7:
			var t=i/6.0
			var q=pin.lerp(cuff,t)+Vector2(0,sin(t*PI)*(2+.55*sin(time*5)))
			var loop=PackedVector2Array()
			for j in 9:
				var u=j*TAU/8
				loop.append(q+Vector2(3.0*cos(u),(.68 if i%2 else 1.65)*sin(u)).rotated(angle))
			c.draw_polyline(loop,Color("#110814",a),3,true)
			c.draw_polyline(loop,Color(Color("#831128").lerp(Color("#ff4224"),.5+.5*sin(time*5-i)),a),1,true)
			c.draw_line(loop[1],loop[2],Color("#ffa474",a*.8),.75,true)
		c.draw_colored_polygon(PackedVector2Array([pin+Vector2(-4,1),pin+Vector2(0,-8),pin+Vector2(4,1)]),Color("#170912",a))
		c.draw_line(pin+Vector2(-3,0),pin+Vector2(0,-8),Color("#ff4023",a),1,true)
		for j in 4:
			var t=fposmod(time*.86+j*.273,1)
			var ember=pin+Vector2(sin(j*11+time*3)*4,-16*t)
			c.draw_line(ember,ember+Vector2(0,2),Color("#ff5c28",a*(1-t)),1,true)


const SCARLET = Color("#ff1529")

static func fire(c) -> Color:
	return SCARLET if c.chain_time()>0 else HONEY

static func light(c) -> Color:
	return Color("#ffb6ab") if c.chain_time()>0 else WHITE

static func shadow(c) -> Color:
	return Color("#690018") if c.chain_time()>0 else BRONZE

static func aura(c,fx,p:Vector2,time:float,left:float):
	var a=smoothstep(0,.27,left)*smoothstep(0,.18,preload("res://scripts/trio.gd").CURSE_DURATION-left)
	var pulse=.84+.16*sin(time*6)
	fx.glow(c,p,Vector2(88,109),SCARLET,a*pulse)
	fx.glow(c,p+Vector2(0,25),Vector2(66,17),SCARLET,a)
	for side in [-1,1]:
		for i in 6:
			var u=fposmod(i/6.0+time*.53,1.0)
			var q=p+Vector2(side*(10+10*sin(PI*u)),30-55*u)
			var axis=Vector2(side*(9-16*u+3*sin(time*6+i)), -29-7*cos(i+time*5))
			var intensity=a*sin(PI*u)
			fx.plume(c,q,axis,19,Color(SCARLET,intensity))
			fx.plume(c,q,axis*.75,6,Color("#ff7664",intensity))
		for j in 9:
			var u=fposmod(time*(.48+j*.023)+j*.377,1.0)
			var q=p+Vector2(side*(13+10*sin(j*6.7+u*3)),28-75*u)
			var intensity=a*sin(PI*u)
			c.draw_line(q,q+Vector2(side,2+j%3),Color("#ff9284",intensity),1,true)
			fx.glow(c,q,Vector2(9,12),SCARLET,intensity)
