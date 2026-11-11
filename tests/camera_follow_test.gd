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
    player._update_camera_follow(1.0 / 144.0)
    check(is_equal_approx(player.camera_eye_height, player.standing_camera_height), "Basic movement keeps fixed standing eye height")
    player.rotation = Vector3.ZERO
    player._reset_camera_follow()
    player._update_walk_bob(0.05, Vector3.FORWARD * player.move_speed, true)
    var forward_bob: Vector3 = player.walk_bob_offset
    var slow_phase: float = player.walk_bob_phase
    check(forward_bob.length() > 0.0 and forward_bob.length() < 0.04, "Walking adds subtle bounded position bob")
    player._reset_camera_follow()
    player._update_walk_bob(0.05, Vector3.FORWARD * player.move_speed * 2.0, true)
    check(player.walk_bob_phase > slow_phase, "Faster movement increases step frequency")
    player._reset_camera_follow()
    player._update_walk_bob(0.05, Vector3.RIGHT * player.move_speed, true)
    var right_tilt: float = player.walk_bob_angles.z
    player._reset_camera_follow()
    player._update_walk_bob(0.05, Vector3.LEFT * player.move_speed, true)
    check(player.walk_bob_angles.z < right_tilt, "Left and right strafing produce direction-aware tilt")
    for i in range(60): player._update_walk_bob(1.0 / 60.0, Vector3.ZERO, true)
    check(player.walk_bob_offset.length() < 0.00001 and player.walk_bob_angles.length() < 0.00001, "Bob smoothly settles when movement stops")
    player._reset_camera_follow()
    player._update_walk_bob(0.1, Vector3.FORWARD * player.move_speed, false)
    check(player.walk_bob_offset.is_zero_approx(), "Airborne motion does not generate walk bob")
    check(is_equal_approx(player.camera_pitch, -0.2), "Walk bob never changes stored mouse aim")
    player._update_speed_fov(1.0, Vector3.ZERO)
    check(is_equal_approx(player.camera.fov, player.base_camera_fov), "Resting FOV matches scene baseline")
    player._update_speed_fov(1.0, Vector3.FORWARD * player.move_speed)
    var walking_fov: float = player.camera.fov
    player._update_speed_fov(1.0, Vector3.RIGHT * player.dash_speed)
    check(is_equal_approx(walking_fov, player.base_camera_fov), "Normal walking does not widen FOV")
    check(player.camera.fov > walking_fov, "Speed above walking widens FOV in any direction")
    player._update_speed_fov(1.0, Vector3.DOWN * 1000.0)
    check(absf(player.camera.fov - (player.base_camera_fov + player.speed_fov_max_boost)) < 0.01, "Falling widens FOV with a bounded maximum")
    var fast_fov: float = player.camera.fov
    player._update_speed_fov(1.0 / 60.0, Vector3.ZERO)
    check(player.camera.fov < fast_fov and player.camera.fov > player.base_camera_fov, "Stopping eases FOV back without snapping")
    player._respawn()
    check(is_equal_approx(player.camera.fov, player.base_camera_fov), "Respawn immediately restores baseline FOV")
    player._update_slide_friction_shake(0.1, Vector3.FORWARD * player._slide_speed(), true)
    check(player.slide_shake_motion.length() > 0.0, "Ground slide generates friction shake")
    player._update_camera_follow(0.0)
    check(not player.camera.global_position.is_equal_approx(player.global_position + Vector3.UP * player.standing_camera_height), "Friction shake moves the camera")
    player._update_slide_friction_shake(0.25, Vector3.FORWARD * player._slide_speed(), false)
    check(player.slide_shake_strength > 0.0, "Friction shake eases out gradually")
    player._update_slide_friction_shake(0.5, Vector3.FORWARD * player._slide_speed(), false)
    check(player.slide_shake_motion.is_zero_approx(), "Friction shake settles when floor contact ends")
    check(is_zero_approx(player.camera_pitch), "Friction shake preserves stored mouse aim")
    print("Camera follow failures: ", failures)
    quit(0 if failures == 0 else 1)
