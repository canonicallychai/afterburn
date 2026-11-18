extends SceneTree
func _initialize() -> void: run.call_deferred()
func skinned_vertex(mesh: MeshInstance3D, rig: Skeleton3D, arrays: Array, index: int) -> Vector3:
    var vertex: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
    var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
    var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
    var count: int = bones.size() / arrays[Mesh.ARRAY_VERTEX].size()
    var result := Vector3.ZERO
    for influence in range(count):
        var slot := index * count + influence
        if weights[slot] < 0.00001: continue
        var bind := bones[slot]
        var bone := rig.find_bone(mesh.skin.get_bind_name(bind))
        result += (rig.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind) * vertex) * weights[slot]
    return result
func run() -> void:
    var avatar = load("res://scripts/player/animation/world_character.gd").new()
    root.add_child(avatar)
    var reference = load("res://assets/characters/player/playercharacter.glb").instantiate()
    root.add_child(reference)
    var rig: Skeleton3D = reference.find_children("*", "Skeleton3D",true,false)[0]
    var saved_pose = load("res://assets/characters/player/poses/left_arm_idle.tres")
    for title in saved_pose.bone_poses:
        rig.set_bone_pose(rig.find_bone(title), saved_pose.bone_poses[title])
    for i in range(300):
        avatar.update_locomotion(Vector3.FORWARD * 8,true,false,1.0/60.0)
        avatar.update_aim(0.4,Vector3.RIGHT,1.0/60.0)
    var expected_mesh: MeshInstance3D = reference.find_child("4 - Gloves",true,false)
    var live_mesh: MeshInstance3D = avatar.model.find_child("4 - Gloves",true,false)
    var arrays: Array = expected_mesh.mesh.surface_get_arrays(0)
    var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
    var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
    var count: int = bones.size() / arrays[Mesh.ARRAY_VERTEX].size()
    var expected_hand := rig.get_bone_global_pose(rig.find_bone("DEF-hand.L")).affine_inverse()
    var actual_hand: Transform3D = avatar.skeleton.get_bone_global_pose(avatar.skeleton.find_bone("DEF-hand.L")).affine_inverse()
    var worst := 0.0
    var checked := 0
    for vertex in range(arrays[Mesh.ARRAY_VERTEX].size()):
        var fingers_only := true
        for influence in range(count):
            var slot := vertex * count + influence
            if weights[slot] < 0.00001: continue
            var title := str(expected_mesh.skin.get_bind_name(bones[slot]))
            if not title.ends_with(".L") or not ("f_" in title or "thumb" in title or "palm" in title): fingers_only = false
        if not fingers_only: continue
        var expected := expected_hand * skinned_vertex(expected_mesh,rig,arrays,vertex)
        var actual := actual_hand * skinned_vertex(live_mesh,avatar.skeleton,arrays,vertex)
        worst = maxf(worst,expected.distance_to(actual))
        checked += 1
    var ok := checked > 100 and worst < 0.0001
    if ok: print("PASS: ",checked," skinned finger vertices match imported hand after movement and aiming; worst error ",worst)
    else: push_error("Finger skin mismatch: %d vertices, error %f" % [checked,worst])
    avatar.free()
    reference.free()
    quit(0 if ok else 1)

