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
    gun.add_ammo_charge(200.0) # Provision ammo for this weapon scenario.
    var blade = player.get_node("Camera3D/BladeHolder")
    var model = blade.get_node("Blade")
    gun.set_process(false)
    gun.set_physics_process(false)
    blade.set_process(false)
    gun.start_sequence()
    check(is_equal_approx(gun.shot_cooldown_remaining, gun.total_seconds + model.return_clip.length), "Cooldown combines the full gun and sword return durations")
    gun._process(gun.total_seconds)
    gun.start_sequence()
    check(not gun.sequence_active and gun.shot_cooldown_remaining > 0.0, "Gun completion cannot immediately start another shot")
    model.play_idle()
    gun.start_sequence()
    check(not gun.sequence_active, "Reaching idle early cannot bypass the fixed cooldown")
    blade.request_swing()
    gun._process(0.3)
    check(is_equal_approx(gun.shot_cooldown_remaining, model.return_clip.length - 0.3), "Starting a swing neither resets nor shortens cooldown")
    blade._process(0.5)
    gun.start_sequence()
    check(not gun.sequence_active, "Completing a swing cannot unlock the gun early")
    gun._process(model.return_clip.length - 0.3 + 0.001)
    gun.start_sequence()
    check(gun.sequence_active, "Next shot is available after the full fixed period")
    print("Gun cooldown failures: ", failures)
    quit(0 if failures == 0 else 1)
