extends SceneTree

var failures: int = 0
var shots: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func settle() -> void:
    await physics_frame
    await process_frame

func fire(weapon: Node3D) -> void:
    # Keep range/occlusion checks independent of the separately tested ammo economy.
    weapon._set_ammo_charge(200.0)
    weapon.start_sequence()
    weapon._process(1.0)
    weapon._physics_process(1.0 / 60.0)
    weapon._process(weapon.total_seconds - weapon.sequence_elapsed)
    weapon._process(weapon.get_node("../BladeHolder/Blade").return_clip.length)

func run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    world.add_child(player)
    player.set_physics_process(false)
    player.set_process(false)
    var weapon = player.get_node("Camera3D/WeaponHolder")
    weapon.add_ammo_charge(200.0) # Provision ammo for this weapon scenario.
    weapon.set_process(false)
    weapon.set_physics_process(false)
    weapon.shot_fired.connect(func(): shots += 1)
    var camera: Camera3D = player.get_node("Camera3D")
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    dummy.position = Vector3(0, 1.25, -12)
    world.add_child(dummy)
    dummy.set_process(false)
    await settle()

    weapon.start_sequence()
    weapon._process(0.999)
    weapon._physics_process(1.0 / 60.0)
    check(shots == 0 and is_equal_approx(dummy.health, 150.0), "No shot or damage during first second of aiming")
    weapon._process(0.002)
    check(shots == 1 and weapon.pending_shots.size() == 1, "Crossing one second queues exactly one hitscan")
    # Aim is sampled at firing time, even if the camera moves before physics resolves it.
    camera.rotation.y = 0.5
    weapon._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 100.0) and dummy.hit_count == 1, "Crosshair hitscan excludes shooter and damages dummy once")
    weapon._physics_process(1.0 / 60.0)
    check(dummy.hit_count == 1, "Queued shot cannot deal duplicate damage")
    check(dummy.flash_remaining > 0.0 and is_equal_approx(dummy.health_bar.fraction, 2.0 / 3.0), "Dummy provides flash and health-bar feedback")
    weapon._process(weapon.total_seconds - weapon.sequence_elapsed)
    weapon._process(weapon.get_node("../BladeHolder/Blade").return_clip.length)

    fire(weapon)
    check(is_equal_approx(dummy.health, 100.0), "Aiming away misses the dummy")
    camera.rotation.y = 0.0

    var blocker := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(4, 4, 0.4)
    collider.shape = shape
    blocker.add_child(collider)
    blocker.position = Vector3(0, 1.5, -6)
    world.add_child(blocker)
    await settle()
    fire(weapon)
    check(is_equal_approx(dummy.health, 100.0), "Wall blocks damage to a dummy behind it")
    blocker.queue_free()
    await settle()

    var normal_range: float = weapon.hitscan_range
    weapon.hitscan_range = 5.0
    fire(weapon)
    check(is_equal_approx(dummy.health, 100.0), "Hitscan range is respected")
    weapon.hitscan_range = normal_range
    for i in range(2):
        fire(weapon)
    await settle()
    check(is_zero_approx(dummy.health) and not dummy.body_mesh.visible and dummy.body_collision.disabled, "Three hits destroy and disable the dummy")
    dummy._process(dummy.respawn_seconds)
    await settle()
    check(is_equal_approx(dummy.health, 150.0) and dummy.hit_count == 0 and dummy.body_mesh.visible and not dummy.body_collision.disabled, "Dummy respawns with full health after two seconds")
    print("Revolver hitscan failures: ", failures)
    quit(0 if failures == 0 else 1)
