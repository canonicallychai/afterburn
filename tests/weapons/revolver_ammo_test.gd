extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, message: String) -> void:
    if value:
        print("PASS: ", message)
    else:
        failures += 1
        push_error(message)

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_process(false)
    player.set_physics_process(false)
    var gun = player.get_node("Camera3D/WeaponHolder")
    var blade = player.get_node("Camera3D/BladeHolder")
    gun.set_process(false)
    gun.set_physics_process(false)
    blade.set_process(false)
    blade.set_physics_process(false)
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    dummy.position = Vector3(0, 1.25, -4)
    root.add_child(dummy)
    dummy.set_process(false)
    await physics_frame
    await process_frame
    check(gun.ammo_charge == 0.0 and is_instance_valid(gun.ammo_display), "Gun starts empty with an ammo meter")
    gun._set_ammo_charge(0.0)
    gun.start_sequence()
    check(not gun.sequence_active, "Empty ammo blocks gun use")
    gun.add_ammo_charge(90.0)
    gun.start_sequence()
    check(not gun.sequence_active, "Partial bullet cannot fire")
    gun._set_ammo_charge(0.0)
    for i in range(4):
        dummy._reset_dummy()
        blade._resolve_strike(player.camera.global_transform)
        check(gun.ammo_charge == (i + 1) * 25.0, "Confirmed blade hit adds 25 percent charge")
    gun.start_sequence()
    check(gun.sequence_active and gun.ammo_charge == 100.0, "Full bullet allows aiming without spending until shot")
    dummy._reset_dummy()
    gun._process(1.0)
    check(gun.ammo_charge == 0.0, "Firing spends exactly one bullet")
    gun._physics_process(1.0 / 60.0)
    check(gun.ammo_charge == 50.0 and dummy.health == 100.0, "Successful gun hit returns 50 percent charge")
    gun._physics_process(1.0 / 60.0)
    check(gun.ammo_charge == 50.0, "Resolved shot cannot grant charge twice")
    gun._process(gun.total_seconds)
    gun._process(blade.get_node("Blade").return_clip.length)
    gun.add_ammo_charge(75.0)
    check(gun.ammo_charge == 125.0 and gun.ammo_display.charge == 125.0, "Overflow fills the next bullet and updates meter")
    player.camera.rotation.y = PI * 0.5
    gun.start_sequence()
    gun._process(1.0)
    gun._physics_process(1.0 / 60.0)
    check(gun.ammo_charge == 25.0, "Miss spends a bullet without returning charge")
    gun._process(gun.total_seconds)
    gun._process(blade.get_node("Blade").return_clip.length)
    gun.add_ammo_charge(1000.0)
    check(gun.ammo_charge == 200.0, "Charge is capped at two bullets")
    player.camera.rotation.y = 0.0
    gun._set_ammo_charge(0.0)
    dummy._reset_dummy()
    dummy.health = 25.0
    blade._resolve_strike(player.camera.global_transform)
    check(dummy.health == 0.0 and gun.ammo_charge == 100.0, "Blade kill awards exactly one bullet instead of the 25 percent hit reward")
    dummy._reset_dummy()
    dummy.health = 50.0
    await physics_frame
    await process_frame
    gun.start_sequence()
    gun._process(1.0)
    check(gun.ammo_charge == 0.0, "Kill shot spends its bullet before damage resolves")
    gun._physics_process(1.0 / 60.0)
    check(dummy.health == 0.0 and gun.ammo_charge == 100.0, "Gun kill awards exactly one bullet instead of the 50 percent hit reward")
    gun._physics_process(1.0 / 60.0)
    check(gun.ammo_charge == 100.0, "Kill reward cannot be granted twice for the same shot")
    gun._process(gun.total_seconds)
    gun._process(blade.get_node("Blade").return_clip.length)
    gun._set_ammo_charge(100.0)
    blade.request_swing()
    gun.start_sequence()
    check(not gun.sequence_active and gun.ammo_charge == 100.0, "Blocked gun input during swing spends no ammo")
    gun.reset_combat_state()
    check(gun.ammo_charge == 0.0 and gun.ammo_display.charge == 0.0, "Combat reset clears ammo and meter")
    print("Ammo failures: ", failures)
    quit(0 if failures == 0 else 1)
