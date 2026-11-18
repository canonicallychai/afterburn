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
    for i in range(45):
        avatar.update_locomotion(Vector3(0, 0, -12), true, true, 1.0 / 60.0)
        avatar.update_aim(0.3, Vector3.RIGHT, 1.0 / 60.0)
    check(avatar.slide_weight > 0.99, "Slide blends into low pose")
    check(avatar.model.position.y < avatar.locomotion_model_base.y - avatar.fitted_bounds.size.y * 0.25, "Slide lowers pelvis substantially")
    var feet: Array[Vector3] = []
    for leg in avatar.locomotion_legs:
        feet.append(avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(leg["foot"]).origin)
    check(absf(feet[0].z - feet[1].z) > avatar.fitted_bounds.size.y * 0.03, "Both legs extend forward with one slightly folded")
    var hip: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(avatar.locomotion_legs[0]["hip"]).origin
    check(hip.y < avatar.fitted_bounds.size.y * 0.09, "Seated hips settle close to the ground")
    check(feet[0].y > 0.0 and feet[1].y > 0.0, "Boot pivots stay above floor")
    for i in range(120): avatar.update_locomotion(Vector3.FORWARD * 8, true, false, 1.0 / 60.0)
    check(avatar.slide_weight == 0.0 and avatar.locomotion_weight > 0.99, "Slide recovers into running")
    for i in range(45): avatar.update_locomotion(Vector3.FORWARD * 12, false, false, 1.0 / 60.0, true, true)
    check(avatar.slide_weight == 0.0 and avatar.air_weight == 0.0, "Dash does not trigger slide or jump pose")
    avatar.free()
    quit(failures)


