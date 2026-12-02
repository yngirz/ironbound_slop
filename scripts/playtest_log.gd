extends RefCounted

const DEFAULT_PATH := "user://ironbound_playtest.jsonl"
var path := ""
var session := ""
var pending: PackedStringArray = []

func start(filename: String) -> void:
	path = filename
	session = "%d-%d-%d" % [int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()]

func append(entry: Dictionary) -> void:
	if path.is_empty():
		return
	entry.session = session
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
