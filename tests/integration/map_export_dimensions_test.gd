extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var data := DOC.starter()
	for depth in [1.0,0.5,2.0,4.0,7.0]:
		data.append(DOC.piece("ramp",Vector3((data.size()-4)*12,4,0),Vector3(7,4,depth)))
	data.append(DOC.piece("floor",Vector3(0,15,10),Vector3(2,2,2)))
	var preview := DOC.build(data,true)
	root.add_child(preview)
	var saved: Array = JSON.parse_string(JSON.stringify(data))
	var source := DOC.build(saved)
	var selector = load("res://scripts/ui/duel_map_select.gd").new()
	selector.set_owners(source,source)
	var packed := PackedScene.new()
	check(packed.pack(source) == OK,"Generated map packs successfully")
	source.free()
	selector.free()
	var game: Node3D = packed.instantiate()
	root.add_child(game)
	for frame in 4:
		await physics_frame
		await process_frame
	for child in game.get_node("Geometry").get_children():
		var index: int = child.get_meta("piece_index")
		if data[index].type == "ramp":
			var expected := DOC.vector(data[index].size)
			check(is_equal_approx(child.depth,expected.z),"Packed ramp retains saved depth %s" % expected.z)
			var expected_profile := PackedVector2Array([Vector2(-expected.x/2,0),Vector2(expected.x/2,0),Vector2(expected.x/2,expected.y)])
			check(child.polygon == expected_profile,"Packed ramp retains width and height")
			var baked: Array = child.get_meshes()
			check(baked[1].get_aabb().size.is_equal_approx(expected),"Rendered ramp matches saved dimensions")
		elif index == data.size()-1:
			check(child.size == Vector3(2,2,2),"Other primitives also preserve class-default dimensions rather than prefab sizes")
	var space := game.get_world_3d().direct_space_state
	var inside := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0,10,-0.5),Vector3(0,4.1,-0.5)))
	check(not inside.is_empty() and is_equal_approx(inside.position.y,6.0),"Packed ramp collision matches resized profile")
	var outside := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0,10,-2),Vector3(0,4.1,-2)))
	check(outside.is_empty(),"Depth-1 ramp does not retain depth-4 prefab collision")
	game.queue_free()
	preview.queue_free()
	await process_frame
	print("Map export dimension failures: ",failures)
	quit(1 if failures else 0)
