extends Control

const C = preload("res://scripts/catalog.gd")
const UI = preload("res://scripts/ui_style.gd")
const SCENE = preload("res://assets/camp_backdrop.png")
const SPRITES = preload("res://assets/camp_heroes.png")
const EXTRA_SPRITES = preload("res://assets/expansion_camp.png")
const CELL := Vector2(108,96)
const IDLE_SEQUENCE := [0,0,1,1,2,2,1,0,0,0]
const JOBS := ["Полирует клинок","Готовит перевязь","Чистит пушку","Правит кинжал",
	"Сматывает плеть","Сверяет руны","Наматывает нить","Чинит энергощит",
	"Оперяет стрелы","Смазывает меч","Греет ладони","Правит катану",
	"Закрывает трещины","Проверяет узы","Читает печати","Чистит молот","Тасует карты","Чинит копьё","Плетёт кокон", "Молится", "Заваривает чай", "Считает монеты"]
const REST_TINT := Color("#ebc88e")

var app: Control
var clock := 0.0
var timer: Label
var route: Label
var progress: ProgressBar
var names: Array[Label] = []
var jobs: Array[Label] = []
var members: Array[int] = []
var spots: Array[float] = []
var art: Node2D
var backdrop: TextureRect
var strip_mode := false
var strip_info: Label
var footer: Panel
var standard: Array[Control] = []
var leave_dialog: ColorRect

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	standard.append(UI.plate(self,Rect2(0,0,616,398),Color("#1a131d"),UI.GOLD))
	var background := UI.picture(self,SCENE,Rect2(2,2,612,312),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	backdrop = background
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art = Node2D.new()
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(art)
	art.draw.connect(draw_camp)
	var heading := UI.plate(self,Rect2(10,9,596,52),Color("#21172be3"),Color("#be8a58"),1)
	UI.heading(heading,"ПРИВАЛ У КОСТРА",Rect2(0,0,596,31),23)
	route = UI.label(heading,"",Rect2(8,29,580,19),13,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	for slot in range(3):
		names.append(UI.strong(UI.label(self,"",Rect2(0,269,148,19),15,REST_TINT,HORIZONTAL_ALIGNMENT_CENTER)))
		jobs.append(UI.label(self,"",Rect2(0,288,148,18),13,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	footer = UI.plate(self,Rect2(10,315,596,74),Color("#251927"),Color("#96684b"),1)
	UI.strong(UI.label(footer,"+%d%% урона   ·   +20%% золота за бой   ·   2 ч" % app.game.camp_damage_percent(),Rect2(13,6,395,21),15,REST_TINT))
	timer = UI.label(footer,"",Rect2(13,46,395,20),14,UI.TEXT)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = app.game.CAMP_REST_SECONDS
	progress.add_theme_stylebox_override("background",UI.gradient_box(Color("#38242b"),Color("#17121c"),Color("#916545"),1))
	progress.add_theme_stylebox_override("fill",UI.gradient_box(Color("#ffcc83"),Color("#9a4131"),Color("#dda46c"),1))
	UI.put(footer,progress,Rect2(13,31,390,10))
	var leave := UI.button(footer,"Свернуть лагерь",Rect2(416,20,167,35),confirm_leave,15)
	leave.name = "LeaveCamp"
	leave.tooltip_text = "Вернуться сейчас. Бонус выдаётся после полного отдыха."

	standard.append(heading)
	standard.append(footer)
	strip_info = UI.strong(UI.label(self,"",Rect2(208,212,204,23),15,REST_TINT,HORIZONTAL_ALIGNMENT_CENTER))
	strip_info.add_theme_color_override("font_outline_color",Color("#160d15"))
	strip_info.add_theme_constant_override("outline_size",5)
	strip_info.mouse_filter = Control.MOUSE_FILTER_STOP
	strip_info.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	strip_info.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			confirm_leave())
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_info.hide()

func set_strip(enabled: bool) -> void:
	close_leave_dialog()
	strip_mode = enabled
	z_index = 0 if enabled else 35
	position = Vector2.ZERO if enabled else Vector2(2,44)
	size = Vector2(706,244) if enabled else Vector2(616,398)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if enabled else Control.MOUSE_FILTER_STOP
	for part in standard:
		part.visible = not enabled
	for i in names.size():
		names[i].visible = not enabled and i < members.size()
		jobs[i].visible = names[i].visible
	strip_info.visible = enabled
	progress.reparent(self if enabled else footer,false)
	progress.position = Vector2(220,233) if enabled else Vector2(13,31)
	progress.size = Vector2(180,6) if enabled else Vector2(390,10)
	art.position = Vector2(2,-40) if enabled else Vector2.ZERO
	backdrop.position = Vector2(4,-38) if enabled else Vector2(2,2)
	backdrop.material = null
	if enabled:
		var mist := ShaderMaterial.new()
		mist.shader = preload("res://shaders/camp_edges.gdshader")
		backdrop.material = mist

func confirm_leave() -> void:
	if is_instance_valid(leave_dialog) or app.game.s.campRemaining <= 0.0:
		return
	leave_dialog = ColorRect.new()
	leave_dialog.name = "CampLeaveConfirmation"
	leave_dialog.color = Color("#120b17d9")
	leave_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	leave_dialog.z_index = 12
	UI.put(self,leave_dialog,Rect2(Vector2.ZERO,size))
	var card := UI.plate(leave_dialog,Rect2((size-Vector2(470,225))*.5,Vector2(470,225)),Color("#291a28"),UI.GOLD,2)
	card.add_theme_stylebox_override("panel",UI.ornate_box(Color("#2e1d2b"),Color("#c59263")))
	UI.reveal(card)
	UI.trim(card,Rect2(Vector2.ZERO,card.size),31)
	UI.banner(card,Rect2(14,12,442,44),true)
	UI.heading(card,"Свернуть лагерь?",Rect2(14,12,442,44),23)
	UI.label(card,"Отряд вернётся на прежнее поле боя.\nНакопленное время отдыха сбросится.",Rect2(28,66,414,54),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.strong(UI.label(card,"Бонус выдаётся после 30 минут отдыха.",Rect2(28,124,414,24),15,REST_TINT,HORIZONTAL_ALIGNMENT_CENTER))
	var cancel := UI.button(card,"Продолжить отдых",Rect2(23,165,204,41),close_leave_dialog,16)
	cancel.name = "StayInCamp"
	var accept := UI.button(card,"Свернуть лагерь",Rect2(243,165,204,41),func():
		close_leave_dialog()
		app.leave_camp(),16)
	accept.name = "ConfirmLeaveCamp"
	accept.add_theme_stylebox_override("normal",UI.stone_box(Color("#5d2836"),Color("#be8060")))
	accept.add_theme_stylebox_override("hover",UI.stone_box(Color("#813c47"),UI.GOLD))
	cancel.grab_focus()

func close_leave_dialog() -> void:
	if is_instance_valid(leave_dialog):
		remove_child(leave_dialog)
		leave_dialog.queue_free()
		leave_dialog = null

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(leave_dialog) and event.is_action_pressed("ui_cancel"):
		close_leave_dialog()
		get_viewport().set_input_as_handled()

func refresh() -> void:
	var game = app.game
	if game.s.campRemaining <= 0.0:
		close_leave_dialog()
		hide()
		return
	if not visible:
		modulate.a = .1
		show()
		create_tween().tween_property(self,"modulate:a",1.0,.32).set_trans(Tween.TRANS_SINE)
	route.text = "После отдыха · "+("Бездна" if game.s.abyss else C.ZONES[game.s.stage])
	var remaining := ceili(game.s.campRemaining)
	timer.text = "%02d:%02d до возвращения" % [remaining/60,remaining%60]
	progress.value = game.CAMP_REST_SECONDS-game.s.campRemaining
	if strip_mode:
		strip_info.text = "Привал · %02d:%02d" % [remaining/60,remaining%60]
	var next: Array[int] = []
	for hero: int in game.s.partySlots:
		if game.available(hero):
			next.append(hero)
	if next != members:
		members = next
		spots.assign([[184.0],[171.0,449.0],[96.0,486.0,230.0]][mini(2,maxi(0,members.size()-1))])
		for slot in range(names.size()):
			names[slot].visible = not strip_mode and slot < members.size()
			jobs[slot].visible = names[slot].visible
			if slot < members.size():
				var label_x := spots[slot]-74
				names[slot].position.x = label_x
				jobs[slot].position.x = label_x
				names[slot].text = C.SHORT[members[slot]]
				jobs[slot].text = JOBS[members[slot]]

func _process(delta: float) -> void:
	if not is_visible_in_tree() or get_window().mode == Window.MODE_MINIMIZED or (is_instance_valid(app.tray) and app.tray.rendering_suspended):
		return
	clock += delta
	art.queue_redraw()

func draw_camp() -> void:
	var fire := Vector2(308,242)
	var pulse := .94+.06*sin(clock*9.6)
	for ring in range(6,0,-1):
		art.draw_circle(fire-Vector2(0,9),ring*8.0*pulse,Color(1.0,.38,.16,.022))
	for pixel in range(28):
		var phase := fposmod(clock*(.65+float(pixel%5)*.11)+pixel*.179,1.0)
		var drift := cos(pixel*8.31+phase*6.0)*(17.0-phase*12.0)
		var at := fire+Vector2(drift,-phase*(38+pixel%20)).round()
		var tint := Color("#fff1b1").lerp(Color("#ee492a"),phase)
		tint.a = (1.0-phase)*.95
		art.draw_rect(Rect2(at,Vector2(4,4)-Vector2.ONE*phase*2),tint)
	for slot in range(members.size()):
		var hero := members[slot]
		var phase := posmod(floori(clock*(5.0+float(hero%4)*.31))+hero*2,IDLE_SEQUENCE.size())
		var frame: int = IDLE_SEQUENCE[phase]
		var at := Vector2(spots[slot]-66,139 if slot < 2 else 147)
		var mirror := spots[slot] > fire.x
		art.draw_set_transform(Vector2(spots[slot],at.y),0.0,Vector2(-1.0 if mirror else 1.0,1.0))
		var sheet: Texture2D = EXTRA_SPRITES if hero >= C.Expansion.FIRST else SPRITES
		var row := hero-C.Expansion.FIRST if hero >= C.Expansion.FIRST else hero
		if hero == 22:
			var angel = preload("res://scripts/seraph_art.gd")
			angel.pose(art,angel.ACTION,2+2*sin(clock*1.5),Vector2(0,59),118,Color.WHITE)
			art.draw_set_transform(Vector2.ZERO)
			continue
		if hero>=19:
			sheet=preload("res://assets/trio_camp.png")
			row=hero-19
		art.draw_texture_rect_region(sheet,Rect2(-66,0,132,117),Rect2(Vector2(frame,row)*CELL,CELL),Color.WHITE)
		art.draw_set_transform(Vector2.ZERO)
		var tint: Color = C.HERO_COLORS[hero].lightened(.3)
		var glint := at+Vector2(63 if mirror else 69,73)
		if frame == 2:
			match hero:
				C.PRIEST,C.ARCHER,C.SUCCUBUS:
					art.draw_rect(Rect2(glint,Vector2(2,2)),Color(tint,.6))
				C.NOON,C.RUNEMAGE,C.LINA:
					for i in range(3):
						var mote := glint+Vector2((i-1)*7,-5-i*frame)
						art.draw_rect(Rect2(mote,Vector2(2,2)),Color(tint,.38+i*.12))
				_:
					art.draw_rect(Rect2(glint,Vector2(2,7)),Color(tint,.55))
					art.draw_rect(Rect2(glint+Vector2(-2,2),Vector2(6,2)),Color(tint,.75))
	if app.game.pet_active() == app.game.FINEK:
		var cat := preload("res://assets/finek_rest.png")
		var cell := cat.get_size()/4.0
		var pose: int = [0,1,2,3,2,1][int(clock*2.0)%6]
		var breath := sin(clock*2.4)*1.3
		art.draw_texture_rect_region(cat,Rect2(369,182-breath,84,86+breath),Rect2(Vector2(pose,3)*cell,cell))
		for i in 2:
			var drift := fmod(clock*.45+i*.5,1.0)
			art.draw_string(ThemeDB.fallback_font,Vector2(434+sin(drift*5)*5,220-26*drift),"z",HORIZONTAL_ALIGNMENT_LEFT,-1,12+int(drift*5),Color(1,.87,.63,sin(drift*PI)))
