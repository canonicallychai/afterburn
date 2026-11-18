extends Control
const DOC = preload("res://scripts/maps/map_document.gd")
const DIRECTORY := "user://maps"
const DEFAULT_ARENA := "res://scenes/testing/duel_test.tscn"
var maps: ItemList
var details: Label
var start: Button
var paths: Array[String] = []

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var background := ColorRect.new()
	background.color = Color("0b1220")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,40)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",16)
	margin.add_child(content)
	var heading := Label.new()
	heading.text = "1v1 / CHOOSE A MAP"
	heading.add_theme_font_size_override("font_size",32)
	content.add_child(heading)
	var hint := Label.new()
	hint.text = "Play the default arena or a map saved in the dev map editor."
	content.add_child(hint)
	maps = ItemList.new()
	maps.name = "Maps"
	maps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(maps)
	maps.item_selected.connect(_selected)
	maps.item_activated.connect(func(_index): launch())
	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size.y = 60
	content.add_child(details)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	start = add_button(actions,"START 1v1",launch)
	add_button(actions,"Refresh maps",refresh_maps)
	add_button(actions,"Back",func(): get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn"))
	refresh_maps()
	start.grab_focus()
func add_button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(180,50)
	parent.add_child(button)
	button.pressed.connect(action)
	return button
func refresh_maps() -> void:
	var previous := ""
	var selected := maps.get_selected_items()
	if not selected.is_empty(): previous = paths[selected[0]]
	maps.clear()
	paths.assign([""])
	maps.add_item("Default arena")
	var files := DirAccess.get_files_at(DIRECTORY)
	files.sort()
	for file in files:
		if not file.ends_with(".json"): continue
		paths.append(DIRECTORY.path_join(file))
		maps.add_item(file.get_basename())
	var index := maxi(0,paths.find(previous))
	maps.select(index)
	_selected(index)
func read_map(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return {"error":"Map is missing or could not be opened. Refresh the list."}
	if file.get_length() > 16000000: return {"error":"Map file is too large."}
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or data.get("version") != 1 or not DOC.valid(data.get("pieces")):
		return {"error":"Invalid or unsupported map file. Open and resave it in the map editor."}
	var issues := DOC.issues(data.pieces)
	if not issues.is_empty(): return {"error":"Map is not ready for 1v1: " + "; ".join(issues)}
	return {"pieces":data.pieces}
func _selected(index: int) -> void:
	start.disabled = false
	if paths[index].is_empty():
		details.text = "Default enclosed arena / two players / first to 5."
		return
	var result := read_map(paths[index])
	if result.has("error"):
		details.text = result.error
		start.disabled = true
	else:
		details.text = "%s / %d pieces / two players / first to 5.\nUses this map's geometry, spawns, and kill zone. Playtest routes and spawn clearance in the editor." % [maps.get_item_text(index),result.pieces.size()]
func launch() -> void:
	var selected := maps.get_selected_items()
	if selected.is_empty(): return
	var path := paths[selected[0]]
	if path.is_empty():
		get_tree().change_scene_to_file(DEFAULT_ARENA)
		return
	# Re-read on launch so a changed or removed file cannot launch stale content.
	var result := read_map(path)
	if result.has("error"):
		details.text = result.error
		start.disabled = true
		return
	var map := DOC.build(result.pieces)
	set_owners(map,map)
	var packed := PackedScene.new()
	var error := packed.pack(map)
	map.free()
	if error == OK: error = get_tree().change_scene_to_packed(packed)
	if error != OK: details.text = "Could not launch map (error %d)." % error
func set_owners(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		set_owners(child,root)
