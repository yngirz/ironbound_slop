extends Control

const C = preload("res://scripts/catalog.gd")
const UI = preload("res://scripts/ui_style.gd")
const KnightAnimation = preload("res://scripts/knight_animation.gd")
const PriestAnimation = preload("res://scripts/priest_animation.gd")
const WeaponAnimations = preload("res://scripts/weapon_animations.gd")
const PRIEST_GROUND := 99.0
const PRIEST_HOVER := 94.0
const PRIEST_GLIDE_SPEED := 72.0
const GUNNER_SCALE := .212
const GUNNER_STRIDE_SCALE_Y := .228
const ASSASSIN_SCALE := .210
const ASSASSIN_STRIDE_SCALE_Y := .222
const GUNNER_ANCHORS := [
	Vector2(166,284),Vector2(476,287),Vector2(785,284),Vector2(1094,286),
	Vector2(151,594),Vector2(467,594),Vector2(776,594),Vector2(1100,594),
	Vector2(155,910),Vector2(465,910),Vector2(775,910),Vector2(1096,910),
	Vector2(159,1205),Vector2(460,1205),Vector2(767,1205),Vector2(1086,1205)
]
const ASSASSIN_ANCHORS := [
	Vector2(166,287),Vector2(481,287),Vector2(785,284),Vector2(1107,287),
	Vector2(152,598),Vector2(457,598),Vector2(791,598),Vector2(1111,598),
	Vector2(152,914),Vector2(445,914),Vector2(778,914),Vector2(1115,914),
	Vector2(159,1220),Vector2(462,1220),Vector2(778,1220),Vector2(1099,1220)
]
const GUNNER_EFFECTS := [
	Rect2(45,128,352,300),Rect2(447,180,520,230),Rect2(1037,76,474,380),
	Rect2(36,620,370,240),Rect2(445,641,523,255),Rect2(1030,543,483,435)
]
const BACKDROP = [Color.WHITE,Color("#c8d6a5"),Color("#c5c6cf"),Color("#f8c699"),Color("#b2d8af"),Color("#b6d7f8"),Color.WHITE,Color.WHITE,Color("#d0b1fd"),Color("#cbc3d3")]
const MOB_ART := [Rect2(10,265,272,175),Rect2(284,220,340,216),Rect2(643,176,232,264),Rect2(933,33,273,407),Rect2(1214,147,309,293),Rect2(8,563,265,366),Rect2(293,706,319,222),Rect2(612,585,299,345),Rect2(892,576,322,357),Rect2(1221,596,308,338)]
const BOSS_ART := [Rect2(4,119,297,312),Rect2(299,186,314,245),Rect2(609,109,325,323),Rect2(924,82,284,350),Rect2(1209,100,327,336),Rect2(4,564,302,349),Rect2(308,602,271,309),Rect2(580,585,337,324),Rect2(866,599,354,317),Rect2(1225,558,311,359)]
const ENEMY_COLORS := [Color("#b9f465"),Color("#ff997d"),Color("#9fe9ff"),Color("#9cd8ff"),Color("#e9bb59"),Color("#eac477"),Color("#ff7c57"),Color("#ff8559"),Color("#ff6c5a"),Color("#dea1ff")]
var game
var textures := {}
var visual_time := 0.0
var travel := 0.0
var down_age := [-1.0,-1.0,-1.0,-1.0]
var rise_age := [-1.0,-1.0,-1.0,-1.0]
var priest_height := PRIEST_GROUND
var known_encounter := -1
var painted_heroes := [-1.0,-1.0,-1.0,-1.0]
var painted_enemies := [-1.0,-1.0,-1.0]
var hero_motion := [false,false,false,false]
var step_clock := [0.0,0.0,0.0,0.0]
var step_settle := [0.0,0.0,0.0,0.0]
var step_destination := [-1.0,-1.0,-1.0,-1.0]
var step_origin := [0.0,0.0,0.0,0.0]
var step_age := [0.0,0.0,0.0,0.0]
var assassin_in_shadow := false
var enemy_motion := [false,false,false]
var hero_health := [-1.0,-1.0,-1.0,-1.0]
var hero_health_trail := [-1.0,-1.0,-1.0,-1.0]
var enemy_health := [-1.0,-1.0,-1.0]
var enemy_health_trail := [-1.0,-1.0,-1.0]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture("knight_atlas")
	texture("priest_atlas")
	for i in range(10):
		texture("terrain%d" % i)
	for i in range(3):
		texture("bg%d" % i)
	texture("gunner_atlas")
	texture("assassin_atlas")
	texture("biomes")
	texture("enemy_atlas")
	texture("boss_atlas")
	texture("hero_effects")
	texture("gunner_effects")

