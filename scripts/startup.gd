extends Control

const UI = preload("res://scripts/ui_style.gd")
const GAME := "res://scenes/main.tscn"
const LOGO = preload("res://assets/ironbound_logo.png")
const ReleaseUpdate = preload("res://scripts/release_update.gd")
var progress_bar: ProgressBar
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
	UI.trim(card,Rect2(0,0,560,260),42)
	UI.picture(card,LOGO,Rect2(18,10,524,146))
	progress_bar = ProgressBar.new()
	progress_bar.name = "StartupProgress"
	progress_bar.show_percentage = false
	progress_bar.step = .001
	progress_bar.add_theme_stylebox_override("background",UI.stone_box(Color("#100b12"),Color("#937049"),1))
	progress_bar.add_theme_stylebox_override("fill",UI.gradient_box(Color("#f4cd83"),Color("#963b3b"),Color("#edb875"),1))
	UI.put(card,progress_bar,Rect2(82,159,396,12))
	caption = UI.strong(UI.label(card,"Загрузка игры…",Rect2(0,179,560,23),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	install = UI.button(card,"Да, обновить",Rect2(95,210,177,34),accept_update,16)
	decline = UI.button(card,"Нет, играть",Rect2(288,210,177,34),func(): load_game(""),16)
	install.hide()
	decline.hide()
	updater = ReleaseUpdate.new()
	add_child(updater)
	updater.offered.connect(offer_update)
	updater.ready_to_play.connect(load_game)
	updater.download_progress.connect(func(fraction: float): progress_bar.value = fraction*100)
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
	updater.download()

func load_game(message: String) -> void:
	install.hide()
	decline.hide()
	caption.text = message if not message.is_empty() else "Загрузка игры…"
	seconds = 0.0
	loading = true
	if ResourceLoader.load_threaded_request(GAME) != OK:
		fail()

func _process(delta: float) -> void:
	if not loading:
		return
	seconds += delta
	var progress := []
	match ResourceLoader.load_threaded_get_status(GAME,progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				progress_bar.value = progress[0]*100.0
		ResourceLoader.THREAD_LOAD_LOADED:
			progress_bar.value = 100.0
			if seconds >= .65:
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
