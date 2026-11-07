extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, message: String) -> void:
    if value:
        print("PASS: ", message)
    else:
        push_error(message)
        failures += 1

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_physics_process(false)
    player.set_process(false)
    player.camera_pitch = deg_to_rad(45.0)
    Input.action_press("move_forward")
    var aimed: Vector3 = player._get_dash_direction()
    check(aimed.y > 0.7 and aimed.z < -0.7, "W dash includes vertical camera aim")
    Input.action_release("move_forward")
    for action in ["move_left", "move_right", "move_backward"]:
        Input.action_press(action)
        var direction: Vector3 = player._get_dash_direction()
        var expected := Vector3.LEFT if action == "move_left" else (Vector3.RIGHT if action == "move_right" else Vector3.BACK)
        check(direction.is_equal_approx(expected), action + " dash remains horizontal despite camera pitch")
        Input.action_release(action)
    check(player._get_dash_direction().is_equal_approx(Vector3.FORWARD), "No input dashes horizontally forward")
    player.is_sliding = true
    check(not player._start_dash() and player.dash_charges == 3, "Sliding blocks dash without consuming a charge")
    player.is_sliding = false
    player.velocity = Vector3(200, 70, 200)
    check(player._start_dash(), "First dash consumes a charge")
    check(player.velocity.is_equal_approx(Vector3.FORWARD * player.dash_speed), "Dash replaces all previous momentum with fixed velocity")
    player._start_dash()
    player._start_dash()
    check(player.dash_charges == 0 and not player._start_dash(), "Three charges available and fourth dash rejected")
    player._update_dash_recharge(0.5)
    check(player.dash_charges == 0, "Partial recharge does not grant a charge")
    player._update_dash_recharge(0.5)
    check(player.dash_charges == 1, "One charge restores after one second")
    player._update_dash_recharge(5.0)
    check(player.dash_charges == 3, "Recharge caps at three charges")
    player._process(0.1)
    check(player.camera.fov > player.base_camera_fov, "Dash widens FOV")
    player.dash_remaining = 0.0
    for i in range(60):
        player._process(1.0 / 60.0)
    check(absf(player.camera.fov - player.base_camera_fov) < 0.01, "FOV settles after dash ends")
    player.position.y = 10.0
    player.camera_pitch = 0.0
    player._start_dash()
    player._physics_process(0.05)
    check(is_zero_approx(player.velocity.y) and absf(player.velocity.length() - player.dash_speed) < 0.01, "Dash keeps fixed velocity without gravity during burst")
    player._respawn()
    check(player.dash_charges == 3 and player.dash_remaining == 0.0, "Respawn restores charges and clears dash")
    print("Dash failures: ", failures)
    quit(0 if failures == 0 else 1)
