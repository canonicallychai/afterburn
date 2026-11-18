extends SceneTree
var failures: int = 0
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
    var dial = player.get_node("HUD/InstrumentViewport/InstrumentCluster/BottomCircle")
    var fire = dial.get_node("SpeedFire")
    fire.set_process(false)
    check(fire.target_intensity(0.0) == 0.0 and fire.target_intensity(0.1) > 0.0, "Fire stays off at rest and starts with any horizontal movement")
    check(fire.target_intensity(35.0) > 0.0 and fire.target_intensity(35.0) < fire.target_intensity(40.0), "Fire grows with horizontal speed")
    player.velocity = Vector3(45, 100, 0)
    fire._process(0.1)
    check(fire.intensity > 0.0 and fire.intensity < 1.0, "Fire eases in rather than snapping")
    fire._process(2.0)
    check(fire.intensity == 1.0, "High speed reaches full fire")
    player.velocity = Vector3(0, 100, 0)
    fire._process(0.5)
    check(fire.intensity == 1.0, "Flame height holds briefly after horizontal speed drops")
    fire._process(0.3)
    check(fire.intensity > 0.7 and fire.intensity < 1.0, "Flames fade gently only after the hold delay and ignore vertical speed")
    fire._process(6.0)
    check(fire.intensity == 0.0 and not fire.visible, "Fire eventually disappears after slowing to rest")
    check(fire.z_index < dial.get_node("Needle").z_index and fire.z_index < dial.get_node("CircleEdge").z_index, "Fire draws behind the needle and speedometer edge")
    print("Speed fire failures: ", failures)
    quit(0 if failures == 0 else 1)