func texture(file: String) -> Texture2D:
	if not textures.has(file):
		textures[file] = load("res://assets/" + file + ".png")
	return textures[file]

func _process(delta: float) -> void:
	if game == null or get_window().mode == Window.MODE_MINIMIZED or not is_visible_in_tree():
		return
	if known_encounter != game.encounter_serial:
		known_encounter = game.encounter_serial
		painted_enemies.fill(-1.0)
		enemy_health.fill(-1.0)
		enemy_health_trail.fill(-1.0)
	if not game.s.paused:
		visual_time += delta
		if game.s.enemy == null and game.s.rest <= 0 and not game.s.done:
			travel = fposmod(travel+delta*47,192.0*400.0)
		for key in game.effects:
			game.effects[key] = maxf(0,game.effects[key]-delta)
		for hero in range(C.HERO_IDS.size()):
			update_pose_clock(hero,delta)
		update_positions(delta)
		update_health_tracks(delta)
	queue_redraw()

func update_pose_clock(hero: int, delta: float) -> void:
	if not game.active(hero):
		down_age[hero] = -1
		rise_age[hero] = -1
	elif game.s[game.hp_key(hero)] <= 0:
		down_age[hero] = maxf(0,down_age[hero])+delta
		rise_age[hero] = -1
	else:
		if down_age[hero] >= 0:
			rise_age[hero] = 0
		down_age[hero] = -1
		if rise_age[hero] >= 0:
			rise_age[hero] += delta

func update_positions(delta: float) -> void:
	var hovering: bool = game.active(C.PRIEST) and game.s.priestHP > 0
	var hover_height := PRIEST_HOVER if hovering else PRIEST_GROUND
	priest_height = move_toward(priest_height,hover_height,24.0*delta)
	var marching: bool = game.s.enemy == null and game.s.rest <= 0 and not game.s.done
	var shadow_now: bool = game.ignores_hero(C.ASSASSIN)
	var shadow_changed: bool = assassin_in_shadow != shadow_now and game.effects.assassin_shadow > 0
	assassin_in_shadow = shadow_now
	for hero in range(C.HERO_IDS.size()):
		if not game.active(hero):
			painted_heroes[hero] = -1
			hero_motion[hero] = false
			step_clock[hero] = 0.0
			step_settle[hero] = 0.0
			step_destination[hero] = -1.0
			continue
		var target: float = game.hero_x(hero)
		var previous: float = painted_heroes[hero]
		if previous < 0:
			previous = target
		var striking: bool = hero == C.KNIGHT and game.effects.swing > 0
		if striking and game.s.enemy == null:
			target = previous
		if hero == C.ASSASSIN and shadow_changed:
			previous = target
			step_destination[hero] = -1.0
		var gap := absf(previous-target)
		var distance: float = game.HERO_MOVE_SPEEDS[hero]*1.55*delta
		if hero == C.PRIEST:
			distance = minf(PRIEST_GLIDE_SPEED,gap*12.0)*delta
		if hero == C.GUNNER or hero == C.ASSASSIN:
			painted_heroes[hero] = update_weapon_position(hero,previous,target,marching,delta)
			continue
		hero_motion[hero] = gap > .5
		if striking and game.hero_in_range(hero):
			distance = maxf(distance,gap-3.0)
		painted_heroes[hero] = move_toward(previous,target,distance)
	for enemy: Dictionary in game.s.enemies:
		var slot: int = enemy.ordinal
		var target: float = game.enemy_x(enemy)
		var previous: float = painted_enemies[slot]
		if previous < 0:
			previous = target
		enemy_motion[slot] = absf(previous-target) > .5
		painted_enemies[slot] = move_toward(previous,target,game.ENEMY_MOVE_SPEED*1.6*delta)

