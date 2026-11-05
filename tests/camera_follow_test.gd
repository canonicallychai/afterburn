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
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_physics_process(false)
    player.set_process(false)
    check(ProjectSettings.get_setting("physics/common/physics_interpolation", false), "Physics interpolation is enabled")
    check(player.camera.top_level and player.camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "Camera interpolates independently of its physics parent")
    player.global_position = Vector3(50, 12, -40)
    player._reset_camera_follow()
    check(player.camera.global_position.is_equal_approx(player.global_position + Vector3.UP * player.standing_camera_height), "Teleport reset places camera immediately without a trailing streak")
    player.rotate_y(PI * 0.5)
    player.camera_pitch = -0.2
    player._sync_camera_orientation()
    var expected: Basis = player.global_basis * Basis.from_euler(Vector3(-0.2, 0, 0))
    check(player.camera.global_basis.is_equal_approx(expected), "Mouse orientation updates independently of physics interpolation")
    player.camera_eye_target = player.slide_camera_height
    var before: float = player.camera_eye_height
    player._update_camera_follow(1.0 / 144.0)
    check(player.camera_eye_height < before and player.camera_eye_height > player.slide_camera_height, "Crouch eye height eases on render frames instead of stepping instantly")
    player._update_camera_follow(0.2)
    check(is_equal_approx(player.camera_eye_height, player.slide_camera_height), "Crouch smoothing reaches the intended eye height")
    print("Camera follow failures: ", failures)
    quit(0 if failures == 0 else 1)
