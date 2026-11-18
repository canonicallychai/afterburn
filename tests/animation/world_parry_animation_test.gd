extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
    if ok: print("PASS: ",message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var avatar = load("res://scripts/player/animation/world_character.gd").new()
    root.add_child(avatar)
    var hand: int = avatar.skeleton.find_bone("DEF-hand.R")
    var idle: Transform3D = avatar.skeleton.get_bone_global_pose(hand)
    for i in range(15):
        avatar.update_sword_parry(true,false,0.15,1.0/60.0)
        avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
    var guard: Transform3D = avatar.skeleton.get_bone_global_pose(hand)
    check(avatar.parry_weight > 0.99 and not guard.is_equal_approx(idle), "Parry raises a distinct blade guard")
    check(avatar.parry_body_twist < 0.0 and avatar.parry_shoulder_angles.length() > 0.1, "Parry braces torso and shoulder")
    for i in range(15):
        avatar.update_sword_parry(false,true,0.15,1.0/60.0)
        avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
    check(not avatar.skeleton.get_bone_global_pose(hand).is_equal_approx(guard), "Successful parry plays distinct deflection")
    check(avatar.parry_body_twist > 0.0, "Deflection turns torso through impact")
    for i in range(120):
        avatar.update_sword_parry(false,false,0.0,1.0/60.0)
        avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
    check(avatar.parry_weight == 0.0 and absf(avatar.parry_body_twist) < 0.001, "Parry recovers smoothly into idle")
    avatar.free()
    quit(failures)
