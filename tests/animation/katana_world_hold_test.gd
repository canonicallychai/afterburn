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
    check(avatar.katana_arm_bones.size() > 20, "Katana hold retargets arms and finger grip")
    check(avatar.katana_attachment.bone_name == "DEF-hand.R" and avatar.katana_attachment.get_child_count() == 1, "World katana attaches to gripping hand")
    var arm: int = avatar.skeleton.find_bone("DEF-forearm.R")
    var pose: Transform3D = avatar.skeleton.get_bone_global_pose(arm)
    for i in range(60):
        avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
        avatar.update_aim(0.6, Vector3.RIGHT, 1.0 / 60.0)
    check(not avatar.skeleton.get_bone_global_pose(arm).basis.is_equal_approx(pose.basis), "Sword arm follows upper body aim")
    check(avatar.katana_hold_time > 0.0, "Authored idle loop advances")
    check(not avatar.katana_reference.visible, "Reference viewmodel stays hidden")
    avatar.free()
    quit(failures)
