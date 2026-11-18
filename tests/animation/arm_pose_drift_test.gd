extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func run() -> void:
    var avatar = load("res://scripts/player/animation/world_character.gd").new()
    root.add_child(avatar)
    var chains: Array[Vector3i] = []
    var lengths: Array[Vector2] = []
    for suffix in ["L", "R"]:
        var chain := Vector3i(avatar.skeleton.find_bone("DEF-upper_arm." + suffix), avatar.skeleton.find_bone("DEF-forearm." + suffix), avatar.skeleton.find_bone("DEF-hand." + suffix))
        chains.append(chain)
        var a: Vector3 = avatar.skeleton.get_bone_global_pose(chain.x).origin
        var b: Vector3 = avatar.skeleton.get_bone_global_pose(chain.y).origin
        var c: Vector3 = avatar.skeleton.get_bone_global_pose(chain.z).origin
        lengths.append(Vector2(a.distance_to(b), b.distance_to(c)))
    var worst := 0.0
    for frame in range(2400):
        var t := frame / 60.0
        var moving := frame % 300 < 200
        var attacking := frame % 180 < 30
        avatar.update_locomotion(Vector3.FORWARD * 12.0 if moving else Vector3.ZERO, true, false, 1.0/60.0)
        avatar.update_sword_swing(attacking, (frame % 30) / 60.0, 0, 1.0/60.0)
        avatar.update_aim(sin(t) * 0.8, Vector3.RIGHT, 1.0/60.0)
        for i in range(chains.size()):
            var chain := chains[i]
            var a: Vector3 = avatar.skeleton.get_bone_global_pose(chain.x).origin
            var b: Vector3 = avatar.skeleton.get_bone_global_pose(chain.y).origin
            var c: Vector3 = avatar.skeleton.get_bone_global_pose(chain.z).origin
            worst = maxf(worst, maxf(a.distance_to(b) / lengths[i].x, b.distance_to(c) / lengths[i].y))
    if not is_finite(worst) or worst > 1.10:
        failures += 1
        push_error("Arm length drift: %f" % worst)
    else: print("PASS: Both arms retain limb lengths across 40 seconds of movement, aiming, and repeated swings; maximum ratio ", worst)
    avatar.free()
    quit(failures)
