extends RefCounted

const DEFAULT_PATH := "user://ironbound_playtest.jsonl"
var path := ""
var session := ""
var build := ""
var pending: PackedStringArray = []

func start(filename: String) -> void:
	path = filename
	build = str(ProjectSettings.get_setting("application/config/version",""))
	session = "%d-%d-%d" % [int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()]

func restart() -> Error:
	if path.is_empty():
		return OK
	var replacement := path + ".reset.tmp"
	var file := FileAccess.open(replacement,FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.close()
	var error := DirAccess.rename_absolute(replacement,path)
	if error != OK:
		DirAccess.remove_absolute(replacement)
		return error
	pending.clear()
	start(path)
	return OK

func append(entry: Dictionary) -> void:
	if path.is_empty():
		return
	entry.session = session
	entry.build = build
	entry.schema = entry.get("schema",1)
	pending.append(JSON.stringify(entry))
	if pending.size() >= 48:
		flush()

func flush() -> Error:
	if path.is_empty() or pending.is_empty():
		return OK
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE_READ
	var file := FileAccess.open(path,mode)
	if file == null:
		if pending.size() > 512:
			pending = pending.slice(pending.size()-512)
		return FileAccess.get_open_error()
	file.seek_end()
	file.store_string("\n".join(pending)+"\n")
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		pending.clear()
	return error
