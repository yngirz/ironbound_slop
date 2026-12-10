extends Control

const UI = preload("res://scripts/ui_style.gd")
const GAME := "res://scenes/main.tscn"
const LOGO = preload("res://assets/ironbound_logo.png")
const ReleaseUpdate = preload("res://scripts/release_update.gd")
const HEARTH = preload("res://shaders/startup_hearth.gdshader")
const PROGRESS = preload("res://shaders/startup_progress.gdshader")
var gauge: ShaderMaterial
var progress_target := 0.0
var progress_visible := 0.0
var caption: Label
var seconds := 0.0
var updater: Node
var install: Button
var decline: Button
var loading := false

func _ready() -> void:
	get_window().title = "IRONBOUND"
	theme = UI.skin()
	var card := UI.plate(self,Rect2(0,0,560,260),Color("#251420"),Color("#a67949"),3)
	card.name = "StartupCard"
	card.add_theme_stylebox_override("panel",UI.ornate_box(UI.WINE.darkened(.42),UI.GOLD))
	UI.shade(card,Rect2(4,4,552,252),HEARTH)
	UI.trim(card,Rect2(0,0,560,260),42)
	var logo := UI.picture(card,LOGO,Rect2(24,7,512,143))
	logo.pivot_offset = Vector2(256,72)
	logo.scale = Vector2(.94,.94)
	logo.modulate.a = .0
	var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.tween_property(logo,"modulate:a",1.0,.62)
	reveal.tween_property(logo,"scale",Vector2.ONE,.78)
	var track := UI.plate(card,Rect2(73,154,414,23),Color("#100910"),Color("#dca269"),2)
	track.add_theme_stylebox_override("panel",UI.gradient_box(Color("#67282b"),Color("#200b14"),Color("#d69a58"),2))
	var line := UI.shade(track,Rect2(7,4,400,15),PROGRESS)
	line.name = "StartupProgress"
	gauge = line.material as ShaderMaterial
	line.set_meta("interface_fx",Color("#ecb96c"))
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var effects := preload("res://scripts/interface_fx.gd").new()
	effects.frame = card
	add_child(effects)
	caption = UI.strong(UI.label(card,"Загрузка игры…",Rect2(0,179,560,23),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	install = UI.button(card,"Да, обновить",Rect2(95,210,177,34),accept_update,16)
	decline = UI.button(card,"Нет, играть",Rect2(288,210,177,34),func(): load_game(""),16)
	install.hide()
	decline.hide()
	updater = ReleaseUpdate.new()
	add_child(updater)
	updater.offered.connect(offer_update)
	updater.ready_to_play.connect(load_game)
	updater.download_progress.connect(func(fraction: float): progress_target = clampf(fraction,0,1))
	caption.text = "Проверка обновлений…"
	updater.check()

func offer_update(version: String) -> void:
	caption.text = "Доступно обновление %s. Установить?" % version
	install.show()
	decline.show()

func accept_update() -> void:
	install.hide()
	decline.hide()
	caption.text = "Скачивание обновления…"
	progress_target = 0.0
	progress_visible = 0.0
	gauge.set_shader_parameter("scanning",false)
	updater.download()

func load_game(message: String) -> void:
	install.hide()
	decline.hide()
	caption.text = message if not message.is_empty() else "Загрузка игры…"
	seconds = 0.0
	progress_target = 0.0
	progress_visible = 0.0
	gauge.set_shader_parameter("scanning",false)
	loading = true
	if ResourceLoader.load_threaded_request(GAME) != OK:
		fail()

func _process(delta: float) -> void:
	progress_visible = lerpf(progress_visible,progress_target,1.0-exp(-delta*10.0))
	gauge.set_shader_parameter("completion",progress_visible)
	if not loading:
		return
	seconds += delta
	var progress := []
	match ResourceLoader.load_threaded_get_status(GAME,progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				progress_target = progress[0]
		ResourceLoader.THREAD_LOAD_LOADED:
			progress_target = 1.0
			if seconds >= .85:
				var scene := ResourceLoader.load_threaded_get(GAME) as PackedScene
				if scene == null or get_tree().change_scene_to_packed(scene) != OK:
					fail()
				else:
					set_process(false)
		_:
			fail()

func fail() -> void:
	caption.text = "Не удалось загрузить игру"
	set_process(false)
