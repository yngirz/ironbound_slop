extends Node

signal offered(version: String)
signal ready_to_play(message: String)
signal download_progress(fraction: float)

const CONFIG := "ironbound_updates.cfg"
const ASSET := "IRONBOUND-Windows.zip"
const RELEASE_MANIFEST := "ironbound-release.json"
const INSTALLER := "res://native/install_update.ps1"
const MAX_DOWNLOAD := 250_000_000
const CHECK_LOG := "user://ironbound-update-check.log"
const CHECK_SOURCES := ["Манифест репозитория","Манифест релиза","API GitHub"]
var request := HTTPRequest.new()
var asset_url := ""
var asset_bytes := 0
var asset_sha := ""
var archive := ""
var downloading := false
var best_candidate: Dictionary = {}
var saw_valid_version := false
var check_nonce := ""

static func version_numbers(tag: String) -> Array[int]:
	var result: Array[int] = []
	var parts := tag.trim_prefix("v").split(".")
	if parts.size() != 3:
		return []
	for part in parts:
		if not part.is_valid_int() or part.begins_with("+") or part.begins_with("-") or part.length() > 6:
			return []
		result.append(int(part))
	return result

static func is_newer(remote: String, installed: String) -> bool:
	var latest := version_numbers(remote)
	var current := version_numbers(installed)
	if latest.is_empty() or current.is_empty():
		return false
	for index in range(3):
		if latest[index] != current[index]:
			return latest[index] > current[index]
	return false

static func release_asset(response: Variant, repository: String, installed: String) -> Dictionary:
	if not response is Dictionary or response.get("draft",true) or response.get("prerelease",true):
		return {}
	var tag := str(response.get("tag_name",""))
	if not is_newer(tag,installed) or not response.get("assets") is Array:
		return {}
	var url := "https://github.com/%s/releases/download/%s/%s" % [repository,tag,ASSET]
	for asset in response.assets:
		if not asset is Dictionary or asset.get("name") != ASSET or asset.get("browser_download_url") != url:
			continue
		var digest := str(asset.get("digest","")).to_lower()
		var length := int(asset.get("size",0))
		if digest.begins_with("sha256:") and digest.length() == 71 and length > 0 and length <= MAX_DOWNLOAD:
			var hash := digest.substr(7)
			if hash.is_valid_hex_number(false):
				return {"url":url,"sha":hash,"length":length,"version":tag}
	return {}

func check() -> void:
	var args := OS.get_cmdline_user_args()
	if "--ironbound-update-failed" in args:
		ready_to_play.emit("Обновление не установлено · запускаем игру")
		return
	if OS.get_name() != "Windows" or OS.has_feature("editor") or "--ironbound-test" in args or "--ironbound-skip-update" in args:
		ready_to_play.emit("")
		return
	var config := ConfigFile.new()
	var trace := FileAccess.open(CHECK_LOG,FileAccess.WRITE)
	if trace != null:
		trace.store_line("IRONBOUND "+str(ProjectSettings.get_setting("application/config/version","")))
		trace.close()
	if config.load(OS.get_executable_path().get_base_dir().path_join(CONFIG)) != OK:
		log_check("Конфиг обновлений отсутствует или не читается.")
		ready_to_play.emit("")
		return
	var repository := str(config.get_value("updates","github","")).strip_edges()
	var pattern := RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9][A-Za-z0-9_.-]*$")
	if pattern.search(repository) == null:
		log_check("Некорректный адрес репозитория в конфиге обновлений.")
		ready_to_play.emit("")
		return
	add_child(request)
	request.body_size_limit = 512_000
	best_candidate.clear()
	saw_valid_version = false
	check_nonce = str(int(Time.get_unix_time_from_system()))
	check_source(repository,0)

