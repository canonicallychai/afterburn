extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
const DUEL = preload("res://scripts/testing/duel_test.gd")
const SELECT_SCENE := "res://scenes/ui/duel_map_select.tscn"
const DEFAULT_ARENA := "res://scenes/testing/duel_test.tscn"
var failures := 0
var map_path := "user://maps/__duel_selector_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		failures += 1
	return ok
func _initialize() -> void:
	run.call_deferred()
func finish() -> void:
	if FileAccess.file_exists(map_path):
		check(DirAccess.remove_absolute(map_path) == OK, "Duel map fixture is removed")
	print("Duel map selector failures: ", failures)
	quit(1 if failures else 0)

func write_fixture(contents: String) -> bool:
	var file := FileAccess.open(map_path, FileAccess.WRITE)
	if not check(file != null, "Duel map fixture opens for writing"):
		return false
	var stored := file.store_string(contents)
	file.close()
	return check(stored, "Duel map fixture is saved")

func press_and_wait(button: Button) -> void:
	var transition := root.get_node("LevelTransition")
	button.pressed.emit()
	if transition.phase != "idle":
		await transition.finished

func run() -> void:
	if not check(DirAccess.make_dir_recursive_absolute(map_path.get_base_dir()) == OK, "User maps directory is writable"):
		finish()
		return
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
	if not write_fixture(JSON.stringify({"version":1,"pieces":pieces})) or not check(change_scene_to_file("res://scenes/ui/training_select.tscn") == OK, "Training selector loads"):
		finish()
		return
	await scene_changed
	var duel_button := current_scene.get_node_or_null("%DuelButton") as Button
	if not check(duel_button != null, "Training selector offers local 1v1"):
		finish()
		return
	await press_and_wait(duel_button)
	if not check(current_scene != null and current_scene.scene_file_path == SELECT_SCENE, "1v1 menu opens map selector"):
		finish()
		return
	var selector = current_scene
	check(not selector.paths.is_empty() and selector.paths[0] == "", "Default arena remains available")
	var index: int = selector.paths.find(map_path)
	if not check(index > 0 and is_instance_valid(selector.maps) and is_instance_valid(selector.start), "Saved map appears in initialized selector"):
		finish()
		return
	selector.maps.select(index)
	selector.maps.item_selected.emit(index)
	check(not selector.start.disabled,"Valid saved map can launch")
	check(selector.read_map(map_path + ".missing").has("error"), "Missing file rejected")
	await press_and_wait(selector.start)
	var arena := current_scene as DUEL
	if not check(arena != null and arena.authored_map and arena.players.size() == 2 and is_instance_valid(arena.player), "Saved map launches real two-player duel"):
		finish()
		return
	var authored_point := false
	var authored_sun := false
	var aurora := false
	for child in arena.get_children():
		if child is OmniLight3D and is_equal_approx(child.light_energy,4.0): authored_point = true
		if child is DirectionalLight3D and is_equal_approx(child.light_energy,0.6): authored_sun = true
		if child is WorldEnvironment and child.environment != null and child.environment.sky != null:
			var sky := child.environment.sky.sky_material as ShaderMaterial
			aurora = sky != null and is_equal_approx(sky.get_shader_parameter("speed"), 0.25)
	check(aurora, "1v1 preserves saved aurora preset and settings")
	check(authored_point and authored_sun,"1v1 preserves placed and world lighting settings")
	check(arena.player.character_size_multiplier == 1.25,"Legacy module scale does not resize gameplay player")
	var floor := arena.get_node_or_null("Geometry/Floor") as CSGBox3D
	var cube := arena.get_node_or_null("Geometry/Cube") as CSGBox3D
	if not check(floor != null and floor.material is ShaderMaterial and cube != null, "Authored floor and cube are initialized"):
		finish()
		return
	check(floor.material.get_shader_parameter("base_color").is_equal_approx(Color.html("3984ff")),"1v1 preserves saved object color")
	var subtractors := 0
	for child in cube.get_children():
		if child is CSGMesh3D and child.operation == CSGShape3D.OPERATION_SUBTRACTION: subtractors += 1
	check(subtractors == 1,"1v1 preserves saved grid-block intrusions")
	check(cube.has_node("Extension"), "1v1 preserves saved solid extensions")
	check(cube.has_node("PaintedTile"), "1v1 preserves saved per-tile face colors")
	check(cube.basis.is_equal_approx(DOC.piece_basis(tilted)),"1v1 preserves full X/Y/Z map rotation")
	check(arena.player.spawn_transform.origin.is_equal_approx(Vector3(3,0.05,4)),"Duel uses saved spawn")
	arena.player.position = Vector3.ZERO
	arena.reset_round()
	check(arena.player.position.is_equal_approx(Vector3(3,0.05,4)),"Round resets use saved spawn")
	if not check(change_scene_to_file(SELECT_SCENE) == OK, "Map selector reopens"):
		finish()
		return
	await scene_changed
	if not write_fixture("{}"):
		finish()
		return
	selector = current_scene
	index = selector.paths.find(map_path)
	if not check(index > 0, "Selector lists the fixture before validating its changed contents"):
		finish()
		return
	selector.maps.select(index)
	selector.maps.item_selected.emit(index)
	check(selector.start.disabled,"Invalid saved map cannot launch")
	selector.maps.select(0)
	selector.maps.item_selected.emit(0)
	await press_and_wait(selector.start)
	arena = current_scene as DUEL
	check(arena != null and arena.scene_file_path == DEFAULT_ARENA and not arena.authored_map and arena.players.size() == 2, "Default arena launches")
	finish()
