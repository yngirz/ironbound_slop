extends Control

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")
const Bond = preload("res://scripts/hero_bond.gd")
const MIST = preload("res://shaders/legacy_mist.gdshader")
const LOCKED = preload("res://shaders/wardrobe_locked.gdshader")
const PRIEST_ART = preload("res://assets/priest_wardrobe.png")
const GUNNER_ART = preload("res://assets/gunner_wardrobe.png")
const HERO_ART = preload("res://assets/hero_wardrobe.png")
# Atlas order, with two adjacent costumes per hero.
const ATLAS_HEROES := [C.ARCHER,C.NOON,C.LINA,C.SUCCUBUS,C.ASSASSIN,C.KLIN,C.KNIGHT,C.RUNEMAGE,C.SAMURAI,C.SWORDSMAN]
const EXPANSION_ART = preload("res://assets/expansion_wardrobe.png")
const TRIO_ART := [
	[preload("res://assets/wardrobe_azriel.png")],
	[preload("res://assets/wardrobe_etta.png")],
	[preload("res://assets/wardrobe_aurelia_red.png"), preload("res://assets/wardrobe_aurelia_gold.png")]
]
const TITLES := {
	19: ["Азраэль","Ритуальные ризы","Киберброня"],
	20: ["Этта","Вишнёвый атлас","Белый фарфор"],
	21: ["Аврелия","Бордовая королева","Златая леди"],
	C.Expansion.WITCH: ["Мора","Ночная смена","Розовое заклятье"],
	C.Expansion.GUIDE: ["Ива","Белая омела","Багряный обет"],
	C.Expansion.ARCHIVIST: ["Веспа","Хранительница тайн","Лунная брошь"],
	C.Expansion.EXECUTIONER: ["Гарт","Чёрный бархат","Грозные рюши"],
	C.Expansion.HARLEQUIN: ["Финн","Праздничный шут","Кошмарный шут"],
	C.Expansion.QUEEN: ["Ливия","Костяной венец","Изумрудный трон"],
	C.Expansion.MOTH: ["Элира","Ночной мотылёк","Весенний свет"],
	C.KNIGHT: ["Рыцарь","Багряный дозор","Золотой страж"],
	C.PRIEST: ["Белая жрица","Багряная литургия","Лунная вуаль"],
	C.GUNNER: ["Полевой стрелок","Бархатная аристократка","Белый корсаж"],
	C.ASSASSIN: ["Ассасин","Песчаный странник","Воронов плащ"],
	C.SUCCUBUS: ["Лилит","Терновая корона","Падший нимб"],
	C.RUNEMAGE: ["Каэль","Печатник прилива","Звёздный архив"],
	C.LINA: ["Лина","Лунная пряха","Алая пряха"],
	C.KLIN: ["Клин","Магмовый каркас","Солнечный каркас"],
	C.ARCHER: ["Лесная лучница","Лунный дозор","Алая стрела"],
	C.SWORDSMAN: ["Вейн","Северный клинок","Ночной герольд"],
	C.NOON: ["Нун","Мантия феникса","Солнечная корона"],
	C.SAMURAI: ["Рэн","Белый журавль","Сумеречный клинок"],
}
const SAVE_KEYS := {C.PRIEST:"priestCostume",C.GUNNER:"gunnerCostume"}
var pages: Control
var hero := C.PRIEST
var cards: Array[Control] = []
var costume_art: Array[TextureRect] = []
var locks: Array[Panel] = []
var locked_art := ShaderMaterial.new()
var selection := 0
var orbit := 0.0
var travel: Tween
var title: Label
var requirement: Label
var equip: Button
var spark_time := 0.0
var spark_ink: Node2D


static func supports(hero_id: int) -> bool:
	return TITLES.has(hero_id)

static func selected_costume(state: Dictionary, hero_id: int) -> int:
	if SAVE_KEYS.has(hero_id):
		return int(state.get(SAVE_KEYS[hero_id],0))
	var choices: Array = state.get("heroCostumes",[])
	return int(choices[hero_id]) if hero_id >= 0 and hero_id < choices.size() else 0

static func set_costume(state: Dictionary, hero_id: int, index: int) -> void:
	if SAVE_KEYS.has(hero_id):
		state[SAVE_KEYS[hero_id]] = index
	else:
		state.heroCostumes[hero_id] = index

