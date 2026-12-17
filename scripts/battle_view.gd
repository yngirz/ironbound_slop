extends Control

const ExpansionSprites = preload("res://assets/expansion_battle.png")
const ExpansionVFX = preload("res://scripts/expansion_vfx.gd")
const ExpansionIcons = preload("res://scripts/expansion_icons.gd")
const ExpansionRig = preload("res://scripts/expansion_rig.gd")

const FLAME_SHADER = preload("res://shaders/noon_flame.gdshader")
const DUO_CELL := Vector2(144,100)
const DUO_FOOT := Vector2(71,95)
const C = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progression.gd")
const UI = preload("res://scripts/ui_style.gd")
const CombatVFX = preload("res://scripts/combat_vfx.gd")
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
const ENEMY_MOTION_CELL := Vector2(128,112)
const ENEMY_HUES := [Color("#8bff33"),Color("#ff962d"),Color("#44e9ff"),Color("#699bff"),Color("#ffe12b"),Color("#eead55"),Color("#ff3f49"),Color("#ff771d"),Color("#f92f52"),Color("#bc49ff")]
const MOTION_CELL := Vector2(192,164)
const MOTION_FOOT := Vector2(96,148)
const ASSASSIN_MOTION_SCALE := .40
const STRIKE_POSES := [1,2,2,3,3,5,7]
const SUPPORT_POSES := [1,4,4,5,5,7,7]
var game
var taskbar_mode := false
var moving_view := false
var textures := {}
var visual_time := 0.0
var charmed_visual_x := -1.0
var charmed_visual_target := -1.0
var charmed_visual_origin := 0.0
var charmed_visual_age := 0.0
var charmed_stride := 0.0
var charmed_walk := 0.0
var travel := 0.0
var down_age := Progress.filled(C.HERO_IDS.size(),-1.0)
var rise_age := Progress.filled(C.HERO_IDS.size(),-1.0)
var priest_height := PRIEST_GROUND
var known_encounter := -1
var known_game: RefCounted
var painted_heroes := Progress.filled(C.HERO_IDS.size(),-1.0)
var painted_enemies := Progress.filled(C.MAX_PACK_SIZE,-1.0)
var hero_motion := Progress.filled(C.HERO_IDS.size(),false)
var guardian_position := Vector2.ZERO
var step_clock := Progress.filled(C.HERO_IDS.size(),0.0)
var step_settle := Progress.filled(C.HERO_IDS.size(),0.0)
var step_destination := Progress.filled(C.HERO_IDS.size(),-1.0)
var step_age := Progress.filled(C.HERO_IDS.size(),0.0)
var assassin_in_shadow := false
var enemy_motion := Progress.filled(C.MAX_PACK_SIZE,false)
var hero_health := Progress.filled(C.HERO_IDS.size(),-1.0)
var hero_health_trail := Progress.filled(C.HERO_IDS.size(),-1.0)
var enemy_health := Progress.filled(C.MAX_PACK_SIZE,-1.0)
var enemy_health_trail := Progress.filled(C.MAX_PACK_SIZE,-1.0)
var hero_level_labels: Array[Label] = []
var simulation_remainder := 0.0
var gait_weight := Progress.filled(C.HERO_IDS.size(),0.0)
var alert_canvas: CanvasLayer
var alert_ink: Node2D
var speech_layer: Node2D
var speech_name: Label
var speech_body: Label
var speech_bounds := Rect2()
var show_dialogue := true
var dialogue_scale := 1.0
const KNEEL = preload("res://assets/chain_kneel.png")
const Trio = preload("res://scripts/trio.gd")
var trio_visibility := 0.0
var moments: Array[Dictionary] = []
var enemy_attack_starts := {}
var duo_actions := {}
var flame_rect: ColorRect
var flame_material: ShaderMaterial

