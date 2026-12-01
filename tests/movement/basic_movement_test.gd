
extends SceneTree

class ControlledPlayer:
    extends "res://scripts/player/first_person_player.gd"

    var revived_at := Vector3.INF

    func _has_movement_control() -> bool:
        return true

    func _revive() -> void:
        super._revive()
        revived_at = global_position


var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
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
    var shape := BoxShape3D.new()
    shape.size = Vector3(1000, 1, 1000)
    collision.shape = shape
    floor_body.add_child(collision)
    floor_body.position.y = -0.5
    root.add_child(floor_body)

    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    player.set_script(ControlledPlayer)
    root.add_child(player)
    await frames(3)

    Input.action_press("move_forward")
    await frames(1)
    check(player.velocity.z < 0.0 and player.velocity.z > -15.625, "Movement builds speed instead of starting instantly")

    await frames(9)
    check(is_equal_approx(player.velocity.z, -15.625), "Movement reaches full speed in 0.15 seconds")

    Input.action_press("move_right")
    await frames(12)
    check(absf(Vector2(player.velocity.x, player.velocity.z).length() - 15.625) < 0.01, "Diagonal input is normalized")

    Input.action_release("move_forward")
    Input.action_release("move_right")
    await frames(1)
    check(Vector2(player.velocity.x, player.velocity.z).length() > 0.0, "Releasing WASD decelerates instead of stopping instantly")

    await frames(18)
    check(Vector2(player.velocity.x, player.velocity.z).is_zero_approx(), "Baseline speed stops in 0.3 seconds with fixed-rate braking")

    player.velocity = Vector3.ZERO
    Input.action_press("jump")

    var launches := 0
    var previous_y := 0.0

    for i in range(240):
        await frames(1)
        if player.velocity.y > 15.0 and previous_y <= 0.0:
            launches += 1
        previous_y = player.velocity.y

    check(launches >= 3, "Holding Space repeatedly jumps while standing still")

    var speed_needle = player.get_node("HUD/InstrumentViewport/InstrumentCluster/BottomCircle/Needle")
    speed_needle._process(0.0)
    check(is_zero_approx(speed_needle.speed), "Jumping does not affect horizontal speedometer")

    Input.action_release("jump")
    await frames(90)

    check(player.is_on_floor(), "Releasing Space allows landing without another jump")
    check(player.has_node("HUD/DashBars") and InputMap.has_action("dash") and InputMap.has_action("slide"), "Dash charges and Ctrl slide are available")
    check(is_equal_approx(player.collision.shape.height, 1.8) and is_equal_approx(player.camera.fov, 90.0), "Basic movement keeps standing height and base FOV")

    # Out-of-bounds death and automatic respawn.
    # Shorten the death timer only for this test instance.
    var original_death_duration: float = player.death_state_seconds
    player.death_state_seconds = 0.2
    player.revived_at = Vector3.INF

    await physics_frame
    player.global_position.y = -30.0
    await physics_frame

    check(
        player.death_state.active,
        "Falling below the map enters the death state"
    )

    var max_frames := ceili(
        Engine.physics_ticks_per_second * player.death_state_seconds
    ) + 5

    for i in range(max_frames):
        if not player.death_state.active:
            break
        await frames(1)

    check(
        not player.death_state.active
        and player.revived_at != Vector3.INF
        and player.revived_at.is_equal_approx(player.spawn_transform.origin),
        "Automatic revival restores the spawn position"
    )

    player.death_state_seconds = original_death_duration

    # Turn momentum and acceleration.
    var initial := Vector3.FORWARD * 15.625
    var speeds: Array[float] = []

    for rate in [30.0, 60.0, 120.0, 180.0, 360.0, 720.0]:
        var result: Vector3 = player._apply_turn_momentum(initial, Vector3.FORWARD, rate, 0.016)
        speeds.append(result.length())

    check(speeds[0] > 15.625 and speeds[1] > speeds[0] and speeds[2] > speeds[1] and speeds[3] > speeds[2], "Faster controlled turning gives progressively stronger momentum gain")

    check(speeds[4] > speeds[3] and speeds[5] > speeds[4], "Sharp aligned turns provide strongest acceleration")

    var extreme: Vector3 = player._apply_turn_momentum(initial, Vector3.FORWARD, 1440.0, 0.016)
    check(extreme.length() > speeds[5], "Sharper aligned turns keep increasing acceleration")

    var against: Vector3 = player._apply_turn_momentum(initial, Vector3.BACK, 720.0, 0.016)
    check(against.length() < initial.length(), "Turning against movement sheds momentum")

    var across: Vector3 = player._apply_turn_momentum(initial, Vector3.RIGHT, 720.0, 0.016)
    check(across.length() > initial.length(), "Perpendicular input is allowed because it does not oppose momentum")

    var circular_speeds: Array[float] = []

    for rate in [90.0, 360.0, 720.0]:
        var momentum := Vector3.FORWARD * 15.625
        var heading := Vector3.FORWARD

        for i in range(60):
            heading = heading.rotated(Vector3.UP, deg_to_rad(rate) / 60.0)
            momentum = player._steer_mouse_curve(momentum, heading, rate, 1.0 / 60.0)
            momentum = player._apply_turn_momentum(momentum, heading, rate, 1.0 / 60.0)

        circular_speeds.append(momentum.length())

    check(circular_speeds[0] > 15.625 and circular_speeds[1] > circular_speeds[0] and circular_speeds[2] > circular_speeds[1], "Continuous tighter circles build speed faster without triggering reversal braking")

    check(player._steer_mouse_curve(initial, Vector3.BACK, 720.0, 0.016).is_equal_approx(initial), "Turning around against momentum does not bypass reversal braking")

    var once: Vector3 = player._apply_turn_momentum(initial, Vector3.FORWARD, 120.0, 0.1)
    var split := initial

    for i in range(10):
        split = player._apply_turn_momentum(split, Vector3.FORWARD, 120.0, 0.01)

    check(once.is_equal_approx(split), "Turn-speed gain is independent of physics step subdivision")

    # Mouse turn measurement.
    player.mouse_turn_speed_degrees = 0.0

    for i in range(60):
        player._update_mouse_turn_speed(deg_to_rad(90.0) / 60.0, 1.0 / 60.0)

    check(absf(player.mouse_turn_speed_degrees - 90.0) < 0.01, "Mouse measurement reports degrees per second")

    player._update_mouse_turn_speed(deg_to_rad(900.0) / 60.0, 1.0 / 60.0)

    check(player.mouse_turn_speed_degrees > 90.0 and player.mouse_turn_speed_degrees < 900.0, "Light smoothing softens isolated input spikes")

    for i in range(60):
        player._update_mouse_turn_speed(0.0, 1.0 / 60.0)

    check(player.mouse_turn_speed_degrees < 0.01, "Turn measurement returns to zero after mouse stops")

    check(player._apply_turn_momentum(Vector3.ZERO, Vector3.ZERO, 90.0, 0.016).is_zero_approx(), "Mouse motion at rest cannot create movement")

    check(player._apply_turn_momentum(initial, Vector3.ZERO, 90.0, 0.016).is_equal_approx(initial), "Mouse motion without movement input adds no speed")

    # Boost decay and braking.
    var boost_decay: Vector3 = player._advance_horizontal_movement(Vector3.FORWARD * 31.25, Vector3.FORWARD, 100.0, false, 0.1)

    check(absf(boost_decay.length() - (31.25 - 15.625 / 0.3 * 0.1)) < 0.01, "Stopping mouse movement counts boost down at a fixed rate")

    var split_decay := Vector3.FORWARD * 31.25

    for i in range(6):
        split_decay = player._advance_horizontal_movement(split_decay, Vector3.FORWARD, 0.0, false, 1.0 / 60.0)

    check(split_decay.is_equal_approx(boost_decay), "Fixed-rate boost decay is independent of physics step size")

    var fast_stop: Vector3 = player._advance_horizontal_movement(Vector3.FORWARD * 31.25, Vector3.ZERO, 0.0, false, 0.3)

    check(absf(fast_stop.length() - 15.625) < 0.01, "Higher starting speed takes longer to stop with the same countdown rate")

    fast_stop = player._advance_horizontal_movement(fast_stop, Vector3.ZERO, 0.0, false, 0.3)

    check(fast_stop.is_zero_approx(), "Double baseline speed fully stops after 0.6 seconds")

    # Turn reversal behavior.
    player.last_mouse_turn_sign = 0.0

    check(not player._track_mouse_turn_direction(0.02) and not player._track_mouse_turn_direction(0.03), "Continuous same-direction turning keeps earned momentum")

    check(player._track_mouse_turn_direction(-0.02), "Switching mouse turn direction detects a reversal")

    var restarted: Vector3 = player._advance_turn_reversal(Vector3.FORWARD * 29.296875, Vector3.FORWARD, 360.0, true, true, 1.0 / 60.0)

    check(restarted.length() > 27.34375 and restarted.length() < 29.296875, "Turn reversal drains boost gradually instead of snapping to baseline")

    check(player.turn_reversal_braking, "Reversal braking persists while excess boost remains")

    for i in range(30):
        if not player.turn_reversal_braking:
            break
        restarted = player._advance_turn_reversal(restarted, Vector3.FORWARD, 360.0, true, false, 1.0 / 60.0)

    check(is_equal_approx(restarted.length(), 15.625) and not player.turn_reversal_braking, "Reversal counts down to walking speed before allowing new boost")

    restarted = player._advance_turn_reversal(restarted, Vector3.FORWARD, 360.0, true, false, 1.0 / 60.0)

    check(restarted.length() > 15.625, "Continued turning rebuilds boost after reversal braking completes")

    # Airborne momentum preservation.
    for heading in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3(1, 0, -1).normalized()]:
        Input.action_release("jump")
        player.global_position = Vector3(0, 0.01, 0)
        player.velocity = Vector3.ZERO
        player._reset_camera_follow()

        await frames(3)

        var launch: Vector3 = heading * 25.390625
        player.velocity = launch

        Input.action_press("jump")
        await frames(1)
        Input.action_release("jump")

        check(Vector3(player.velocity.x, 0, player.velocity.z).is_equal_approx(launch), "Jump preserves takeoff speed and direction " + str(heading))

        await frames(3)

        check(Vector3(player.velocity.x, 0, player.velocity.z).is_equal_approx(launch), "Released input preserves horizontal momentum while airborne")

    check(is_equal_approx(player.jump_velocity, 18.0), "Jump strength provides a useful higher arc")

    # Direction tracking.
    player.last_move_input = Vector2.ZERO

    check(not player._track_move_direction(Vector2(0, -1)) and not player._track_move_direction(Vector2(0, -1)), "Holding the same movement key keeps direction state")

    check(player._track_move_direction(Vector2.RIGHT), "Switching movement keys triggers the same boost-braking state")

    # Consistent braking across movement states.
    var sample := Vector3.FORWARD * 31.25
    var expected: float = 31.25 - player._braking_rate() * 0.1
    var drains: Array[Vector3] = []

    drains.append(player._advance_horizontal_movement(sample, Vector3.ZERO, 0.0, false, 0.1))
    drains.append(player._advance_horizontal_movement(sample, Vector3.FORWARD, 0.0, false, 0.1))
    drains.append(player._advance_horizontal_movement(sample, Vector3.BACK, 2000.0, true, 0.1))
    drains.append(player._advance_air_movement(sample, Vector3.BACK, 0.0, false, 0.1))
    drains.append(player._apply_turn_momentum(sample, Vector3.BACK, 2000.0, 0.1))

    player.turn_reversal_braking = false

    drains.append(player._advance_turn_reversal(sample, Vector3.RIGHT, 2000.0, true, true, 0.1, false))

    var equal_drains := true

    for value in drains:
        equal_drains = equal_drains and absf(value.length() - expected) < 0.001

    check(equal_drains, "Release, mouse stop, direction reversal, opposing input and air braking all use identical drain rate")

    # Ground responsiveness.
    var responsive := Vector3.FORWARD * 15.625

    for i in range(4):
        responsive = player._advance_horizontal_movement(responsive, Vector3.BACK, 0.0, false, 1.0 / 60.0)

    check(responsive.z > 15.234375, "Ground WASD reversal responds within roughly sixty milliseconds instead of waiting to stop")

    player.turn_reversal_braking = false

    var steering_boost: Vector3 = player._advance_turn_reversal(Vector3.FORWARD * 29.296875, Vector3.BACK, 0.0, false, true, 1.0 / 60.0)

    for i in range(3):
        steering_boost = player._advance_turn_reversal(steering_boost, Vector3.BACK, 0.0, false, false, 1.0 / 60.0)

    check(steering_boost.z > 0.0 and steering_boost.length() > 15.625, "Ground steering responds while boost is still counting down")

    # Standing friction.
    var high_speed: Vector3 = Vector3.FORWARD * player.turn_momentum_max_speed
    var friction_speed: Vector3 = player._apply_standing_friction(high_speed, true, 0.1)

    check(friction_speed.length() < high_speed.length() and friction_speed.length() > player.move_speed, "Standing ground friction continuously removes excess momentum")

    for i in range(600):
        friction_speed = player._apply_standing_friction(friction_speed, true, 1.0 / 60.0)

    check(is_equal_approx(friction_speed.length(), player.move_speed), "Standing friction settles moving player at walking speed")

    var idle_speed: Vector3 = high_speed

    for i in range(60):
        idle_speed = player._apply_standing_friction(idle_speed, false, 1.0 / 60.0)

    check(idle_speed.is_zero_approx(), "Standing without movement input settles at rest")

    var turning: Vector3 = player._advance_horizontal_movement(Vector3.FORWARD * player.move_speed, Vector3.FORWARD, 1440.0, true, 1.0 / 60.0)

    check(turning.length() > player.move_speed, "Active turn boosting still overcomes ground friction")

    print("Basic movement failures: ", failures)
    quit(0 if failures == 0 else 1)