func update_weapon_position(hero: int, previous: float, target: float, marching: bool, delta: float) -> float:
	var gap := absf(previous-target)
	var position := target
	if marching or game.s.enemy == null:
		step_destination[hero] = -1.0
		if gap >= .25:
			var limit: float = game.HERO_MOVE_SPEEDS[hero]*1.55*delta
			position = move_toward(previous,target,minf(limit,gap*(1.0-exp(-24.0*delta))))
	else:
		# Interpolate across one combat tick so sequential position samples form a continuous run.
		if not is_equal_approx(step_destination[hero],target):
			step_origin[hero] = previous
			step_destination[hero] = target
			step_age[hero] = 0.0
		step_age[hero] += delta
		position = lerpf(step_origin[hero],target,minf(1.0,step_age[hero]/game.STEP))
	var moved := absf(position-previous)
	var was_running: bool = hero_motion[hero]
	var following_sample: bool = game.s.enemy != null and was_running and step_age[hero] <= game.STEP+.025
	var running: bool = game.s[game.hp_key(hero)] > 0 and (marching or gap >= 4.0 or following_sample)
	hero_motion[hero] = running
	if running:
		var phase_delta := delta if marching else minf(delta*1.65,moved*.020)
		step_clock[hero] = (step_clock[hero] if was_running else 0.0)+phase_delta
		step_settle[hero] = 0.0
	elif was_running:
		step_settle[hero] = WeaponAnimations.SETTLE_TIME
	else:
		step_settle[hero] = maxf(0,step_settle[hero]-delta)
		step_clock[hero] += delta
	return position

func hero_x(hero: int) -> float:
	var position: float = painted_heroes[hero]
	return position if position >= 0 else game.hero_x(hero)

func enemy_x(enemy: Dictionary) -> float:
	var position: float = painted_enemies[enemy.ordinal]
	return position if position >= 0 else game.enemy_x(enemy)

func update_health_tracks(delta: float) -> void:
	for hero in range(C.HERO_IDS.size()):
		var target := clampf(game.s[game.hp_key(hero)]/game.stats(hero).health,0,1)
		ease_health(hero_health,hero_health_trail,hero,target,delta)
	for enemy in game.s.enemies:
		ease_health(enemy_health,enemy_health_trail,enemy.ordinal,clampf(enemy.hp/enemy.max,0,1),delta)

func ease_health(front: Array, trail: Array, slot: int, target: float, delta: float) -> void:
	if front[slot] < 0:
		front[slot] = target
		trail[slot] = target
		return
	var dropping: bool = target < front[slot]
	if dropping:
		trail[slot] = maxf(front[slot],lerpf(trail[slot],target,1-exp(-delta*4.0)))
	front[slot] = lerpf(front[slot],target,1-exp(-delta*(10.0 if dropping else 11.0)))
	if not dropping:
		trail[slot] = front[slot]

func bar(x: float,y: float,ratio: float,trail: float,width: float,tint: Color,offset: float) -> void:
	var filled := width*clampf(ratio,0,1)
	draw_rect(Rect2(x-1,y-1,width+2,6),Color("#180e1c"))
	draw_rect(Rect2(x,y,width,4),Color("#382738"))
	if trail > ratio:
		draw_rect(Rect2(x,y,width*clampf(trail,0,1),4),tint.darkened(.44))
	if filled < .3:
		return
	draw_rect(Rect2(x-1,y-1,filled+2,6),Color(tint,.21))
	draw_rect(Rect2(x,y,filled,4),tint.darkened(.22))
	draw_rect(Rect2(x,y,filled,1),Color(tint.lightened(.5),.72))
	var center := (width+20)*fposmod(visual_time*.30+offset,1.0)-10
	for step in range(-10,11,2):
		var left := clampf(center+step,0,filled)
		var right := clampf(center+step+2,0,filled)
		if right > left:
			draw_rect(Rect2(x+left,y,right-left,3),Color(tint.lightened(.70),.25*(1-absf(step)/10)))

