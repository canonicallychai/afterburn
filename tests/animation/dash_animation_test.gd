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
    for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3(1,0,-1).normalized()]:
        for i in range(15):
            avatar.update_locomotion(direction * 45,true,false,1.0/60.0,true,true,direction)
            avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
        check(avatar.dash_weight > 0.99 and avatar.dash_pose_direction.dot(direction) > 0.99,"Dash pose follows direction %s" % direction)
        if absf(direction.z) > 0.99:
            var head: int = avatar.skeleton.find_bone("DEF-spine.006")
            var rest_basis: Basis = avatar.skeleton.global_basis * avatar.skeleton.get_bone_global_rest(head).basis
            var live_basis: Basis = avatar.skeleton.global_basis * avatar.skeleton.get_bone_global_pose(head).basis
            var tilted_up: Vector3 = live_basis * rest_basis.inverse() * Vector3.UP
            check(tilted_up.dot(direction) > 0.1, "Head tilts into forward/back dash direction")
        check(avatar.locomotion_weight < 0.01 and avatar.air_weight < 0.01 and avatar.slide_weight == 0.0,"Dash overrides running without triggering jump or slide")
    var feet: Array[Vector3] = []
    for leg in avatar.locomotion_legs: feet.append(avatar.skeleton.get_bone_global_pose(leg["foot"]).origin)
    check(absf(feet[0].y-feet[1].y)>0.05,"Dash staggers trailing legs")
    for i in range(120):
        avatar.update_locomotion(Vector3.FORWARD*8,true,false,1.0/60.0)
        avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
    check(avatar.dash_weight == 0.0 and avatar.locomotion_weight > 0.99,"Dash blends back into running")
    for i in range(15): avatar.update_locomotion(Vector3.FORWARD*45,false,false,1.0/60.0,true,true)
    for i in range(45): avatar.update_locomotion(Vector3(0,-12,-8),false,false,1.0/60.0)
    check(avatar.dash_weight == 0.0 and avatar.air_weight > 0.99,"Air dash blends back into falling")
    avatar.free()
    quit(failures)

