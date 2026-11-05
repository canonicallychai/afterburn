extends SceneTree

var failures: int = 0
var graphics: Node

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func settle() -> void:
    for i in range(3):
        await physics_frame
        await process_frame

func run() -> void:
    graphics = root.get_node("GraphicsSettings")
    check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/ui/training_select.tscn", "Game starts at training selector")
    change_scene_to_file("res://scenes/ui/training_select.tscn")
    await settle()
    check(current_scene.get_node("%MovementButton") != null and current_scene.get_node("%CombatButton") != null, "Selector offers Movement and Combat")
    current_scene.get_node("%CombatButton").pressed.emit()
    await settle()
    check(current_scene.name == "CombatTraining", "Combat selection loads separate arena")
    var arena := current_scene
    check(arena.get_node("Geometry").get_child_count() == 5, "Arena geometry contains only floor and four boundary walls")
    check(arena.get_node("Player/Camera3D/WeaponHolder") != null, "Combat arena includes playable revolver-equipped player")
    check(arena.has_node("TrainingDummy"), "Combat arena includes a damageable testing dummy")
    var physics_world = arena.get_world_3d().direct_space_state
    for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
        var hit: Dictionary = physics_world.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(10, 2, 0), Vector3(10, 2, 0) + direction * 60.0))
        check(not hit.is_empty() and str(hit["collider"].name).ends_with("Wall"), "Boundary blocks direction " + str(direction))
    var nav = arena.get_node("TrainingNavigation")
    var escape := InputEventAction.new()
    escape.action = "ui_cancel"
    escape.pressed = true
    nav._input(escape)
    check(paused and nav.get_node("Overlay").visible, "Esc pauses gameplay and shows navigation")
    graphics.open_menu()
    await process_frame
    check(is_instance_valid(graphics.menu) and paused, "Graphics settings open without unpausing training")
    graphics.menu._close()
    await process_frame
    nav._resume()
    check(not paused and not nav.get_node("Overlay").visible, "Resume returns to gameplay")
    nav._input(escape)
    nav._select_training()
    await settle()
    check(not paused and current_scene.name == "TrainingSelect", "Choose training returns to unpaused selector")
    current_scene.get_node("%MovementButton").pressed.emit()
    await settle()
    check(current_scene.name == "MovementTest" and current_scene.has_node("TrainingNavigation"), "Movement selection opens existing courses with return navigation")
    print("Training flow failures: ", failures)
    quit(0 if failures == 0 else 1)