func _draw() -> void:
	if game == null:
		return
	var zoom := size / Vector2(320,120)
	draw_set_transform(Vector2.ZERO,0,zoom)
	var state: Dictionary = game.s
	var z := int(state.stage)
	var walking: bool = state.enemy == null and state.rest <= 0 and not state.done
	draw_rect(Rect2(0,0,320,120),Color("#221d2e"))
	# All drawing uses the original 320×120 battlefield coordinates.
	if z < 2:
		tiled_world("bg0",travel*.27,-48,192,BACKDROP[z],zoom)
		tiled_world("terrain0",travel*1.6,86,48,Color.WHITE,zoom)
	else:
		draw_biome(z)
	var fight: Dictionary = game.effects
	var lineup: Array = state.partySlots
	if state.enemy != null:
		draw_enemy(state)
	elif fight.death > 0:
		sparks(Vector2(220,70),1-fight.death/.7,Color("#f9d174"),12)
	for slot in range(C.PARTY_LIMIT):
		var hero: int = lineup[slot]
		if hero < 0:
			continue
		var x := hero_x(hero)
		var knocked_out: bool = state[game.hp_key(hero)] <= 0
		var tint := Color("#8b8295aa") if knocked_out else Color.WHITE
		var moving: bool = (walking or hero_motion[hero]) and not knocked_out
		match hero:
			C.KNIGHT: draw_knight(state,fight,x,moving,tint)
			C.PRIEST: draw_priest(state,fight,x,moving,tint)
			C.GUNNER: draw_gunner(state,fight,x,visual_target(C.GUNNER),hero_motion[hero],tint)
			C.ASSASSIN: draw_assassin(fight,x,hero_motion[hero],tint)
	for slot in range(C.PARTY_LIMIT):
		var hero: int = lineup[slot]
		if hero >= 0:
			draw_hero_bar(hero,slot,lineup)
	var caster: int = game.party_position(C.PRIEST)
	if caster >= 0 and state.priestHP > 0 and state.cast > 0:
		draw_spell(state,hero_x(C.PRIEST),visual_target(C.PRIEST))
	draw_hero_aura(game.heal_fx_target,fight.heal,.82,Color("#6dff89"))
	draw_hero_aura(state.blessTarget,fight.blessing,.70,Color("#ffab3a"))
	draw_hero_aura(C.ASSASSIN,fight.assassin_dodge,.6,Color("#be93ee"))
	draw_hero_aura(C.ASSASSIN,fight.assassin_evade,.58,Color("#e6cdf8"))

func draw_hero_bar(hero: int, slot: int, lineup: Array) -> void:
	var x := hero_x(hero)
	var y := 34.0
	for index in range(slot):
		var other: int = lineup[index]
		if other >= 0 and absf(hero_x(other)-x) <= 42:
			y -= 7
	bar(x-20,y,hero_health[hero],hero_health_trail[hero],40,C.HERO_COLORS[hero],.10+.22*hero)

func draw_hero_aura(hero: int, remaining: float, length: float, color: Color) -> void:
	if remaining > 0 and game.active(hero):
		var age := clampf(1-remaining/length,0,1)
		var art := 3 if color == Color("#6dff89") else (7 if hero == C.ASSASSIN else 1)
		draw_effect(art,Vector2(hero_x(hero),78-age*6),Vector2(45+8*age,40+7*age),sin(age*PI)*.74)
		draw_aura(hero_x(hero),age,Color(color,.6))

func draw_effect(index: int, center: Vector2, dimensions: Vector2, opacity: float) -> void:
	if opacity <= .005:
		return
	var atlas := texture("hero_effects")
	var cell := atlas.get_size()/Vector2(4,2)
	var region := Rect2(Vector2(index%4,floori(index/4.0))*cell,cell).grow(-2)
	draw_texture_rect_region(atlas,Rect2(center-dimensions*.5,dimensions),region,Color(1,1,1,clampf(opacity,0,1)))

