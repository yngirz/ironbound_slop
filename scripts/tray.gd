extends Node

const OPEN := 1
const PAUSE := 2
const EXIT := 3
const TASKBAR_RESOURCE := "res://native/tray_window.bin"
const TASKBAR_CACHE := "user://tray_window_v4.exe"
var indicator: StatusIndicator
var popup: PopupMenu
var app
var in_tray := false
var taskbar_helper := ""
var taskbar_helper_pid := -1
var window_action := ""
var helper_action := ""
var visibility_pid := -1
var visibility_path := ""
var visibility_timer := 0.0
var rendering_suspended := false
var manage_render_budget := false

func supported() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR) and not Engine.is_embedded_in_editor()

func _ready() -> void:
	manage_render_budget = not app.testing
	if not supported():
		return
	get_tree().auto_accept_quit = false
	indicator = StatusIndicator.new()
	indicator.name = "TrayIcon"
	indicator.visible = false
	indicator.icon = app.icon("ironbound_icon")
	indicator.tooltip = "IRONBOUND"
	indicator.pressed.connect(on_indicator_pressed)
	add_child(indicator)
	popup = PopupMenu.new()
	popup.name = "TrayMenu"
	popup.prefer_native_menu = true
	popup.add_item("Открыть",OPEN)
	popup.add_item("Пауза",PAUSE)
	popup.add_separator()
	popup.add_item("Выйти",EXIT)
	popup.id_pressed.connect(handle_action)
	indicator.add_child(popup)
	indicator.menu = indicator.get_path_to(popup)
	app.get_window().focus_entered.connect(on_focus_entered)
	if OS.get_name() == "Windows":
		taskbar_helper = unpack_taskbar_helper()
		if not taskbar_helper.is_empty():
			indicator.visible = true
			hide_taskbar_button()
			if manage_render_budget:
				visibility_path = OS.get_temp_dir().path_join("ironbound-window-%d.txt" % OS.get_process_id())
				DirAccess.remove_absolute(visibility_path)
				var args := taskbar_arguments("observe")
				args.append(visibility_path)
				visibility_pid = OS.create_process(taskbar_helper,args,false)

func on_indicator_pressed(mouse_button: int, _position: Vector2i) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		restore()

func unpack_taskbar_helper() -> String:
	var helper := FileAccess.get_file_as_bytes(TASKBAR_RESOURCE)
	if helper.size() < 2 or helper[0] != 0x4d or helper[1] != 0x5a:
		return ""
	var cache := ProjectSettings.globalize_path(TASKBAR_CACHE)
	if FileAccess.file_exists(cache) and FileAccess.get_file_as_bytes(cache) == helper:
		return cache
	var file := FileAccess.open(cache,FileAccess.WRITE)
	if file == null:
		return ""
	file.store_buffer(helper)
	file.close()
	return cache

func taskbar_arguments(action: String) -> PackedStringArray:
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,app.get_window().get_window_id())
	return PackedStringArray([action,str(handle),str(OS.get_process_id())])

var input_pipe := {}

func send_input_mode(command: String):
	if taskbar_helper.is_empty(): return
	if input_pipe.is_empty() or not OS.is_process_running(input_pipe.pid):
		input_pipe = OS.execute_with_pipe(taskbar_helper,taskbar_arguments("input"))
	if not input_pipe.is_empty():
		input_pipe.stdio.store_line(command)
		input_pipe.stdio.flush()

func hide_taskbar_button() -> void:
	if not taskbar_helper.is_empty():
		window_action = "apply"

func _process(delta: float) -> void:
	if manage_render_budget:
		visibility_timer -= delta
		if visibility_timer <= 0.0:
			visibility_timer = .35
			update_render_budget()
	if taskbar_helper_pid > 0 and OS.is_process_running(taskbar_helper_pid):
		return
	if helper_action == "show" and not in_tray:
		app.get_window().grab_focus()
		app.paint()
	helper_action = window_action
	window_action = ""
	if not helper_action.is_empty():
		taskbar_helper_pid = OS.create_process(taskbar_helper,taskbar_arguments(helper_action),false)

func update_render_budget() -> void:
	var window: Window = app.get_window()
	var covered := not window.has_focus() and visibility_pid > 0 and FileAccess.file_exists(visibility_path) and FileAccess.get_file_as_string(visibility_path) == "covered"
	var suspend := in_tray or window.mode == Window.MODE_MINIMIZED or covered
	Engine.max_fps = 12 if suspend else 60
	if suspend == rendering_suspended:
		return
	rendering_suspended = suspend
	RenderingServer.render_loop_enabled = not suspend
	app.battle.set_process(not suspend)
	if not suspend:
		app.paint()

func _exit_tree() -> void:
	if not input_pipe.is_empty():
		input_pipe.stdio.close()
	if rendering_suspended:
		RenderingServer.render_loop_enabled = true
		Engine.max_fps = 0

func taskbar_button_is_hidden() -> bool:
	return not taskbar_helper.is_empty() and OS.execute(taskbar_helper,taskbar_arguments("check")) == 0

func native_window_is(state: String) -> bool:
	return not taskbar_helper.is_empty() and OS.execute(taskbar_helper,taskbar_arguments(state)) == 0

func minimize() -> void:
	if indicator == null:
		app.get_window().mode = Window.MODE_MINIMIZED
		return
	if in_tray:
		return
	app.save_now()
	refresh_menu()
	in_tray = true
	app.battle.set_process(false)
	if manage_render_budget:
		update_render_budget()
	indicator.visible = true
	if taskbar_helper.is_empty():
		app.get_window().mode = Window.MODE_MINIMIZED
	else:
		window_action = "hide"

func restore() -> void:
	var window: Window = app.get_window()
	if not taskbar_helper.is_empty():
		in_tray = false
		app.battle.set_process(true)
		window_action = "show"
		return
	window.mode = Window.MODE_WINDOWED
	window.grab_focus()
	on_focus_entered()

func on_focus_entered() -> void:
	if manage_render_budget:
		update_render_budget()
	if not taskbar_helper.is_empty() or not in_tray or app.get_window().mode == Window.MODE_MINIMIZED:
		return
	in_tray = false
	app.battle.set_process(true)
	indicator.visible = not taskbar_helper.is_empty()
	app.paint()

func refresh_menu() -> void:
	if popup != null:
		popup.set_item_text(popup.get_item_index(PAUSE),"Продолжить" if app.game.s.paused else "Пауза")

func handle_action(id: int) -> void:
	match id:
		OPEN: restore()
		PAUSE:
			app.toggle_pause()
			refresh_menu()
		EXIT: app.exit_game()
