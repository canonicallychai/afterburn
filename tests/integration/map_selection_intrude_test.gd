extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func settle() -> void:
	for i in 4:
		await physics_frame
		await process_frame
func select_pair(editor: Control) -> void:
	editor.select_object(0)
	editor.select_object(1,true)
func run() -> void:
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	editor.pieces = [DOC.piece("cube",Vector3(-2,1,0),Vector3(2,2,2)),DOC.piece("cube",Vector3(2,1,0),Vector3(2,2,2))]
	select_pair(editor)
	check(editor.selection_indices().size() == 2,"Shift selection retains multiple objects")
	var highlights := 0
	for child in editor.preview.get_children():
		if child is MeshInstance3D: highlights += 1
	check(highlights == 2,"All selected objects have visible highlights")
	var mouse = editor.tools
	var pivot: Vector3 = editor.selection_center()
	mouse.begin_drag(mouse.project(pivot),0)
	mouse.drag_to(mouse.start_mouse+mouse.axis_screen*(1.0/mouse.units_per_pixel))
	mouse.finish_drag()
	check(is_equal_approx(editor.pieces[0].position[0],-1.0) and is_equal_approx(editor.pieces[1].position[0],3.0),"Move gizmo translates whole selection")
	editor.undo()
	select_pair(editor)
	mouse.set_mode("rotate")
	pivot = editor.selection_center()
	mouse.begin_drag(mouse.project(pivot+Vector3(3,0,0)),1)
	mouse.drag_to(mouse.project(pivot+Vector3(0,0,-3)))
	mouse.finish_drag()
	check(DOC.vector(editor.pieces[0].position).is_equal_approx(Vector3(0,1,2)) and DOC.vector(editor.pieces[1].position).is_equal_approx(Vector3(0,1,-2)),"Group rotation uses shared pivot")
	editor.undo()
	select_pair(editor)
	mouse.set_mode("scale")
	mouse.begin_drag(mouse.project(editor.selection_center()),0)
	mouse.drag_to(mouse.start_mouse+mouse.axis_screen*(2.0/mouse.units_per_pixel))
	mouse.finish_drag()
	check(editor.pieces[0].size[0] == 4.0 and editor.pieces[1].size[0] == 4.0,"Scale gizmo resizes all selected objects")
	check(is_equal_approx(editor.pieces[0].position[0],-4.0) and is_equal_approx(editor.pieces[1].position[0],4.0),"Group scaling preserves relative layout")
	editor.undo()
	select_pair(editor)
	editor.apply_color("#3984ff")
	check(editor.pieces[0].color == "3984ff" and editor.pieces[1].color == "3984ff","Color applies to entire selection")
	editor.duplicate_selected()
	check(editor.pieces.size() == 4 and editor.selection_indices().size() == 2,"Duplicate copies selection together")
	editor.delete_selected()
	check(editor.pieces.size() == 2,"Delete removes selected group only")
	editor.undo()
	check(editor.pieces.size() == 4,"Undo restores deleted group")
	# Confirm actual Shift-click routing, including toggle-off.
	editor.pieces.resize(2)
	editor.select_object(0)
	editor.camera.position = Vector3(0,6,12)
	editor.camera.look_at(Vector3(0,1,0))
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.shift_pressed = true
	press.position = editor.camera.unproject_position(Vector3(2,1,0))
	mouse.on_gui_input(press)
	check(editor.selection_indices().size() == 2,"Viewport Shift-click adds object")
	mouse.on_gui_input(press)
	check(editor.selection_indices() == [0],"Viewport Shift-click toggles object off")
	# Cut a grid block and verify exposed cavity picking and collision.
	var cube := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	var origin := Vector3(0.25,0.25,4)
	var tile := DOC.TILES.pick([cube],origin,Vector3.FORWARD,0.5)
	check(DOC.TILES.extrude(cube,[tile],-0.5),"Intrusion stores a subtractive grid block")
	check(cube.extensions[0].operation == "subtract" and DOC.valid([cube]),"Intrusion is valid saved map geometry")
	var cavity := DOC.TILES.pick([cube],origin,Vector3.FORWARD,0.5)
	check(not cavity.is_empty() and cavity.face >= 6,"Picking ignores removed surface and selects cavity floor")
	for point in DOC.TILES.decode(cavity.vertices,Vector3(2,2,2)):
		check(is_equal_approx(point.z,0.5),"Cavity depth equals one grid block")
	var map := DOC.build([cube],true)
	root.add_child(map)
	await settle()
	var space := map.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,Vector3(0.25,0.25,0)))
	check(not hit.is_empty() and is_equal_approx(hit.position.z,0.5),"Intrusion removes collision from selected block")
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.75,0.25,4),Vector3(0.75,0.25,0)))
	check(not hit.is_empty() and is_equal_approx(hit.position.z,1.0),"Neighboring unselected blocks remain solid")
	map.queue_free()
	await settle()
	var through := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	tile = DOC.TILES.pick([through],origin,Vector3.FORWARD,0.5)
	DOC.TILES.paint(through,[tile],"ef4444")
	var back := DOC.TILES.pick([through],Vector3(0.25,0.25,-4),Vector3.BACK,0.5)
	DOC.TILES.paint(through,[back],"3984ff")
	check(DOC.TILES.extrude(through,[tile],-3.0),"Intrusion can cut through entire object")
	check(DOC.TILES.pick([through],origin,Vector3.FORWARD,0.5).is_empty(),"Through-hole has no phantom selectable front or rear face")
	map = DOC.build([through],true)
	root.add_child(map)
	await settle()
	hit = map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,Vector3(0.25,0.25,-4)))
	check(hit.is_empty(),"Through-hole removes collision completely")
	var floating_paint := 0
	for child in map.get_node("Geometry/Cube").get_children():
		if child is MeshInstance3D: floating_paint += 1
	check(floating_paint == 0,"Intrusion removes paint from deleted geometry")
	map.queue_free()
	await settle()
	editor.pieces = [DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))]
	editor.selected = 0
	editor.set_edit_mode(true)
	editor.selected_tiles = [DOC.TILES.pick(editor.pieces,origin,Vector3.FORWARD,0.5)]
	editor.intrude_selected_tiles()
	check(editor.pieces[0].extensions[0].operation == "subtract","Intrude button removes one grid block")
	editor.undo()
	check(not editor.pieces[0].has("extensions"),"Undo restores removed block")
	editor.selected_tiles = [DOC.TILES.pick(editor.pieces,origin,Vector3.FORWARD,0.5)]
	editor.camera.position = origin
	editor.camera.look_at(Vector3(0.25,0.25,1))
	await process_frame
	var handle: Dictionary = mouse.extrusion_handles()[0]
	mouse.begin_extrusion(handle.end,handle)
	mouse.drag_extrusion(handle.end-mouse.axis_screen*(0.5/mouse.units_per_pixel))
	check(editor.pieces[0].extensions[0].operation == "subtract","Dragging arrow inward previews intrusion")
	mouse.finish_drag()
	editor.undo()
	check(not editor.pieces[0].has("extensions"),"Inward drag is one undo step")
	editor.queue_free()
	await process_frame
	print("Selection and intrude failures: ",failures)
	quit(1 if failures else 0)
