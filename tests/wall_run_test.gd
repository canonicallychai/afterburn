extends SceneTree

class ControlledPlayer:
    extends "res://scripts/player/first_person_player.gd"

    func _has_movement_control() -> bool:
        return true # Headless display cannot capture a mouse.

var player: CharacterBody3D
var failures: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, description: String) -> void:
    if condition:
        print("PASS: ", description)
    else:
        push_error("FAIL: " + description)
        failures += 1

func frames(count: int) -> void:
    for index in range(count):
        await physics_frame
        await process_frame

func reset_player() -> void:
    Input.action_release("jump")
    Input.action_release("dash")
    Input.action_release("slide")
    Input.action_press("move_forward")
    player._end_wall_run(false)
    player.wall_run_blocked_surface = null
    player.wall_run_used = false
    player.wall_run_transfer_surface = null
    player.wall_run_transfer_normal = Vector3.ZERO
    player.wall_jump_push_remaining = 0.0
    player.dash_remaining = 0.0
    player.is_ground_pounding = false
    player.is_sliding = false
    player.global_position = Vector3(-10, 15, 0)
    player.velocity = Vector3(0, 0, -15)
    await frames(2)

func start_ground_jump() -> void:
    await reset_player()
    player.global_position = Vector3(1.1, 0.01, 0)
    player.velocity = Vector3.ZERO
    await frames(4)
    Input.action_press("jump")
    await frames(2)
    # Entry now cancels jump rise; use altitude to isolate timeout and cancel tests.
    player.global_position.y = 15.0

