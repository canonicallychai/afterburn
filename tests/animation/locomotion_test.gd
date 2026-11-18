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
    check(avatar.locomotion_legs.size() == 2, "Both deform legs are configured")
    for direction in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
        var points: Array[Vector3] = []
        for i in range(120):
            avatar.update_locomotion(direction * 8.0, true, false, 1.0 / 60.0)
            var foot: int = avatar.locomotion_legs[0]["foot"]
            var pose: Transform3D = avatar.skeleton.get_bone_global_pose(foot)
            points.append(pose.origin)
            if not pose.origin.is_finite(): check(false, "Finite foot pose")
        var span := AABB(points[0], Vector3.ZERO)
        for point in points: span = span.expand(point)
        check(span.size.length() > 0.1, "Gait moves feet for direction %s" % direction)
    var leg_pose: Transform3D = avatar.skeleton.get_bone_pose(avatar.locomotion_legs[0]["hip"])
    avatar.update_aim(0.5, Vector3.RIGHT, 0.1)
    check(avatar.skeleton.get_bone_pose(avatar.locomotion_legs[0]["hip"]).is_equal_approx(leg_pose), "Upper body aim preserves leg pose")
    for i in range(120): avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
    check(avatar.locomotion_weight == 0.0 and avatar.idle_weight > 0.99, "Stopping blends running into idle")
    var idle_start: Vector3 = avatar.model.position
    var foot_start: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(avatar.locomotion_legs[0]["foot"]).origin
    for i in range(45):
        avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
        avatar.update_aim(0.0, Vector3.RIGHT, 1.0 / 60.0)
    check(avatar.model.position.distance_to(idle_start) > 0.001, "Idle gently shifts body weight")
    var foot_end: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(avatar.locomotion_legs[0]["foot"]).origin
    check(foot_end.distance_to(foot_start) < 0.01, "Idle keeps feet planted")
    for i in range(120): avatar.update_locomotion(Vector3.FORWARD * 8.0, true, false, 1.0 / 60.0)
    check(avatar.idle_weight < 0.001 and avatar.locomotion_weight > 0.99, "Running smoothly suppresses idle")
    for i in range(120): avatar.update_locomotion(Vector3.ZERO, false, false, 1.0 / 60.0, false)
    check(avatar.idle_weight == 0.0, "Airborne disables grounded idle")
    for leg in avatar.locomotion_legs:
        check(avatar.skeleton.get_bone_pose(leg["hip"]).is_equal_approx(leg["hip_pose"]), "Neutral pose has no accumulated drift")
    avatar.free()
    quit(failures)


