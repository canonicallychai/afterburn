extends RefCounted
## Source maps live in the repository; exported dev builds use a sibling folder.
const PROJECT_DIRECTORY := "res://Afterburn Maps"
const LEGACY_DIRECTORY := "user://maps"
static func writable_directory() -> String:
	if OS.has_feature("editor"): return PROJECT_DIRECTORY
	return OS.get_executable_path().get_base_dir().path_join("Afterburn Maps")
static func ensure_directory() -> Error:
	return DirAccess.make_dir_recursive_absolute(writable_directory())
static func list_maps(directories: Array[String] = []) -> Array[String]:
	if directories.is_empty():
		directories = [writable_directory(),PROJECT_DIRECTORY,LEGACY_DIRECTORY]
	var seen_names := {}
	var seen_directories := {}
	var result: Array[String] = []
	for directory in directories:
		if seen_directories.has(directory): continue
		seen_directories[directory] = true
		if not DirAccess.dir_exists_absolute(directory): continue
		var files := DirAccess.get_files_at(directory)
		files.sort()
		for file in files:
			if file.get_extension().to_lower() != "json": continue
			var key := file.to_lower()
			if seen_names.has(key): continue
			seen_names[key] = true
			result.append(directory.path_join(file))
	result.sort_custom(func(a: String,b: String) -> bool: return a.get_file().nocasecmp_to(b.get_file()) < 0)
	return result
