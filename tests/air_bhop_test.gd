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
    box.size = Vector3(2000, 1, 2000)
    collision.shape = box
    floor_body.add_child(collision)
    floor_body.position.y = -0.5
    root.add_child(floor_body)
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    player.set_script(ControlledPlayer)
    root.add_child(player)
    await frames(3)
    var launch := Vector3.FORWARD * 30.0
    player.velocity = launch
    Input.action_press("jump")
    await frames(1)
    check(Vector3(player.velocity.x, 0, player.velocity.z).is_equal_approx(launch), "Takeoff preserves complete horizontal launch momentum")
    Input.action_release("jump")
    await frames(6)
    check(Vector3(player.velocity.x, 0, player.velocity.z).is_equal_approx(launch), "Released airborne input preserves launch velocity")
    player.air_mouse_yaw = -0.02
    var steered: Vector3 = player._advance_turn_reversal(launch, Vector3.RIGHT, 360.0, true, true, 1.0 / 60.0, true)
    check(steered.z > launch.z and steered.x > 0.0, "Mouse yaw immediately redirects airborne momentum without ground reversal braking")
    check(not player.turn_reversal_braking, "Air key and mouse alternation does not start standing boost drain")
    var mouse_only: Vector3 = player._advance_air_movement(launch, Vector3.ZERO, 360.0, true, 0.016)
    check(mouse_only.is_equal_approx(launch), "Looking around without steering keys preserves airborne momentum")
    var forward_turn: Vector3 = player._advance_air_movement(launch, Vector3.FORWARD, 360.0, true, 0.016)
    check(forward_turn.normalized().is_equal_approx(launch.rotated(Vector3.UP, player.air_mouse_yaw).normalized()), "Forward input and mouse turn redirect airborne momentum immediately")
    var braked: Vector3 = player._advance_air_movement(launch, Vector3.BACK, 0.0, false, 0.1)
    check(absf(braked.length() - (launch.length() - player._braking_rate() * 0.1)) < 0.001, "S brakes airborne momentum at shared drain rate")
    var side_hold := launch
    for i in range(120): side_hold = player._advance_air_movement(side_hold, Vector3.RIGHT, 0.0, false, 1.0 / 60.0)
    check(absf(side_hold.x - player.move_speed) < 0.001 and is_equal_approx(side_hold.z, launch.z), "Air steering preserves forward inertia while building side velocity")
    var no_turn_bonus: Vector3 = player._advance_air_movement(launch, Vector3.RIGHT, 1000.0, true, 1.0 / 60.0)
    var plain: Vector3 = player._advance_air_movement(launch, Vector3.RIGHT, 0.0, false, 1.0 / 60.0)
    check(no_turn_bonus.x > plain.x, "Matching mouse turns restore stronger airborne strafe acceleration")
    player.position = Vector3(0, 0.01, 0)
    player.velocity = Vector3.ZERO
    player._reset_camera_follow()
    await frames(3)
    player.velocity = Vector3.FORWARD * player.move_speed
    Input.action_press("jump")
    var launches := 0
    var previous_y := 0.0
    for i in range(240):
        var side := -1.0 if (i / 30) % 2 == 0 else 1.0
        Input.action_release("move_left" if side > 0 else "move_right")
        Input.action_press("move_right" if side > 0 else "move_left")
        var yaw := -side * deg_to_rad(0.5)
        player.rotate_y(yaw)
        player.pending_mouse_turns.append(yaw)
        await frames(1)
        if player.velocity.y > 15.0 and previous_y <= 0.0: launches += 1
        previous_y = player.velocity.y
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    check(launches >= 4, "Held Space chains hops across repeated landings")
    check(speed > player.move_speed, "Repeated hops retain airborne momentum")
    var resting := launch
    for i in range(12):
        resting = player._advance_air_movement(resting, Vector3.ZERO, 0.0, false, 1.0 / 60.0)
    check(resting.is_equal_approx(launch), "Airborne coasting has no passive friction")
    print("Bhop final speed: ", speed)
    Input.action_release("jump")
    Input.action_release("move_left")
    Input.action_release("move_right")
    player.position = Vector3(0, 1.0, 0)
    player.velocity = Vector3(30.0, -10.0, 0.0)
    player._reset_camera_follow()
    for i in range(60):
        await frames(1)
        if player.is_on_floor():
            break
    check(player.is_on_floor(), "Landing test reaches ground")
    await frames(12)
    check(Vector2(player.velocity.x, player.velocity.z).length() < 0.01, "Grounded standing friction clears landing drift within 0.2 seconds")
    print("Air bhop failures: ", failures)
    quit(0 if failures == 0 else 1)
