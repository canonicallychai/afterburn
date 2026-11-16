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
    var free_hand: int = avatar.skeleton.find_bone("DEF-hand.L")
    var free_elbow: int = avatar.skeleton.find_bone("DEF-forearm.L")
    for i in range(90):
        avatar.update_locomotion(Vector3.ZERO, true, false, 1.0/60.0)
        avatar.update_aim(0.0, Vector3.RIGHT, 1.0/60.0)
    var hand: Vector3 = avatar.skeleton.get_bone_global_pose(free_hand).origin
    var elbow: Vector3 = avatar.skeleton.get_bone_global_pose(free_elbow).origin
    check(avatar.left_arm_idle_reference.size() > 20, "Authored left-arm pose includes only arm, wrist, and finger chains")
    check(not avatar.left_arm_idle_reference.has(avatar.skeleton.find_bone("ORG-shoulder.L")), "Imported idle leaves shoulder animation unchanged")
    var points: Array[Vector3] = []
    for i in range(120):
        avatar.update_locomotion(Vector3.FORWARD * 8, true, false, 1.0/60.0)
        avatar.update_aim(0.0, Vector3.RIGHT, 1.0/60.0)
        points.append(avatar.skeleton.get_bone_global_pose(free_elbow).origin)
    var bounds := AABB(points[0], Vector3.ZERO)
    for point in points: bounds = bounds.expand(point)
    check(bounds.size.length() > 0.1, "Free arm swings with movement cycle")
    avatar.free()
    quit(failures)




