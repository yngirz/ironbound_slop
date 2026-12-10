extends Control

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")
const MIST = preload("res://shaders/legacy_mist.gdshader")
const LOCKED = preload("res://shaders/wardrobe_locked.gdshader")
const ART = preload("res://assets/priest_wardrobe.png")
const TITLES := ["Белая жрица","Багряная литургия","Лунная вуаль"]
const LEVELS := [1,3,7]
var pages: Control
var cards: Array[Control] = []
var selection := 0
var orbit := 0.0
var travel: Tween
var title: Label
var requirement: Label
var equip: Button
var spark_time := 0.0
var spark_ink: Node2D


static func portrait(index: int, base: Texture2D) -> Texture2D:
	if index == 0:
		return base
	var cell := ART.get_size()*Vector2(.5,1.0)
	var crop := AtlasTexture.new()
	crop.atlas = ART
	# Frame the alternate art to the measured crown, eye line and torso of the original.
	var offset := Vector2(.095 if index == 1 else .117,.0625)
	crop.region = Rect2(Vector2(cell.x*(index-1),0)+(cell*offset).round(),(cell*Vector2(.833333,.830078)).round())
	crop.filter_clip = true
	return crop


func _ready() -> void:
	clip_contents = true
	UI.shade(self,Rect2(Vector2.ZERO,size),MIST)
	selection = clampi(int(pages.game.s.priestCostume),0,TITLES.size()-1)
	orbit = selection
	for index in range(TITLES.size()):
		var card := UI.plate(self,Rect2(0,0,188,278),UI.INK,UI.GOLD,3)
		card.name = "CostumeCard%d" % index
		card.pivot_offset = card.size*.5
		var art := UI.picture(card,pages.app.hero_portrait(C.PRIEST,index),Rect2(5,5,178,268),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		if pages.game.profile_level() < LEVELS[index]:
			var effect := ShaderMaterial.new()
			effect.shader = LOCKED
			art.material = effect
			var lock := UI.plate(card,Rect2(63,108,62,62),Color("#180f20df"),UI.GOLD,2)
			UI.label(lock,"🔒",Rect2(Vector2.ZERO,lock.size),28,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		UI.trim(card,Rect2(Vector2.ZERO,card.size),26)
		cards.append(card)
	spark_ink = Node2D.new()
	spark_ink.z_index = 7
	add_child(spark_ink)
	spark_ink.draw.connect(draw_sparks)
	var left := UI.button(self,"‹",Rect2(9,285,47,51),func(): turn(-1),27)
	var right := UI.button(self,"›",Rect2(size.x-56,285,47,51),func(): turn(1),27)
	left.name = "CostumePrevious"
	right.name = "CostumeNext"
	left.z_index = 8
	right.z_index = 8
	title = UI.heading(self,"",Rect2(63,288,size.x-126,34),20)
	requirement = UI.label(self,"",Rect2(32,333,size.x-64,28),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	equip = UI.button(self,"",Rect2(size.x*.5-99,367,198,39),apply_choice,16)
	equip.name = "EquipCostume"
	update_cards()
	update_caption()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		turn(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		accept_event()


func turn(direction: int) -> void:
	if is_instance_valid(travel) and travel.is_running():
		return
	var angle := orbit+direction
	selection = posmod(roundi(angle),TITLES.size())
	spark_time = .36
	travel = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	travel.tween_method(set_orbit,orbit,angle,.34)
	travel.finished.connect(func():
		orbit = selection
		update_cards()
		update_caption())


func set_orbit(value: float) -> void:
	orbit = value
	update_cards()


func update_cards() -> void:
	for index in range(cards.size()):
		var offset := fposmod(index-orbit+1.5,3.0)-1.5
		var phase := offset*PI/3.0
		var depth := (1+cos(phase*1.35))*.5
		var card := cards[index]
		card.position = Vector2(size.x*.5+sin(phase)*170,140+(1-depth)*34)-card.size*.5
		card.scale = Vector2(1.0-.33*absf(sin(phase)),.69+.31*depth)
		card.z_index = 1+roundi(depth*5)
		card.modulate = Color(Color.WHITE.lerp(Color("#80717b"),1-depth),1.0-smoothstep(1.03,1.5,absf(offset)))


func update_caption() -> void:
	title.text = TITLES[selection]
	var locked: bool = pages.game.profile_level() < LEVELS[selection]
	var active: bool = pages.game.s.priestCostume == selection
	requirement.text = "Откроется на уровне профиля %d" % LEVELS[selection] if locked else ("Выбранный портрет" if active else "Наряд доступен")
	equip.text = "Закрыто" if locked else ("Надето" if active else "Надеть")
	equip.disabled = locked or active


func apply_choice() -> void:
	if pages.game.profile_level() < LEVELS[selection]:
		return
	pages.game.s.priestCostume = selection
	pages.app.commit()
	pages.app.social.broadcast_profile()
	update_caption()


func _process(delta: float) -> void:
	if spark_time > 0.0:
		spark_time = maxf(0,spark_time-delta)
		spark_ink.queue_redraw()


func draw_sparks() -> void:
	if spark_time <= 0.0:
		return
	var t := 1.0-spark_time/.36
	for i in range(13):
		var direction := Vector2.from_angle(i*2.399963)
		var point := Vector2(size.x*.5,142)+direction*(86+73*t)
		spark_ink.draw_circle(point,1.7,Color("#ffd387",sin(t*PI)*.88),true,-1.0,true)
