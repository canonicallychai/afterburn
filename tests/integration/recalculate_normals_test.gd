extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	var cube := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	var tile := DOC.TILES.pick([cube],Vector3(0.25,0.25,4),Vector3.FORWARD,0.5)
	DOC.TILES.extrude(cube,[tile],0.5)
	editor.pieces = [cube,DOC.piece("cube",Vector3(4,0,0),Vector3(2,2,2))]
	editor.select_object(0)
	var old: Node3D = editor.find_preview_piece(editor.preview,0)
	var unselected: Node3D = editor.find_preview_piece(editor.preview,1)
	var extension = old.get_node("Extension")
	var arrays: Array = extension.mesh.surface_get_arrays(0)
	var expected: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	var broken := expected.duplicate()
	for i in broken.size(): broken[i] = -broken[i]
	arrays[Mesh.ARRAY_NORMAL] = broken
	var corrupt := ArrayMesh.new()
	corrupt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	extension.mesh = corrupt
	var before: Array = editor.pieces.duplicate(true)
	var history: int = editor.undo_stack.size()
	editor.recalculate_normals()
	var rebuilt: Node3D = editor.find_preview_piece(editor.preview,0)
	check(rebuilt != old,"Recalculate rebuilds selected geometry")
	var corrected: PackedVector3Array = rebuilt.get_node("Extension").mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check(corrected == expected,"Recalculate restores face normals from polygon winding")
	check(editor.find_preview_piece(editor.preview,1) == unselected,"Unselected objects remain intact")
	check(editor.pieces == before and editor.undo_stack.size() == history,"Derived normal rebuild preserves map data and undo history")
	var polygon := PackedVector3Array([Vector3(0,0,0),Vector3(1,0,0),Vector3(2,0,0),Vector3(2,1,0),Vector3(0,1,0)])
	check(DOC.EXTENSIONS.normal(polygon).is_equal_approx(Vector3.BACK),"Normal calculation tolerates collinear polygon vertices")
	editor.queue_free()
	await process_frame
	print("Recalculate normals failures: ",failures)
	quit(1 if failures else 0)
