extends SceneTree

var failures := 0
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
    player.set_process(false)
    player.set_physics_process(false)
    var gun = player.get_node("Camera3D/WeaponHolder")
    gun.add_ammo_charge(200.0) # Provision ammo for this weapon scenario.
    gun.set_process(false)
    gun.set_physics_process(false)
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    dummy.position = Vector3(1.0, 1.6, -12)
    root.add_child(dummy)
    dummy.set_process(false)
    await physics_frame
    await process_frame
    var ring_entry: Dictionary = gun.get_aim_targets()[0]
    var center: Vector2 = player.camera.unproject_position(dummy.get_aim_point())
    var body_edge: Vector2 = player.camera.unproject_position(dummy.get_aim_point() + player.camera.global_basis.y * dummy.get_aim_visual_radius())
    check(is_equal_approx(ring_entry["radius"], center.distance_to(body_edge)), "Aim-assist circle fits opponent without extra margin")
    check(not gun.is_aiming(), "No rings while gun is idle")
    gun.start_sequence()
    var overlay = gun.get_node("TargetOverlay").get_child(0)
    overlay.set_process(false)
    overlay._process(0.0)
    var entry: Dictionary = overlay.targets[0]
    check(overlay.lock_radius(entry)*25.0/16.0<=entry["radius"]+0.001,"Spinning ticks and pixel corners fit inside assist radius")
    check(is_equal_approx(overlay.lock_radius(entry), minf(entry["target_radius"],entry["radius"]*16.0/25.0)), "Lock reticle is capped within aim-assist bounds")
    check(is_zero_approx(overlay.lock_rotation(entry)), "Spin starts at zero rotation")
    check(overlay.lock_center(entry).is_equal_approx(entry["screen"]), "Lock and assist remain concentric throughout animation")
    check(is_equal_approx(overlay.lock_speed_rps(entry), 4.0), "Spin starts at four rotations per second")
    overlay._process(0.2)
    var first_angle: float = overlay.lock_rotation(entry)
    check(first_angle > 0.0, "Opening impulse rotates immediately")
    overlay._process(0.2)
    var second_angle: float = overlay.lock_rotation(entry)
    check(second_angle - first_angle < first_angle, "Rotation slows continuously rather than keeping constant speed")
    check(is_equal_approx(overlay.lock_speed_rps(entry), 1.0), "Spin speed eases to one rotation per second halfway through")
    check(is_equal_approx(overlay.lock_radius(entry), minf(entry["target_radius"],entry["radius"]*16.0/25.0)), "Reticle size remains fixed during spin")
    overlay._process(0.2)
    check(overlay.lock_speed_rps(entry) > 0.0 and overlay.lock_speed_rps(entry) < 1.0, "Long slow tail continues near animation end")
    overlay._process(0.2)
    var final_angle: float = overlay.lock_rotation(entry)
    check(is_zero_approx(overlay.lock_speed_rps(entry)), "Spin reaches zero speed after 0.8 seconds")
    check(is_equal_approx(final_angle, TAU * 4.0 * 0.8 / 3.0), "Total rotation comes from integrated starting speed and duration")
    overlay._process(0.01)
    check(is_equal_approx(overlay.lock_rotation(entry), final_angle), "Reticle rests at its natural final angle without snapping")
    gun._process(0.999)
    check(gun.is_aiming() and gun.get_aim_targets().size() == 1, "Target rings available throughout first second")
    check(is_equal_approx(entry["target_radius"], center.distance_to(player.camera.unproject_position(dummy.get_aim_point() + player.camera.global_basis.x * 0.75)) * 2.5), "Lock reticle is 2.5 times hitbox width")
    dummy.position.x = 1.5
    var nearby = gun.get_aim_targets()
    var crosshair: Vector2 = player.camera.get_viewport().get_visible_rect().size * 0.5
    check(nearby.size() == 1 and crosshair.distance_to(nearby[0]["screen"]) > nearby[0]["radius"], "Invisible detection ring reveals main ring before crosshair enters it")
    dummy.position.x = 3.0
    check(gun.get_aim_targets().is_empty(), "Main ring disappears outside invisible detection ring")
    dummy.position.x = 1.0
    check(overlay.lock_color().is_equal_approx(Color.WHITE.lerp(Color("c42b47"), smoothstep(gun.DRAW_SECONDS + gun.HOLD_SECONDS - overlay.RED_FADE_SECONDS, gun.DRAW_SECONDS + gun.HOLD_SECONDS, gun.sequence_elapsed))), "Lock ring fades to C42B47 as aiming ends")
    gun._process(0.0011)
    overlay._process(0.0)
    check(overlay.lock_times.is_empty(), "Lock ring clears when aiming ends")
    check(not gun.is_aiming(), "Rings end at firing instant")
    var expected: Vector3 = (dummy.get_aim_point() - gun.pending_shots[0]["origin"]).normalized()
    check(gun.pending_shots[0]["direction"].is_equal_approx(expected), "Aim inside ring redirects shot toward off-center target")
    player.camera.rotation.y = 0.6
    gun._physics_process(0.016)
    check(is_equal_approx(dummy.health, 100.0), "Assisted shot uses firing-frame snapshot despite later camera motion")
    gun._process(gun.total_seconds - gun.sequence_elapsed)
    gun._process(gun.get_node("../BladeHolder/Blade").return_clip.length)
    gun.start_sequence()
    check(overlay.seen_targets.is_empty(), "Starting a new gun sequence resets target memory")
    gun._process(1.0)
    check(gun.pending_shots[0]["direction"].is_equal_approx(player.camera.project_ray_normal(player.camera.get_viewport().get_visible_rect().size * 0.5)), "Aim outside ring retains crosshair direction")
    gun.pending_shots.clear()
    dummy.health = 0.0
    check(gun.get_aim_targets().is_empty(), "Destroyed enemies are excluded")
    dummy.health = 150.0
    dummy.position.z = 12
    check(gun.get_aim_targets().is_empty(), "Enemies behind camera are excluded")
    print("Aim assist failures: ", failures)
    quit(0 if failures == 0 else 1)

