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

    var gunner = load("res://scenes/enemies/campaign_gunner.tscn").instantiate()
    root.add_child(gunner)
    gunner.set_physics_process(false)
    gunner.apply_damage(25.0, gunner.position, Vector3.UP)
    var bar = gunner.health_bar
    for angle in [0.0, PI * 0.5, PI, -PI * 0.5]:
        gunner.rotation.y = angle
        await physics_frame
        await process_frame
        bar._process(0.0)
        check(bar.global_basis.is_equal_approx(camera.global_basis), "Health bar stays camera-facing while enemy turns")
    check(bar.fraction == 0.75, "Health bar shows damage taken")
    gunner.die()
    check(not bar.visible, "Death hides the health bar")
    gunner.queue_free()

    # The Sapper Bot is shorter than the capsule, so its bar must sit lower.
    var pursuer = load("res://scenes/enemies/campaign_melee_enemy.tscn").instantiate()
    root.add_child(pursuer)
    pursuer.set_physics_process(false)
    await physics_frame
    await process_frame
    var pursuer_bar = pursuer.health_bar
    pursuer_bar._process(0.0)
    var model_height: float = pursuer.avatar.get_model_height()
    var bar_height: float = pursuer_bar.global_position.y - pursuer.global_position.y
    check(is_equal_approx(bar_height, model_height + 0.3), "Pursuer's health bar floats just above the Sapper Bot")
    pursuer.position.x = 3.0
    pursuer.reset_physics_interpolation()
    await physics_frame
    await process_frame
    pursuer_bar._process(0.0)
    check(is_equal_approx(pursuer_bar.global_position.x, 3.0), "Pursuer's health bar follows it")

    print("Total failures: ", failures)
    quit(1 if failures else 0)
