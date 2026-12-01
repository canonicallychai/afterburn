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

func run() -> void:
    var camera := Camera3D.new()
    root.add_child(camera)
    camera.position = Vector3(0, 2, 8)
    camera.make_current()
    var enemy = load("res://scenes/enemies/campaign_orb_enemy.tscn").instantiate()
    root.add_child(enemy)
    enemy.set_physics_process(false)
    enemy.apply_damage(25.0, enemy.position, Vector3.UP)
    var bar = enemy.health_bar
    var mesh_size: Vector2 = bar.fill_mesh.mesh.size
    var tint: Color = bar.fill_material.get_shader_parameter("tint")
    for angle in [0.0, PI * 0.5, PI, -PI * 0.5]:
        enemy.rotation.y = angle
        await physics_frame
        await process_frame
        bar._process(0.0)
        check(bar.global_basis.is_equal_approx(camera.global_basis), "Health bar stays camera-facing while enemy turns")
    enemy._prepare_orb()
    await physics_frame
    await process_frame
    bar._process(0.0)
    check(bar.fraction == 0.75, "Charging leaves displayed health unchanged")
    check(bar.fill_mesh.mesh.size == mesh_size and bar.fill_material.get_shader_parameter("tint") == tint, "Charging leaves health-bar appearance unchanged")
    check(enemy.prepared_orb.global_position.y - 0.22 * 1.2 > bar.global_position.y + 0.12, "Pulsing held orb clears the health bar")
    enemy._cancel_preparation()
    check(bar.fraction == 0.75 and bar.visible, "Cancelling charge leaves health bar intact")
    enemy.die()
    check(not bar.visible, "Death still hides the health bar")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
