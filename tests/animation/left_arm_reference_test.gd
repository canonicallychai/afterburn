extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    var avatar = load("res://scripts/player/animation/world_character.gd").new()
    root.add_child(avatar)
    var reference = load("res://assets/characters/player/playercharacter.glb").instantiate()
    root.add_child(reference)
    var rig: Skeleton3D = reference.find_children("*", "Skeleton3D",true,false)[0]
    var saved_pose = load("res://assets/characters/player/poses/left_arm_idle.tres")
    for title in saved_pose.bone_poses:
        rig.set_bone_pose(rig.find_bone(title), saved_pose.bone_poses[title])
    avatar.update_aim(0.0, Vector3.RIGHT, 0.0)
    var failures := 0
    for bone: int in avatar.left_arm_idle_reference:
        var name: String = avatar.skeleton.get_bone_name(bone)
        var source := rig.find_bone(name)
        if not avatar.skeleton.get_bone_pose(bone).is_equal_approx(rig.get_bone_pose(source)):
            push_error("Local joint mismatch: " + name)
            failures += 1
        if not avatar.skeleton.get_bone_global_pose(bone).is_equal_approx(rig.get_bone_global_pose(source)):
            push_error("Joint chain mismatch: " + name)
            failures += 1
    if failures == 0: print("PASS: Every left-arm and finger joint matches the exported pose in local and skeleton space")
    avatar.free()
    reference.free()
    quit(failures)

