extends Node

signal status_changed(text: String)

const C = preload("res://scripts/catalog.gd")
const DEFAULT_APPLICATION_ID := "1578129740722610176"
const PRIESTESS_ASSET := "priestess"
const SETTINGS := "user://ironbound_discord.cfg"
const RESOURCE := "res://native/discord_presence.bin"
const BRIDGE := "user://discord_presence_v1.exe"
const POLL_INTERVAL := 2.0

var game
var enabled := false
var child_pid := -1
var session := ""
var last_payload := ""
var poll := 0.0
var session_started := 0
var status := ""

func supported() -> bool:
	return OS.get_name() == "Windows"

func _ready() -> void:
	session_started = int(Time.get_unix_time_from_system())
	var config := ConfigFile.new()
	if supported() and "--ironbound-test" not in OS.get_cmdline_user_args():
		config.load(SETTINGS)
		enabled = config.get_value("discord","enabled",true) == true
	if not supported():
		set_status("Доступно в Windows")
	elif enabled:
		poll = POLL_INTERVAL
		set_status("Подключаемся к Discord…")
	else:
		set_status("Выключено")
	set_process(enabled)

func set_enabled(value: bool) -> Error:
	if not supported():
		return ERR_UNAVAILABLE
	var config := ConfigFile.new()
	config.set_value("discord","enabled",value)
	var error := config.save(SETTINGS)
	if error != OK:
		return error
	enabled = value
	if not enabled:
		stop_bridge()
		set_status("Выключено")
	else:
		poll = POLL_INTERVAL
		set_status("Подключаемся к Discord…")
	set_process(enabled)
	return OK

func set_status(text: String) -> void:
	if status != text:
		status = text
		status_changed.emit(text)

func activity() -> Dictionary:
	var mode: String = game.difficulty_name()
	var details := ""
	var head: String = "Пауза · " if game.s.paused else ""
	if game.s.abyss:
		details = "%sБездна · %s" % [head,"босс %d" % (game.s.abyssWave+1) if game.s.abyssActive else "между забегами"]
	else:
		details = "%s%s · %d. %s" % [head,mode,game.s.stage+1,C.ZONES[game.s.stage]]
	var state := "Профиль ур. %d" % game.profile_level()
	if game.s.abyss:
		state += " · Боссов: %d" % game.s.abyssWave
	else:
		var goal: int = game.route_goal(game.s.stage,game.s.hardcore)
		var repeats: bool = game.s.cleared[game.s.stage] or (game.s.farmLock and game.s.stage < 9)
		var kills: int = 1+posmod(game.s.kills-1,goal) if repeats and game.s.kills > 0 else mini(game.s.kills,goal)
		if game.s.enemy != null and game.s.enemy.b:
			kills = goal
		var progress := clampi(roundi(100.0*kills/goal),0,100)
		state += " · Этап: %d%%" % progress
	return {"type":0,"details":details,"state":state,"timestamps":{"start":session_started},
		"assets":{"large_image":PRIESTESS_ASSET,"large_text":"IRONBOUND · Жрица"}}

func _process(delta: float) -> void:
	poll += delta
	if poll < POLL_INTERVAL:
		return
	poll = 0.0
	if child_pid <= 0 or not OS.is_process_running(child_pid):
		stop_bridge()
		if not launch_bridge():
			set_status("Не удалось запустить подключение")
			poll = -8.0
			return
	var current := JSON.stringify(activity())
	if current != last_payload:
		write_activity(current)
	var filename := session+".status"
	if not FileAccess.file_exists(filename):
		return
	match FileAccess.get_file_as_string(filename).strip_edges():
		"connected": set_status("Активность отправлена в Discord")
		"rejected": set_status("Discord отклонил активность")
		_: set_status("Ожидание настольного Discord…")

func launch_bridge() -> bool:
	var helper := FileAccess.get_file_as_bytes(RESOURCE)
	if helper.size() < 2 or helper[0] != 0x4d or helper[1] != 0x5a:
		return false
	if not FileAccess.file_exists(BRIDGE) or FileAccess.get_file_as_bytes(BRIDGE) != helper:
		var file := FileAccess.open(BRIDGE,FileAccess.WRITE)
		if file == null:
			return false
		file.store_buffer(helper)
		file.close()
	session = "user://discord_activity_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not write_activity(JSON.stringify(activity())):
		stop_bridge()
		return false
	child_pid = OS.create_process(ProjectSettings.globalize_path(BRIDGE),
		PackedStringArray([str(OS.get_process_id()),DEFAULT_APPLICATION_ID,ProjectSettings.globalize_path(session)]),false)
	return child_pid > 0

func write_activity(payload: String) -> bool:
	var file := FileAccess.open(session,FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(payload)
	file.close()
	last_payload = payload
	return true

func stop_bridge() -> void:
	if not session.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session))
		session = ""
	last_payload = ""
	child_pid = -1

func _exit_tree() -> void:
	stop_bridge()
