extends SceneTree
func _initialize() -> void:
	var pack_path := ProjectSettings.globalize_path("res://Сборка/IRONBOUND.pck")
	var mounted := ProjectSettings.load_resource_pack(pack_path,true)
	var script := ResourceLoader.load("res://scripts/auto_progress.gd") as GDScript
	var out := FileAccess.open("C:/Users/CTAN/AppData/Local/Temp/auto_progress_source.txt",FileAccess.WRITE)
	out.store_string("MOUNT="+str(mounted)+"\nSCRIPT="+str(script)+"\n")
	if script != null:
		out.store_string("LENGTH="+str(script.source_code.length())+"\n")
		out.store_string(script.source_code)
	out.close()
	quit()
