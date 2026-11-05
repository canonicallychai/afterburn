extends SceneTree

var failures: int = 0
var last_hit: Dictionary = {}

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
    var weapon = player.get_node("Camera3D/WeaponHolder")
    weapon.set_process(false)
    weapon.set_physics_process(false)
    weapon.shot_resolved.connect(func(hit: Dictionary): last_hit = hit)
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    dummy.position = Vector3(0, 1.25, -12)
    root.add_child(dummy)
    await physics_frame
    await process_frame
    check(not weapon.muzzle_flash.emitting, "Muzzle particles are off before firing")
    weapon.start_sequence()
    weapon._process(0.5)
    weapon._process(0.5)
    var queued_muzzle: Vector3 = weapon.pending_shots[0]["muzzle"]
    check(weapon.muzzle_flash.emitting and weapon.muzzle_flash.one_shot, "Firing starts a one-shot muzzle particle flash")
    check(is_equal_approx(weapon.muzzle_flash.lifetime, 0.065), "Muzzle flash stays brief")
    check(weapon.muzzle_flash.local_coords and is_zero_approx(weapon.muzzle_flash.initial_velocity_max), "Flash remains anchored to the gun muzzle without drifting")
    check(weapon.muzzle_flash.mesh.size.x >= 0.3 and weapon.muzzle_flash.mesh.material.albedo_texture.resource_path.ends_with("muzzle_star.svg"), "Muzzle flash uses a larger cartoon starburst")
    weapon._physics_process(1.0 / 60.0)
    var tracer = root.get_node("ShotTracer")
    check(not last_hit.is_empty() and is_equal_approx(dummy.health, 100.0), "Visual effects retain instant hitscan damage")
    check(tracer.start_point.is_equal_approx(queued_muzzle) and tracer.end_point.is_equal_approx(last_hit["position"]), "Tracer connects the sampled barrel to the actual collision point")
    var fixed_endpoint: Vector3 = tracer.end_point
    player.camera.rotation.y = 0.7
    check(tracer.end_point.is_equal_approx(fixed_endpoint), "Tracer stays in world space when camera turns")
    tracer._process(0.025)
    check(tracer.tracer_material.albedo_color.a < 1.0 and tracer.tracer_material.albedo_color.a > 0.0, "Tracer fades smoothly")
    tracer._process(0.03)
    await process_frame
    check(not is_instance_valid(tracer), "Expired tracer cleans itself up")
    weapon._process(0.5)
    weapon.start_sequence()
    weapon._process(1.0)
    var miss_origin: Vector3 = weapon.pending_shots[0]["origin"]
    weapon._physics_process(1.0 / 60.0)
    var miss_tracer = root.get_node("ShotTracer")
    check(last_hit.is_empty() and absf(miss_tracer.end_point.distance_to(miss_origin) - weapon.hitscan_range) < 0.01, "Miss tracer ends at weapon range")
    print("Revolver effects failures: ", failures)
    quit(0 if failures == 0 else 1)
