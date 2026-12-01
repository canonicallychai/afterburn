extends SceneTree

class Target:
    extends CharacterBody3D
    var collision: CollisionShape3D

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
    var caster = load("res://scenes/enemies/campaign_orb_enemy.tscn").instantiate()
    root.add_child(caster)
    caster.set_physics_process(false)
    var player := Target.new()
    player.collision = CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.45
    capsule.height = 2.0
    player.collision.shape = capsule
    player.collision.position.y = 1.0
    player.add_child(player.collision)
    root.add_child(player)
    player.position = Vector3(0, 0, -12)
    var origin := Vector3(0, 2.65, 0)
    check(caster.predict_orb_target(origin, player).is_equal_approx(caster.target_point(player)), "Stationary player is aimed at directly")
    for velocity in [Vector3(15.625, 0, 0), Vector3(0, 0, -15.625), Vector3(0, 0, 15.625), Vector3(10, 8, 0)]:
        player.velocity = velocity
        var predicted: Vector3 = caster.predict_orb_target(origin, player)
        var travel_time: float = origin.distance_to(predicted) / caster.orb_speed
        var expected: Vector3 = caster.target_point(player) + velocity * travel_time
        check(predicted.distance_to(expected) < 0.001, "Prediction intercepts constant movement: %s" % velocity)
    player.velocity = Vector3.RIGHT * 45.0
    var unreachable: Vector3 = caster.predict_orb_target(origin, player)
    check(unreachable.is_finite() and unreachable.distance_to(caster.target_point(player)) <= 45.001, "Faster-than-orb targets use a bounded fallback")
    player.velocity = Vector3.BACK * caster.orb_speed
    check(caster.predict_orb_target(origin, player).is_finite(), "Equal projectile and player speeds stay numerically stable")
    player.velocity = Vector3.RIGHT * 15.625
    caster.fire_at(player)
    var orb = caster.active_orb
    var shot_direction: Vector3 = orb.direction
    check(shot_direction.x > 0.1, "Launched orb leads a strafing player")
    player.velocity = Vector3.LEFT * 15.625
    check(orb.direction == shot_direction, "Changing direction after release can dodge the fixed trajectory")
    orb.cancel()
    # Lock before release, then reverse direction inside the dodge window.
    player.velocity = Vector3.RIGHT * 15.625
    caster.current_target = player
    caster._prepare_orb()
    await physics_frame
    await process_frame
    caster.shot_elapsed = caster.shot_interval - caster.aim_lock_before_release - 0.02
    caster._update_shooting(0.01)
    check(not caster.aim_locked, "Aim tracks before the commitment window")
    caster._update_shooting(0.02)
    check(caster.aim_locked and caster.prepared_orb.charge_locked, "Aim locks with a visible charge cue before release")
    var locked: Vector3 = caster._locked_direction
    check(locked.x > 0.1, "Locked aim anticipates the original strafe")
    var predicted: Vector3 = caster.predict_orb_target(caster.prepared_orb.global_position, player, caster.shot_interval - caster.shot_elapsed)
    var delay: float = caster.shot_interval - caster.shot_elapsed
    var flight: float = predicted.distance_to(caster.prepared_orb.global_position) / caster.orb_speed
    var future: Vector3 = caster.target_point(player) + player.velocity * (delay + flight)
    check(predicted.distance_to(future) < 0.001, "Prediction includes both remaining windup and flight")
    player.velocity = Vector3.LEFT * 15.625
    caster._update_shooting(caster.aim_lock_before_release + 0.01)
    check(caster.active_orb.direction.is_equal_approx(locked), "Late direction changes do not get tracked at release")
    caster.active_orb.cancel()
    caster._prepare_orb()
    check(not caster.aim_locked, "Next orb gets a fresh aim lock")
    caster._lock_aim(player, 0.1)
    caster._cancel_preparation()
    check(not caster.aim_locked, "Cancelled preparation clears the aim lock")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
