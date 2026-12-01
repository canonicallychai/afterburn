extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func inspect_scenery(node: Node) -> bool:
    if node is CSGShape3D and node.use_collision:
        return false
    if node is CharacterBody3D or node is Area3D:
        return false
    for child in node.get_children():
        if not inspect_scenery(child):
            return false
    return true

func path_is_clear(backdrop: Node) -> bool:
    var shot: Dictionary = backdrop.SHOTS[backdrop.current_shot]
    var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(backdrop.MAP_ROOT + shot.map))
    for step in range(21):
        var point: Vector3 = (shot.from as Vector3).lerp(shot.to, float(step) / 20.0)
        for piece in document.pieces:
            if not piece.type in ["cube", "floor", "wall", "platform", "cover"]:
                continue
            var local: Vector3 = backdrop.DOCUMENT.piece_basis(piece).inverse() * (point - backdrop.DOCUMENT.vector(piece.position))
            var half_size: Vector3 = backdrop.DOCUMENT.vector(piece.size) * 0.5 + Vector3.ONE * 0.2
            if absf(local.x) < half_size.x and absf(local.y) < half_size.y and absf(local.z) < half_size.z:
                print("Blocked shot: ", backdrop.current_shot, " at ", point, " by ", piece.position)
                return false
    return true

func run() -> void:
    change_scene_to_file("res://scenes/ui/title_screen.tscn")
    await scene_changed
    await create_timer(0.8).timeout
    var screen = current_scene
    var backdrop = screen.get_node("MapBackdrop")
    check(backdrop.get_index() == 0 and backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Backdrop sits behind menus and ignores input")
    check(backdrop.viewport.own_world_3d and backdrop.viewport.gui_disable_input, "Scenery uses an isolated world without input")
    var directions: Dictionary = {}
    var seen: Array[int] = []
    for i in range(backdrop.SHOTS.size()):
        check(not seen.has(backdrop.current_shot), "Shuffle visits each camera path once")
        seen.append(backdrop.current_shot)
        var shot: Dictionary = backdrop.SHOTS[backdrop.current_shot]
        var travel: Vector3 = shot.to - shot.from
        check(is_zero_approx(travel.y), "Camera travel stays horizontal")
        var midpoint: Vector3 = (shot.from + shot.to) * 0.5
        var forward: Vector3 = shot.look - midpoint
        forward.y = 0.0
        forward = forward.normalized()
        var right := forward.cross(Vector3.UP)
        var direction := Vector2(travel.dot(right), travel.dot(forward)).normalized()
        var horizontal := 0 if absf(direction.x) < 0.25 else (1 if direction.x > 0 else -1)
        var depth := 0 if absf(direction.y) < 0.25 else (1 if direction.y > 0 else -1)
        if not directions.has(shot.map):
            directions[shot.map] = {}
        directions[shot.map][Vector2i(horizontal, depth)] = true
        check(path_is_clear(backdrop), "Camera path stays clear of solid map geometry")
        check(inspect_scenery(backdrop.scenery), "Scenery contains no actors, triggers, or active collisions")
        backdrop.elapsed = backdrop.shot_duration * 0.5
        backdrop._position_camera()
        if DisplayServer.get_name() != "headless":
            for frame in range(5):
                await process_frame
            await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png("res://artifacts/menu_shot_%d.png" % backdrop.current_shot)
        if i + 1 < backdrop.SHOTS.size():
            backdrop._choose_shot()
    for map_name in backdrop.LEVEL_MAPS:
        check(directions[map_name].size() == 8, "Each campaign map offers lateral, forward, backward, and all diagonal travel directions")
    var last_shot: int = backdrop.current_shot
    backdrop._choose_shot()
    check(backdrop.current_shot != last_shot, "Shuffle avoids repeating the last shot at the loop boundary")
    var initial_position: Vector3 = backdrop.camera.position
    await create_timer(1.0).timeout
    check(not backdrop.camera.position.is_equal_approx(initial_position), "Camera pans over time")
    await screen.show_level_select()
    check(screen.get_node("MapBackdrop") == backdrop and backdrop.camera.position != initial_position, "Level select keeps the same moving backdrop")
    check(backdrop.level_select, "Level select enables faster camera pans")
    var start_elapsed: float = backdrop.elapsed
    backdrop._process(0.1)
    check(is_equal_approx(backdrop.elapsed - start_elapsed, 0.3), "Level-select pans run at three times normal speed")
    for level_index in range(3):
        screen.level_buttons[level_index].mouse_entered.emit()
        await create_timer(0.5).timeout
        check(backdrop.current_map == backdrop.LEVEL_MAPS[level_index], "Hover previews the corresponding campaign map")
    screen.level_buttons[0].mouse_entered.emit()
    await create_timer(0.08).timeout
    screen.level_buttons[1].mouse_entered.emit()
    await create_timer(0.08).timeout
    screen.level_buttons[2].mouse_entered.emit()
    await create_timer(0.85).timeout
    check(backdrop.current_map == backdrop.LEVEL_MAPS[2] and not backdrop.changing, "Rapid hovering settles on the latest requested map")
    backdrop._choose_shot()
    check(backdrop.current_map == backdrop.LEVEL_MAPS[2], "Preview loop stays on the hovered level")
    await screen.show_main_menu()
    check(not backdrop.level_select and backdrop.preview_map.is_empty(), "Returning to main restores the normal map loop and speed")
    await screen.show_options()
    check(backdrop.is_visible_in_tree() and not backdrop.changing, "Options keeps the map backdrop running")
    await screen.show_main_menu()
    var old_shot: int = backdrop.current_shot
    await backdrop._next_shot()
    check(backdrop.current_shot != old_shot and is_zero_approx(backdrop.shade.color.a), "Shot change fades away and reveals a different view")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
