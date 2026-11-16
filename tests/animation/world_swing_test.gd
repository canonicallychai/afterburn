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
    var hand: int = avatar.skeleton.find_bone("DEF-hand.R")
    var idle: Basis = avatar.skeleton.get_bone_global_pose(hand).basis
    var twists: Array[float] = []
    for index in range(2):
        for i in range(20):
            avatar.update_sword_swing(true, 0.13, index, 1.0/60.0)
            avatar.update_aim(0.0, Vector3.RIGHT, 1.0/60.0)
        check(avatar.sword_shoulder_angles.length() > 0.1, "Shoulder coils independently during windup")
        var coil: float = avatar.sword_body_twist
        for i in range(20):
            avatar.update_sword_swing(true, 0.34, index, 1.0/60.0)
            avatar.update_aim(0.0, Vector3.RIGHT, 1.0/60.0)
        check(coil * avatar.sword_body_twist < 0.0, "Swing %d drives torso from coil to follow-through" % index)
        var shoulder_position: Vector3 = avatar.skeleton.get_bone_global_pose(avatar.skeleton.find_bone("DEF-upper_arm.R")).origin
        var elbow_position: Vector3 = avatar.skeleton.get_bone_global_pose(avatar.skeleton.find_bone("DEF-forearm.R")).origin
        var hand_position: Vector3 = avatar.skeleton.get_bone_global_pose(hand).origin
        var bend := (elbow_position - shoulder_position).normalized().angle_to((hand_position - elbow_position).normalized())
        check(bend > deg_to_rad(80.0), "Sword elbow stays curled through cut")
        twists.append(avatar.sword_body_twist)
        check(not avatar.skeleton.get_bone_global_pose(hand).basis.is_equal_approx(idle), "Swing %d changes gripping arm pose" % index)
        check(avatar.sword_swing_weight > 0.99, "Swing fully blends in")
    check(absf(twists[0] - twists[1]) < 0.01, "Second swing repeats the first torso motion")
    for i in range(120):
        avatar.update_sword_swing(false, 0.5, 1, 1.0/60.0)
        avatar.update_aim(0.0, Vector3.RIGHT, 1.0/60.0)
    check(avatar.sword_swing_weight < 0.001 and absf(avatar.sword_body_twist) < 0.001, "Cancellation and completion recover to guard")
    check(avatar.sword_shoulder_angles.length() < 0.001 and absf(avatar.sword_body_lean) < 0.001, "Shoulders and body lean recover without drift")
    avatar.free()
    quit(failures)



