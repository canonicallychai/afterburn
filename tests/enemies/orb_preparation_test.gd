extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func spawn_enemy(at: Vector3) -> Node3D:
    var enemy = load("res://scenes/enemies/campaign_orb_enemy.tscn").instantiate()
    root.add_child(enemy)
    enemy.position = at
    enemy.set_physics_process(false)
    return enemy

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_physics_process(false)
    var weapon = player.get_node("Camera3D/WeaponHolder")
    weapon.set_physics_process(false)
    var caster = spawn_enemy(Vector3(0, 0, -6))
    var neighbor = spawn_enemy(Vector3(1, 0, -6))
    caster.current_target = player
    await physics_frame
    await physics_frame
    caster._update_shooting(0.1)
    var orb = caster.prepared_orb
    check(is_instance_valid(orb) and orb.held, "Enemy visibly holds an orb during preparation")
    check(orb.global_position.y > caster.global_position.y + 2.1, "Prepared orb is above the head")
    var original: Vector3 = orb.global_position
    orb._physics_process(0.3)
    check(orb.global_position.is_equal_approx(original), "Held orb does not travel")
    check(not caster.has_method("receive_attack"), "Melee uses ordinary damage rather than the gunshot interrupt")
    caster.apply_damage(25.0, caster.position, Vector3.UP)
    check(caster.health == 75.0 and not caster.is_dead, "Melee damage during preparation is not an instant kill")
    check(caster.prepared_orb == orb and not orb._finished, "Nonlethal melee does not detonate the held orb")
    orb.get_node("Weakpoint").apply_damage(10.0, orb.global_position, Vector3.UP)
    check(caster.health == 65.0 and not orb._finished, "Non-gun damage to the orb also avoids instant detonation")
    await physics_frame
    await physics_frame
    var origin: Vector3 = player.get_node("Camera3D").global_position
    weapon.pending_shots.append({"origin": origin, "direction": (orb.global_position - origin).normalized(), "muzzle": origin})
    weapon._physics_process(0.0)
    check(caster.is_dead, "Shooting the held orb through the revolver kills its caster instantly")
    check(orb._finished and orb.unstable, "Held orb detonates immediately")
    check(neighbor.health == neighbor.max_health - caster.shot_damage, "Neighbors receive normal orb damage rather than an instant kill")
    check(caster.shots_fired == 0, "Interrupted preparation launches no projectile")

    var body_target = spawn_enemy(Vector3(4, 0, -6))
    body_target.current_target = player
    await physics_frame
    await physics_frame
    body_target._update_shooting(0.1)
    check(is_instance_valid(body_target.prepared_orb), "Second caster starts preparation")
    weapon.pending_shots.append({"origin": origin, "direction": (body_target.target_point(body_target) - origin).normalized(), "muzzle": origin})
    weapon._physics_process(0.0)
    check(body_target.is_dead, "Shooting the caster's body also interrupts with an instant kill")

    var launcher = spawn_enemy(Vector3(-4, 0, -6))
    launcher.current_target = player
    await physics_frame
    await physics_frame
    launcher._update_shooting(0.1)
    var held = launcher.prepared_orb
    launcher._update_shooting(launcher.shot_interval)
    check(launcher.prepared_orb == null and launcher.active_orb == held and not held.held, "Completed preparation launches the same orb")
    check(held.get_node("Weakpoint").collision_layer == 0, "Weakpoint stops blocking shots after launch")
    launcher.active_orb.cancel()
    launcher._prepare_orb()
    var cancelled = launcher.prepared_orb
    launcher.die()
    check(launcher.prepared_orb == null and cancelled._finished, "Death cleans up a prepared orb")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
