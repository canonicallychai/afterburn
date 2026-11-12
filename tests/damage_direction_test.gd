extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        push_error(message)
        failures += 1

func run() -> void:
    change_scene_to_file("res://scenes/testing/combat_test.tscn")
    for i in range(4):
        await process_frame
    paused = true
    var player = current_scene.get_node("Player")
    var receiver = player.get_node("CombatReceiver")
    var indicator = receiver.damage_indicator
    var camera: Camera3D = player.get_node("Camera3D")
    camera.global_rotation = Vector3.ZERO
    var source := Node3D.new()
    current_scene.add_child(source)
    source.global_position = camera.global_position + Vector3(0, 0, -10)
    receiver.receive_shot(source.global_position, 25.0, source)
    check(indicator.hits.size() == 1, "Unblocked damage creates a direction indicator")
    check(indicator.direction_to(source.global_position).is_equal_approx(Vector2.UP), "Front damage points upward")
    source.global_position = camera.global_position + Vector3(10, 0, 0)
    indicator._process(0.5)
    check(indicator.hits[0]["position"].is_equal_approx(source.global_position), "Indicator tracks the moving attacker")
    check(indicator.direction_to(source.global_position).is_equal_approx(Vector2.RIGHT), "Right-side damage points right")
    camera.global_rotation.y = -PI / 2.0
    check(indicator.direction_to(source.global_position).is_equal_approx(Vector2.UP), "Indicator updates direction when the camera turns")
    source.free()
    indicator._process(0.5)
    check(indicator.hits.size() == 1, "Deleted attacker retains its last known position")
    receiver.receive_shot(camera.global_position + Vector3.BACK, 0.0)
    check(indicator.hits.size() == 1, "Zero damage creates no indicator")
    indicator._process(0.99)
    check(indicator.hits.size() == 1, "Indicator remains until two seconds")
    indicator._process(0.02)
    check(indicator.hits.is_empty(), "Indicator expires after two seconds")
    print("Damage direction failures: ", failures)
    quit(0 if failures == 0 else 1)
