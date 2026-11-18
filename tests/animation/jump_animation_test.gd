extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
    if ok: print("PASS: ", message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var avatar = load("res://scripts/player/animation/world_character.gd").new()
    root.add_child(avatar)
    for i in range(60): avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
    for i in range(15): avatar.update_locomotion(Vector3(0, 15, -6), false, false, 1.0 / 60.0)
    check(avatar.air_weight > 0.98 and avatar.jump_rise > 0.95, "Takeoff blends rapidly into rising tuck")
    var left: int = avatar.locomotion_legs[0]["foot"]
    var right: int = avatar.locomotion_legs[1]["foot"]
    var rise_left: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(left).origin
    var rise_right: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(right).origin
    check(rise_left.y > rise_right.y + 0.08, "Asymmetric tuck gives leading knee a stronger lift")
    for i in range(35): avatar.update_locomotion(Vector3(0, -16, -6), false, false, 1.0 / 60.0)
    var fall_left: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(left).origin
    check(fall_left.y < rise_left.y - 0.15, "Falling releases tuck toward landing")
    avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
    check(avatar.landing_compression > 0.1, "Ground contact triggers landing compression")
    for i in range(120): avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
    check(avatar.air_weight == 0.0 and avatar.landing_compression == 0.0 and avatar.idle_weight > 0.99, "Landing recovers into idle")
    avatar.free()
    quit(failures)