func draw_knight(state: Dictionary, fight: Dictionary, x: float, walking: bool, tint: Color) -> void:
	var swing: float = fight.swing if not walking or game.s.enemy == null or game.hero_in_range(C.KNIGHT) else 0
	var down := maxf(0,down_age[C.KNIGHT]) if state.hp <= 0 else -1.0
	var ward_age: float = 2+.2*state.knightExtra[2]-state.ward
	var attack: int = game.knight_attack_kind
	var frame := KnightAnimation.frame(visual_time,walking,swing,fight.hurt,state.ward,ward_age,down,rise_age[C.KNIGHT],attack)
	var swing_age := clampf(1-swing/KnightAnimation.SWING_DURATION,0,1)
	var motion := sin(swing_age*PI) if swing > 0 and down < 0 else 0.0
	var shift: float = motion*[1.0,5.0,8.0][attack]
	draw_knight_frame(frame,x+shift,tint)
	if state.ward > 0 and down < 0:
		draw_effect(1,Vector2(x+13,70),Vector2(55,57),minf(.44,state.ward*2.6)*(.92+.08*sin(visual_time*4)))
	if swing > 0 and down < 0 and attack == KnightAnimation.BASH:
		draw_effect(1,Vector2(x+25+5*swing_age,73),Vector2(32,34),motion*.67)
	elif swing > 0 and frame in [6,7]:
		draw_effect(0,Vector2(x+26+6*swing_age,70),Vector2(51,48),sin(swing_age*PI)*.89)

func draw_knight_frame(frame: int, x: float, tint: Color) -> void:
	var atlas := texture("knight_atlas")
	var source := KnightAnimation.atlas_region(frame,atlas.get_size())
	var anchor: Vector2 = KnightAnimation.ANCHORS[frame]
	var scale_factor := .235
	var position := Vector2(x,99)-(anchor-source.position)*scale_factor
	draw_texture_rect_region(atlas,Rect2(position.round(),source.size*scale_factor),source,tint)

func draw_priest(state: Dictionary, fight: Dictionary, x: float, flying: bool, tint: Color) -> void:
	var down := maxf(0,down_age[C.PRIEST]) if state.priestHP <= 0 else -1.0
	var frame := PriestAnimation.frame(visual_time,flying,state.cast,state.castKind,fight.priest_hurt,down,rise_age[C.PRIEST])
	var atlas := texture("priest_atlas")
	var source := PriestAnimation.atlas_region(frame,atlas.get_size())
	var anchor: Vector2 = PriestAnimation.ANCHORS[frame]
	var scale_factor := .22
	var position := Vector2(x,priest_height)-(anchor-source.position)*scale_factor
	draw_texture_rect_region(atlas,Rect2(position.round(),source.size*scale_factor),source,tint)

func visual_target(hero: int) -> float:
	var target: Variant = game.hero_target(hero)
	return enemy_x(target) if target != null else 178.0

func draw_gunner(state: Dictionary, fight: Dictionary, x: float, target: float, walking: bool, tint: Color) -> void:
	var anim: float = state.gunnerAnim
	var down := maxf(0,down_age[C.GUNNER]) if state.gunnerHP <= 0 else -1.0
	var frame := WeaponAnimations.gunner(step_clock[C.GUNNER],walking,anim,state.gunnerKind,fight.gunner_hurt,down,
		rise_age[C.GUNNER],step_settle[C.GUNNER] > 0,game.s.enemy != null)
	var pose_scale := Vector2(GUNNER_SCALE,GUNNER_STRIDE_SCALE_Y if frame < 4 else GUNNER_SCALE)
	draw_weapon_pose("gunner_atlas",frame,Vector2(x,99),tint,GUNNER_ANCHORS,pose_scale)
	if anim > 0 and down < 0:
		draw_gunner_shot(int(state.gunnerKind),anim,x,target,frame)

