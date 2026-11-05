extends SceneTree

var shots: int = 0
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
    weapon.shot_fired.connect(func(): shots += 1)
    var camera = player.get_node("Camera3D")
    var starting_fov: float = camera.fov
    check(not weapon.visible and not weapon.sequence_active, "Weapon starts hidden")
    check(InputMap.action_get_events("use_revolver")[0].physical_keycode == KEY_Q, "Q is bound to revolver")
    weapon.start_sequence()
    weapon._process(0.25)
    var elapsed: float = weapon.sequence_elapsed
    weapon.start_sequence()
    check(is_equal_approx(weapon.sequence_elapsed, elapsed), "Repeated presses cannot restart an active sequence")
    weapon._process(0.25)
    check(weapon.visible and weapon.position.is_equal_approx(weapon.AIM_POSITION) and weapon.position.x < 0.0, "Draw ends at left-handed aiming pose after 0.5 seconds")
    var aim_transform: Transform3D = weapon.transform
    weapon._process(0.49)
    check(weapon.transform.is_equal_approx(aim_transform) and shots == 0, "Gun holds steady for the aiming interval")
    weapon._process(0.04)
    check(shots == 1 and weapon.position.z > weapon.AIM_POSITION.z, "Shot cue fires once and gun recoils backward")
    weapon._process(0.3)
    check(weapon.position.y < weapon.AIM_POSITION.y, "Recoil transitions into lowering the weapon")
    weapon._process(0.17)
    check(not weapon.visible and not weapon.sequence_active, "Gun is hidden at the end of 1.5 seconds")
    check(is_equal_approx(camera.fov, starting_fov), "Weapon sequence never zooms the camera")
    weapon.start_sequence()
    weapon._process(1.5)
    check(shots == 2 and not weapon.visible, "Sequence can replay and handles a large frame step")
    print("Revolver sequence failures: ", failures)
    quit(0 if failures == 0 else 1)