func run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    var wall := StaticBody3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1, 60, 250)
    var collider := CollisionShape3D.new()
    collider.shape = shape
    wall.add_child(collider)
    wall.position = Vector3(2, 15, 0)
    world.add_child(wall)
    var other_wall := StaticBody3D.new()
    var other_collider := CollisionShape3D.new()
    other_collider.shape = shape
    other_wall.add_child(other_collider)
    other_wall.position = Vector3(-2, 15, 0)
    world.add_child(other_wall)
    var floor_body := StaticBody3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = Vector3(300, 1, 300)
    var floor_collision := CollisionShape3D.new()
    floor_collision.shape = floor_shape
    floor_body.add_child(floor_collision)
    floor_body.position.y = -0.5
    world.add_child(floor_body)
    player = load("res://scenes/player/first_person_player.tscn").instantiate()
    player.set_script(ControlledPlayer)
    world.add_child(player)
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    await reset_player()
    Input.action_release("move_forward")
    player.global_position.x = 1.1
    await frames(3)
    check(player.is_wall_running, "Airborne momentum activates wall run without any input")
    check(player.velocity.z <= -15.0, "Wall run moves along the wall")
    check(player.velocity.y >= -3.01, "Wall run limits falling")
    check(absf(player.camera.rotation.z) > 0.01, "Wall run leans camera")
    Input.action_release("jump")
    await frames(2)
    check(player.is_wall_running, "Space release no longer ends automatic wall runs")
    check(not player.is_on_wall(), "Wall-run jump regression uses probe contact without body collision")
    Input.action_press("jump")
    await frames(1)
    check(not player.is_wall_running and player.wall_jumps_used == 1, "Space interrupts probe-detected wall run into wall jump")
    check(player.velocity.x < 0.0 and player.velocity.y > 0.0, "Wall-run jump launches upward and away from wall")

    await start_ground_jump()
    await frames(5)
    Input.action_press("dash")
    await frames(1)
    check(not player.is_wall_running and player.dash_remaining > 0.0, "Dash interrupts wall run")
    Input.action_release("dash")
    await frames(20)
    check(not player.is_wall_running and player.wall_run_used, "Dash cannot reset one-run limit")

    await start_ground_jump()
    await frames(5)
    Input.action_press("slide")
    await frames(1)
    check(not player.is_wall_running and player.is_ground_pounding, "Ground pound interrupts wall run")

    await start_ground_jump()
    await frames(110)
    check(not player.is_wall_running and player.wall_run_used, "Run expires after duration")
    await frames(20)
    check(not player.is_wall_running, "Expired run cannot restart before landing")

    await reset_player()
    player.velocity = Vector3(0, 0, -50)
    player.global_position.x = 1.1
    await frames(3)
    check(player.is_wall_running and -player.velocity.z > 30.0, "Wall run preserves fast entry")

    await reset_player()
    Input.action_release("move_forward")
    Input.action_press("move_right")
    player.velocity = Vector3(15, 0, 0)
    player.global_position.x = 1.1
    await frames(3)
    check(not player.is_wall_running, "Head-on approach cannot wall run")
    Input.action_press("jump")
    await frames(1)
    check(player.wall_jumps_used == 1 and player.velocity.x < 0.0 and player.velocity.y > 0.0, "Fresh Space press still wall jumps immediately")
    await frames(14)
    check(player.wall_jumps_used == 1, "Holding Space does not repeat wall jumps")
    Input.action_release("move_right")

    await reset_player()
    Input.action_press("slide")
    await frames(1)
    player.is_ground_pounding = false
    player.is_sliding = true
    player.slide_direction = Vector3.FORWARD
    player.global_position.x = 1.1
    await frames(10)
    check(player.is_sliding and not player.is_wall_running and not player.wall_run_used, "Airborne slide blocks wall-run activation")
    Input.action_release("slide")
    await frames(2)
    check(player.is_wall_running, "Ending slide allows automatic wall run")

    await start_ground_jump()
    await frames(5)
    player.global_position.x = -10.0
    await frames(2)
    check(not player.is_wall_running, "Losing wall ends run")
    player.global_position.x = -1.1
    player.velocity = Vector3(0, 0, -15)
    await frames(5)
    check(not player.is_wall_running and player.wall_run_used, "Changing walls cannot bypass one-run limit")

    await start_ground_jump()
    await frames(5)
    player.global_position.y = 0.01
    player.velocity.y = -3.0
    await frames(4)
    check(player.is_on_floor() and not player.is_wall_running, "Landing ends wall run")
    check(not player.wall_run_used, "Landing resets wall-run allowance")
    Input.action_release("jump")
    await frames(2)
    Input.action_press("jump")
    await frames(5)
    check(player.is_wall_running, "Wall running available again after landing")

    await reset_player()
    Input.action_release("move_forward")
    player.global_position.x = 1.1
    player.velocity = Vector3(0, 0, 15)
    await frames(3)
    check(not player.is_wall_running, "Backward momentum cannot start wall running")

    await reset_player()
    Input.action_release("move_forward")
    Input.action_press("move_right")
    player.global_position.x = 1.1
    await frames(3)
    check(not player.is_wall_running, "Sideways input cannot start wall running")
    Input.action_release("move_right")

    await start_ground_jump()
    await frames(5)
    player.rotation.y = PI
    await frames(2)
    check(not player.is_wall_running, "Facing backward ends a forward wall run")
    player.rotation.y = 0.0

    await start_ground_jump()
    await frames(5)
    var initial_wall: Object = player.wall_run_surface
    Input.action_release("jump")
    await frames(1)
    Input.action_press("jump")
    await frames(1)
    check(not player.is_wall_running and is_instance_valid(player.wall_run_transfer_surface), "Jumping off a wall run arms an opposite-wall transfer")
    check(player.velocity.z < -10.0 and player.velocity.x < 0.0, "Transfer jump preserves forward momentum and pushes away")
    Input.action_release("jump")
    await frames(18)
    check(player.is_wall_running and player.wall_run_surface != initial_wall, "Wall jump to opposite wall starts a new run without landing")
    check(not is_instance_valid(player.wall_run_transfer_surface), "Successful transfer consumes its exception")

    await start_ground_jump()
    await frames(5)
    Input.action_release("jump")
    await frames(1)
    Input.action_press("jump")
    await frames(1)
    Input.action_release("jump")
    player.global_position.x = -10.0
    await frames(14)
    player.global_position.x = 1.1
    player.velocity = Vector3(0, 0, -15)
    await frames(4)
    check(not player.is_wall_running, "Transfer eligibility cannot restart the source wall")

    await reset_player()
    player.global_position.x = 1.1
    player.velocity = Vector3(0, 22.5, -15)
    await frames(1)
    check(player.is_wall_running and player.velocity.y <= 0.0 and player.velocity.y > -1.0, "Wall-run entry cancels upward jump momentum")

    await reset_player()
    player.global_position.x = 1.1
    player.velocity = Vector3(0, -30, -15)
    await frames(1)
    check(player.is_wall_running and player.velocity.y <= 0.0 and player.velocity.y > -1.0, "Wall-run entry cancels downward momentum")

    var boost := Vector3(0, 0, -50)
    for index in range(120):
        boost = player._steer_in_air(boost, Vector3.FORWARD, 1.0 / 60.0)
    check(is_equal_approx(boost.length(), 50.0), "Holding forward preserves dash-jump speed")
    boost = player._steer_in_air(boost, Vector3.ZERO, 1.0 / 60.0)
    check(is_equal_approx(boost.length(), 50.0), "Releasing movement preserves the same boost speed")
    for index in range(60):
        boost = player._steer_in_air(boost, Vector3.RIGHT, 1.0 / 60.0)
    check(absf(boost.length() - 50.0) < 0.001 and boost.x > 40.0, "Sideways air steering redirects boosted speed without braking")
    var braked: Vector3 = player._steer_in_air(boost, -boost.normalized(), 1.0 / 60.0)
    check(braked.length() < boost.length() and braked.length() > boost.length() - 2.0 and braked.dot(boost) > 0.0, "Opposing input slows gradually without instantly stopping or reversing")
    for index in range(150):
        boost = player._steer_in_air(boost, Vector3.LEFT, 1.0 / 60.0)
    check(boost.x < -10.0 and boost.length() <= player.move_speed + 0.001, "Sustained opposite input brakes then accelerates into reverse")
    boost = Vector3.FORWARD * player.move_speed
    for index in range(600):
        var wish := Vector3.FORWARD.rotated(Vector3.UP, index * 0.03)
        boost = player._steer_in_air(boost, wish, 1.0 / 60.0)
    check(boost.length() <= player.move_speed + 0.001, "Air steering cannot build strafe speed")

    player.set_physics_process(false)
    var course: Node3D = load("res://scenes/testing/movement_test.tscn").instantiate()
    var course_player: CharacterBody3D = course.get_node("Player")
    course_player.set_script(ControlledPlayer)
    root.add_child(course)
    player = course_player
    Input.action_release("jump")
    Input.action_press("move_forward")
    player.global_position = Vector3(-82.9, 6, 35)
    player.velocity = Vector3(0, 0, -15)
    await frames(4)
    check(player.is_wall_running, "Actual transfer course starts a forward wall run")
    var course_wall: Object = player.wall_run_surface
    Input.action_press("jump")
    await frames(1)
    Input.action_release("jump")
    await frames(22)
    check(player.is_wall_running and player.wall_run_surface != course_wall, "Actual 4 m corridor supports an opposite-wall transfer")

    Input.action_release("jump")
    Input.action_release("move_forward")
    print("Wall run integration failures: ", failures)
    quit(0 if failures == 0 else 1)