func draw_gunner_shot(kind: int, remaining: float, x: float, target: float, frame: int) -> void:
	var age := clampf(1-remaining/(.9 if kind == 1 else .6),0,1)
	var muzzle := Vector2(x+27,71) if kind == 2 else Vector2(x+25,55)
	if frame < 4:
		muzzle = Vector2(x+24,78)
	var destination := Vector2(target,71)
	var flash := pow(maxf(0,1-age*4.5),1.2)
	if kind == 1:
		flash = maxf(flash,.65*maxf(0,1-absf(age-.33)*9))
	match frame:
		5: gunner_effect(0,Vector2(x+27,66),Vector2(39,34),flash*.89)
		6: gunner_effect(0,Vector2(x+32,66),Vector2(39,34),flash*.89)
		0,1,2,3,7,11: gunner_effect(0,muzzle,Vector2(39,34),flash*.89)
	var flight := clampf((age-.07)/.52,0,1)
	var projectile := 4 if kind == 2 else (3 if kind == 1 else 1)
	var dimensions := Vector2(56,24) if kind >= 0 else Vector2(44,17)
	if flight > 0 and flight < 1:
		var center := muzzle.lerp(destination,flight)-Vector2(dimensions.x*.22*flight,0)
		gunner_effect(projectile,center,dimensions,minf(1,3*sin(flight*PI))*.92)
	var impact := clampf((age-.51)/.49,0,1)
	var impact_size := (42.0 if kind < 0 else 58.0)*(1.0+.20*impact)
	gunner_effect(5 if kind == 2 else 2,destination,Vector2(impact_size,impact_size*.88),sin(impact*PI)*.84)

func gunner_effect(index: int, center: Vector2, dimensions: Vector2, opacity: float) -> void:
	if opacity > .005:
		draw_texture_rect_region(texture("gunner_effects"),Rect2(center-dimensions*.5,dimensions),
			GUNNER_EFFECTS[index],Color(1,1,1,clampf(opacity,0,1)))

func draw_weapon_pose(file: String, frame: int, center: Vector2, tint: Color, anchors: Array, scale_factor: Vector2) -> void:
	var atlas := texture(file)
	var source := WeaponAnimations.atlas_region(frame,atlas.get_size())
	var anchor: Vector2 = anchors[frame]
	var position := center-(anchor-source.position)*scale_factor
	draw_texture_rect_region(atlas,Rect2(position.round(),source.size*scale_factor),source,tint)

func draw_assassin(fight: Dictionary, x: float, walking: bool, tint: Color) -> void:
	var remaining: float = fight.assassin_strike if not walking or game.s.enemy == null or game.hero_in_range(C.ASSASSIN) else 0.0
	var down := maxf(0,down_age[C.ASSASSIN]) if game.s.assassinHP <= 0 else -1.0
	var frame := WeaponAnimations.assassin(step_clock[C.ASSASSIN],walking,remaining,game.assassin_move,
		maxf(fight.assassin_dodge,fight.assassin_evade),fight.assassin_hurt,down,rise_age[C.ASSASSIN],
		step_settle[C.ASSASSIN] > 0,game.s.enemy != null)
	var pose_scale := Vector2(ASSASSIN_SCALE,ASSASSIN_STRIDE_SCALE_Y if frame < 4 else ASSASSIN_SCALE)
	var age := clampf(1-fight.assassin_strike/.38,0,1)
	var evade := sin(clampf(fight.assassin_evade/.58,0,1)*PI)
	var center := x-6*evade
	var facing := -1.0 if game.ignores_hero(C.ASSASSIN) else 1.0
	var zoom := size/Vector2(320,120)
	if fight.assassin_shadow > 0:
		var phase := clampf(1-fight.assassin_shadow/.42,0,1)
		draw_shadow(game.shadow_from,phase)
		draw_shadow(game.shadow_to,phase)
		tint.a *= smoothstep(0,.61,phase)
	if facing < 0:
		draw_set_transform(Vector2(center*2,0)*zoom,0,Vector2(-zoom.x,zoom.y))
	if evade > .18 and down < 0:
		draw_weapon_pose("assassin_atlas",frame,Vector2(center-7,99),Color("#c68dff39"),ASSASSIN_ANCHORS,pose_scale)
	draw_weapon_pose("assassin_atlas",frame,Vector2(center,99),tint,ASSASSIN_ANCHORS,pose_scale)
	if remaining > 0 and frame in [5,6]:
		var mark := Color(Color("#e1bcff"),sin(age*PI)*.74)
		if game.assassin_move == 2:
			draw_effect(6,Vector2(center+22,72),Vector2(51,43),mark.a)
		else:
			draw_effect(6,Vector2(center+23,69),Vector2(32,23),mark.a*.83)
			draw_line(Vector2(center+19,66),Vector2(center+34,66),mark,1.5)
	if facing < 0:
		draw_set_transform(Vector2.ZERO,0,zoom)
	if evade > .18:
		UI.ensure_fonts()
		draw_string(UI.bold,Vector2(x-24,28-4*evade),"Уворот",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color(Color("#ead1fd"),evade))

