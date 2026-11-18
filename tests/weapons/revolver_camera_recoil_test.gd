extends SceneTree

var failures: int = 0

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
    player.camera_pitch = 0.1
    player._sync_camera_orientation()
    var base_fov: float = player.camera.fov
    weapon.shot_fired.emit()
    player._process(0.025)
    check(player.revolver_recoil_active and player.revolver_recoil_pitch > 0.0, "Shot signal kicks the camera upward")
    check(player.revolver_recoil_roll < 0.0 and player.revolver_recoil_back > 0.0, "Camera recoil adds a small roll and backward kick")
    check(is_equal_approx(player.camera_pitch, 0.1), "Recoil does not alter stored mouse-look pitch")
    check(is_equal_approx(player.camera.fov, base_fov), "Weapon recoil does not zoom")
    check(absf(rad_to_deg(player.revolver_recoil_pitch) - 10.0) < 0.01, "Strong ten-degree kick reaches peak in 25 milliseconds")
    var peak: float = player.revolver_recoil_pitch
    player._process(0.1)
    check(player.revolver_recoil_pitch > 0.0 and player.revolver_recoil_pitch < peak, "Recoil eases back smoothly")
    player._process(0.2)
    check(not player.revolver_recoil_active and is_zero_approx(player.revolver_recoil_pitch) and is_zero_approx(player.revolver_recoil_roll) and is_zero_approx(player.revolver_recoil_back), "Recovery clears all visual offsets without drift")
    check(is_equal_approx(player.camera.global_basis.get_euler().x, 0.1), "Camera returns to the player's original aim")
    print("Revolver camera recoil failures: ", failures)
    quit(0 if failures == 0 else 1)
