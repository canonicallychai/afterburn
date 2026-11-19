extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
const PATH := "res://Afterburn Maps/__duel_selector_test.json"
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func settle() -> void:
	for i in 3: await process_frame
func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://Afterburn Maps")
	var pieces := DOC.starter()
	pieces[1].position = [3,0.05,4]
	pieces[1].size = [2.0,2.0,2.0]
	pieces[0].color = "3984ff"
	var tilted := DOC.piece("cube",Vector3(7,3,7),Vector3(2,2,2),25.0)
	tilted.pitch = 30.0
	tilted.roll = -20.0
	var paint_transform := Transform3D(DOC.piece_basis(tilted),DOC.vector(tilted.position))
	var paint_origin := paint_transform * Vector3(0,0,8)
	var paint_target := paint_transform * Vector3(0.25,0.25,1)
	var paint_tile := DOC.TILES.pick([tilted],paint_origin,(paint_target-paint_origin).normalized(),0.5)
	DOC.TILES.paint(tilted,[paint_tile],"f472b6")
	DOC.TILES.extrude(tilted,[paint_tile],0.5)
	var cap := DOC.TILES.pick([tilted],paint_origin,(paint_target-paint_origin).normalized(),0.5)
	DOC.TILES.extrude(tilted,[cap],-0.1)
	pieces.append(tilted)
	var point_light := DOC.piece("point_light",Vector3(2,5,0))
	point_light.light_energy = 4.0
	pieces.append(point_light)
	var world_light := DOC.LIGHTS.default_world()
	world_light.light_energy = 0.6
	world_light.ambient_energy = 0.2
	world_light.sky_preset = "aurora"
	world_light.aurora_speed = 0.25
	pieces.append(world_light)
	var file := FileAccess.open(PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"pieces":pieces}))
	file.close()
	change_scene_to_file("res://scenes/ui/training_select.tscn")
	await settle()
	current_scene.get_node("%DuelButton").pressed.emit()
	await settle()
	check(current_scene.name == "DuelMapSelect","1v1 menu opens map selector")
	var selector = current_scene
	check(selector.paths[0] == "","Default arena remains available")
	var index: int = selector.paths.find(PATH)
	check(index > 0,"Saved map appears in selector")
	selector.maps.select(index)
	selector._selected(index)
	check(not selector.start.disabled,"Valid saved map can launch")
	check(selector.read_map("res://Afterburn Maps/__missing_map.json").has("error"),"Missing file rejected")
	selector.launch()
	await settle()
	var authored_point := false
	var authored_sun := false
	for child in current_scene.get_children():
		if child is OmniLight3D and is_equal_approx(child.light_energy,4.0): authored_point = true
		if child is DirectionalLight3D and is_equal_approx(child.light_energy,0.6): authored_sun = true
	for child in current_scene.get_children():
		if child is WorldEnvironment:
			check(child.environment.sky.sky_material is ShaderMaterial and is_equal_approx(child.environment.sky.sky_material.get_shader_parameter("speed"),0.25),"1v1 preserves saved aurora preset and settings")
	check(authored_point and authored_sun,"1v1 preserves placed and world lighting settings")
	check(current_scene.player.character_size_multiplier == 1.25,"Legacy module scale does not resize gameplay player")
	check(current_scene.authored_map and current_scene.players.size() == 2,"Saved map launches real two-player duel")
	check(current_scene.get_node("Geometry/Floor").material.get_shader_parameter("base_color").is_equal_approx(Color.html("3984ff")),"1v1 preserves saved object color")
	var subtractors := 0
	for child in current_scene.get_node("Geometry/Cube").get_children():
		if child is CSGMesh3D and child.operation == CSGShape3D.OPERATION_SUBTRACTION: subtractors += 1
	check(subtractors == 1,"1v1 preserves saved grid-block intrusions")
	check(current_scene.get_node("Geometry/Cube").get_node_or_null("Extension") != null,"1v1 preserves saved solid extensions")
	check(current_scene.get_node("Geometry/Cube").get_node_or_null("PaintedTile") != null,"1v1 preserves saved per-tile face colors")
	check(current_scene.get_node("Geometry/Cube").basis.is_equal_approx(DOC.piece_basis(tilted)),"1v1 preserves full X/Y/Z map rotation")
	check(current_scene.player.spawn_transform.origin.is_equal_approx(Vector3(3,0.05,4)),"Duel uses saved spawn")
	current_scene.player.position = Vector3.ZERO
	current_scene.reset_round()
	check(current_scene.player.position.is_equal_approx(Vector3(3,0.05,4)),"Round resets use saved spawn")
	change_scene_to_file("res://scenes/ui/duel_map_select.tscn")
	await settle()
	file = FileAccess.open(PATH,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	selector = current_scene
	index = selector.paths.find(PATH)
	selector.maps.select(index)
	selector._selected(index)
	check(selector.start.disabled,"Invalid saved map cannot launch")
	selector.maps.select(0)
	selector.launch()
	await settle()
	check(current_scene.name == "DuelTest" and current_scene.players.size() == 2,"Default arena launches")
	DirAccess.remove_absolute(PATH)
	current_scene.queue_free()
	await settle()
	print("Duel map selector failures: ",failures)
	quit(1 if failures else 0)
