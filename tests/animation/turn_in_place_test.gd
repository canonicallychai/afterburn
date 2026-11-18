extends SceneTree
var failures := 0
var actor: Node3D
var avatar
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
    if ok: print("PASS: ",message)
    else:
        failures += 1
        push_error(message)
func tick(yaw: float, speed: float = 0.0) -> void:
    actor.rotation.y = yaw
    avatar.update_turn_in_place(yaw,speed,true,false,true,1.0/60.0)
    avatar.update_locomotion(Vector3.FORWARD * speed,true,false,1.0/60.0)
    avatar.update_aim(0.0,actor.global_basis.x,1.0/60.0)
func run() -> void:
    actor = Node3D.new()
    root.add_child(actor)
    avatar = load("res://scripts/player/animation/world_character.gd").new()
    actor.add_child(avatar)
    tick(0.0)
    var start: Array = avatar.turn_feet.duplicate()
    for i in range(40): tick(deg_to_rad((i + 1) * 0.5))
    for i in range(10): tick(deg_to_rad(20.0))
    check(absf(avatar.lower_body_yaw) < 0.001 and not avatar.turn_step_active,"Small look turns keep lower body planted")
    check(avatar.turn_aim_twist > deg_to_rad(19.0),"Torso follows look while hips wait")
    check(avatar.turn_feet[0].is_equal_approx(start[0]) and avatar.turn_feet[1].is_equal_approx(start[1]),"Small turns preserve both world foot anchors")
    for i in range(6): tick(deg_to_rad(31.0))
    check(avatar.turn_step_active and avatar.turn_step_lift > 0.01,"Large turn triggers lifted step")
    var support := 1 - int(avatar.turn_step_leg)
    check(avatar.turn_feet[support].is_equal_approx(start[support]),"Support foot stays planted during first step")
    var foot: int = avatar.locomotion_legs[support]["foot"]
    var foot_world: Vector3 = avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(foot).origin
    check(foot_world.distance_to(start[support]) < 0.02, "Rendered support foot follows planted anchor")
    for i in range(70): tick(deg_to_rad(31.0))
    check(not avatar.turn_step_active and absf(angle_difference(avatar.lower_body_yaw,deg_to_rad(31.0))) < 0.01,"Two steps settle hips toward new facing")
    check(avatar.turn_feet[0].distance_to(start[0]) > 0.02 and avatar.turn_feet[1].distance_to(start[1]) > 0.02,"Both feet reposition through alternating steps")
    tick(deg_to_rad(60.0))
    check(absf(angle_difference(avatar.lower_body_yaw,deg_to_rad(60.0))) > 0.1, "Fast turn below full-turn angle keeps normal stepping lag")
    var phase_before: float = avatar.turn_step_elapsed
    var leg_before: int = avatar.turn_step_leg
    var yaw_before: float = avatar.lower_body_yaw
    tick(deg_to_rad(160.0))
    check(absf(angle_difference(yaw_before,avatar.lower_body_yaw)) < deg_to_rad(15.0), "Large turn eases in without a single-frame snap")
    check(avatar.turn_step_active and avatar.turn_step_elapsed > phase_before and avatar.turn_step_leg == leg_before, "Large turn preserves step phase and active leg")
    for i in range(30): tick(deg_to_rad(160.0))
    check(absf(angle_difference(avatar.lower_body_yaw,deg_to_rad(160.0))) < deg_to_rad(5.0), "Smoothed large turn settles toward facing")
    for i in range(40): tick(deg_to_rad(-80.0),8.0)
    check(not avatar.turn_planted and not avatar.turn_step_active,"Running blends out turn-in-place")
    check(absf(angle_difference(avatar.lower_body_yaw,deg_to_rad(-80.0))) < 0.01,"Moving hips align with facing")
    avatar.reset_turn_in_place(PI)
    check(avatar.turn_aim_twist == 0.0 and not avatar.turn_planted,"Reset clears cached foot anchors")
    actor.free()
    quit(failures)