func check_source(repository: String, source: int) -> void:
	var urls := [
		"https://raw.githubusercontent.com/%s/main/%s" % [repository,RELEASE_MANIFEST],
		"https://github.com/%s/releases/latest/download/%s" % [repository,RELEASE_MANIFEST],
		"https://api.github.com/repos/%s/releases/latest" % repository
	]
	request.timeout = 7.0
	if check_nonce.is_empty():
		check_nonce = str(int(Time.get_unix_time_from_system()))
	var url: String = urls[source] + "?check=" + check_nonce
	var received := func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		handle_check(repository,source,result,code,body)
	request.request_completed.connect(received,CONNECT_ONE_SHOT)
	var error := request.request(url,["User-Agent: IRONBOUND-Updater","Accept: application/json","Cache-Control: no-cache"])
	if error != OK:
		request.request_completed.disconnect(received)
		handle_check(repository,source,error,0,PackedByteArray())

func handle_check(repository: String, source: int, result: int, code: int, body: PackedByteArray) -> void:
	var response: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	var tag := str(response.get("tag_name","")) if response is Dictionary else ""
	log_check("%s · HTTP %d · результат %d · %s" % [CHECK_SOURCES[source],code,result,tag])
	var installed := str(ProjectSettings.get_setting("application/config/version",""))
	var asset := release_asset(response,repository,installed)
	if response is Dictionary and not response.get("draft",true) and not response.get("prerelease",true) and not version_numbers(tag).is_empty():
		saw_valid_version = true
	if not asset.is_empty() and (best_candidate.is_empty() or is_newer(asset.version,best_candidate.version)):
		best_candidate = asset
	# A cached manifest can equal the installed version or advertise an older update.
	# Always finish the remaining independent checks before selecting the newest release.
	if source+1 < CHECK_SOURCES.size():
		check_source.call_deferred(repository,source+1)
		return
	if best_candidate.is_empty():
		ready_to_play.emit("" if saw_valid_version else "Проверка обновлений недоступна · запускаем игру")
		return
	asset_url = best_candidate.url
	asset_sha = best_candidate.sha
	asset_bytes = best_candidate.length
	offered.emit(best_candidate.version)

func log_check(message: String) -> void:
	var trace := FileAccess.open(CHECK_LOG,FileAccess.READ_WRITE)
	if trace != null:
		trace.seek_end()
		trace.store_line(Time.get_datetime_string_from_system()+" · "+message)

func download() -> void:
	archive = "user://ironbound-update-%d.zip" % OS.get_process_id()
	request.download_file = archive
	request.timeout = 180.0
	request.body_size_limit = asset_bytes
	request.request_completed.connect(download_finished,CONNECT_ONE_SHOT)
	downloading = request.request(asset_url,["User-Agent: IRONBOUND-Updater"]) == OK
	if not downloading:
		download_failed()

func _process(_delta: float) -> void:
	if downloading:
		download_progress.emit(clampf(float(request.get_downloaded_bytes())/asset_bytes,0,1))

func download_finished(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	downloading = false
	log_check("Скачивание · HTTP %d · результат %d" % [code,result])
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or FileAccess.get_sha256(archive) != asset_sha:
		download_failed()
		return
	var source := FileAccess.get_file_as_string(INSTALLER)
	if source.is_empty():
		download_failed()
		return
	var executable := OS.get_executable_path().replace("/","\\").replace("'","''")
	var zip_path := ProjectSettings.globalize_path(archive).replace("/","\\").replace("'","''")
	var parameters := "$gamePid=%d\n$gameExe='%s'\n$archive='%s'\n$expectedSha='%s'\n" % [OS.get_process_id(),executable,zip_path,asset_sha]
	var encoded := Marshalls.raw_to_base64((parameters+source).to_utf16_buffer())
	if OS.create_process("powershell.exe",["-NoProfile","-NonInteractive","-EncodedCommand",encoded]) <= 0:
		download_failed()
		return
	get_tree().quit()

func download_failed() -> void:
	if FileAccess.file_exists(archive):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(archive))
	ready_to_play.emit("Обновление недоступно · запускаем игру")