func draw_shadow(x: float, phase: float) -> void:
	draw_effect(7,Vector2(x,84-phase*14),Vector2(39+26*phase,43+18*phase),sin(phase*PI)*.85)
	for index in range(10):
		var angle := index*2.4
		var center := Vector2(x+cos(angle)*phase*21,88-sin(angle)*phase*20-phase*20)
		draw_circle(center,7-4*phase,Color(.11,.055,.16,(1-phase)*.75))

func tiled_world(file: String, offset: float, y: float, height: float, tint: Color, zoom: Vector2) -> void:
	var tex := texture(file)
	for i in range(3):
		var x := floorf(-fposmod(offset,192.0)+i*192)
		if (floori(offset/192)+i)%2 == 0:
			draw_texture_rect(tex,Rect2(x,y,192,height),false,tint)
		else:
			draw_set_transform(Vector2(x+192,y)*zoom,0,Vector2(-zoom.x,zoom.y))
			draw_texture_rect(tex,Rect2(0,0,192,height),false,tint)
			draw_set_transform(Vector2.ZERO,0,zoom)

func draw_biome(stage: int) -> void:
	var tex := texture("biomes")
	var scene := C.biome_region(stage,tex.get_size())
	var horizon := floorf(scene.size.y*(.72 if stage < 6 else .64))
	var top := Rect2(scene.position,Vector2(scene.size.x,horizon))
	var ground := Rect2(scene.position+Vector2(0,horizon),Vector2(scene.size.x,scene.size.y-horizon))
	draw_texture_rect_region(tex,Rect2(0,0,320,86),top)
	var offset := fposmod(travel*1.11,320)
	for repeat in range(2):
		draw_texture_rect_region(tex,Rect2(repeat*320-offset,86,320,34),ground)

func draw_enemy(state: Dictionary) -> void:
	for index in range(state.enemies.size()-1,-1,-1):
		var enemy: Dictionary = state.enemies[index]
		var slot := int(enemy.ordinal)
		var x := enemy_x(enemy)
		var species: int = enemy.get("species",state.stage)
		draw_enemy_sprite(enemy,species,x,slot)
		if x < 272:
			if enemy.b:
				bar(x-51,20,enemy_health[slot],enemy_health_trail[slot],104,Color("#bc76ee"),.21)
				draw_boss_alert(enemy,x)
			else:
				bar(x-17+slot*4,22+8*slot,enemy_health[slot],enemy_health_trail[slot],34,Color("#de6877"),.14+slot*.23)
		if enemy.hurt > 0:
			sparks(Vector2(x,66),1-enemy.hurt/.17,Color("#ffdb9c"),5)

