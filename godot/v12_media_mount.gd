extends Node
# The editor and an ordinary one-pack export need no additional files.
func _init() -> void:
	var marker := "res://isla_v12_collections.flag"
	if not FileAccess.file_exists(marker):
		return
	var count := FileAccess.get_file_as_string(marker).strip_edges().to_int()
	var folder := OS.get_executable_path().get_base_dir()
	if count < 1 or count > 64:
		_quit_incomplete("展馆的资源清单打不开。请重新解压所有 Run 文件。")
		return
	for i in range(count):
		var name := "Collection.pck" if i == 0 else "Collection-%02d.pck" % (i + 1)
		var path := folder.path_join(name)
		if not FileAccess.file_exists(path) or not ProjectSettings.load_resource_pack(path, false):
			_quit_incomplete("缺少或打不开 Data/%s。请把所有 Run 压缩包解压到同一处。" % name)
			return
	print("ISLA_COLLECTION_MOUNTED ",count)
func _quit_incomplete(msg: String) -> void:
	push_error(msg)
	if not DisplayServer.get_name() == "headless":
		OS.alert(msg, "ISLA · 81920")
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		(loop as SceneTree).quit(2)
