extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
const STORAGE = preload("res://scripts/maps/map_storage.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	check(STORAGE.writable_directory() == "res://Afterburn Maps","Development saves target repository maps folder")
	check(STORAGE.ensure_directory() == OK,"Map folder is available")
	var project := "res://artifacts/storage-test/project"
	var legacy := "res://artifacts/storage-test/legacy"
	DirAccess.make_dir_recursive_absolute(project)
	DirAccess.make_dir_recursive_absolute(legacy)
	for path in [project.path_join("same.json"),legacy.path_join("same.json"),legacy.path_join("older.json"),project.path_join("README.md")]:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string("{}")
		file.close()
	var files := STORAGE.list_maps([project,legacy])
	check(files.size() == 2 and files.has(project.path_join("same.json")) and not files.has(legacy.path_join("same.json")),"Project maps take priority over legacy duplicate filenames")
	check(files.has(legacy.path_join("older.json")),"Older local maps remain accessible")
	for path in [project.path_join("same.json"),legacy.path_join("same.json"),legacy.path_join("older.json"),project.path_join("README.md")]: DirAccess.remove_absolute(path)
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	check(editor.map_path().begins_with("res://Afterburn Maps/"),"Editor save path uses Git-shareable folder")
	check(editor.save_dialog.access == FileDialog.ACCESS_FILESYSTEM and editor.save_dialog.current_dir.ends_with("Afterburn Maps"),"Save As opens repository map folder")
	var selector = load("res://scripts/ui/duel_map_select.gd").new()
	var fixture := project.path_join("valid.json")
	var file := FileAccess.open(fixture,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"pieces":DOC.starter()}))
	file.close()
	check(not selector.read_map(fixture).has("error"),"Selector reads project JSON map files")
	DirAccess.remove_absolute(fixture)
	selector.free()
	editor.queue_free()
	await process_frame
	print("Map storage failures: ",failures)
	quit(1 if failures else 0)
