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
func run() -> void:
	var cube := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	var origin := Vector3(0.25,0.25,4)
	var first := DOC.TILES.pick([cube],origin,Vector3.FORWARD,0.5)
	DOC.TILES.paint(cube,[first],"ef4444")
	check(DOC.TILES.extrude(cube,[first],0.5),"Selected cell extrudes outward")
	check(cube.extensions.size() == 1 and DOC.valid([cube]),"Extension persists as valid object geometry")
	var cap := DOC.TILES.pick([cube],origin,Vector3.FORWARD,0.5)
	check(cap.face >= 6,"New end face is selectable")
	var cap_points := DOC.TILES.decode(cap.vertices,DOC.vector(cube.size))
	for point in cap_points: check(is_equal_approx(point.z,1.5),"Extrusion depth extends from original face")
	check(cube.tiles.size() == 1 and cube.tiles[0].face == cap.face,"Paint on source cell follows new end face")
	check(DOC.TILES.extrude(cube,[cap],0.5),"Extended end face can be extruded again")
	var saved: Array = JSON.parse_string(JSON.stringify([cube]))
	check(DOC.valid(saved),"Extended geometry survives JSON round trip")
	var map := DOC.build(saved,true)
	root.add_child(map)
	await settle()
	var node = map.get_node("Geometry/Cube")
	var baked: Array = node.get_meshes()
	check(is_equal_approx(baked[1].get_aabb().end.z,2.0),"CSG union extends rendered geometry to new end")
	var space := map.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,Vector3(0.25,0.25,0)))
	check(not hit.is_empty() and is_equal_approx(hit.position.z,2.0),"Extension has solid gameplay collision")
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.75,0.25,4),Vector3(0.75,0.25,0)))
	check(not hit.is_empty() and is_equal_approx(hit.position.z,1.0),"Unselected part of face stays unchanged")
	map.queue_free()
	await settle()
	var adjacent := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	var tile_a := DOC.TILES.pick([adjacent],Vector3(0.25,0.25,4),Vector3.FORWARD,0.5)
	var tile_b := DOC.TILES.pick([adjacent],Vector3(0.75,0.25,4),Vector3.FORWARD,0.5)
	check(DOC.TILES.extrude(adjacent,[tile_a,tile_b],0.5),"Multiple selected cells extend together")
	map = DOC.build([adjacent],true)
	root.add_child(map)
	await settle()
	hit = map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.5,0.25,4),Vector3(0.5,0.25,0)))
	check(not hit.is_empty() and is_equal_approx(hit.position.z,1.5),"Adjacent extensions join into continuous solid collision")
	map.queue_free()
	await settle()
	var ramp := DOC.piece("ramp",Vector3.ZERO,Vector3(6,3,4),25)
	ramp.pitch = 15
	var rotation := DOC.piece_basis(ramp)
	var on_slope := rotation*Vector3(1,2,-2)
	var outward := rotation*Vector3(-0.5,1,0).normalized()
	var tile := DOC.TILES.pick([ramp],on_slope+outward*5,-outward,0.5)
	check(DOC.TILES.extrude(ramp,[tile],0.5),"Rotated ramp extends along selected face normal")
	map = DOC.build([ramp],true)
	root.add_child(map)
	await settle()
	space = map.get_world_3d().direct_space_state
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(on_slope+outward*5,on_slope-outward))
	check(not hit.is_empty() and hit.position.distance_to(on_slope+outward*0.5) < 0.001,"Ramp extension collision matches sloped extrusion")
	map.queue_free()
	await settle()
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	editor.pieces = [DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))]
	editor.selected = 0
	editor.set_edit_mode(true)
	editor.selected_tiles = [DOC.TILES.pick(editor.pieces,origin,Vector3.FORWARD,0.5)]
	editor.camera.position = Vector3(0.25,0.25,4)
	editor.camera.look_at(Vector3(0.25,0.25,1))
	await process_frame
	var mouse = editor.tools
	var handle: Dictionary = mouse.extrusion_handles()[0]
	check(handle.start.distance_to(handle.end) >= 30,"Head-on faces have a usable screen-space extrusion handle")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = handle.end
	mouse.on_gui_input(press)
	check(mouse.gesture == "extrude","Mouse press on arrow begins extrusion")
	var history: int = editor.undo_stack.size()
	var motion := InputEventMouseMotion.new()
	var local_point: Vector2 = handle.end+mouse.axis_screen*(0.5/mouse.units_per_pixel)
	motion.position = mouse.get_global_transform_with_canvas()*local_point
	mouse._input(motion)
	check(editor.pieces.size() == 1 and editor.pieces[0].extensions.size() == 1,"Drag previews extension on same object")
	check(editor.undo_stack.size() == history,"Live preview does not fill undo history")
	mouse.drag_extrusion(handle.end+mouse.axis_screen*(1.0/mouse.units_per_pixel))
	mouse.drag_extrusion(local_point)
	check(editor.pieces[0].extensions.size() == 1,"Dragging back and forth updates the same extrusion")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	mouse._input(release)
	check(mouse.gesture.is_empty() and editor.undo_stack.size() == history+1,"Release commits exactly one undo step")
	check(not editor.selected_tiles.is_empty(),"New cap stays selected for another drag")
	var before_cancel: Dictionary = editor.pieces[0].duplicate(true)
	var selection_before: Array = editor.selected_tiles.duplicate(true)
	handle = mouse.extrusion_handles()[0]
	mouse.begin_extrusion(handle.end,handle)
	mouse.drag_extrusion(handle.end+mouse.axis_screen*(1.0/mouse.units_per_pixel))
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	mouse._input(escape)
	check(editor.pieces[0] == before_cancel and editor.selected_tiles == selection_before,"Esc restores geometry and selected cells")
	check(editor.undo_stack.size() == history+1,"Canceled extrusion adds no history entry")
	handle = mouse.extrusion_handles()[0]
	mouse.begin_extrusion(handle.end,handle)
	mouse.drag_extrusion(handle.end+mouse.axis_screen*(0.5/mouse.units_per_pixel))
	mouse.drag_extrusion(handle.end)
	mouse.finish_drag()
	check(editor.pieces[0] == before_cancel and editor.undo_stack.size() == history+1,"Dragging back to zero leaves no extrusion or undo entry")
	for step in [1.0,2.0]:
		editor.set_snap_step(step)
		editor.selected_tiles = [DOC.TILES.pick(editor.pieces,origin,Vector3.FORWARD,step)]
		editor.refresh()
		handle = mouse.extrusion_handles()[0]
		mouse.begin_extrusion(handle.end,handle)
		mouse.drag_extrusion(handle.end+mouse.axis_screen*(1.3/mouse.units_per_pixel))
		check(is_equal_approx(mouse.extrusion_distance,snappedf(1.3,step)),"Mouse extrusion follows main slider spacing")
		mouse.finish_drag(true)
	editor.set_snap_step(0.0)
	editor.selected_tiles = [DOC.TILES.pick(editor.pieces,origin,Vector3.FORWARD,0.1)]
	editor.refresh()
	handle = mouse.extrusion_handles()[0]
	mouse.begin_extrusion(handle.end,handle)
	mouse.drag_extrusion(handle.end+mouse.axis_screen*(0.26/mouse.units_per_pixel))
	check(is_equal_approx(mouse.extrusion_distance,0.26),"Snap Off permits free mouse extrusion")
	mouse.finish_drag(true)
	editor.undo()
	check(not editor.pieces[0].has("extensions"),"Undo removes extension")
	editor.redo()
	check(editor.pieces[0].extensions.size() == 1,"Redo restores extension")
	editor.set_edit_mode(false)
	editor.camera.position = Vector3(0.25,0.25,4)
	editor.camera.look_at(Vector3(0.25,0.25,1))
	await process_frame
	check(editor.tools.pick(editor.camera.unproject_position(Vector3(0.25,0.25,1.5))) == 0,"Extended geometry can be picked in Object mode")
	editor.queue_free()
	await process_frame
	print("Surface extrusion failures: ",failures)
	quit(1 if failures else 0)
