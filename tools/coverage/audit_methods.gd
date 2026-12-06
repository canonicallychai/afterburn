extends SceneTree

var inventory: Array[Dictionary] = []
var failed := false

func _initialize() -> void:
    collect_directory("scripts")
    var output := FileAccess.open("res://artifacts/coverage-methods.json", FileAccess.WRITE)
    if output == null or not output.store_string(JSON.stringify(inventory, "  ")):
        push_error("Could not write the Godot method inventory")
        failed = true
    if output != null:
        output.close()
    quit(1 if failed else 0)

func collect_directory(path: String) -> void:
    for directory in DirAccess.get_directories_at("res://" + path):
        collect_directory(path.path_join(directory))
    for file in DirAccess.get_files_at("res://" + path):
        if file.get_extension() != "gd":
            continue
        var source_path := path.path_join(file)
        var script := load("res://" + source_path) as GDScript
        if script == null:
            push_error("Could not load " + source_path)
            failed = true
            continue
        var counts := {}
        collect_methods(script, counts, {})
        for method in counts:
            if counts[method] > 0:
                inventory.append({"path": source_path, "name": method, "count": counts[method]})

func collect_methods(script: GDScript, counts: Dictionary, seen: Dictionary) -> void:
    if seen.has(script):
        return
    seen[script] = true
    for method in script.get_script_method_list():
        counts[method.name] = counts.get(method.name, 0) + 1
    var base := script.get_base_script()
    if base != null:
        # Godot includes inherited methods, including names overridden here.
        for method in base.get_script_method_list():
            counts[method.name] -= 1
    for value in script.get_script_constant_map().values():
        if value is GDScript and value.resource_path.is_empty():
            collect_methods(value, counts, seen)