func draw_enemy_sprite(enemy: Dictionary, species: int, x: float, slot: int) -> void:
	var source: Rect2 = BOSS_ART[species] if enemy.b else MOB_ART[species]
	var base_height := 66.0 if enemy.b else (29.0 if species in [0,1,4,6] else 43.0)
	var walking: bool = enemy_motion[slot]
	var cycle := visual_time*(14.0 if walking else 4.0)+slot*.8
	var stride := sin(cycle)
	var kind: String = game.enemy_profile(enemy)[0]
	var progress := clampf(1-float(enemy.pose)/.42,0,1)
	var impulse := sin(PI*progress)
	var lift := absf(stride)*(3.0 if walking else 1.0)
	if species in [7,9]:
		lift += 4+2*sin(visual_time*5)
	var height := base_height*(1+stride*(.065 if species == 0 else .025))
	var width := minf(114,height*source.size.aspect())*(1+.07*impulse)
	var step: float = impulse*(-10.0 if kind == "rear" else (-5.0 if kind != "ranged" else 3.0))
	var recoil := 3.0*float(enemy.hurt)/.17
	var tint := Color.WHITE
	var color: Color = ENEMY_COLORS[species]
	if game.boss_charging(enemy):
		tint = tint.lerp(color,.26+.10*sin(visual_time*12))
	draw_texture_rect_region(texture("boss_atlas" if enemy.b else "enemy_atlas"),Rect2(x-width*.5+step+recoil,99-height-lift,width,height),source,tint)
	if enemy.pose <= 0:
		return
	var aim := Vector2(enemy.get("aimX",x-28),74)
	var origin := Vector2(x-width*.24,74-lift)
	color.a = .84*(1-progress)
	if kind == "ranged" or (kind == "rear" and origin.distance_to(aim) > 40):
		var bolt := origin.lerp(aim,minf(progress*1.75,1))
		draw_line(bolt,bolt.move_toward(origin,12),color,2)
		draw_circle(bolt,3.3,color)
	elif kind == "splash":
		draw_arc(Vector2(aim.x,94),9+26*progress,PI,TAU,24,color,2)
		draw_arc(Vector2(aim.x,95),9+34*progress,PI,TAU,24,color.darkened(.29),1.2)
	else:
		draw_arc(Vector2(x-12,74-slot*2),14,2.2,4.0,10,color,2)

func draw_boss_alert(enemy: Dictionary, x: float) -> void:
	var alert: String = game.boss_alert(enemy)
	if alert.is_empty():
		return
	UI.ensure_fonts()
	var width := UI.bold.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+10
	var origin := Vector2(clampf(x-width*.5,4,316-width),29)
	draw_rect(Rect2(origin,Vector2(width,15)),Color("#511422ef"))
	draw_rect(Rect2(origin,Vector2(width,15)),Color("#ff9d67"),false,1)
	draw_string(UI.bold,origin+Vector2(5,11),alert,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#ffda9d"))

func sparks(origin: Vector2, age: float, color: Color, count: int) -> void:
	color.a = 1-age
	for i in range(count):
		var angle := i*2.4
		draw_rect(Rect2(origin+Vector2(cos(angle)*24,sin(angle)*19)*age,Vector2(2,2)),color)

func draw_spell(state: Dictionary, px: float, target_x: float) -> void:
	var enemy := Vector2(target_x,68)
	var staff := Vector2(px+16,priest_height-30)
	var age := clampf(1-state.cast/.7,0,1)
	if state.castKind == 6 and state.bolt > 0 and state.enemy != null:
		var bolt := staff.lerp(enemy,1-state.bolt/.45)
		draw_effect(2,bolt,Vector2(37,18),.86)
	elif state.castKind == 5:
		draw_line(staff,enemy,Color(0.70,.86,1,sin(age*PI)),2)
		draw_effect(2,staff.lerp(enemy,age),Vector2(48,22),sin(age*PI)*.86)
		draw_effect(2,enemy,Vector2(34,24),sin(age*PI)*.65)
		sparks(enemy,age,Color("#d2ebff"),12)

func draw_aura(x: float, age: float, tint: Color) -> void:
	tint.a = sin(age*PI)
	for i in range(3):
		var rise := age*1.35-i*.18
		if rise >= 0 and rise <= 1:
			var center := Vector2(x,95-rise*54)
			var points := PackedVector2Array()
			for step in range(21):
				var angle := step*TAU/20
				points.append(center+Vector2(cos(angle)*(20-5*rise),sin(angle)*4))
			draw_polyline(points,tint,1.5)
