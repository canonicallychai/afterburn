extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
const TILES = preload("res://scripts/maps/surface_tiles.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func ray_tile(data: Array, point: Vector3, step: float) -> Dictionary:
	return TILES.pick(data,Vector3(0,0,8),(point-Vector3(0,0,8)).normalized(),step)
func paint_area(item: Dictionary, color: String) -> float:
	var area := 0.0
	for patch in item.get("tiles",[]):
		if patch.color == color: area += TILES.area(TILES.decode(patch.vertices,DOC.vector(item.size)))
	return area
func run() -> void:
	var cube := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	var coarse := ray_tile([cube],Vector3(0.25,0.25,1),0.5)
	check(not coarse.is_empty(),"Ray selects one visible surface cell")
	var polygon := TILES.decode(coarse.vertices,Vector3(2,2,2))
	check(is_equal_approx(TILES.area(polygon),0.25),"0.5 grid selects exactly 0.5 by 0.5 surface area")
	TILES.paint(cube,[coarse],"ef4444")
	check(DOC.piece_color(cube) == DOC.default_color("cube"),"Tile painting preserves base object color")
	var fine := ray_tile([cube],Vector3(0.15,0.15,1),0.1)
	check(is_equal_approx(TILES.area(TILES.decode(fine.vertices,Vector3(2,2,2))),0.01),"0.1 grid selects exactly 0.1 by 0.1 surface area")
	TILES.paint(cube,[fine],"3984ff")
	check(is_equal_approx(paint_area(cube,"ef4444"),0.24) and is_equal_approx(paint_area(cube,"3984ff"),0.01),"Fine repaint subtracts only its region from a coarse painted tile")
	check(DOC.valid([cube]),"Painted surface data validates")
	TILES.paint(cube,[coarse],"43bf70")
	check(cube.tiles.size() == 1 and is_equal_approx(paint_area(cube,"43bf70"),0.25),"Coarse repaint replaces overlapping fine patches without stacking")
	var erased := cube.duplicate(true)
	TILES.paint(erased,[fine],"",true)
	check(is_equal_approx(paint_area(erased,"43bf70"),0.24),"Erasing fine cell restores only its region to base material")
	var copied: Array = JSON.parse_string(JSON.stringify([cube]))
	check(DOC.valid(copied) and is_equal_approx(paint_area(copied[0],"43bf70"),0.25),"Surface paint survives JSON round trip")
	var runtime := DOC.build(copied)
	check(runtime.get_node("Geometry/Cube").get_node_or_null("PaintedTile") != null,"Painted tile geometry is attached in gameplay maps")
	runtime.free()
	var invalid := cube.duplicate(true)
	invalid.tiles[0].vertices = [[INF,0,0],[0,1,0],[0,0,1]]
	check(not DOC.valid([invalid]),"Malformed surface data is rejected")
	# A transformed ramp's selection uses the same world-space cells as its shader.
	var ramp := DOC.piece("ramp",Vector3(2,1,-3),Vector3(6,3,4),25)
	ramp.pitch = 17
	ramp.roll = -13
	var transform := Transform3D(DOC.piece_basis(ramp),DOC.vector(ramp.position))
	var target := transform*Vector3(1,2,-2)
	var ramp_normal := DOC.piece_basis(ramp)*Vector3(-0.5,1,0).normalized()
	var tile := TILES.pick([ramp],target+ramp_normal*10,-ramp_normal,0.5)
	check(not tile.is_empty(),"Rotated ramp face is selectable")
	var face_points := TILES.decode(tile.vertices,DOC.vector(ramp.size))
	for vertex in face_points:
		check(absf(vertex.y-0.5*(vertex.x+3)) < 0.0001,"Ramp tile stays on its sloped face")
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	editor.pieces = [DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))]
	editor.selected = 0
	editor.refresh()
	editor.set_edit_mode(true)
	editor.camera.position = Vector3(0,0,8)
	editor.camera.look_at(Vector3.ZERO)
	await process_frame
	var first: Vector2 = editor.camera.unproject_position(Vector3(0.25,0.25,1))
	var second: Vector2 = editor.camera.unproject_position(Vector3(0.75,0.25,1))
	editor.select_surface_tile(first)
	editor.select_surface_tile(second,true)
	check(editor.selected_tiles.size() == 2,"Shift selection adds distinct grid tiles")
	check(editor.preview.get_node_or_null("SelectionHighlight") == null,"Edit mode highlights cells instead of whole object")
	editor.find_child("Color_Red",true,false).pressed.emit()
	check(is_equal_approx(paint_area(editor.pieces[0],"ef4444"),0.5),"Preset paints only selected cells")
	editor.undo()
	check(not editor.pieces[0].has("tiles"),"Undo removes tile painting")
	editor.redo()
	check(is_equal_approx(paint_area(editor.pieces[0],"ef4444"),0.5),"Redo restores tile painting")
	editor.snap_slider.value = 0
	check(is_equal_approx(editor.edit_step,0.1),"Snap Off retains fine 0.1-unit paint cells")
	editor.select_surface_tile(first)
	editor.color_hex.text = "#9955EF"
	editor.color_hex.text_submitted.emit(editor.color_hex.text)
	check(is_equal_approx(paint_area(editor.pieces[0],"9955ef"),0.01),"Hex paint works on fine grid cells")
	editor.delete_selected()
	check(is_equal_approx(paint_area(editor.pieces[0],"9955ef"),0.0),"Delete in edit mode erases selected cell paint instead of geometry")
	check(editor.pieces.size() == 1,"Edit deletion preserves object")
	for slider_index in [1,2,3]:
		editor.snap_slider.value = slider_index
		var expected_step: float = editor.SNAP_STEPS[slider_index]
		check(is_equal_approx(editor.edit_step,expected_step),"Edit cells follow the main Snap slider")
		check(editor.selected_tiles.is_empty(),"Changing snap clears stale selected cells")
		editor.select_surface_tile(first)
		var selected_polygon := TILES.decode(editor.selected_tiles[0].vertices,Vector3(2,2,2))
		check(is_equal_approx(TILES.area(selected_polygon),minf(expected_step,1.0)*minf(expected_step,1.0)),"Selected cell area follows shared grid and clips to object")
		editor.apply_color("#f7d548")
		check(DOC.valid(editor.pieces),"Paint at each shared snap spacing saves as valid map data")
	editor.set_edit_mode(false)
	check(not editor.edit_mode and editor.selected_tiles.is_empty(),"Returning to Object mode clears tile selection")
	check(editor.preview.get_node_or_null("SelectionHighlight") != null,"Object mode restores normal selection")
	editor.queue_free()
	await process_frame
	print("Surface tile failures: ",failures)
	quit(1 if failures else 0)
