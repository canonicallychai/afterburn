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
    var motion = player.get_node("CombatReceiver/HUDMotion")
    motion.set_process(false)
    motion.set_physics_process(false)
    var reticle = player.get_node("HUD/Reticle") if player.has_node("HUD/Reticle") else null
    var reticle_position: Vector2 = reticle.position if reticle != null else Vector2.ZERO
    var receiver = player.get_node("CombatReceiver")
    var fixed_indicators: Array = [player.get_node("HUD/DashBars"), receiver.damage_indicator, receiver.gun_sequence_indicator]
    var fixed_transforms: Array = []
    for indicator in fixed_indicators:
        fixed_transforms.append(indicator.get_global_transform())
    motion.add_look(Vector2(-100, 0))
    motion._process(1.0 / 60.0)
    check(motion.motion_offset.x < 0.0 and motion.motion_offset.length() <= motion.maximum_look_offset, "Look sway follows input and stays bounded")
    var indicators_stayed_fixed := true
    for index in range(fixed_indicators.size()):
        indicators_stayed_fixed = indicators_stayed_fixed and fixed_indicators[index].get_global_transform() == fixed_transforms[index]
    check(indicators_stayed_fixed, "Dash, damage, and gun indicators remain fixed during HUD sway")
    var initial: float = motion.motion_offset.length()
    motion._process(0.2)
    check(motion.motion_offset.length() < initial and motion.motion_offset.length() > 0.0, "Look sway returns gradually instead of snapping")
    player.velocity = Vector3(0, 100, 0)
    motion._process(1.0)
    check(motion.motion_offset.y > 9.0 and motion.motion_offset.y <= 10.0, "Jump offset is capped even at extreme vertical speed")
    player.velocity = Vector3.ZERO
    motion._process(2.0)
    check(motion.motion_offset == Vector2.ZERO, "HUD returns to rest when movement stops")
    motion._on_damage(50.0)
    check(motion.shake_power > 0.0, "Damage triggers HUD impact feedback")
    motion.enabled = false
    motion._process(2.0)
    check(motion.motion_offset == Vector2.ZERO and motion.instrument_display.position == Vector2(motion.instrument_display.get_meta("rest_position")), "Disabling motion restores the anchored layout")
    check(reticle == null or reticle.position == reticle_position, "HUD sway does not move the aiming reticle")
    print("HUD motion failures: ", failures)
    quit(0 if failures == 0 else 1)
