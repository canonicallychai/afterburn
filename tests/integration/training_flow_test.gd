extends SceneTree

const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"
const SELECT_SCENE := "res://scenes/ui/training_select.tscn"
const COMBAT_SCENE := "res://scenes/testing/combat_test.tscn"
const MOVEMENT_SCENE := "res://scenes/testing/movement_test.tscn"
var failures: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> bool:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1
    return value

func press_and_wait(button: Button) -> void:
    var transition := root.get_node("LevelTransition")
    button.pressed.emit()
    if transition.phase != "idle":
        await transition.finished

func wait_for_pause_animation(nav: Node) -> bool:
    var deadline := Time.get_ticks_msec() + 3000
    while nav._transitioning and Time.get_ticks_msec() < deadline:
        await process_frame
    return check(not nav._transitioning, "Pause menu animation completes")

func run() -> void:
    var startup: String = ProjectSettings.get_setting("application/run/main_scene")
    if not check(startup == TITLE_SCENE, "Game starts at the title screen") or not check(change_scene_to_file(startup) == OK, "Title scene loads"):
        quit(1)
        return
    await scene_changed
    var testing := current_scene.get_node_or_null("TestingMargin/Testing") as Button
    if not check(testing != null, "Title offers Testing"):
        quit(1)
        return
    await press_and_wait(testing)
    if not check(current_scene != null and current_scene.scene_file_path == SELECT_SCENE, "Testing opens the training selector"):
        quit(1)
        return
    var combat := current_scene.get_node_or_null("%CombatButton") as Button
    if not check(current_scene.has_node("%MovementButton") and combat != null, "Selector offers Movement and Combat"):
        quit(1)
        return
    await press_and_wait(combat)
    var arena := current_scene as Node3D
    if not check(arena != null and arena.scene_file_path == COMBAT_SCENE, "Combat selection loads a separate arena"):
        quit(1)
        return
    var geometry := arena.get_node_or_null("Geometry")
    check(geometry != null and geometry.get_child_count() == 5, "Arena geometry contains only floor and four boundary walls")
    check(arena.has_node("Player/Camera3D/WeaponHolder"), "Combat arena includes playable revolver-equipped player")
    check(arena.has_node("TrainingDummy"), "Combat arena includes a damageable testing dummy")
    await physics_frame
    var physics_world := arena.get_world_3d().direct_space_state
    for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
        var hit: Dictionary = physics_world.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(10, 2, 0), Vector3(10, 2, 0) + direction * 60.0))
        check(not hit.is_empty() and str(hit["collider"].name).ends_with("Wall"), "Boundary blocks direction " + str(direction))
    var nav = arena.get_node_or_null("TrainingNavigation")
    if not check(nav != null and nav.has_node("Overlay") and is_instance_valid(nav.options_button) and is_instance_valid(nav.leave_button), "Combat pause navigation is initialized"):
        quit(1)
        return
    var escape := InputEventAction.new()
    escape.action = "ui_cancel"
    escape.pressed = true
    nav._input(escape)
    check(paused and nav.get_node("Overlay").visible, "Esc pauses gameplay and shows navigation")
    if not await wait_for_pause_animation(nav):
        quit(1)
        return
    nav.options_button.pressed.emit()
    if not await wait_for_pause_animation(nav):
        quit(1)
        return
    check(nav.options_view.visible and paused, "Inline options open without unpausing training")
    await nav._back_from_options()
    check(not nav.options_view.visible and paused, "Options Back restores the paused navigation")
    await nav._resume()
    check(not paused and not nav.get_node("Overlay").visible, "Resume returns to gameplay")
    nav._input(escape)
    if not await wait_for_pause_animation(nav):
        quit(1)
        return
    await press_and_wait(nav.leave_button)
    if not check(not paused and current_scene != null and current_scene.scene_file_path == SELECT_SCENE, "Leave returns to the unpaused training selector"):
        quit(1)
        return
    var movement := current_scene.get_node_or_null("%MovementButton") as Button
    if not check(movement != null, "Returning selector offers Movement"):
        quit(1)
        return
    await press_and_wait(movement)
    check(current_scene != null and current_scene.scene_file_path == MOVEMENT_SCENE and current_scene.has_node("TrainingNavigation"), "Movement selection opens existing courses with return navigation")
    print("Training flow failures: ", failures)
    quit(0 if failures == 0 else 1)
