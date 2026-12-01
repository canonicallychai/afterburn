extends SceneTree

class Target:
    extends CharacterBody3D
    var collision: CollisionShape3D

var failures := 0

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func strafe_position(time: float) -> float:
    var phase := fposmod(time, 0.32)
    return -1.2 + phase * 15.0 if phase < 0.16 else 1.2 - (phase - 0.16) * 15.0

func run() -> void:
    var caster = load("res://scenes/enemies/campaign_orb_enemy.tscn").instantiate()
    var linear_caster = load("res://scenes/enemies/campaign_orb_enemy.tscn").instantiate()
    root.add_child(caster)
    root.add_child(linear_caster)
    caster.set_physics_process(false)
    linear_caster.set_physics_process(false)
    var player := Target.new()
    root.add_child(player)
    var origin := Vector3(0, 3, 0)
    var adaptive_error := 0.0
    var linear_error := 0.0
    for tick in range(100):
        var time := float(tick) * 0.02
        player.position = Vector3(strafe_position(time), 0, -12)
        player.velocity = Vector3(15.0 if fposmod(time, 0.32) < 0.16 else -15.0, 0, 0)
        caster._record_target_motion(player, 0.02)
        if tick < 35:
            continue
        var adaptive: Vector3 = caster.predict_orb_target(origin, player, 0.22)
        var linear: Vector3 = linear_caster.predict_orb_target(origin, player, 0.22)
        var adaptive_arrival: float = time + 0.22 + origin.distance_to(adaptive) / caster.orb_speed
        var linear_arrival: float = time + 0.22 + origin.distance_to(linear) / caster.orb_speed
        adaptive_error += absf(adaptive.x - strafe_position(adaptive_arrival))
        linear_error += absf(linear.x - strafe_position(linear_arrival))
    print("Back-and-forth prediction error: ", adaptive_error, " versus linear ", linear_error)
    check(adaptive_error < linear_error * 0.5, "Recent movement cuts prediction error against repeated direction reversals")
    var predicted: Vector3 = caster.predict_orb_target(origin, player, 0.22)
    check(absf(predicted.x) <= 1.6, "Caster does not wildly overlead short zigzag strafes")
    player.velocity = Vector3.ZERO
    check(caster.predict_orb_target(origin, player).is_equal_approx(caster.target_point(player)), "Stopping still produces direct accurate aim")
    for tick in range(45):
        player.velocity = Vector3.RIGHT * 15.0
        player.position.x += 0.3
        caster._record_target_motion(player, 0.02)
    check(caster.predict_orb_target(origin, player, 0.22).is_equal_approx(linear_caster.predict_orb_target(origin, player, 0.22)), "Old zigzag history expires when the player commits to straight movement")
    var other := Target.new()
    root.add_child(other)
    other.position = Vector3(3, 0, -8)
    other.velocity = Vector3.LEFT * 8.0
    caster._record_target_motion(other, 0.02)
    check(caster._motion_history.size() == 1, "Switching targets clears previous movement history")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
