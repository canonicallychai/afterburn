extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	check(DOC.valid(DOC.starter()), "Starter schema valid")
	check(not DOC.valid([{"type":"../../bad"}]), "Reject malformed map")
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	await process_frame
	var palette: GridContainer = editor.find_child("PiecePalette",true,false)
	check(palette != null and palette.get_child_count() == DOC.TYPES.size(),"Visual palette includes all piece types")
	palette.get_node("Piece_cube").pressed.emit()
	check(editor.pieces[editor.selected].size == [2.0,2.0,2.0],"Cube starts with equal dimensions")
	check(is_equal_approx(editor.pieces[editor.selected].position[1]-editor.pieces[editor.selected].size[1]/2.0,editor.target.y),"Cube base rests on placement plane instead of being half buried")
	var cube_card = palette.get_node("Piece_cube")
	var projected_x: Vector2 = cube_card.iso(Vector3.RIGHT)
	var projected_y: Vector2 = cube_card.iso(Vector3.UP)
	var projected_z: Vector2 = cube_card.iso(Vector3.BACK)
	check(is_equal_approx(projected_x.length(),projected_y.length()) and is_equal_approx(projected_y.length(),projected_z.length()),"Cube thumbnail projects all three axes at equal scale")
	check(DOC.valid(JSON.parse_string(JSON.stringify(editor.pieces))),"Cube survives map JSON round trip")
	var cube_map := DOC.build(editor.pieces,true)
	check(cube_map.get_node("Geometry/Cube").use_collision,"Cube has collision in map construction")
	var cube = cube_map.get_node("Geometry/Cube")
	check(cube.size == Vector3(2,2,2) and cube.scale == Vector3.ONE,"Cube mesh and collision retain equal dimensions without scale distortion")
	check(cube_map.get_node("Geometry/Cube").material.shader.resource_path.ends_with("piece_edges.gdshader"),"Solid pieces use white-edge shader")
	check(cube.material.get_shader_parameter("grid_spacing") == DOC.GRID.STEP,"Surface grid spacing equals mouse snap spacing")
	check(cube_map.get_node("Spawns/Player1").get_child(0).material_override.get_shader_parameter("grid_spacing") == DOC.GRID.STEP,"Spawn preview shares world grid spacing")
	check(cube_map.get_node("KillZone").get_child(1).material_override.get_shader_parameter("grid_spacing") == DOC.GRID.STEP,"Kill zone preview shares world grid spacing")
	check(cube_map.get_node("Geometry/Cube").material.get_shader_parameter("piece_size") == Vector3(2,2,2),"Edge shader matches piece dimensions")
	check(cube_map.get_node("Spawns/Player1").get_child(0).material_override is ShaderMaterial,"Spawn preview uses edge material")
	check(cube_map.get_node("KillZone").get_child(1).material_override.shader.resource_path.ends_with("piece_edges_ghost.gdshader"),"Kill zone preview uses translucent white edges")
	check(editor.COLOR_PRESETS.has("Light gray") and not editor.COLOR_PRESETS.has("White"),"White preset replaced by light gray")
	cube_map.free()
	editor.find_child("Color_Red",true,false).pressed.emit()
	check(DOC.piece_color(editor.pieces[editor.selected]).to_html(false) == "ef4444","Preset colors selected object")
	editor.undo()
	check(DOC.piece_color(editor.pieces[editor.selected]) == DOC.default_color("cube"),"Undo restores object color")
	editor.redo()
	editor.color_hex.text = "#27A5D9"
	editor.color_hex.text_submitted.emit(editor.color_hex.text)
	check(editor.pieces[editor.selected].color == "27a5d9","Hex entry accepts and normalizes RGB")
	var color_history: int = editor.undo_stack.size()
	editor.apply_color("#ZZZZZZ")
	check(editor.undo_stack.size() == color_history and editor.pieces[editor.selected].color == "27a5d9","Invalid hex leaves map and history unchanged")
	var colored_map := DOC.build(JSON.parse_string(JSON.stringify(editor.pieces)))
	check(colored_map.get_node("Geometry/Cube").material.get_shader_parameter("base_color").is_equal_approx(Color.html("27a5d9")),"Saved color builds into runtime map material")
	colored_map.free()
	var old_map := DOC.starter()
	for item in old_map: item.erase("color")
	check(DOC.valid(old_map),"Older uncolored maps remain valid")
	old_map[0].color = "not a color"
	check(not DOC.valid(old_map),"Saved maps reject malformed colors")
	check(DOC.valid_hex("#f80") and not DOC.valid_hex(15) and not DOC.valid_hex("#12345678"),"RGB hex validation excludes malformed types and alpha")
	editor.undo()
	editor.undo()
	editor.undo()
	var duplicate_spawns := DOC.starter()
	duplicate_spawns.append(DOC.piece("spawn1"))
	check(not DOC.valid(duplicate_spawns),"Files with duplicate player spawns are rejected")
	for kind in ["spawn1", "spawn2"]:
		var count: int = editor.pieces.size()
		var history: int = editor.undo_stack.size()
		palette.get_node("Piece_" + kind).pressed.emit()
		check(editor.pieces.size() == count and editor.pieces[editor.selected].type == kind,"Player tile selects existing spawn")
		editor.duplicate_selected()
		check(editor.pieces.size() == count and editor.undo_stack.size() == history,"Player spawn cannot be duplicated and no undo entry is added")
	# A deleted spawn can be replaced, but never doubled.
	editor.delete_selected()
	editor.add_piece("spawn2")
	editor.add_piece("spawn2")
	check(editor.pieces.size() == 4,"Deleted spawn can be replaced once")
	editor.undo()
	editor.undo()
	check(DOC.valid(editor.pieces) and editor.pieces.size() == 4,"Undo preserves unique player spawns")
	palette.get_node("Piece_ramp").pressed.emit()
	check(editor.pieces.size() == 5,"Add piece")
	editor.fields[0].value = 4
	check(editor.pieces[4].position[0] == 4,"Edit selected piece")
	editor.duplicate_selected()
	check(editor.pieces.size() == 6,"Duplicate")
	editor.undo()
	check(editor.pieces.size() == 5,"Undo")
	editor.redo()
	check(editor.pieces.size() == 6,"Redo")
	editor.delete_selected()
	check(editor.pieces.size() == 5,"Delete")
	# Project actual screen positions to exercise picking and constrained dragging.
	editor.add_piece("cover")
	var index: int = editor.selected
	editor.pieces[index].position = [0,2,0]
	editor.refresh()
	await process_frame
	var mouse = editor.tools
	var center: Vector2 = mouse.project(Vector3(0,2,0))
	check(mouse.pick(center) == index,"Viewport ray selects visible cover")
	var before: Array = editor.pieces[index].position.duplicate()
	var undo_count: int = editor.undo_stack.size()
	mouse.begin_drag(center,0)
	mouse.drag_to(center + mouse.axis_screen * (1.1 / mouse.units_per_pixel))
	mouse.drag_to(center + mouse.axis_screen * (2.1 / mouse.units_per_pixel))
	mouse.finish_drag()
	check(is_equal_approx(editor.pieces[index].position[0],2.0),"Axis movement snaps to grid")
	check(editor.pieces[index].position[1] == before[1] and editor.pieces[index].position[2] == before[2],"Axis movement preserves other coordinates")
	check(editor.undo_stack.size() == undo_count+1,"Whole drag creates one undo entry")
	editor.undo()
	check(editor.pieces[index].position == before,"Undo restores entire drag")
	mouse.set_mode("scale")
	mouse.begin_drag(mouse.project(mouse.center_world()),1)
	mouse.drag_to(mouse.start_mouse + mouse.axis_screen * (1.0 / mouse.units_per_pixel))
	mouse.finish_drag()
	check(is_equal_approx(editor.pieces[index].size[1],4.0),"Local axis scale changes height")
	var scale_before: Array = editor.pieces[index].size.duplicate()
	mouse.begin_drag(mouse.project(mouse.center_world()),0)
	mouse.drag_to(mouse.start_mouse + mouse.axis_screen * (2.0 / mouse.units_per_pixel))
	mouse.finish_drag(true)
	check(editor.pieces[index].size == scale_before,"Cancel restores drag")
	mouse.set_mode("rotate")
	var origin: Vector3 = mouse.center_world()
	mouse.begin_drag(mouse.project(origin+Vector3(3,0,0)),1)
	mouse.drag_to(mouse.project(origin+Vector3(0,0,-3)))
	mouse.finish_drag()
	check(is_equal_approx(editor.pieces[index].yaw,90.0),"Rotation ring changes yaw")
	mouse.set_mode("move")
	var orbit := InputEventMouseButton.new()
	orbit.button_index = MOUSE_BUTTON_RIGHT
	orbit.pressed = true
	mouse.on_gui_input(orbit)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(20,10)
	var old_angle: float = editor.angle
	mouse._input(motion)
	mouse.finish_drag()
	check(editor.angle != old_angle,"Right mouse orbits camera")
	var pan := InputEventMouseButton.new()
	pan.button_index = MOUSE_BUTTON_MIDDLE
	pan.pressed = true
	mouse.on_gui_input(pan)
	var old_target: Vector3 = editor.target
	mouse._input(motion)
	mouse.finish_drag()
	check(not editor.target.is_equal_approx(old_target),"Middle mouse pans camera")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var old_distance: float = editor.distance
	mouse.on_gui_input(wheel)
	check(editor.distance < old_distance,"Wheel zooms camera")
	mouse.set_mode("move")
	var start: Vector2 = mouse.project(mouse.center_world())
	var old_position: Array = editor.pieces[index].position.duplicate()
	mouse.begin_drag(start,-1)
	mouse.drag_to(start+Vector2(35,20))
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	mouse._input(release)
	check(mouse.gesture.is_empty(),"Mouse release ends drag outside viewport")
	check(editor.pieces[index].position[1] == old_position[1],"Free drag preserves elevation")
	editor.delete_selected()
	editor.selected = 4
	editor.refresh()
	var size_before: Array = editor.pieces[4].size.duplicate()
	var position_before: Array = editor.pieces[4].position.duplicate()
	editor.edit_selected(2.3,3)
	check(editor.pieces[4].size[0] == 2.5,"Numeric sizing rounds final dimension to world grid")
	check(editor.pieces[4].position == position_before,"Sizing does not move the object")
	editor.undo()
	check(editor.pieces[4].size == size_before,"Undo restores snapped size edit")
	editor.set_snapping(false)
	editor.edit_selected(2.3,3)
	check(is_equal_approx(editor.pieces[4].size[0],2.3),"Snap off permits fine dimensions")
	editor.set_snapping(true)
	check(is_equal_approx(editor.pieces[4].size[0],2.3),"Enabling snap does not silently resize objects")
	mouse.set_mode("scale")
	mouse.begin_drag(mouse.project(mouse.center_world()),0)
	mouse.drag_to(mouse.start_mouse+mouse.axis_screen*(0.4/mouse.units_per_pixel))
	mouse.finish_drag()
	check(is_equal_approx(editor.pieces[4].size[0],2.5),"Mouse resize removes pre-existing off-grid size offset")
	editor.undo()
	editor.undo()
	mouse.set_mode("move")
	var slider_state: Array = editor.pieces.duplicate(true)
	for slider_index in [0,2,3]:
		editor.snap_slider.value = slider_index
		var step: float = editor.SNAP_STEPS[slider_index]
		check(is_equal_approx(mouse.snap_step,step),"Slider selects requested snap spacing")
		editor.edit_selected(3.3,3)
		var expected: float = snappedf(3.3,step) if step > 0 else 3.3
		check(is_equal_approx(editor.pieces[4].size[0],expected),"Numeric sizing honors slider spacing")
		editor.undo()
		mouse.set_mode("scale")
		mouse.begin_drag(mouse.project(mouse.center_world()),0)
		mouse.drag_to(mouse.start_mouse+mouse.axis_screen*(1.3/mouse.units_per_pixel))
		mouse.finish_drag()
		var start_size: float = slider_state[4].size[0]
		expected = snappedf(start_size+1.3,step) if step > 0 else start_size+1.3
		check(is_equal_approx(editor.pieces[4].size[0],expected),"Mouse resizing honors slider spacing")
		editor.undo()
	check(editor.pieces == slider_state,"Slider and undo preserve authored map")
	editor.snap_slider.value = 1
	mouse.set_mode("move")
	editor.apply_color("#9955EF")
	editor.title.text = "__editor_test"
	editor.write_map(editor.map_path())
	editor.refresh_saved()
	for i in editor.saved.item_count:
		if editor.saved.get_item_text(i) == "__editor_test.json": editor.saved.select(i)
	editor.load_map()
	check(editor.pieces.size() == 5,"Saved map round trip")
	check(editor.pieces[4].color == "9955ef","Saved map retains object colors")
	var shortcut := InputEventKey.new()
	shortcut.pressed = true
	shortcut.ctrl_pressed = true
	shortcut.keycode = KEY_D
	editor.selected = 0
	var focus: Control = editor.get_viewport().gui_get_focus_owner()
	if focus != null: focus.release_focus()
	editor._input(shortcut)
	check(editor.pieces.size() == 6,"Ctrl+D duplicates")
	shortcut.keycode = KEY_Z
	editor._input(shortcut)
	check(editor.pieces.size() == 5,"Ctrl+Z undoes")
	shortcut.shift_pressed = true
	editor._input(shortcut)
	check(editor.pieces.size() == 6,"Ctrl+Shift+Z redoes")
	shortcut.shift_pressed = false
	editor._input(shortcut)
	editor.title.grab_focus()
	editor._input(shortcut)
	check(editor.pieces.size() == 5,"Text focus prevents map undo")
	editor.title.release_focus()
	shortcut.keycode = KEY_S
	editor._input(shortcut)
	check(not editor.confirm.visible,"Ctrl+S saves current file without overwrite prompt")
	check(JSON.parse_string(FileAccess.get_file_as_string(editor.map_path())).pieces.size() == 5,"Shortcut writes current map")
	shortcut.shift_pressed = true
	editor._input(shortcut)
	check(editor.save_dialog.visible,"Ctrl+Shift+S opens Save As")
	editor.save_dialog.hide()
	shortcut.shift_pressed = false
	shortcut.keycode = KEY_O
	editor._input(shortcut)
	check(editor.load_dialog.visible,"Ctrl+O opens file browser")
	editor.load_dialog.hide()
	editor.playtest()
	await process_frame
	check(is_instance_valid(editor.live) and editor.live.players.size() == 2,"Playtest spawns both players")
	editor.stop_playtest()
	await process_frame
	check(editor.ui.visible,"Return restores editor")
	check(editor.pieces.size() == 5,"Playtest retains edits")
	DirAccess.remove_absolute(editor.map_path())
	editor.queue_free()
	await process_frame
	print("Runtime editor failures: ",failures)
	quit(1 if failures else 0)
