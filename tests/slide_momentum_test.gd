extends SceneTree

class ControlledPlayer:
    extends "res://scripts/player/first_person_player.gd"
    func _has_movement_control() -> bool:
        return true

var player: CharacterBody3D
var failures: int = 0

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

func reset_player() -> void:
    for action in ["slide", "jump", "move_forward", "move_left", "move_right", "dash"]:
        Input.action_release(action)
    player._end_slide()
    player.is_crouching = false
    player.is_ground_pounding = false
    player.slide_requires_release = false
    player.dash_remaining = 0.0
    player.ground_dash_jump_remaining = 0.0
    player.rotation = Vector3.ZERO
    player.velocity = Vector3.ZERO
    player.global_position = Vector3(0, 0.01, 0)
    player._reset_camera_follow()
    await frames(3)

func walking_slide() -> void:
    await reset_player()
    Input.action_press("move_forward")
    await frames(2)
    Input.action_press("slide")
    await frames(2)
    Input.action_release("move_forward")

func run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    var floor_body := StaticBody3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(2000, 1, 2000)
    var collider := CollisionShape3D.new()
    collider.shape = shape
    floor_body.add_child(collider)
    floor_body.position.y = -0.5
    world.add_child(floor_body)
    player = load("res://scenes/player/first_person_player.tscn").instantiate()
    player.set_script(ControlledPlayer)
    world.add_child(player)

    await reset_player()
    Input.action_press("slide")
    await frames(2)
    check(player.is_crouching and not player.is_sliding and player.velocity.length() < 0.01, "Ctrl at rest crouches without launching")
    check(is_equal_approx(player.collision.shape.height, player.slide_height), "Crouch uses the low collider")
    Input.action_press("move_forward")
    await frames(5)
    check(player.is_crouching and not player.is_sliding and player.velocity.length() < 0.01, "Movement input cannot move or launch a slide while stationary crouching")

    player._begin_slide(Vector3.FORWARD * 6.0, false)
    var slow_entry: float = player.current_slide_speed
    player._begin_slide(Vector3.FORWARD * 50.0, false)
    check(is_equal_approx(slow_entry, player.slide_speed) and is_equal_approx(player.current_slide_speed, slow_entry), "Normal slide starts at fixed speed regardless of entry momentum")
    player._begin_slide(Vector3.FORWARD * 90.0, true)
    check(is_equal_approx(player.current_slide_speed, player.slide_speed * player.dash_slide_speed_multiplier), "Dash slide uses fixed boosted entry speed")

    await walking_slide()
    check(player.is_sliding and player.current_slide_speed > player.move_speed, "Walking into Ctrl starts a momentum slide")
    var initial_speed: float = player.current_slide_speed
    await frames(60)
    check(player.current_slide_speed < initial_speed and player.current_slide_speed > 0.0, "Ground friction gradually reduces speed")
    var friction_before_hop: float = player.slide_friction_elapsed
    var speed_before_hop: float = player.current_slide_speed
    Input.action_press("jump")
    await frames(2)
    Input.action_release("jump")
    check(player.is_sliding and not player.is_on_floor(), "Jump while holding Ctrl keeps slide state airborne")
    check(absf(player.current_slide_speed - speed_before_hop) < 0.1, "Slide hop preserves horizontal speed at takeoff")
    await frames(15)
    check(absf(player.slide_friction_elapsed - friction_before_hop) < 0.04, "Airborne hop pauses rather than resets ground friction")
    check(absf(player.current_slide_speed - speed_before_hop) < 0.1, "Unsteered airborne slide retains momentum")
    await frames(90)
    check(player.is_on_floor() and player.is_sliding and player.slide_friction_elapsed >= friction_before_hop, "Landing continues the same friction clock")

    await walking_slide()
    var straight_speed: float = player.current_slide_speed
    await frames(12)
    var straight_loss: float = straight_speed - player.current_slide_speed
    await walking_slide()
    var turning_speed: float = player.current_slide_speed
    Input.action_press("move_forward")
    player.rotation.y = PI * 0.5
    await frames(12)
    check(turning_speed - player.current_slide_speed > straight_loss + 0.5, "Sharp camera-follow turns shed additional speed")

    await walking_slide()
    await frames(485)
    check(not player.is_sliding and player.is_crouching and player.velocity.length() < 0.01, "Eight seconds of grounded sliding ends in stationary crouch")
    check(not player.is_dash_sliding and not player.ramp_slide_boost_active, "Exhausted slide clears boosts")
    Input.action_press("move_forward")
    await frames(5)
    check(player.is_crouching and not player.is_sliding and player.velocity.length() < 0.01, "Exhausted crouch stays stationary despite movement input")
    Input.action_release("slide")
    await frames(2)
    check(not player.is_crouching and player.velocity.length() > 0.0, "Releasing Ctrl stands and restores walking when clear")
    print("Slide momentum failures: ", failures)
    quit(0 if failures == 0 else 1)
