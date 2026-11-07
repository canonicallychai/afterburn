extends SceneTree
class ControlledPlayer:
    extends "res://scripts/player/first_person_player.gd"
    func _has_movement_control() -> bool: return true
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(value: bool, description: String) -> void:
    if value: print("PASS: ", description)
    else:
        push_error(description)
        failures += 1
func frames(count: int) -> void:
    for i in range(count):
        await physics_frame
        await process_frame
func run() -> void:
    var floor_body := StaticBody3D.new()
    var collision := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(1000, 1, 1000)
    collision.shape = box
    floor_body.add_child(collision)
    floor_body.position.y = -0.5
    root.add_child(floor_body)
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    player.set_script(ControlledPlayer)
    root.add_child(player)
    await frames(3)
    Input.action_press("slide")
    await frames(3)
    check(player.is_sliding and player.velocity.length() < 0.01, "Ctrl at rest enters stationary slide posture without speed")
    check(is_equal_approx(player.collision.shape.height, player.slide_height), "Slide lowers collider")
    player._update_slide_camera(0.2)
    check(player.camera_eye_height < player.standing_camera_height, "Slide lowers camera smoothly")
    Input.action_press("move_forward")
    await frames(3)
    check(player.velocity.length() < 0.01, "Stationary slide cannot generate launch speed from W")
    Input.action_release("move_forward")
    Input.action_release("slide")
    await frames(2)
    player.velocity = Vector3.FORWARD * player.move_speed
    Input.action_press("slide")
    await frames(1)
    var launch: float = player._slide_speed()
    check(absf(Vector2(player.velocity.x, player.velocity.z).length() - 25.265625) < 0.01, "Moving slide launches at the 30 percent reduced speed")
    player.set_physics_process(false)
    var original := Vector3.FORWARD * launch
    player.rotation.y = -0.15
    var no_w: Vector3 = player._advance_slide(original, Vector2.RIGHT, 360.0, true, false, 0.016)
    check(no_w.x > 0.0 and no_w.length() > original.length() and no_w.x < 2.0, "D plus mouse supplies rightward steering force and turn boost")
    player._advance_slide(original, Vector2.ZERO, 0.0, false, false, 0.016)
    var no_mouse: Vector3 = player._advance_slide(original, Vector2.RIGHT, 0.0, false, false, 0.016)
    check(no_mouse.is_equal_approx(original), "D alone does not steer even after coasting")
    var left: Vector3 = player._advance_slide(original, Vector2.LEFT, 360.0, true, false, 0.016)
    check(left.x < 0.0 and left.length() > original.length(), "A plus mouse supplies leftward steering force and turn boost")
    player.rotation.y = 0.4
    var frame_left: Vector3 = player._advance_slide(original, Vector2.RIGHT, 360.0, true, false, 0.016)
    player.rotation.y = -0.4
    var frame_right: Vector3 = player._advance_slide(original, Vector2.RIGHT, 360.0, true, false, 0.016)
    check(not frame_left.normalized().is_equal_approx(frame_right.normalized()), "Mouse camera orientation rotates the side-force reference frame")
    player.rotation.y = -0.15
    var alone_a: Vector3 = player._advance_slide(original, Vector2.LEFT, 0.0, false, false, 0.016)
    check(alone_a.is_equal_approx(original), "A alone does not steer even after coasting")
    var forward: Vector3 = player._advance_slide(original, Vector2(0, -1), 360.0, true, false, 0.016)
    check(forward.x > 0.0 and forward.length() > launch, "W plus mouse steers and applies walking-style turn boost")
    var mouse_idle: Vector3 = player._advance_slide(original, Vector2(0, -1), 0.0, false, false, 0.016)
    check(mouse_idle.x > 0.0 and absf(mouse_idle.length() - original.length()) < 0.001, "W resumes directional control without adding a mouse-speed boost")
    player.rotation.y = 0.5
    var coast: Vector3 = player._advance_slide(original, Vector2.ZERO, 720.0, true, false, 0.016)
    check(coast.is_equal_approx(original), "No movement keys keeps slide direction fixed despite mouse yaw")
    var forward_curve: Vector3 = player._advance_slide(original, Vector2(0, -1), 720.0, true, false, 0.016)
    check(forward_curve.x < 0.0 and forward_curve.normalized().dot(original.normalized()) > 0.99, "W plus mouse applies a gradual camera-forward force rather than snapping heading")
    player.rotation.y = -0.15
    player.rotation.y = 0.5
    var immediate: Vector3 = player._advance_slide(original, Vector2(0, -1), 0.0, true, false, 0.016, 0.5)
    var first_turn := original.normalized().angle_to(immediate.normalized())
    check(first_turn > 0.2 and first_turn < 0.5, "Mouse steering responds immediately with a slight easing instead of snapping")
    for i in range(8):
        immediate = player._advance_slide(immediate, Vector2(0, -1), 0.0, false, false, 0.016)
    check(absf(player.slide_pending_yaw) < 0.002, "Steering ease finishes within a few frames after mouse input stops")
    var unsteered: Vector3 = player._advance_slide(original, Vector2.ZERO, 360.0, true, false, 0.016, 0.5)
    check(unsteered.normalized().is_equal_approx(original.normalized()), "Mouse yaw alone cannot turn a slide without movement keys")
    player.rotation.y = -0.15
    var sharp: Vector3 = player._advance_slide(original, Vector2(0, -1), 2160.0, true, false, 0.016)
    check(sharp.length() < original.length(), "Excessively fast mouse turns drain slide speed below its launch speed")
    var flick: Vector3 = player._advance_slide(original, Vector2.RIGHT, 0.0, true, false, 0.016, 0.6)
    check(flick.length() < original.length(), "Raw mouse flicks trigger slide braking before the smoothed rate catches up")
    var stopped: Vector3 = player._advance_slide(original, Vector2(0, 1), 0.0, false, false, 0.1)
    check(stopped.is_equal_approx(original), "S alone does not brake or steer slide")
    var fast: Vector3 = player._resolve_slide_wall(Vector3.RIGHT * launch, Vector3.LEFT)
    check(fast.is_zero_approx(), "Head-on wall hit stops a fast slide without bouncing")
    var slow: Vector3 = player._resolve_slide_wall(Vector3.RIGHT * 2.0, Vector3.LEFT)
    check(slow.is_zero_approx(), "Head-on wall hit stops low momentum")
    var glance_in := Vector3(0.3, 0, -1).normalized() * launch
    var glance: Vector3 = player._resolve_slide_wall(glance_in, Vector3.LEFT)
    check(absf(glance.length() - launch) < 0.001 and is_zero_approx(glance.x), "Angled wall contact preserves speed while gliding instead of bouncing")
    player.slide_mouse_turn_rate = deg_to_rad(360.0)
    player._update_slide_camera(0.1)
    check(absf(player.slide_pendulum_angle) > deg_to_rad(0.5), "Mouse turning drives a strong slide camera spring")
    player.slide_mouse_turn_rate = 0.0
    for i in range(120): player._update_slide_camera(1.0 / 60.0)
    check(absf(player.slide_pendulum_angle) < 0.001, "Pendulum settles after mouse input stops")
    var wall := StaticBody3D.new()
    var wall_shape := CollisionShape3D.new()
    var wall_box := BoxShape3D.new()
    wall_box.size = Vector3(1, 5, 100)
    wall_shape.shape = wall_box
    wall.add_child(wall_shape)
    wall.position = Vector3(2, 2.5, 0)
    root.add_child(wall)
    player.position = Vector3(0, 0.01, 0)
    player.velocity = Vector3.RIGHT * launch
    player._reset_camera_follow()
    player.set_physics_process(true)
    await frames(5)
    check(Vector2(player.velocity.x, player.velocity.z).length() < 0.01, "Actual head-on collision stops slide without bouncing")
    player.position = Vector3(1.1, 0.01, 0)
    player.velocity = Vector3.RIGHT * 2.0
    player._reset_camera_follow()
    await frames(6)
    check(Vector2(player.velocity.x, player.velocity.z).length() < 0.01, "Actual low-speed wall contact stops without bouncing")
    player.position = Vector3(1.1, 0.01, 0)
    player.velocity = glance_in
    player._reset_camera_follow()
    await frames(5)
    check(absf(Vector2(player.velocity.x, player.velocity.z).length() - launch) < 0.1 and player.velocity.z < 0.0, "Actual angled wall contact glides at retained slide speed")
    player.set_physics_process(false)
    player.is_sliding = false
    player._update_slide_posture()
    check(is_equal_approx(player.collision.shape.height, player.standing_height), "Releasing slide restores standing collider when clear")
    check(is_equal_approx(player.gravity, 56.0) and is_equal_approx(player.jump_velocity, 18.0), "Higher gravity retains the existing jump impulse")
    Input.action_release("slide")
    player.slide_exit_braking = true
    var exit_to_rest := Vector3.FORWARD * launch
    for i in range(9): exit_to_rest = player._settle_slide_exit(exit_to_rest, Vector3.ZERO, 1.0 / 60.0)
    check(exit_to_rest.is_zero_approx(), "Standing out of slide reaches rest within about 0.15 seconds")
    player.slide_exit_braking = true
    var exit_to_walk := Vector3.FORWARD * launch
    for i in range(6): exit_to_walk = player._settle_slide_exit(exit_to_walk, Vector3.FORWARD, 1.0 / 60.0)
    check(absf(exit_to_walk.length() - player.move_speed) < 0.001, "Standing out of slide settles to walking speed while movement is held")
    print("Slide failures: ", failures)
    quit(0 if failures == 0 else 1)
