extends SceneTree

var failures: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func run() -> void:
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    root.add_child(dummy)
    dummy.set_process(false)
    check(is_equal_approx(dummy.health, 150.0) and is_equal_approx(dummy.health_bar.fraction, 1.0), "Dummy starts with 150 HP and a full bar")
    check(dummy.status_label.text == "BOX DUMMY", "Overhead label no longer displays numeric health")
    dummy.apply_damage(50.0, Vector3(0, 1, 0), Vector3.BACK)
    check(is_equal_approx(dummy.health, 100.0) and is_equal_approx(dummy.health_bar.fraction, 2.0 / 3.0), "50 damage removes one third of the health bar")
    var number = root.get_node("DamageNumber")
    number.set_process(false)
    check(number.text == "50", "Impact popup displays the actual damage amount")
    var initial_height: float = number.global_position.y
    number._process(0.4)
    check(number.global_position.y > initial_height and number.modulate.a < 1.0, "Damage number rises and fades")
    number._process(0.4)
    await process_frame
    check(not is_instance_valid(number), "Damage popup cleans itself up")
    dummy.apply_damage(50.0, Vector3.ZERO, Vector3.BACK)
    dummy.apply_damage(50.0, Vector3.ZERO, Vector3.BACK)
    await process_frame
    check(is_zero_approx(dummy.health) and not dummy.health_bar.fill_mesh.visible and not dummy.body_mesh.visible, "Third hit empties the bar and destroys the dummy")
    dummy._process(2.0)
    await process_frame
    check(is_equal_approx(dummy.health, 150.0) and is_equal_approx(dummy.health_bar.fraction, 1.0) and dummy.body_mesh.visible, "Respawn restores full health and the full bar")
    var camera := Camera3D.new()
    root.add_child(camera)
    camera.current = true
    camera.rotation.y = PI / 3.0
    dummy.health_bar._process(0.0)
    check(dummy.health_bar.global_basis.is_equal_approx(camera.global_basis), "Health bar faces the viewing camera")
    print("Dummy feedback failures: ", failures)
    quit(0 if failures == 0 else 1)