func _ready() -> void:
	add_child(preload("res://scripts/seraph_show.gd").new())
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pet_sprite = Sprite2D.new()
	pet_sprite.name = "PetVisual"
	finek_eyes.shader = preload("res://shaders/finek.gdshader")
	pet_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pet_sprite.hide()
	add_child(pet_sprite)
	finek_voice = UI.strong(UI.label(self,"",Rect2(0,0,96,28),18,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	finek_voice.z_index = 6
	finek_voice.pivot_offset = Vector2(48,14)
	finek_voice.add_theme_constant_override("outline_size",5)
	finek_voice.add_theme_color_override("font_outline_color",Color("#241020"))
	finek_voice.hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for _hero in C.HERO_IDS:
		var level := UI.strong(UI.label(self,"",Rect2(),15,Color("#d4f1ff"),HORIZONTAL_ALIGNMENT_CENTER))
		level.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		level.hide()
		hero_level_labels.append(level)
	flame_rect = ColorRect.new()
	flame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flame_rect.hide()
	flame_material = ShaderMaterial.new()
	flame_material.shader = FLAME_SHADER
	flame_rect.material = flame_material
	add_child(flame_rect)
	alert_canvas = CanvasLayer.new()
	alert_canvas.layer = 100
	add_child(alert_canvas)
	alert_ink = Node2D.new()
	alert_ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	alert_canvas.add_child(alert_ink)
	alert_ink.draw.connect(draw_boss_alerts)
	speech_layer = Node2D.new()
	# A sibling of the clipped battlefield, aligned to the same viewport coordinates.
	get_parent().add_child.call_deferred(speech_layer)
	speech_layer.z_as_relative = false
	speech_layer.z_index = 100
	speech_layer.draw.connect(draw_dialogue)
	speech_name = UI.strong(UI.label(speech_layer,"",Rect2(),15,UI.GOLD))
	speech_body = UI.label(speech_layer,"",Rect2(),19,Color("#fff1d2"))
	for label in [speech_name,speech_body]:
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		label.clip_text = false
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.hide()
	texture("knight_atlas")
	texture("knight_motion")
	texture("hero_motion")
	texture("priest_atlas")
	texture("bg0")
	texture("gunner_atlas")
	texture("assassin_atlas")
	texture("succubus_atlas")
	texture("runemage_atlas")
	texture("lina_atlas")
	texture("klin_atlas")
	texture("archer_atlas")
	texture("swordsman_atlas")
	texture("new_duo_down_atlas")
	texture("hero_down_atlas")
	texture("biomes")
	texture("enemy_atlas")
	texture("boss_atlas")
	texture("enemy_motion")
	texture("boss_motion")
	texture("hero_effects")
	texture("gunner_effects")

func texture(file: String) -> Texture2D:
	if not textures.has(file):
		if file.begins_with("exp"):
			textures[file] = ExpansionIcons.texture(file)
			return textures[file]
		var is_vector := file in C.ASSASSIN_ICONS or file in [
			"runemage_guard","runemage_hunt","runemage_blood","succubus_whip","succubus_heart"]
		var suffix := ".webp" if file.begins_with("lilith_skill_") else (".svg" if is_vector else ".png")
		textures[file] = load("res://assets/" + file + suffix)
	return textures[file]

const SeraphArt = preload("res://scripts/seraph_art.gd")

func _process(delta: float) -> void:
	if game != null and game.seraph.skill == 2:
		var age: float = game.seraph.age
		for ally in game.seraph.victims:
			if game.active(ally):
				down_age[ally] = maxf(0,age-game.seraph.arrivals.get(ally,0.0))
				hero_health[ally] = 0.0
				hero_health_trail[ally] = 0.0
		self_modulate = Color.WHITE.lerp(Color(.78,.68,1.08),smoothstep(0,.35,age)*(1-smoothstep(4.5,5,age)))
		queue_redraw()
		return
	self_modulate = Color.WHITE
	if game == null or get_window().mode == Window.MODE_MINIMIZED or not is_visible_in_tree():
		return
	sync_visual_encounter()
	if not game.s.paused:
		visual_time += delta
		trio_visibility=move_toward(trio_visibility,0.0 if game.s.enemy==null else 1.0,delta*3.5)
		var scroll := 1.0 if is_marching() else 0.0
		if game.s.enemy != null and not game.training_targets and game.s.cycle <= game.ENTRY_TIME:
			scroll = smoothstep(210.0,370.0,enemy_x(game.s.enemy))
		if scroll > 0.0:
			travel = fposmod(travel+delta*68*game.route_speed()*scroll,192000.0)
		for key in game.effects:
			var rate := 1.0
			if key == "swing" and game.knight_attack_kind == KnightAnimation.SWORD:
				rate = game.animation_rates.get(C.KNIGHT,1.0)
			elif key == "assassin_strike" and game.assassin_move < 0:
				rate = game.animation_rates.get(C.ASSASSIN,1.0)
			game.effects[key] = maxf(0,game.effects[key]-delta*rate)
		for hero in range(C.HERO_IDS.size()):
			update_pose_clock(hero,delta)
		update_positions(delta)
		update_guardian(delta)
		var traveling := is_marching()
		for hero in range(C.HERO_IDS.size()):
			var target := 1.0 if traveling or hero_motion[hero] else 0.0
			gait_weight[hero] = lerpf(gait_weight[hero],target,1.0-exp(-delta*15.0))
		update_charmed_visual(delta)
		update_pet_visual(delta)
		update_duo_actions(delta)
		update_enemy_attack_clocks()
		advance_moments(delta)
		update_health_tracks(delta)
	update_flame()
	queue_redraw()
	alert_ink.queue_redraw()
	if speech_layer.is_inside_tree():
		speech_layer.global_position = global_position
		speech_layer.scale = Vector2.ONE*dialogue_scale
		speech_layer.queue_redraw()

func _exit_tree() -> void:
	if moving_view:
		return
	ExpansionVFX.veil=null
	ExpansionVFX.halo=null
	if is_instance_valid(speech_layer):
		speech_layer.queue_free()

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

func update_charmed_visual(delta: float) -> void:
	if game.charmed.is_empty():
		charmed_visual_x = -1.0
		charmed_visual_target = -1.0
		charmed_visual_age = 0.0
		return
	var target: float = game.charmed.x
	if charmed_visual_x < 0.0:
		charmed_visual_x = target
		charmed_visual_target = target
		charmed_visual_origin = target
		charmed_visual_age = game.STEP
		return
	if not is_equal_approx(target,charmed_visual_target):
		charmed_visual_origin = charmed_visual_x
		charmed_visual_target = target
		charmed_visual_age = 0.0
	charmed_visual_age = minf(game.STEP,charmed_visual_age+delta)
	var previous_x := charmed_visual_x
	charmed_visual_x = lerpf(charmed_visual_origin,charmed_visual_target,clampf(charmed_visual_age/game.STEP,0.0,1.0))
	var distance := absf(charmed_visual_x-previous_x)
	charmed_stride += distance*.58
	charmed_walk = move_toward(charmed_walk,1.0 if distance > .05 else 0.0,delta*9)


func update_positions(delta: float) -> void:
	var hovering: bool = game.active(C.PRIEST) and game.s.priestHP > 0
	var hover_height := PRIEST_HOVER if hovering else PRIEST_GROUND
	priest_height = move_toward(priest_height,hover_height,24.0*delta)
	var marching := is_marching()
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
		if game.chained(hero):
			hero_motion[hero]=false
			continue
		var target: float = game.hero_x(hero)
		var previous: float = painted_heroes[hero]
		if previous < 0:
			previous = target
		var striking: bool = hero == C.KNIGHT and game.effects.swing > 0
		if game.s.enemy == null and (striking or not marching):
			target = previous
		if hero == C.ASSASSIN and shadow_changed:
			previous = target
			step_destination[hero] = -1.0
		var gap := absf(previous-target)
		var distance: float = game.hero_move_speed(hero)*1.55*delta
		if hero == C.PRIEST:
			distance = minf(PRIEST_GLIDE_SPEED*game.movement_multiplier(),gap*12.0)*delta
		if hero != C.PRIEST:
			painted_heroes[hero] = update_weapon_position(hero,previous,target,marching,delta)
			continue
		var moving := gap > .5
		if hero == C.PRIEST:
			if hero_motion[hero] and not moving:
				step_settle[hero] = .11
			else:
				step_settle[hero] = maxf(0.0,step_settle[hero]-delta)
		hero_motion[hero] = moving
		painted_heroes[hero] = move_toward(previous,target,distance)
	for enemy: Dictionary in game.s.enemies:
		var slot: int = enemy.ordinal
		var target: float = game.enemy_x(enemy)
		var previous: float = game.enemy_previous_x.get(slot,target)
		enemy_motion[slot] = absf(previous-target) > .5
		painted_enemies[slot] = lerpf(previous,target,clampf(simulation_remainder/game.STEP,0,1))

func is_marching() -> bool:
	if game.s.starterPending or game.hero_channeling(C.NOON) or game.hero_channeling(C.SAMURAI) or game.s.enemy != null or game.s.rest > 0 or game.s.done or (game.s.stage == 9 and not game.s.abyss):
		return false
	for moment in moments:
		if moment.kind == "enemy_hit" and moment.fatal and moment.age < moment.delay:
			return false
	for moment: Dictionary in game.presentation_events:
		if moment.kind == "enemy_hit" and moment.fatal and moment.encounter == game.encounter_serial and game.s.time-moment.time <= .30:
			return false
	return true

func update_weapon_position(hero: int, previous: float, target: float, marching: bool, delta: float) -> float:
	var gap := absf(previous-target)
	var position := target
	if marching or game.s.enemy == null:
		step_destination[hero] = -1.0
		if gap >= .25:
			var limit: float = game.hero_move_speed(hero)*1.55*delta
			position = move_toward(previous,target,minf(limit,gap*(1.0-exp(-24.0*delta))))
	else:
		# Interpolate across one combat tick so sequential position samples form a continuous run.
		if not is_equal_approx(step_destination[hero],target):
			step_destination[hero] = target
			step_age[hero] = 0.0
		step_age[hero] += delta
		position = move_toward(previous,target,minf(game.hero_move_speed(hero)*1.5*delta,gap*(1.0-exp(-31.0*delta))))
	var moved := absf(position-previous)
	var was_running: bool = hero_motion[hero]
	var following_sample: bool = game.s.enemy != null and was_running and step_age[hero] <= game.STEP+.025
	var threshold := 1.4 if was_running else 3.2
	var running: bool = game.s[game.hp_key(hero)] > 0 and (marching or gap >= threshold or following_sample or (was_running and gap>.65))
	hero_motion[hero] = running
	if running:
		var phase_delta: float = delta*game.movement_multiplier() if marching else minf(delta*1.45,moved*.011) if hero>=19 else minf(delta*1.65,moved*.020)
		step_clock[hero] += phase_delta
		step_settle[hero] = 0.0
	elif was_running:
		step_settle[hero] = WeaponAnimations.SETTLE_TIME
	else:
		step_settle[hero] = maxf(0,step_settle[hero]-delta)
		if hero<19:step_clock[hero] += delta
	return position

func aura_center(hero: int) -> Vector2:
	var y := 73.0
	if hero == C.PRIEST:
		y = priest_height-26.0
	elif hero == C.Expansion.MOTH and game.new_action.get(hero,{}).get("kind",-1) == 56:
		var action: Dictionary = game.new_action[hero]
		y -= 12.0*sin(PI*clampf(action_age(hero,action)/action.duration,0,1))
	return Vector2(hero_x(hero)+hero_recoil(hero),y)

func update_guardian(delta: float) -> void:
	if game.expansion.guardian_until <= game.s.time:
		guardian_position = Vector2.ZERO
		return
	var ally: int = game.lowest_living_hero()
	if ally < 0:
		return
	var target := aura_center(ally)+Vector2(-16+cos(visual_time*2.7)*5,-10+sin(visual_time*3.6)*4)
	guardian_position = target if guardian_position == Vector2.ZERO else guardian_position.lerp(target,1.0-exp(-delta*20.0))

func hero_x(hero: int) -> float:
	var position: float = painted_heroes[hero]
	return position if position >= 0 else game.hero_x(hero)

func enemy_x(enemy: Dictionary) -> float:
	var position: float = painted_enemies[enemy.ordinal]
	return position if position >= 0 else game.enemy_x(enemy)

func update_health_tracks(delta: float) -> void:
	for hero in range(C.HERO_IDS.size()):
		if not game.active(hero):
			hero_health[hero] = -1.0
			hero_health_trail[hero] = -1.0
			continue
		var target := clampf(game.s[game.hp_key(hero)]/game.stats(hero).health,0,1)
		ease_health(hero_health,hero_health_trail,hero,target,delta)
	for enemy in game.s.enemies:
		var health: float = enemy.hp
		for moment in moments:
			if moment.kind == "enemy_hit" and moment.enemy.ordinal == enemy.ordinal and moment.age < moment.delay:
				health += moment.damage
		ease_health(enemy_health,enemy_health_trail,enemy.ordinal,clampf(health/enemy.max,0,1),delta)

func sync_visual_encounter() -> void:
	if known_game != game or known_encounter != game.encounter_serial:
		guardian_position = Vector2.ZERO
		known_game = game
		known_encounter = game.encounter_serial
		moments.clear()
		enemy_attack_starts.clear()
		painted_enemies.fill(-1.0)
		enemy_health.fill(-1.0)
		enemy_health_trail.fill(-1.0)

func advance_moments(delta: float) -> void:
	sync_visual_encounter()
	for index in range(moments.size()-1,-1,-1):
		var moment := moments[index]
		moment.age += delta
		if game.s.enemy==null and moment.kind=="expansion_fx" and moment.hero>=19 and moment.phase!="shatter":
			moment.fade=maxf(0,moment.get("fade",1.0)-delta*3.5)
			if moment.fade<=0:
				moments.remove_at(index)
				continue
		if moment.age > moment.delay + float(moment.lifetime):
			moments.remove_at(index)
	for moment: Dictionary in game.presentation_events:
		if moment.encounter != known_encounter or game.s.time-moment.time > .30:
			continue
		moment.age = 0.0
		moment.delay = 0.0
		match moment.kind:
			"expansion_fx": moment.lifetime = moment.duration
			"expansion_shot":
				moment.delay = moment.windup
				moment.lifetime = moment.duration
			"cast": moment.lifetime = .82
			"heal", "block", "relic_revive": moment.lifetime = .78
			"enemy_hit": moment.lifetime = .54 if moment.heavy or moment.fatal or moment.piercing else .34
			_: moment.lifetime = .34
		if moment.kind == "enemy_hit":
			var source: int = moment.from
			var enemy: Dictionary = moment.enemy
			moment.contact = Vector2(enemy_x(enemy),70 if enemy.b else 77)
			if source in [C.GUNNER,C.ARCHER]:
				var tip := Vector2(22,67) if source == C.ARCHER else gunner_muzzle(moment.attack)
				moment.origin = tip+Vector2(hero_x(source),0)
				var speed := 470.0 if source == C.ARCHER else 850.0
				moment.delay = projectile_time(source,moment.origin,moment.contact,speed,.28)
			elif source == C.SWORDSMAN:
				moment.delay = .72*.28
			elif source == C.KNIGHT:
				moment.delay = .095 if moment.attack == KnightAnimation.BASH else .185
			elif source in [C.RUNEMAGE,C.LINA] and not moment.piercing:
				moment.origin = Vector2(hero_x(source)+(15 if source == C.RUNEMAGE else 10),65 if source == C.RUNEMAGE else 68)
				moment.delay = projectile_time(source,moment.origin,moment.contact,530.0,.23)
		elif moment.kind == "priest_bolt":
			moment.from = C.PRIEST
			moment.magic = true
			moment.origin = Vector2(hero_x(C.PRIEST)+16,priest_height-30)
			moment.delay = moment.duration
			moment.lifetime = 0.0
		if moments.size() >= 64:
			moments.pop_front()
		moments.append(moment)
	game.presentation_events.clear()

func projectile_time(hero: int, origin: Vector2, target: Vector2, speed: float, maximum: float) -> float:
	var actor_x := hero_x(hero)
	var inside_weapon := target.x >= actor_x-6.0 and target.x <= origin.x+8.0
	return 0.0 if inside_weapon else minf(maximum,maxf(0,origin.distance_to(target)-10.0)/speed)

func hero_recoil(hero: int) -> float:
	if game.chained(hero):return 0.0
	for index in range(moments.size()-1,-1,-1):
		var moment := moments[index]
		if moment.get("hero",-1) == hero and moment.kind in ["hero_hit","dodge"]:
			var age := clampf(moment.age/.20,0,1)
			var distance := 6.5 if moment.kind == "dodge" or moment.get("heavy",false) else 2.8
			return -distance*sin(PI*sqrt(age))
	return 0.0

func enemy_recoil(slot: int) -> float:
	for index in range(moments.size()-1,-1,-1):
		var moment := moments[index]
		if moment.kind != "enemy_hit" or int(moment.enemy.ordinal) != slot or moment.age < moment.delay:
			continue
		var age := clampf((moment.age-moment.delay)/.18,0,1)
		return (5.0 if moment.heavy else 2.4)*sin(PI*sqrt(age))
	return 0.0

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

const PET_ATLASES := [preload("res://assets/pet_0_generated.png"),preload("res://assets/pet_1_generated.png"),preload("res://assets/pet_2_generated.png")]
const PET_CELLS := [40,48,40]
const PET_ALIGNED := [preload("res://assets/pet_0_aligned.png"),null,preload("res://assets/pet_2_aligned.png")]
const PET_SWORD := preload("res://assets/pet_sword_detailed.png")
var pet_sprite: Sprite2D
const PET_IDLE := [[0,1,2,3,4,5,6,5,4,3,2,1],[0,1,2,3,2,1],[0,1,2,3,11,10]]
const PET_ATTACK := [[7,8,9,10,11],[4,5,6,7,8,9,10,11],[4,5,6,7,8,9,10,11]]
var pet_visual_x := -1.0
var pet_visual_id := -1
var finek_eyes := ShaderMaterial.new()
var finek_walk := false
var finek_voice: Label
var finek_idle := 0.0
var finek_clock := 0.0
var pet_visual_clock := 0.0
var pet_attack_clock := 10.0
var pet_attack_start := -1.0
var pet_attack_fx := {}
var pet_visual_y := 56.0

func update_pet_visual(delta: float) -> void:
	var pet: int = game.pet_active()
	var living: Array = game.living_party()
	if pet < 0 or living.is_empty() or game.s.rest > 0:
		pet_visual_x = -1.0
		pet_visual_id = -1
		pet_attack_fx.clear()
		pet_attack_start = -1.0
		return
	var rear := 320.0
	for hero: int in living:
		rear = minf(rear,hero_x(hero))
	var target := clampf(rear-21.0,14.0,302.0)
	if pet == game.FINEK:
		if game.party_position(C.NOON) >= 0:
			target = clampf(hero_x(C.NOON)-16.0,23.0,297.0)
		var walk := is_marching() or (pet_visual_id == pet and absf(target-pet_visual_x)>2.0)
		if walk != finek_walk or pet_visual_id != pet:
			finek_clock = 0.0
		finek_walk = walk
		finek_clock += delta
		if pet_visual_id != pet:
			finek_idle = 0.0
		if not walk:
			finek_idle += delta
	if pet != pet_visual_id or pet_visual_x < 0.0:
		pet_visual_x = target
		pet_visual_id = pet
		pet_attack_start = -1.0
		pet_attack_fx.clear()
		pet_visual_clock = 0.0
	pet_visual_x = lerpf(pet_visual_x,target,1.0-exp(-9.0*delta))
	pet_visual_clock += delta
	pet_visual_y = 56.0+sin(pet_visual_clock*2.7)*3.1
	var fx: Dictionary = game.pet_fx
	if not fx.is_empty() and int(fx.pet) == pet and not is_equal_approx(float(fx.start),pet_attack_start):
		pet_attack_start = float(fx.start)
		pet_attack_clock = 0.0
		pet_attack_fx = fx.duplicate()
		pet_attack_fx.from = pet_visual_x
	else:
		pet_attack_clock += delta
	if pet_attack_clock > 1.0:
		pet_attack_fx.clear()

static func finek_pose(clock: float, walking: bool) -> int:
	if walking:
		return int(clock*11.0)%8
	var t := fmod(clock,18.0)
	if t >= 3.8 and t < 5.2:
		return [8,8,12,13,14,14,14,13,15,15,8,8,8,8][clampi(int((t-3.8)*10),0,13)]
	if t >= 6.0 and t < 9.0:
		return [20,21,20,21,22,23,22,21][int((t-6.0)*5.5)%8]
	if t >= 10.0 and t < 16.0:
		return 24+clampi(int(minf(t-10.0,16.0-t)*3.0),0,3)
	var blink := fmod(t,2.7)
	if blink > 2.45:
		return [17,18,17,19][mini(3,int((blink-2.45)*16))]
	return 16

func finek_call(px: float, zoom: Vector2) -> void:
	if not is_instance_valid(finek_voice) or finek_walk:
		return
	var meow := fmod(finek_idle,18.0)-4.0
	var purr := fmod(finek_idle,36.0)-11.0
	var happy: bool = game.party_position(C.NOON) >= 0 and purr >= 0 and purr < 2.2
	if not happy and (meow < 0 or meow >= 1.25):
		return
	var t := purr/2.2 if happy else meow/1.25
	finek_voice.text = "♥ Мур-р-р" if happy else "Мяу!"
	finek_voice.add_theme_color_override("font_color",Color("#ffacb9") if happy else Color("#ffdf76"))
	finek_voice.modulate.a = minf(1.0,minf(t*9.0,(1.0-t)*5.0))
	finek_voice.scale = Vector2.ONE*(1.0+.12*sin(t*TAU*(5 if happy else 2)))
	finek_voice.position = Vector2(clampf((px+15)*zoom.x,52,size.x-52),(71.0-10*t)*zoom.y)-finek_voice.pivot_offset
	finek_voice.show()

func draw_pet() -> void:
	if is_instance_valid(finek_voice):
		finek_voice.hide()
	if is_instance_valid(pet_sprite):
		pet_sprite.hide()
	var pet: int = game.pet_active()
	var living: Array = game.living_party()
	if pet < 0 or living.is_empty() or game.s.rest > 0:
		return
	var rear := 320.0
	for hero: int in living:
		rear = minf(rear,hero_x(hero))
	var px := pet_visual_x if pet_visual_x >= 0.0 and pet_visual_id == pet else clampf(rear-21.0,14.0,302.0)
	pet_sprite.z_index = 5 if pet == game.FINEK else 0
	pet_sprite.material = finek_eyes if pet == game.FINEK else null
	if pet == game.FINEK:
		var pose := finek_pose(finek_clock if finek_walk else finek_idle,finek_walk)
		var cat := preload("res://assets/finek_rest.png") if pose >= 16 else preload("res://assets/pet_finek.png")
		var cell := cat.get_size()/4.0
		var side := 35.0 if pose >= 16 and pose < 24 else 46.0
		pose %= 16
		var scale_xy := size/Vector2(320,120)
		pet_sprite.texture = cat
		pet_sprite.region_enabled = true
		pet_sprite.region_rect = Rect2(Vector2(pose%4,pose/4)*cell,cell)
		pet_sprite.rotation = 0.0
		pet_sprite.position = Vector2(maxf(px,23.0),86.0)*scale_xy
		pet_sprite.scale = Vector2.ONE*side*scale_xy/cell
		finek_call(px,scale_xy)
		pet_sprite.show()
		return
	var center := Vector2(px,pet_visual_y)
	var fx: Dictionary = pet_attack_fx
	var age := pet_attack_clock
	var delay := .3
	var destination := Vector2.ZERO
	if not fx.is_empty() and int(fx.pet) == pet:
		delay = float(fx.delay)
		destination = Vector2(float(fx.to),73.0)
	var attacking := not fx.is_empty() and age >= 0.0 and age < delay+.32
	# A rigid sword never swaps drawn frames: its position and rotation are continuous.
	# Bat and wisp use aligned body anchors plus gentle, continuous deformation.
	var angle := sin(pet_visual_clock*1.7)*.035
	var art_size := Vector2(26,60) if pet == 1 else Vector2(38,38)
	var frame := 0
	if pet == 1:
		if attacking:
			var fraction := clampf(age/(delay+.32),0.0,1.0)
			var travel_weight := sin(fraction*PI)
			center = center.lerp(destination-Vector2(7,15),travel_weight)
			angle += sin(fraction*TAU)*.75*travel_weight
	else:
		var cycle := pet_visual_clock*(9.0 if pet == 0 else 6.0)
		var sequence: Array = PET_IDLE[pet]
		# No attack-frame projectile duplication or irregular body shifts.
		frame = sequence[posmod(floori(cycle),sequence.size())]
		if attacking and pet == 0:
			frame = 7 if age < delay else frame
		var breath := sin(pet_visual_clock*(8.0 if pet == 0 else 4.0))
		art_size *= Vector2(1.0+.035*breath,1.0-.025*breath)
		if attacking:
			var pulse := sin(clampf(age/(delay+.32),0.0,1.0)*PI)
			art_size *= 1.0+.065*pulse
	var zoom := size/Vector2(320,120)
	if not is_instance_valid(pet_sprite):
		return
	pet_sprite.visible = true
	pet_sprite.position = center*zoom
	pet_sprite.rotation = angle
	if pet == 1:
		pet_sprite.texture = PET_SWORD
		pet_sprite.region_enabled = false
		pet_sprite.scale = art_size*zoom/PET_SWORD.get_size()
	else:
		pet_sprite.texture = PET_ALIGNED[pet]
		pet_sprite.region_enabled = true
		pet_sprite.region_rect = Rect2(frame*64,0,64,64)
		pet_sprite.scale = art_size*zoom/Vector2(40,40)
	if attacking:
		var color: Color = game.PET_COLORS[pet]
		if pet != 1 and age < delay:
			var origin := Vector2(float(fx.from),55.0)
			var t := clampf(age/delay,0.0,1.0)
			var point := origin.lerp(destination,t)+Vector2(0,-sin(t*PI)*9)
			for i in range(4):
				var trail := point.lerp(origin,i*.045)
				draw_circle(trail,3.8-i*.65,Color(color,.20+(3-i)*.12))
			draw_circle(point,2.7,color)
			draw_circle(point-Vector2(1,1),1.2,Color("#edfff4"))
		elif age >= delay:
			var t := clampf((age-delay)/.32,0.0,1.0)
			if pet == 1:
				draw_arc(destination,9+10*t,-1.7,1.2,15,Color(color,1.0-t),2,true)
			else:
				draw_arc(destination,3+12*t,0,TAU,16,Color(color,.85*(1.0-t)),1.5,true)
				for i in range(6):
					var point := destination+Vector2.from_angle(i*TAU/6)*(3+12*t)
					draw_circle(point,1.4,Color(color,1.0-t))

func chain_time() -> float:
	var left:float=game.expansion.trio.curse-game.s.time
	return left if game.s.enemy!=null else minf(left,.34*trio_visibility)

func kneel(hero:int,x:float,age:float,tint:Color) -> void:
	if hero == 22:
		SeraphArt.ground(self,x,false,true,tint)
		return
	var pose:=13 if age<.13 or age>Trio.CURSE_DURATION-.10 else 14
	match hero:
		C.KNIGHT:draw_knight_frame(pose,x,tint)
		C.PRIEST:
			var atlas:=texture("priest_atlas")
			var region:=PriestAnimation.atlas_region(pose,atlas.get_size())
			var anchor:Vector2=PriestAnimation.ANCHORS[pose]
			draw_texture_rect_region(atlas,Rect2(Vector2(x,100)-(anchor-region.position)*.22,region.size*.22),region,tint)
		C.GUNNER:draw_weapon_pose("gunner_atlas",pose,Vector2(x,99),tint,GUNNER_ANCHORS,Vector2.ONE*GUNNER_SCALE)
		C.ASSASSIN:draw_weapon_pose("assassin_atlas",pose,Vector2(x,99),tint,ASSASSIN_ANCHORS,Vector2.ONE*ASSASSIN_SCALE)
		_:
			if hero<10:
				draw_defeated_hero(hero,x,true,tint)
			else:
				var index:=hero-10
				draw_texture_rect_region(KNEEL,Rect2(x-40,51,80,50),Rect2(index%4*160,index/4*100,160,100),tint)

var combat_fx := true
var synergy_fx := true

func _draw() -> void:
	if game == null:
		return
	var zoom := size / Vector2(320,120)
	draw_set_transform(Vector2.ZERO,0,zoom)
	var state: Dictionary = game.s
	var z := 9 if state.abyss else int(state.stage)
	var walking := is_marching()
	if taskbar_mode:
		draw_strip_route(z)
	else:
		draw_rect(Rect2(0,0,320,120),Color("#221d2e"))
		# All drawing uses the original 320×120 battlefield coordinates.
		if z < 2:
			tiled_world("bg0",travel*.27,-48,192,BACKDROP[z],zoom)
		else:
			draw_biome(z)
		draw_route(z)
	var fight: Dictionary = game.effects
	var lineup: Array = state.partySlots
	for hero in range(hero_level_labels.size()):
		hero_level_labels[hero].visible = hero in lineup
	if state.enemy != null:
		var b=game.expansion.trio
		if b.statue>state.time:
			ExpansionVFX.Gold.statue(self,ExpansionVFX,b.statue_x,b.boss,b.model,b.statue-state.time)
		draw_enemy(state)
	draw_fading_enemies()
	draw_pet()
	if synergy_fx:
		draw_synergy_field()
	var curse_time:=chain_time()
	if curse_time>0:
		if game.active(21) and state.aureliaHP>0:
			ExpansionVFX.Gold.aura(self,ExpansionVFX,aura_center(21),visual_time,curse_time)
		for ally in game.living_party():
			if ally!=21:
				ExpansionVFX.Gold.seal(self,ExpansionVFX,Vector2(aura_center(ally).x,100),visual_time,curse_time)
	if not game.charmed.is_empty():
		draw_charmed(game.charmed)
	if not game.charmed_fade.is_empty():
		draw_charmed_fade(game.charmed_fade)
	for slot in range(C.PARTY_LIMIT):
		var hero: int = lineup[slot]
		if hero < 0:
			continue
		var x := hero_x(hero)+hero_recoil(hero)
		var knocked_out: bool = state[game.hp_key(hero)] <= 0
		var tint := Color("#8b8295aa") if knocked_out else Color.WHITE
		if game.expansion.trio.is_copy(hero):
			knocked_out=false
			tint=Color("#8cdfff")
			ExpansionVFX.stamp(self,14,Vector2(x,77),49,49,.78,visual_time)
		var moving: bool = (walking or hero_motion[hero]) and not knocked_out
		var gait: float = gait_weight[hero] if not knocked_out else 0.0
		var cycle: float = step_clock[hero]*TAU*1.7
		var local_pose := Transform2D(0.0,Vector2(0,-gait*absf(sin(cycle))*.75))
		if knocked_out or hero >= C.Expansion.FIRST:
			local_pose = Transform2D.IDENTITY
		draw_set_transform_matrix(Transform2D(0.0,zoom,0.0,Vector2.ZERO)*local_pose)
		var chain_age:=Trio.CURSE_DURATION-curse_time
		if game.chained(hero) and not knocked_out:
			draw_set_transform(Vector2.ZERO,0,zoom)
			kneel(hero,x,chain_age,tint)
			continue
		match hero:
			C.KNIGHT: draw_knight(state,fight,x,moving,tint)
			C.PRIEST: draw_priest(state,fight,x,moving,tint)
			C.GUNNER: draw_gunner(state,fight,x,hero_motion[hero],tint)
			C.ASSASSIN: draw_assassin(fight,x,hero_motion[hero],tint)
			C.SUCCUBUS,C.RUNEMAGE,C.LINA,C.KLIN,C.ARCHER,C.SWORDSMAN: draw_new_hero(hero,x,moving,knocked_out,tint)
			C.NOON,C.SAMURAI: draw_noon_or_ren(hero,x,moving,knocked_out,tint)
			_: draw_expansion_hero(hero,x,moving,knocked_out,tint)
	draw_set_transform(Vector2.ZERO,0,zoom)
	var linked: Array = game.lina_link_members()
	if linked.size() > 1:
		var tint := Color("#ffd68c")
		tint.a = clampf(game.lina_link_time*2.0,0.0,1.0)*.82
		var origin := Vector2(hero_x(C.LINA),68)
		for ally: int in linked:
			if ally == C.LINA:
				continue
			var target := Vector2(hero_x(ally),68)
			var thread := PackedVector2Array()
			for i in range(13):
				var t := i/12.0
				thread.append(origin.lerp(target,t)+Vector2(0,-sin(t*PI)*12))
			draw_polyline(thread,Color(tint,tint.a*.28),3,true)
			draw_polyline(thread,tint,1,true)
			draw_circle(thread[4+int(game.s.time*8)%8],1.6,tint,true,-1,true)
	for slot in range(C.PARTY_LIMIT):
		var hero: int = lineup[slot]
		if hero >= 0:
			draw_hero_bar(hero,slot,lineup)
			if state[game.hp_key(hero)] > 0:
				draw_status_icons(hero_statuses(hero,state),hero_x(hero),102+slot%2*8)
	draw_hero_aura(game.heal_fx_target,fight.heal,.82,Color("#6dff89"))
	draw_hero_aura(state.blessTarget,fight.blessing,.70,Color("#ffab3a"))
	draw_hero_aura(C.ASSASSIN,fight.assassin_dodge,.6,Color("#be93ee"))
	if combat_fx:
		draw_combat_moments()
		ExpansionVFX.sustain(self,game,visual_time)
	for foe: Dictionary in state.enemies:
		var x := enemy_x(foe)
		if x > -14.0 and x < 334.0:
			draw_status_icons(enemy_statuses(foe),x,102+int(foe.ordinal)%2*8)
	if not game.charmed.is_empty():
		draw_status_icons([["succubus_heart",game.charmed.time],["succubus_whip",game.charmed.buff]],game.charmed.x,110)

func draw_synergy_field() -> void:
	if game.active_synergies().is_empty():
		return
	var members: Array = game.s.partySlots.slice(0,game.party_capacity()).filter(func(hero): return game.available(hero))
	if members.size() < 2:
		return
	var positions: Array[float] = []
	for hero: int in members:
		positions.append(hero_x(hero))
	positions.sort()
	var pulse := .5+.5*sin(visual_time*2.6)
	var haze := C.SYNERGY_COLOR
	haze.a = .12+.10*pulse
	var beam := C.SYNERGY_COLOR
	beam.a = .42+.30*pulse
	draw_line(Vector2(positions[0],96),Vector2(positions[-1],96),haze,5.0,true)
	draw_line(Vector2(positions[0],96),Vector2(positions[-1],96),beam,1.25,true)
	for x: float in positions:
		draw_arc(Vector2(x,96),5.0+1.5*pulse,0.0,TAU,18,beam,1.2,true)
		draw_circle(Vector2(x,96),1.4,Color("#ffd09a"))

func hero_statuses(hero: int, state: Dictionary) -> Array:
	var result := []
	var time: float = state.time
	var trio=game.expansion.trio
	if trio.curse>time and hero!=21:result.append(["exp21_0",trio.curse-time])
	if trio.bond>time:result.append(["exp19_0",trio.bond-time])
	if hero==21 and trio.coins:result.append(["exp21_3",2.0,trio.coins])
	if hero==20 and trio.total():result.append(["exp20_2",2.0,trio.total()])
	var extra: Dictionary = game.expansion.hero_effects.get(hero,{})

	if extra.get("shield",0.0) > 0.0:
		result.append(["exp%d_3" % int(extra.owner),extra.shield_until-time])
	if extra.get("pollen",0) > 0:
		result.append(["exp18_0",2.0,extra.pollen])
	if extra.get("cocoon",0.0) > time:
		result.append(["exp18_1",extra.cocoon-time])
	if hero in game.expansion.link:
		result.append(["exp13_0",game.expansion.link_until-time])
	if game.expansion.blessing_until > time:
		result.append(["exp13_2",game.expansion.blessing_until-time])
	if hero == C.Expansion.EXECUTIONER and game.expansion.rage >= 10:
		result.append(["exp15_3",2.0,int(game.expansion.rage/10)])
	if hero == C.Expansion.QUEEN and game.expansion.bones >= 10:
		result.append(["exp17_3",2.0,int(game.expansion.bones/10)])
	if hero == C.Expansion.HARLEQUIN and game.expansion.madness > 0:
		result.append(["exp16_3",2.0,game.expansion.madness])
	if hero == C.KNIGHT:
		result.append(["newtalent7",state.ward])
	if state.blessTarget == hero:
		result.append(["newtalent11",state.bless])
	if hero == C.ASSASSIN:
		result.append_array([["assassin_dodge",state.dodgeBuff],["assassin_backstab",state.shadowTime]])
	if game.rune_guard.get("hero",-1) == hero:
		result.append(["runemage_guard",game.rune_guard.time])
	if hero in game.lina_link_members():
		result.append(["lina_thread",game.lina_link_time])
	if game.lina_echo.get("hero",-1) == hero:
		result.append(["lina_echo",game.lina_echo.time])
	if hero == C.KLIN:
		if game.klin_shield() > 0.0:
			result.append(["klin_field",99.0])
		result.append_array([["klin_projector",state.klinGuard],["klin_frame",state.klinReboot]])
	if hero == C.SWORDSMAN:
		result.append(["swordsman_guard",game.sword_guard])
	if hero == C.NOON:
		result.append(["noon_rage",game.noon_rage])
	return result

func enemy_statuses(enemy: Dictionary) -> Array:
	var result := [["newtalent5",enemy.stun],["succubus_whip",enemy.get("whip_mark",0.0)],
		["samurai_bleed",enemy.get("bleed_time",0.0),enemy.get("bleed_stacks",0)],["noon_ball",enemy.get("burn_time",0.0)]]
	var mark_state: Dictionary = game.expansion.enemy_effects.get(int(enemy.ordinal),{})
	var time: float = game.s.time
	if enemy.get("cross",0)>time:result.append(["exp19_1",enemy.cross-time])
	if enemy.get("brand",0)>time:result.append(["exp19_0",enemy.brand-time])
	if enemy.get("fragile",0)>time:result.append(["exp21_2",enemy.fragile-time])
	if enemy.get("crack",0)>0:result.append(["exp21_19",2.0,enemy.crack])
	if mark_state.get("marks",0) > 0:
		result.append(["exp12_3",2.0,mark_state.marks])
	for bit in range(3):
		if (int(mark_state.get("seals",0)) & (1 << bit)) != 0:
			result.append(["exp14_%d" % bit,mark_state.seal_until-time])
	for status in [["root","exp17_1"],["slow","exp17_1"],["exposed","exp16_1"],["card_bleed","exp16_3"]]:
		if mark_state.get(status[0],0.0) > time:
			result.append([status[1],mark_state[status[0]]-time])
	for mark in [[game.hunt_mark,"runemage_hunt"],[game.blood_mark,"runemage_blood"],[game.lina_slow,"lina_knot"]]:
		if mark[0].get("target",-1) == enemy.ordinal:
			result.append([mark[1],mark[0].time])
	return result

func draw_status_icons(effects: Array, x: float, y: float) -> void:
	var visible_effects := effects.filter(func(entry): return entry[1] > 0.0)
	var left := clampf(x-visible_effects.size()*4.5,2.0,318.0-visible_effects.size()*9)
	for entry: Array in visible_effects:
		var fade := 1.0 if entry[1] > 1.5 else .65+.35*cos(visual_time*TAU*2.0)
		var rect := Rect2(roundf(left),y,8,8)
		draw_rect(rect,Color(Color("#1b1122"),fade))
		draw_rect(rect,Color(Color("#baa378"),fade*.88),false,.7)
		var art := texture(entry[0])
		if art:
			draw_texture_rect(art,rect.grow(-.8),false,Color(1,1,1,fade))
		if entry.size() > 2 and int(entry[2]) > 1:
			draw_rect(Rect2(rect.end.x-3,rect.end.y-2,2,1.3),Color(Color("#ff8bad"),fade))
		left += 9.0

func draw_dialogue() -> void:
	var speech: Dictionary = game.dialogue.line
	if not show_dialogue or speech.is_empty() or not game.active(speech.hero) or game.living_party().size() < 2:
		speech_name.hide()
		speech_body.hide()
		speech_bounds = Rect2()
		return
	var scale := size/Vector2(320,120)/dialogue_scale
	var view_size := get_viewport_rect().size/dialogue_scale
	var layer_origin := global_position/dialogue_scale
	var font := speech_body.get_theme_font("font")
	var name_text: String = C.SHORT[speech.hero]
	var max_width := minf(305.0,view_size.x-42.0)
	var text_width := clampf(font.get_string_size(speech.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,126.0,max_width)
	speech_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_body.text = speech.text
	speech_body.size = Vector2(text_width,0)
	var width := ceilf(text_width)+24.0
	var height := 34.0+speech_body.get_minimum_size().y
	var speaker := roundf(hero_x(speech.hero)*scale.x)
	var x := roundf(clampf(speaker-width*.5,5-layer_origin.x,view_size.x-layer_origin.x-width-5))
	var y := maxf(7-layer_origin.y,52.0*scale.y-height)
	speech_bounds = Rect2(x,y,width,height)
	var border := Color("#d6aa68")
	var fill := Color("#251a29")
	var tail := clampf(speaker,x+15,x+width-15)
	speech_layer.draw_rect(speech_bounds.grow(3),Color("#100b16aa"))
	speech_layer.draw_rect(speech_bounds,border)
	speech_layer.draw_rect(speech_bounds.grow(-2.0),fill)
	var base := y+height
	speech_layer.draw_colored_polygon(PackedVector2Array([Vector2(tail-8,base-2),Vector2(tail+8,base-2),Vector2(tail,base+9)]),border)
	speech_layer.draw_colored_polygon(PackedVector2Array([Vector2(tail-5,base-3),Vector2(tail+5,base-3),Vector2(tail,base+5)]),fill)
	speech_layer.draw_rect(Rect2(x+3,y+3,4,4),Color("#fff0b0"))
	speech_name.position = Vector2(x+12,y+5)
	speech_name.text = name_text
	speech_name.add_theme_color_override("font_color",C.HERO_COLORS[speech.hero].lightened(.4))
	speech_body.position = Vector2(x+12,y+25)
	speech_name.show()
	speech_body.show()

func update_duo_actions(delta: float) -> void:
	for hero in range(C.SUCCUBUS,C.HERO_IDS.size()):
		var action: Dictionary = game.new_action.get(hero,{})
		if action.is_empty():
			duo_actions.erase(hero)
			continue
		var elapsed := float(action.duration)-float(action.time)
		if duo_actions.get(hero,{}).get("serial",-1) != action.serial:
			duo_actions[hero] = {"serial":action.serial,"elapsed":elapsed}
		else:
			var previous: float = duo_actions[hero].elapsed
			duo_actions[hero].elapsed = minf(previous+delta,elapsed+game.STEP)

func draw_expansion_hero(hero: int, x: float, walking: bool, down: bool, tint: Color) -> void:
	if hero == 22:
		SeraphArt.ground(self,x,walking,down,tint)
		return
	var action: Dictionary = game.new_action.get(hero,{})
	var frame := ExpansionRig.IDLE
	var next := ExpansionRig.IDLE
	var blend := 0.0
	var lift := 0.0
	var recoil := 0.0
	var breath := 0.0
	if down:
		var age: float = down_age[hero]
		frame = ExpansionRig.HIT if age >= 0.0 and age < .24 else ExpansionRig.DOWN
		next = ExpansionRig.DOWN
		blend = smoothstep(.13,.24,age) if frame != next else 0.0
	elif not action.is_empty():
		var elapsed := action_age(hero,action)
		var pose := ExpansionRig.action_pose(elapsed,action.duration,action.kind)
		frame = floori(pose)
		next = (frame+1)%12
		blend = smoothstep(.57,1.0,pose-frame)
		if hero == C.Expansion.MOTH and int(action.kind) == 56:
			lift = 12.0*sin(PI*clampf(elapsed/action.duration,0,1))
	elif hero_recoil(hero) < -.5:
		frame = ExpansionRig.HIT
		recoil = hero_recoil(hero)*.40
	elif walking:
		var cycle := fposmod(step_clock[hero]*9.0,4.0)
		var index := floori(cycle)
		frame = ExpansionRig.STRIDE[index]
		next = ExpansionRig.STRIDE[(index+1)%4]
		blend = smoothstep(.52,1.0,cycle-index)
	else:
		breath = sin(visual_time*3.4+hero)*.65
	var sheet=ExpansionSprites
	var row=hero-C.Expansion.FIRST
	if hero>=19:
		row=hero-19
		sheet=preload("res://assets/trio_battle.png")
		breath=0
		if hero==19 and game.expansion.trio.stand>0:
			frame=6
			blend=0
		elif not down and not action.is_empty():
			var kind:int=action.kind
			var contact:float=.20 if kind<0 else ExpansionRig.CONTACT_TIMES[kind-36]
			var elapsed=action_age(hero,action)
			if kind<0:contact*=action.duration/.72
			var release=4
			var path=[20,21,28,29,30,31,29,28,20]
			if hero==20:path=[20,28,28,29,30,30,29,31,20]
			if hero==21:path=[20,28,28,29,30,30,29,28,20]
			if kind in [57,59]:path=[20,21,22,23,23,23,22,21,20]
			if kind in [61,62]:path=[20,21,22,23,24,23,22,21,20]
			if kind in [63,64]:path=[20,28,29,29,30,30,31,28,20]
			var phase=release*minf(1,elapsed/contact)
			if elapsed>contact:
				phase=release+(8-release)*smoothstep(contact+minf(.075,action.duration*.15),action.duration,elapsed)
			var idx=clampi(floori(phase),0,7)
			frame=path[idx]
			next=path[idx+1]
			blend=smoothstep(.15,.95,phase-idx)
		elif not down and recoil==0:
			if walking:
				var step=fposmod(step_clock[hero]*13.5,8)
				frame=12+floori(step)
				next=12+(frame-11)%8
				blend=smoothstep(.18,.95,step-floorf(step))
			else:
				frame=20
				next=21
				blend=.45+.45*sin(visual_time*2.7+hero)
				if step_settle[hero]>0:
					frame=12+floori(fposmod(step_clock[hero]*13.5,8))
					next=20
					blend=1-step_settle[hero]/WeaponAnimations.SETTLE_TIME
	var cell := ExpansionRig.CELL
	var dimensions := cell*ExpansionRig.scale_for(hero)+Vector2(0,breath)
	var dest := Rect2(x-dimensions.x*.5+recoil,101-dimensions.y-lift,dimensions.x,dimensions.y)
	draw_texture_rect_region(sheet,dest,Rect2(atlas_cell(hero,frame,row)*cell,cell),Color(tint,tint.a*(1.0-blend*blend)))
	if blend > .001:
		draw_texture_rect_region(sheet,dest,Rect2(atlas_cell(hero,next,row)*cell,cell),Color(tint,tint.a*blend))

func atlas_cell(hero:int,frame:int,row:int) -> Vector2:
	if hero<19:return Vector2(frame,row)
	return Vector2(frame%16,row+3*int(frame>=16))

func action_age(hero: int, action: Dictionary) -> float:
	return duo_actions.get(hero,{}).get("elapsed",float(action.duration)-float(action.time))

func update_flame() -> void:
	var action: Dictionary = game.new_action.get(C.NOON,{})
	var firing: bool = game.active(C.NOON) and game.s.noonHP > 0 and action.get("kind",-1) == 30
	flame_rect.visible = firing
	if not firing:
		return
	var t := action_age(C.NOON,action)
	var ignition := smoothstep(C.NOON_BEAM_WINDUP,C.NOON_BEAM_WINDUP+.12,t)
	var strength := ignition*(1.0-smoothstep(C.NOON_BEAM_DURATION-.17,C.NOON_BEAM_DURATION,t))
	var scale := size/Vector2(320,120)
	var start := clampf(float(action.x)+19.0,0.0,319.0)
	flame_rect.position = Vector2(start,45.0)*scale
	var end_x := (get_viewport_rect().size.x-position.x)/scale.x if taskbar_mode else 320.0
	flame_rect.size = Vector2(maxf(1,end_x-start),48.0)*scale
	flame_material.set_shader_parameter("strength",strength)
	flame_material.set_shader_parameter("phase",t)

func draw_noon_or_ren(hero: int, x: float, walking: bool, down: bool, tint: Color) -> void:
	var action: Dictionary = game.new_action.get(hero,{})
	var t := 0.0 if action.is_empty() else action_age(hero,action)
	var kind: int = action.get("kind",-1)
	if kind < 0 and not action.is_empty():
		t *= .54/action.duration
	if down:
		draw_new_pose(hero,x,100.0,8,tint)
		return
	if hero == C.SAMURAI and kind == 34:
		draw_ren_dash(float(action.x),t,tint)
		return
	if hero == C.NOON and game.noon_rage > 0:
		draw_noon_rage(x,false)
		tint = tint.lerp(Color("#ffb47a"),.28)
	if walking and (action.is_empty() or kind == -1):
		var cycle := fposmod(step_clock[hero]*9.0,4.0)
		var frame := floori(cycle)
		var blend := smoothstep(.62,1.0,cycle-frame)*.6
		var foot := 100.0-.65*sin(cycle*PI)
		draw_new_pose(hero,x,foot,1+frame,Color(tint,tint.a*(1.0-blend)))
		if blend > .005:
			draw_new_pose(hero,x,foot,1+(frame+1)%4,Color(tint,tint.a*blend))
	elif action.is_empty():
		draw_new_pose(hero,x,100.0-.45*sin(visual_time*4.5),0,tint)
	elif hero == C.SAMURAI and kind == 33:
		var destination := clampf(float(action.x)-4.0,2.0,317.0)
		var jump := sin(PI*clampf(t/.29,0.0,1.0))
		var anchor := lerpf(x,destination,jump)
		draw_duo_fx(7,Vector2(lerpf(x,anchor,.64),78),Vector2(maxf(24,absf(anchor-x)*1.3),16),.56*jump)
		draw_new_pose(hero,anchor,100.0-7.0*jump,6,Color(tint,1.0-.80*jump))
		draw_duo_fx(4,Vector2(destination,76),Vector2(46,27),.72*jump)
	else:
		var pose := 5 if t < .13 else (6 if kind == 30 or t < .30 else 7)
		var foot := 100.0
		var shooting := hero == C.NOON and kind in [31,-1]
		if kind == 30:
			foot += 1.2*smoothstep(0.0,.22,t)
			draw_duo_fx(0,Vector2(float(action.x)+23.0,69),Vector2(35,34),.75*smoothstep(.04,.25,t))
		if shooting:
			var reach := smoothstep(0.0,.15,t)*(1.0-smoothstep(.32,.54,t))
			draw_new_pose(hero,x+reach*2.2,foot,0,Color(tint,tint.a*(1.0-reach)))
			draw_new_pose(hero,x+reach*2.2,foot,7,Color(tint,tint.a*reach))
		elif hero == C.NOON and kind == 32:
			draw_new_pose(hero,x,foot,7,tint)
		else:
			draw_new_pose(hero,x,foot,pose,tint)
		if shooting and t <= .34:
			var start := Vector2(x+17,68)
			var shot: Dictionary = game.noon_fireball
			var target_x := float(action.x)
			if shot.has("x"):
				target_x = shot.x
			elif not shot.is_empty() and shot.target in game.s.enemies:
				target_x = enemy_x(shot.target)
			var target := Vector2(target_x,74)
			var distance := absf(target.x-start.x)
			var flight := clampf((t-.05)/clampf(distance/360,.045,.25),0,1)
			var tip := start.lerp(target,flight)-Vector2(0,5*sin(PI*flight))
			var span := 35.0 if kind == 31 else 24.0
			draw_duo_fx(0,tip-Vector2(5,0),Vector2(span,span*.58),.92*smoothstep(.03,.07,t)*(1-smoothstep(.29,.34,t)))
	if hero == C.NOON and game.noon_rage > 0:
		draw_noon_rage(x,true)

func draw_noon_rage(x: float, foreground: bool) -> void:
	var pulse := .82+.12*sin(visual_time*10.0)
	var life := clampf(game.noon_rage*3.0,0.0,1.0)
	if not foreground:
		draw_duo_fx(2,Vector2(x-2,73+sin(visual_time*8.0)),Vector2(61,74),pulse*life)
		return
	for i in range(7):
		var phase := fposmod(visual_time*(.75+i*.06)+i*.21,1.0)
		var offset := sin(i*4.6+phase*2.7)*21.0
		var point := Vector2(x+offset,100-phase*57.0)
		var opacity := sin(PI*phase)*.72*life
		draw_duo_fx(3,point,Vector2(10+5*phase,17+12*phase),opacity)
	draw_arc(Vector2(x,96),17.0,0,PI,18,Color("#ff9a39",.62*life),1.5,true)

func draw_ren_dash(origin: float, t: float, tint: Color) -> void:
	var travel := clampf((t-C.REN_DASH_WINDUP)/C.REN_DASH_TRAVEL,0,1)
	var end := C.REN_DASH_EDGE
	var across := smoothstep(0.0,1.0,travel)
	var x := lerpf(origin,end,across)
	var after := maxf(0,t-C.REN_DASH_WINDUP-C.REN_DASH_TRAVEL)
	if travel <= 0.0:
		draw_new_pose(C.SAMURAI,origin,100.0,5,tint)
		draw_duo_fx(4,Vector2(origin+14,88),Vector2(38,23),.50*smoothstep(.10,.30,t))
		return
	var wake := 1.0-smoothstep(.05,.37,after)
	for i in range(7):
		var mark := float(i+1)/7.0
		var lit := smoothstep(mark-.16,mark,across)
		var center := Vector2(lerpf(origin,end,mark)-7,77.0+sin(i*2.1)*6)
		draw_duo_fx(4 if i%2 == 0 else 5,center,Vector2(45,34),lit*wake*.78)
	draw_duo_fx(7,Vector2((origin+x)*.5,83),Vector2(maxf(18,x-origin),17),.64*wake)
	if travel < 1:
		for i in range(1,4):
			var echo := smoothstep(0.0,1.0,clampf(travel-i*.11,0,1))
			draw_new_pose(C.SAMURAI,lerpf(origin,end,echo),100.0,6,Color("#6cc9ff",.22/float(i)))
		draw_new_pose(C.SAMURAI,x,99.0,6,tint)
	else:
		draw_duo_fx(6,Vector2(end-9,76),Vector2(38,62),wake)
		var comeback := smoothstep(.035,.19,after)
		draw_duo_fx(6,Vector2(origin,76),Vector2(40,64),sin(comeback*PI)*.88)
		draw_new_pose(C.SAMURAI,origin,100.0,7,Color(tint,tint.a*comeback))

func draw_duo_fx(index: int, center: Vector2, dimensions: Vector2, alpha: float) -> void:
	if alpha <= .01:
		return
	var atlas := texture("duo_combat_effects")
	var cell := atlas.get_size()/Vector2(4,2)
	var region := Rect2(Vector2(index%4,floori(index/4.0))*cell,cell)
	draw_texture_rect_region(atlas,Rect2(center-dimensions*.5,dimensions),region,Color(1,1,1,alpha))

func draw_new_pose(hero: int, x: float, foot: float, pose: int, tint: Color) -> void:
	var atlas := texture(C.HERO_IDS[hero]+"_motion52")
	var scale := .75
	draw_texture_rect_region(atlas,Rect2(Vector2(x-DUO_FOOT.x*scale,foot-DUO_FOOT.y*scale),DUO_CELL*scale),
		Rect2(Vector2(pose*DUO_CELL.x,0),DUO_CELL),tint)

func draw_new_hero(hero: int, x: float, walking: bool, down: bool, tint: Color) -> void:
	var action: Dictionary = game.new_action.get(hero,{})
	var age := clampf(1-float(action.get("time",0.0))/float(action.get("duration",.54)),0,1)
	if duo_actions.has(hero) and not action.is_empty():
		age = clampf(float(duo_actions[hero].elapsed)/float(action.duration),0,1)
	var kind: int = action.get("kind",-1)
	var frame := posmod(int(visual_time*4),4)
	if walking:
		frame = 4+posmod(int(step_clock[hero]*10),4)
	if not action.is_empty() and not down:
		frame = (8 if kind in [-1,22,24,27] else 12)+mini(3,floori(age*4))
	if down:
		var rest_pose: bool = down_age[hero] < .24 or (game.s.rest > 0 and game.s.rest < .85)
		draw_defeated_hero(hero,x,rest_pose,tint)
		return
	var support := kind in [13,15,16,17,18,19,20,21,23,29]
	var sword_attack := hero == C.SWORDSMAN and not action.is_empty() and not support
	var pose_age := age
	if sword_attack:
		pose_age = .44 if age >= .28 and age < .57 else age
	var posed := draw_motion_pose(hero,x,97.5,walking and not sword_attack,down,pose_age if not action.is_empty() else -1.0,
		support,tint,hero_recoil(hero) < -1.7 and not sword_attack)
	if not posed:
		var atlas := texture(C.HERO_IDS[hero]+"_atlas")
		var cell := atlas.get_size()/4
		var region := Rect2(Vector2(frame%4,frame/4)*cell,cell)
		var portrait_size := 74.0 if hero == C.KLIN else 64.0 if hero == C.SWORDSMAN else 61.0 if hero == C.ARCHER else 60.0
		var art_width := portrait_size*cell.x/cell.y
		draw_texture_rect_region(atlas,Rect2(x-art_width*.5,100-portrait_size,art_width,portrait_size),region,tint)
	if hero == C.KLIN and game.klin_shield() > 0:
		draw_klin_field(x)
	if hero == C.KLIN and game.s.klinReboot > 0:
		CombatVFX.exoframe(self,Vector2(x,71),visual_time,game.s.klinReboot)
	if hero == C.SWORDSMAN and game.sword_guard > 0:
		draw_arc(Vector2(x,78),17,-1.15,1.6,22,Color("#eda35d90"),1.4,true)
	if action.is_empty() or down:
		return
	var target := Vector2(action.x,72)
	var color: Color = C.HERO_COLORS[hero]
	color.a = .86*(1-age)
	if hero == C.SUCCUBUS:
		if kind == 13:
			var heart := Vector2(x+8,58).lerp(target,clampf(age*2,0,1))
			heart.y -= 9*sin(age*PI)
			CombatVFX.charm(self,heart,age,color.a)
		else:
			var start := Vector2(x+8,69)
			var tip := start.lerp(target,clampf(sin(age*PI)*1.25,0,1))
			var lash := PackedVector2Array()
			for i in range(13):
				var t := i/12.0
				var point := start.lerp(tip,t)
				point.y -= sin(t*PI)*sin(age*PI)* (18 if kind == 14 else 9)
				lash.append(point)
			CombatVFX.ribbon(self,lash,CombatVFX.ink(hero),color.a,2.1)
			if kind == 14:
				draw_arc(Vector2(x+16,88),14+24*age,3.8,TAU,24,color,2,true)
	elif hero == C.LINA:
		var start := Vector2(x+8,68)
		if kind == 18:
			for ally: int in game.living_party():
				var end := Vector2(hero_x(ally),68)
				if absf(end.x-start.x) > 5:
					draw_polyline(PackedVector2Array([start,(start+end)*.5-Vector2(0,14),end]),color,1.3,true)
		else:
			draw_line(start,start.lerp(target,clampf(age*2,0,1)),color,1.3,true)
			draw_arc(target,4+10*age,0,TAU,20,color,1.3,true)
	elif hero == C.SWORDSMAN and kind != 29:
		CombatVFX.sword_sweep(self,Vector2(x+10,77),age,kind)

func draw_motion_pose(hero: int, x: float, foot_y: float, walking: bool, down: bool, phase: float,
		support: bool, tint: Color, hurt := false, variant := -1) -> bool:
	if down or walking or hero == C.ARCHER:
		return false
	var pose := -1
	if hurt:
		pose = 6
	elif phase >= 0.0:
		var lane := SUPPORT_POSES if support else STRIKE_POSES
		pose = lane[mini(6,floori(phase*7))]
		if hero == C.GUNNER:
			pose = [2,3,3,4,5,5,7][mini(6,floori(phase*7))]
			if variant == 2 and phase < .35:
				return false
	elif step_settle[hero] > 0.0:
		pose = 0 if step_settle[hero] > .05 else 7
	if pose < 0:
		return false
	var atlas := texture("hero_motion")
	var source := Rect2(Vector2(pose,hero-1)*MOTION_CELL,MOTION_CELL)
	var scale_factor := ASSASSIN_MOTION_SCALE if hero == C.ASSASSIN else .5
	var position := Vector2(x,foot_y)-MOTION_FOOT*scale_factor
	draw_texture_rect_region(atlas,Rect2(position,MOTION_CELL*scale_factor),source,tint)
	if hero == C.GUNNER and int(game.s.gunnerCostume) in [1,2]:
		var finish := texture("gunner_weapon_motion_%d" % int(game.s.gunnerCostume))
		draw_texture_rect_region(finish,Rect2(position,MOTION_CELL*scale_factor),Rect2(Vector2(pose,0)*MOTION_CELL,MOTION_CELL),tint)
	return true

func draw_defeated_hero(hero: int, x: float, resting: bool, tint: Color) -> void:
	var new_duo := hero >= C.ARCHER
	var atlas := texture("new_duo_down_atlas" if new_duo else "hero_down_atlas")
	var column := hero-C.ARCHER if new_duo else hero-C.SUCCUBUS
	var region := Rect2(column*96,0 if resting else 80,96,80)
	var size_factor := .79 if hero == C.KLIN else .66
	var art_size := region.size*size_factor
	var fallen_tint := tint.lightened(.42)
	fallen_tint.a = .93
	draw_texture_rect_region(atlas,Rect2(Vector2(x-art_size.x*.5,100-art_size.y),art_size),region,fallen_tint)

func draw_klin_field(x: float) -> void:
	CombatVFX.shield_dome(self,Vector2(x+2,71),visual_time,game.klin_shield()/game.klin_shield_max())

func draw_charmed(unit: Dictionary) -> void:
	var x: float = charmed_visual_x if charmed_visual_x >= 0.0 else float(unit.x)
	var region: Rect2 = MOB_ART[unit.species]
	var height := 35.0
	var width := minf(82,height*region.size.aspect())
	var stride := absf(sin(charmed_stride))*charmed_walk
	var bob := -2.0*stride
	var attack := sin(PI*clampf(1.0-float(unit.pose)/.42,0,1))
	var facing := 1.0 if visual_target(C.SUCCUBUS) >= x or game.s.enemy == null else -1.0
	height *= 1.0+stride*.025
	x += facing*attack*5.0
	var tint := Color("#eb8ebd")
	var zoom := size / Vector2(320,120)
	draw_set_transform(Vector2(x,99+bob)*zoom,0,Vector2(-facing,1)*zoom)
	var frame := 17
	if unit.pose > 0.0:
		frame = 11+mini(2,floori((1.0-float(unit.pose)/.42)*3))
	elif charmed_walk > .15:
		frame = posmod(floori(charmed_stride*1.27),8)
	draw_enemy_pose(false,unit.species,frame,Vector2.ZERO,Vector2(width,height),tint)
	draw_set_transform(Vector2.ZERO,0,zoom)
	bar(x-14,51,float(unit.hp)/unit.max,float(unit.hp)/unit.max,28,tint,.24)
	CombatVFX.charm(self,Vector2(x,45),.12,.8 if unit.buff > 0 else .54,.50)
	if unit.pose > 0:
		draw_arc(Vector2(x+12,75),12,-1.2,1.2,12,tint,1.4,true)

func draw_charmed_fade(fade: Dictionary) -> void:
	var duration: float = maxf(.001,float(fade.get("duration",.52)))
	var phase: float = clampf(1.0-float(fade.get("time",0.0))/duration,0.0,1.0)
	var alpha: float = 1.0-phase
	var x: float = float(fade.get("x",0.0))
	var species: int = clampi(int(fade.get("species",0)),0,MOB_ART.size()-1)
	var region: Rect2 = MOB_ART[species]
	var height: float = 35.0*(1.0+phase*.18)
	var width: float = minf(82.0,height*region.size.aspect())
	var bob: float = sin(visual_time*8.0)*1.2
	draw_texture_rect_region(texture("enemy_atlas"),Rect2(x+width*.5,99.0-height+bob,-width,height),region,Color(1.0,.62,.80,alpha*.82))
	var center := Vector2(x,82.0)
	draw_arc(center,7.0+phase*19.0,0.0,TAU,24,Color("#f18fc3",alpha*.75),1.6,true)
	for i in range(8):
		var angle: float = float(i)*TAU/8.0+phase*1.6
		var distance: float = 6.0+phase*17.0
		var point := center+Vector2(cos(angle)*distance,sin(angle)*distance*.65-phase*5.0)
		var shard_size: float = 1.1+(1.0-phase)*1.2
		var shard := PackedVector2Array([point+Vector2(0,-shard_size*2),point+Vector2(shard_size,0),
			point+Vector2(0,shard_size*2),point+Vector2(-shard_size,0)])
		draw_colored_polygon(shard,Color("#ffc4e5",alpha*.9))


func draw_hero_bar(hero: int, slot: int, lineup: Array) -> void:
	var x := hero_x(hero)
	var y := 18.0 if hero>=19 else (28.0 if hero in [C.NOON,C.SAMURAI] else 34.0)
	for index in range(slot):
		var other: int = lineup[index]
		if other >= 0 and absf(hero_x(other)-x) <= 42:
			y -= 17 if other == C.KLIN or hero == C.KLIN else 14
	y = maxf(5.0 if hero == C.KLIN else 1.0,y)
	bar(x-20,y,hero_health[hero],hero_health_trail[hero],40,C.HERO_COLORS[hero],.10+.22*hero)
	if hero == C.KLIN and game.klin_shield() > 0 and hero_health[hero] > 0:
		var ratio: float = game.klin_shield()/game.klin_shield_max()
		draw_rect(Rect2(x-20,y-5,40,4),Color("#142436"))
		draw_rect(Rect2(x-19,y-4,38*ratio,2),Color("#91eaff"))
	var level := str(game.hero_level(hero))
	var label := hero_level_labels[hero]
	var scale := size/Vector2(320,120)
	var font := label.get_theme_font("font")
	var label_width := ceili(font.get_string_size(level,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x/scale.x)+5
	var track_width := 39.0-label_width
	var xp_fill := track_width*clampf(float(game.experience(hero))/game.need_xp(hero),0.0,1.0)
	draw_rect(Rect2(x-21,y+5,42,10),Color("#111b28"))
	label.position = Vector2(x-20,y+5)*scale
	label.size = Vector2(label_width,10)*scale
	label.text = level
	draw_rect(Rect2(x-20+label_width,y+9,track_width,2),Color("#2b435c"))
	draw_rect(Rect2(x-20+label_width,y+9,xp_fill,2),Color("#76cff7"))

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
	var clock: float = step_clock[C.KNIGHT] if walking and state.enemy != null else visual_time
	var frame := KnightAnimation.frame(clock,walking,swing,fight.hurt,state.ward,ward_age,down,rise_age[C.KNIGHT],attack)
	var swing_age := clampf(1-swing/KnightAnimation.SWING_DURATION,0,1)
	var motion := sin(swing_age*PI) if swing > 0 and down < 0 else 0.0
	if swing <= 0 and not walking and state.ward <= 0 and down < 0 and fight.hurt <= 0 and step_settle[C.KNIGHT] > 0:
		frame = 16 if step_settle[C.KNIGHT] > .07 else 23
	var shift: float = motion*[2.0,7.0,10.0][attack]
	if swing > 0 and attack != KnightAnimation.BASH:
		shift *= smoothstep(.20,.42,swing_age)
		shift -= 2.4*sin(PI*clampf(swing_age/.32,0,1))
	draw_knight_frame(frame,x+shift,tint)
	if state.ward > 0 and down < 0:
		var center := Vector2(x+13,73)
		var alpha := minf(.66,state.ward*2.6)
		draw_effect(1,center,Vector2(51,53),alpha*(.92+.08*sin(visual_time*4)))
		draw_arc(center,20,-1.45,1.42,24,Color("#a8dafa",alpha*.64),1.2,true)
	if swing > 0 and down < 0 and attack == KnightAnimation.BASH:
		var pulse := clampf((swing_age-.19)/.44,0,1)
		draw_arc(Vector2(x+20+shift,74),10+19*pulse,-1.15,1.20,24,Color("#ffe3a3",sin(PI*pulse)*.82),2.2,true)
	elif swing > 0 and frame in [6,7,19]:
		var strength := 1.18 if attack == KnightAnimation.LUNGE else .91
		draw_effect(0,Vector2(x+22+shift,72),Vector2(56,50)*strength,sin(swing_age*PI)*.89)

func draw_knight_frame(frame: int, x: float, tint: Color) -> void:
	if frame >= 16:
		var pose := frame-16
		var motion_atlas := texture("knight_motion")
		var region := KnightAnimation.motion_region(pose,motion_atlas.get_size())
		var anchor: Vector2 = KnightAnimation.MOTION_ANCHORS[pose]
		var foot := Vector2(x,99)-(anchor-region.position)*.168
		draw_texture_rect_region(motion_atlas,Rect2(foot,region.size*.168),region,tint)
		return
	var atlas := texture("knight_atlas")
	var source := KnightAnimation.atlas_region(frame,atlas.get_size())
	var anchor: Vector2 = KnightAnimation.ANCHORS[frame]
	var scale_factor := .235
	var position := Vector2(x,99)-(anchor-source.position)*scale_factor
	draw_texture_rect_region(atlas,Rect2(position,source.size*scale_factor),source,tint)

func draw_priest(state: Dictionary, fight: Dictionary, x: float, flying: bool, tint: Color) -> void:
	var down := maxf(0,down_age[C.PRIEST]) if state.priestHP <= 0 else -1.0
	var cast_remaining := maxf(0,float(state.cast)-simulation_remainder*(float(game.animation_rates.get(C.PRIEST,1.0)) if state.castKind == 6 else 1.0))
	var frame := PriestAnimation.frame(visual_time,flying,cast_remaining,state.castKind,fight.priest_hurt,down,rise_age[C.PRIEST])
	var duration := .48 if state.castKind == 6 else .7
	var phase := clampf(1-cast_remaining/duration,0,1) if state.cast > 0 else -1.0
	if draw_motion_pose(C.PRIEST,x,priest_height,flying,down >= 0,phase,state.castKind in [3,4],tint,fight.priest_hurt > .09):
		return
	var atlas := texture("priest_atlas")
	var source := PriestAnimation.atlas_region(frame,atlas.get_size())
	var anchor: Vector2 = PriestAnimation.ANCHORS[frame]
	var scale_factor := .22
	var position := Vector2(x,priest_height)-(anchor-source.position)*scale_factor
	draw_texture_rect_region(atlas,Rect2(position,source.size*scale_factor),source,tint)

func visual_target(hero: int) -> float:
	var target: Variant = game.hero_target(hero)
	return enemy_x(target) if target != null else 178.0

func draw_gunner(state: Dictionary, fight: Dictionary, x: float, walking: bool, tint: Color) -> void:
	var anim := maxf(0,float(state.gunnerAnim)-simulation_remainder*(float(game.animation_rates.get(C.GUNNER,1.0)) if state.gunnerKind < 0 else 1.0))
	var down := maxf(0,down_age[C.GUNNER]) if state.gunnerHP <= 0 else -1.0
	var frame := WeaponAnimations.gunner(step_clock[C.GUNNER],walking,anim,state.gunnerKind,fight.gunner_hurt,down,
		rise_age[C.GUNNER],step_settle[C.GUNNER] > 0,game.s.enemy != null)
	var pose_scale := Vector2(GUNNER_SCALE,GUNNER_STRIDE_SCALE_Y if frame < 4 else GUNNER_SCALE)
	var phase := clampf(1-anim/(.9 if state.gunnerKind == 1 else .6),0,1) if anim > 0 else -1.0
	if not draw_motion_pose(C.GUNNER,x,99,walking,down >= 0,phase,false,tint,fight.gunner_hurt > .09,state.gunnerKind):
		draw_weapon_pose("gunner_atlas",frame,Vector2(x,99),tint,GUNNER_ANCHORS,pose_scale)
	if anim > 0 and down < 0:
		draw_gunner_flash(int(state.gunnerKind),anim,x,frame)

func draw_gunner_flash(kind: int, remaining: float, x: float, frame: int) -> void:
	var age := clampf(1-remaining/(.9 if kind == 1 else .6),0,1)
	var muzzle := gunner_muzzle(kind)+Vector2(x,0)
	if frame < 4:
		muzzle = Vector2(x+24,78)
	var flash := pow(maxf(0,1-age*4.5),1.2)
	if kind == 1:
		flash = maxf(flash,.65*maxf(0,1-absf(age-.33)*9))
	match frame:
		5: gunner_effect(0,muzzle,Vector2(39,34),flash*.89)
		6: gunner_effect(0,muzzle,Vector2(39,34),flash*.89)
		0,1,2,3,7,11: gunner_effect(0,muzzle,Vector2(39,34),flash*.89)

func gunner_muzzle(kind: int) -> Vector2:
	return Vector2(27,71) if kind == 2 else Vector2(25,55)

func gunner_effect(index: int, center: Vector2, dimensions: Vector2, opacity: float) -> void:
	if opacity > .005:
		draw_texture_rect_region(texture("gunner_effects"),Rect2(center-dimensions*.5,dimensions),
			GUNNER_EFFECTS[index],Color(1,1,1,clampf(opacity,0,1)))

func draw_weapon_pose(file: String, frame: int, center: Vector2, tint: Color, anchors: Array, scale_factor: Vector2) -> void:
	var atlas := texture(file)
	var source := WeaponAnimations.atlas_region(frame,atlas.get_size())
	var anchor: Vector2 = anchors[frame]
	var position := center-(anchor-source.position)*scale_factor
	draw_texture_rect_region(atlas,Rect2(position,source.size*scale_factor),source,tint)
	if file == "gunner_atlas" and int(game.s.gunnerCostume) in [1,2]:
		var finish := texture("gunner_weapon_pose_%d" % int(game.s.gunnerCostume))
		draw_texture_rect_region(finish,Rect2(position,source.size*scale_factor),source,tint)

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
	if not draw_motion_pose(C.ASSASSIN,center,99,walking,down >= 0,age if remaining > 0 else -1.0,
			game.assassin_move == 1,tint,fight.assassin_hurt > .09):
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
	draw_texture_rect_region(tex,Rect2(0,0,320,86),top)

const SCENERY = preload("res://assets/world_scenery.png")
const PATHS = preload("res://assets/world_paths.png")

func draw_strip_route(stage: int) -> void:
	# Two depths of landmarks, separated by open sky. Keep feet at y=99.
	for depth in 2:
		var spacing := 160 if depth == 0 else 120
		var offset := fposmod(travel*(.31 if depth == 0 else .60),spacing*2)
		for i in range(-1,7):
			var x := floorf(i*spacing-offset)-24
			if x < -145 or x > 385:
				continue
			var id := stage*2+(i+depth+2)%2
			var src := Rect2(id%4*192,int(id/4)*110,192,110)
			var w := (123.0 if i%2 else 98.0) if depth == 0 else (76.0 if i%2 else 87.0)
			var h := w*110/192
			var tint := Color(.54,.55,.72,.72) if depth == 0 else Color(.85,.82,.92,.96)
			draw_texture_rect_region(SCENERY,Rect2(x,96-h,w,h),src,tint)
	var left := -floorf(fposmod(travel*(1.60 if stage<2 else 1.11),640.0))
	for repeat in range(-1,2):
		draw_texture_rect_region(PATHS,Rect2(left+repeat*640,94,640,26),Rect2(0,68*stage,1280,68),Color(.87,.86,.92))

func draw_route(stage: int) -> void:
	# Two landmarks per zone. The 480-unit loop divides the travel wrap exactly.
	var offset := fposmod(travel*.60,480.0)
	for i in 4:
		var variant := i%2
		var x := 22.0+floorf(i*240.0-offset)
		if x > 320 or x < -106:
			continue
		var id := stage*2+variant
		var source := Rect2(id%4*192,int(id/4)*110,192,110)
		var width := 104.0 if variant else 82.0
		var height := width*110/192
		draw_texture_rect_region(SCENERY,Rect2(x,88-height,width,height),source,Color(.73,.72,.81,.88))
	var left := -floorf(fposmod(travel*(1.60 if stage<2 else 1.11),640.0))
	for repeat in 2:
		draw_texture_rect_region(PATHS,Rect2(left+repeat*640,86,640,34),Rect2(0,68*stage,1280,68),Color(.83,.82,.87))

func draw_enemy(state: Dictionary) -> void:
	for index in range(state.enemies.size()-1,-1,-1):
		var enemy: Dictionary = state.enemies[index]
		var slot := int(enemy.ordinal)
		var x := enemy_x(enemy)
		var species: int = enemy.get("species",state.stage)
		draw_enemy_sprite(enemy,species,x,slot)
		if float(enemy.get("whip_mark",0.0)) > 0.0:
			var mark := Vector2(x,45+slot*8)
			draw_colored_polygon(PackedVector2Array([mark+Vector2(0,-5),mark+Vector2(4,0),mark+Vector2(0,5),mark+Vector2(-4,0)]),Color("#f6a0d4"))
			draw_circle(mark,1.5,Color("#6c2b52"))
		draw_enemy_health_bar(enemy,x,enemy_health[slot],enemy_health_trail[slot])
		if game.hunt_mark.get("target",-1) == slot:
			draw_arc(Vector2(x,62),9,0,TAU,18,Color("#63dadcaa"),1.2,true)
		if game.blood_mark.get("target",-1) == slot:
			draw_arc(Vector2(x,62),12,0,TAU,18,Color("#e576b0aa"),1.2,true)

func enemy_health_bar_area(enemy: Dictionary, x: float) -> Rect2:
	var species: int = enemy.get("species",game.s.stage)
	var source: Rect2 = BOSS_ART[species] if enemy.b else MOB_ART[species]
	var height := 66.0 if enemy.b else (29.0 if species in [0,1,4,6] else 43.0)
	var half_width := minf(57.0,height*source.size.aspect()*.5)
	if x-half_width >= 320.0 or x+half_width <= 0.0:
		return Rect2()
	var width := 104.0 if enemy.b else 34.0
	var slot: int = enemy.ordinal
	var left := maxf(3.0,x-width*.5+(0 if enemy.b else slot*4))
	return Rect2(left,20.0 if enemy.b else 22.0+8.0*slot,width,6.0)

func draw_enemy_health_bar(enemy: Dictionary, x: float, health: float, trail: float) -> void:
	var area := enemy_health_bar_area(enemy,x)
	if area.has_area():
		bar(area.position.x,area.position.y,health,trail,area.size.x,
			Color("#bc76ee") if enemy.b else Color("#de6877"),.21 if enemy.b else .14+enemy.ordinal*.23)

func update_enemy_attack_clocks() -> void:
	for enemy: Dictionary in game.s.enemies:
		var slot: int = enemy.ordinal
		if enemy.pose <= 0.0:
			enemy_attack_starts.erase(slot)
		elif enemy_attack_starts.get(slot,{}).get("move",-1) != enemy.moves:
			enemy_attack_starts[slot] = {"move":enemy.moves,"time":visual_time-(.42-enemy.pose)}

func draw_enemy_sprite(enemy: Dictionary, species: int, x: float, slot: int, opacity := 1.0, drop := 0.0) -> void:
	var art: Rect2 = BOSS_ART[species] if enemy.b else MOB_ART[species]
	var height := 66.0 if enemy.b else (29.0 if species in [0,1,4,6] else 43.0)
	var width := minf(114,height*art.size.aspect())
	var kind: String = game.enemy_profile(enemy)[0]
	var started: float = enemy_attack_starts.get(slot,{}).get("time",visual_time-(.42-enemy.pose))
	var progress := clampf((visual_time-started)/.42,0,1)
	var charging: bool = game.boss_charging(enemy)
	var charge := clampf(1.0-float(enemy.attackIn)/.65,0,1)
	var recoil := enemy_recoil(slot)
	var stunned: bool = enemy.stun > 0
	var frame := 17
	if stunned:
		frame = 14+posmod(int(visual_time*12),3)
	elif enemy.pose > 0.0:
		frame = 11+mini(2,floori(progress*3))
	elif charging:
		frame = 8+mini(2,floori(charge*3))
	elif absf(recoil) > .6:
		frame = 14+mini(2,floori(recoil))
	elif enemy_motion[slot]:
		frame = posmod(int(visual_time*(10.5 if enemy.b else 15.0)*game.movement_multiplier())+slot*2,8)
	var tint: Color = Color.WHITE
	var color: Color = ENEMY_HUES[species]
	if charging:
		tint = tint.lerp(color,.17+.18*charge)
	tint.a = opacity
	var ground := 99.0+drop
	var step := sin(PI*progress)*(-5.0 if kind == "melee" else -2.0)
	var center := Vector2(x+step+recoil,ground)
	draw_enemy_pose(enemy.b,species,frame,center,Vector2(width,height),tint)
	if opacity < 1.0 or enemy.hp <= 0:
		return
	var origin := center+Vector2(-width*.24,-height*.55)
	var aim := Vector2(enemy.get("aimX",x-28),74)
	if stunned:
		var spin := visual_time*3
		CombatVFX.orbit(self,center+Vector2(0,-height*.82),Vector2(width*.26,4),spin,PI*1.65,14,Color("#f6c65b"),.82,1.5)
	elif charging:
		var living: Array = game.living_party()
		if not living.is_empty():
			var index := living.size()-1 if kind == "rear" else 0
			aim.x = hero_x(living[index])
		CombatVFX.enemy_charge(self,origin,aim,color,charge,species)
	elif enemy.pose > 0.0:
		CombatVFX.enemy_attack(self,origin,aim,kind,species,color,progress,enemy.get("heavyPose",false))

func draw_enemy_pose(boss: bool, species: int, frame: int, center: Vector2, dimensions: Vector2, tint: Color) -> void:
	var atlas := texture("boss_motion" if boss else "enemy_motion")
	var region := Rect2(Vector2(frame,species)*ENEMY_MOTION_CELL,ENEMY_MOTION_CELL)
	var scale_factor := dimensions/Vector2(104,92)
	var top_left := center-Vector2(64,104)*scale_factor
	draw_texture_rect_region(atlas,Rect2(top_left,ENEMY_MOTION_CELL*scale_factor),region,tint)

func draw_boss_alerts() -> void:
	if game == null or not is_visible_in_tree():
		return
	UI.ensure_fonts()
	var transform := get_global_transform_with_canvas()
	var zoom := size/Vector2(320,120)
	var bounds := get_viewport_rect().size
	var font_size := clampi(roundi(14*zoom.y),14,25)
	for enemy: Dictionary in game.s.enemies:
		if not enemy.b:
			continue
		var alert: String = game.boss_alert(enemy)
		if alert.is_empty():
			continue
		var width := minf(bounds.x-12,UI.bold.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+24)
		var target := transform*Vector2(enemy_x(enemy)*zoom.x,24*zoom.y)
		var height := font_size+12.0
		var origin := Vector2(clampf(target.x-width*.5,6,bounds.x-width-6),maxf(5,target.y-height*.5)).round()
		var card := Rect2(origin,Vector2(width,height))
		alert_ink.draw_rect(card.grow(3),Color("#13080acc"))
		alert_ink.draw_rect(card,Color("#351319f7"))
		alert_ink.draw_rect(card,Color("#f9b37a"),false,1.5)
		alert_ink.draw_string(UI.bold,origin+Vector2(0,font_size+4),alert,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,Color("#fff6e2"))

func sparks(origin: Vector2, age: float, color: Color, count: int) -> void:
	color.a = 1-age
	for i in range(count):
		var angle := i*2.4
		draw_rect(Rect2(origin+Vector2(cos(angle)*24,sin(angle)*19)*age,Vector2(2,2)),color)

func contact_point(moment: Dictionary) -> Vector2:
	var contact: Vector2 = moment.contact
	if moment.enemy in game.s.enemies:
		contact.x = enemy_x(moment.enemy)
	return contact

func draw_fading_enemies() -> void:
	for moment in moments:
		if moment.kind != "enemy_hit" or not moment.fatal:
			continue
		var foe: Dictionary = moment.enemy
		if not visible_in_current_stage(foe):
			continue
		var contact: Vector2 = moment.contact
		var fade := clampf((moment.age-moment.delay)/.26,0,1)
		if fade >= 1.0:
			continue
		draw_enemy_sprite(foe,foe.species,contact.x,foe.ordinal,1.0-fade,11.0*fade*fade)
		if moment.age < moment.delay:
			var health := clampf(moment.health/foe.max,0,1)
			draw_enemy_health_bar(foe,contact.x,health,health)

func draw_combat_moments() -> void:
	for moment in moments:
		var phase := float(moment.age)-float(moment.delay)
		if moment.kind == "expansion_fx":
			ExpansionVFX.draw_effect(self,moment)
		elif moment.kind == "expansion_shot" and phase >= 0.0:
			var contact: Vector2 = moment.contact
			if visible_in_current_stage(moment.enemy):
				contact.x = enemy_x(moment.enemy)
			ExpansionVFX.draw_shot(self,moment,contact,clampf(phase/float(moment.lifetime),0.0,1.0))
		elif moment.kind == "enemy_hit":
			if not visible_in_current_stage(moment.enemy):
				continue
			var point := contact_point(moment)
			if phase < 0.0 and moment.has("origin"):
				draw_flight(moment,point)
			elif phase >= 0.0:
				var color := Color("#bfe9fa") if moment.magic else Color("#ffce78")
				if moment.from == C.SWORDSMAN:
					color = Color("#e3112a")
				elif int(moment.from) >= C.PRIEST and moment.from != C.GUNNER:
					color = C.HERO_COLORS[moment.from].lerp(Color("#fff0d6"),.37)
				draw_contact(point,phase,color,moment.heavy or moment.fatal)
				if moment.from == C.NOON and phase < .34:
					var alpha := (1.0-phase/.34)*.83
					draw_duo_fx(1,point,Vector2(26+phase*62,21+phase*48),alpha)
				elif moment.from == C.SAMURAI and phase < .28:
					draw_duo_fx(5,point,Vector2(32+phase*55,30+phase*48),(1.0-phase/.28)*.88)
				CombatVFX.impact(self, moment.from, point, phase,
					moment.heavy or moment.piercing or moment.fatal, moment.bleed)
				if moment.from == C.GUNNER and phase < .24:
					var spread := 25.0 if int(moment.attack) < 0 else 42.0
					gunner_effect(5 if moment.piercing else 2,point,Vector2(spread,spread),
						sin(PI*phase/.24)*.54)
		elif moment.kind == "noon_explosion":
			var blast := Vector2(clampf(float(moment.x),2,318),76)
			var burst := clampf(phase/.30,0,1)
			draw_duo_fx(1,blast,Vector2(38+58*burst,34+14*burst),pow(1.0-burst,.8))
			draw_arc(blast,7.0+C.NOON_FIREBALL_RADIUS*burst,PI*1.05,PI*1.95,21,Color("#ffc78c",.62*(1.0-burst)),1.5,true)
		elif moment.kind == "priest_bolt":
			if moment.delay >= .035 and moment.age < moment.delay and moment.enemy in game.s.enemies:
				var target: Vector2 = Vector2(enemy_x(moment.enemy),70 if moment.enemy.b else 77)
				draw_flight(moment,target)
		elif moment.kind == "cast":
			var origin := Vector2(clampf(moment.origin_x, 7, 313), 76)
			var target := Vector2(clampf(moment.x, 7, 313), 76)
			if moment.skill == 5:
				origin = Vector2(hero_x(C.PRIEST)+16,priest_height-30)
			if moment.skill == 18:
				for ally: int in game.lina_link_members():
					CombatVFX.cast(self, moment.hero, moment.skill, origin, Vector2(hero_x(ally), 76), phase)
			else:
				CombatVFX.cast(self, moment.hero, moment.skill, origin, target, phase)
		else:
			var point := Vector2(hero_x(moment.hero),76)
			match moment.kind:
				"hero_hit": draw_contact(point,phase,Color("#cba4f0") if moment.magic else Color("#e57d73"),moment.heavy)
				"block":
					draw_contact(point+Vector2(10,0),phase,Color("#9fdfff"),moment.heavy)
					CombatVFX.ward(self, moment.hero, point, phase, .88 if moment.heavy else .62)
				"dodge":
					CombatVFX.impact(self, C.ASSASSIN, point, phase, true, false)
					var alpha := maxf(0.0,1-phase/.18)
					draw_line(point+Vector2(2,-4),point+Vector2(17,-4),Color("#ddd7f0",alpha*.65),1.2,true)
					draw_line(point+Vector2(-2,3),point+Vector2(9,3),Color("#ddd7f0",alpha*.4),1.0,true)
				"relic_revive":
					var alpha := maxf(0.0,1-phase/.70)
					draw_arc(point,7+phase*25,0,TAU,24,Color("#ff9a4f",alpha),2.0,true)
					draw_string(UI.bold,point+Vector2(-20,-17),"ФЕНИКС",HORIZONTAL_ALIGNMENT_LEFT,48,8,Color("#ffd19a",alpha))
				"heal":
					var healer: int = moment.healer if moment.healer >= 0 else C.PRIEST
					CombatVFX.ward(self, healer, point, phase, .75)

func visible_in_current_stage(enemy: Dictionary) -> bool:
	return game.s.stage != 9 or game.s.abyss or (enemy.b and enemy.species == 9)

func draw_flight(moment: Dictionary, destination: Vector2) -> void:
	var origin: Vector2 = moment.origin
	var arrow: bool = moment.from == C.ARCHER
	var progress := clampf(moment.age/moment.delay,0,1)
	var arc := minf(12.0,origin.distance_to(destination)*.13) if arrow or moment.magic else 0.0
	var tip := origin.lerp(destination,progress)+Vector2(0,-arc*sin(PI*progress))
	var ahead := origin.lerp(destination,progress+.025)+Vector2(0,-arc*sin(PI*(progress+.025)))
	var direction := tip.direction_to(ahead)
	var tail := tip-direction*minf(16.0 if arrow else 24.0,tip.distance_to(origin))
	var color := CombatVFX.ink(moment.from)
	CombatVFX.streak(self, tail, tip, color, .90, 2.8 if moment.magic else 1.65)
	if moment.magic:
		CombatVFX.bolt_core(self,tip,direction,color,float(moment.age),moment.from == C.RUNEMAGE)
		return
	var wing := direction.orthogonal()*(2.5 if arrow else 1.5)
	draw_colored_polygon(PackedVector2Array([tip,tip-direction*4+wing,tip-direction*4-wing]),Color("#fff6d8"))
	if arrow and tail.distance_to(tip) > 8.0:
		draw_line(tail+wing,tail+direction*4,Color("#f1e7ce"),1.1,true)

func draw_contact(point: Vector2, age: float, color: Color, heavy: bool) -> void:
	var t := clampf(age/(.28 if heavy else .21),0,1)
	if t >= 1:
		return
	var fade := pow(1-t,1.6)
	var radius := 18.0 if heavy else 10.0
	if heavy:
		draw_arc(point,2.0+12.0*t,0,TAU,20,Color(color,fade*.55),1.2,true)
	for i in range(7 if heavy else 4):
		var ray := Vector2.from_angle(i*2.399)
		var end := point+ray*(3+radius*t)+Vector2(0,7*t*t)
		draw_line(end-ray*(2+3*fade),end,Color(color,fade),1.4 if heavy else 1.1,true)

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
