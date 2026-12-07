extends SceneTree
const Update = preload("res://scripts/release_update.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	ProjectSettings.set_setting("application/config/version","1.0.53")
	var u := Update.new()
	root.add_child(u)
	u.add_child(u.request)
	FileAccess.open(Update.CHECK_LOG,FileAccess.WRITE).close()
	u.offered.connect(func(version):
		print("OFFER: ",version," SHA: ",u.asset_sha)
		print(FileAccess.get_file_as_string(Update.CHECK_LOG))
		quit(0 if version in ["v1.0.58","v1.0.59"] else 1))
	u.ready_to_play.connect(func(message):
		print("NO OFFER: ",message)
		print(FileAccess.get_file_as_string(Update.CHECK_LOG))
		quit(1))
	u.check_source("yngirz/ironbound_slop",0)
	create_timer(25.0).timeout.connect(func(): quit(2))