static func portrait(hero_id: int, index: int, base: Texture2D, wide := false) -> Texture2D:
	if index < 1 or index > 2 or not supports(hero_id):
		return base
	var crop := AtlasTexture.new()
	if hero_id >= 19:
		var art: Array = TRIO_ART[hero_id-19]
		var paired := art.size() == 1
		crop.atlas = art[0 if paired else index-1]
		var width := crop.atlas.get_width() / (2 if paired else 1)
		var inset := 6 if paired else 0
		var w := width-2*inset
		var x := width*(index-1) if paired else 0
		crop.region = Rect2(x+inset,0,w,w if wide else crop.atlas.get_height())
	elif hero_id >= C.Expansion.FIRST:
		var tile := 2*(hero_id-C.Expansion.FIRST)+index-1
		var side := EXPANSION_ART.get_width()/4
		crop.atlas = EXPANSION_ART
		crop.region = Rect2(tile%4*side,tile/4*side,side,side)
		# Keep the full painting in squad and details, crop the sides for tall cards.
		if not wide:
			crop.region = crop.region.grow_individual(-69,0,-69,0)
	elif hero_id == C.PRIEST:
		crop.atlas = PRIEST_ART
		var cell: Vector2 = crop.atlas.get_size()*Vector2(.5,1.0)
		# Match the crown and eye line of the base portrait.
		var offset := Vector2(.095 if index == 1 else .117,.0625)
		crop.region = Rect2(Vector2(cell.x*(index-1),0)+(cell*offset).round(),(cell*Vector2(.833333,.830078)).round())
	elif hero_id == C.GUNNER:
		crop.atlas = GUNNER_ART
		var cell: Vector2 = crop.atlas.get_size()*Vector2(.5,1.0)
		crop.region = Rect2(Vector2(cell.x*(index-1),0),cell)
	else:
		crop.atlas = HERO_ART
		var hero_cell := ATLAS_HEROES.find(hero_id)
		var cell: Vector2 = crop.atlas.get_size()/Vector2(4,5)
		var column := (hero_cell % 2)*2+index-1
		var row := floori(hero_cell*.5)
		crop.region = Rect2(Vector2(column,row)*cell,cell)
	crop.filter_clip = true
	return crop


func _ready() -> void:
	clip_contents = true
	locked_art.shader = LOCKED
	UI.shade(self,Rect2(Vector2.ZERO,size),MIST)
	selection = clampi(selected_costume(pages.game.s,hero),0,TITLES[hero].size()-1)
	orbit = selection
	for index in range(TITLES[hero].size()):
		var card := UI.plate(self,Rect2(0,0,188,278),UI.INK,UI.GOLD,3)
		card.name = "CostumeCard%d" % index
		card.pivot_offset = card.size*.5
		costume_art.append(UI.picture(card,pages.app.hero_portrait(hero,index),Rect2(5,5,178,268),TextureRect.STRETCH_KEEP_ASPECT_COVERED))
		var lock := UI.plate(card,Rect2(63,108,62,62),Color("#180f20df"),UI.GOLD,2)
		UI.label(lock,"🔒",Rect2(Vector2.ZERO,lock.size),28,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		locks.append(lock)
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
	refresh_access()

func refresh_access() -> void:
	for index in range(cards.size()):
		var locked := not Bond.costume_unlocked(pages.game.s,hero,index)
		costume_art[index].material = locked_art if locked else null
		locks[index].visible = locked
	update_caption()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		turn(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		accept_event()


func turn(direction: int) -> void:
	if is_instance_valid(travel) and travel.is_running():
		return
	var angle := orbit+direction
	selection = posmod(roundi(angle),TITLES[hero].size())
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
	title.text = TITLES[hero][selection]
	var bond_state: Dictionary = pages.game.s
	var locked := not Bond.costume_unlocked(bond_state,hero,selection)
	var active: bool = selected_costume(pages.game.s,hero) == selection
	requirement.text = "Диалоги · привязанность %d / %d" % [Bond.affinity(bond_state,hero),Bond.COSTUMES[selection]] if locked else ("Выбранный портрет" if active else "Наряд доступен")
	equip.text = "Закрыто" if locked else ("Надето" if active else "Надеть")
	equip.disabled = locked or active


func apply_choice() -> void:
	if not Bond.costume_unlocked(pages.game.s,hero,selection):
		return
	set_costume(pages.game.s,hero,selection)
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
