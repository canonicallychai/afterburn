extends Node
## Physics ragdoll independent of Rigify control/deform branch layout.
var character: Node3D
var skeleton: Skeleton3D
var active: bool = false
var physics_root: Node3D
var bodies: Dictionary = {}
var bindings: Array[Dictionary] = []
var saved_poses: Array[Transform3D] = []
var camera_offset := Transform3D.IDENTITY
var initial_camera := Transform3D.IDENTITY
var head_body: RigidBody3D
var generation: int = 0
const RAGDOLL_LAYER := 1 << 14
func start(avatar: Node3D, camera: Camera3D, motion: Vector3, push: Vector3) -> void:
    stop()
    character = avatar
    skeleton = avatar.skeleton
    # Players follow the ragdoll's head; bodies without a camera (enemies) pass null.
    initial_camera = camera.global_transform if camera != null else avatar.global_transform
    active = true
    saved_poses.clear()
    for i in range(skeleton.get_bone_count()): saved_poses.append(skeleton.get_bone_pose(i))
    _spawn.call_deferred(generation,motion,push)
func _spawn(token: int, motion: Vector3, push: Vector3) -> void:
    if token != generation or not active or not is_instance_valid(skeleton): return
    physics_root = Node3D.new()
    physics_root.name = "DeathRagdoll"
    var scene := get_tree().current_scene
    (scene if scene != null else get_tree().root).add_child(physics_root)
    var specs := [
        ["pelvis","ORG-spine","DEF-spine.002","",6.0,0.14],
        ["chest","DEF-spine.002","DEF-spine.005","pelvis",8.0,0.17],
        ["head","DEF-spine.006","","chest",3.0,0.13],
        ["upper_L","DEF-upper_arm.L","DEF-forearm.L","chest",2.0,0.07],
        ["lower_L","DEF-forearm.L","DEF-hand.L","upper_L",1.5,0.065],
        ["hand_L","DEF-hand.L","DEF-f_middle.03.L","lower_L",0.5,0.06],
        ["upper_R","DEF-upper_arm.R","DEF-forearm.R","chest",2.0,0.07],
        ["lower_R","DEF-forearm.R","DEF-hand.R","upper_R",1.5,0.065],
        ["hand_R","DEF-hand.R","DEF-f_middle.03.R","lower_R",0.5,0.06],
        ["thigh_L","DEF-thigh.L","DEF-shin.L","pelvis",5.0,0.095],
        ["shin_L","DEF-shin.L","DEF-foot.L","thigh_L",3.0,0.08],
        ["foot_L","DEF-foot.L","DEF-toe.L","shin_L",1.0,0.095],
        ["thigh_R","DEF-thigh.R","DEF-shin.R","pelvis",5.0,0.095],
        ["shin_R","DEF-shin.R","DEF-foot.R","thigh_R",3.0,0.08],
        ["foot_R","DEF-foot.R","DEF-toe.R","shin_R",1.0,0.095],
    ]
    var anchors: Dictionary = {}
    var scale_factor: float = character.fitted_bounds.size.y / 1.95
    for spec in specs:
        var bone := skeleton.find_bone(spec[1])
        var start: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
        var end: Vector3 = start + Vector3.UP * 0.20 * scale_factor
        if spec[2] != "": end = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(spec[2])).origin
        var direction := end-start
        var body := RigidBody3D.new()
        body.name = spec[0]
        body.mass = spec[4]
        body.collision_layer = RAGDOLL_LAYER
        body.collision_mask = 1 | RAGDOLL_LAYER
        body.linear_damp = 0.8
        body.angular_damp = 2.5
        body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
        var material := PhysicsMaterial.new()
        material.friction = 0.85
        material.bounce = 0.0
        body.physics_material_override = material
        physics_root.add_child(body)
        body.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,direction.normalized())),(start+end)*0.5)
        body.reset_physics_interpolation()
        var collision := CollisionShape3D.new()
        var shape := CapsuleShape3D.new()
        shape.radius = float(spec[5])*scale_factor
        shape.height = maxf(direction.length(),shape.radius*2.0)
        collision.shape = shape
        body.add_child(collision)
        var inherited := motion.limit_length(15.0)
        var punch_direction := Vector3(push.x,0.0,push.z).normalized()
        inherited -= punch_direction*minf(inherited.dot(punch_direction),0.0)
        body.linear_velocity = inherited+push
        body.angular_velocity = Vector3(0.8,0.3,-0.6)
        bodies[spec[0]] = body
        anchors[spec[1]] = spec[0]
        if spec[3] != "":
            var joint := ConeTwistJoint3D.new()
            var swing := 70.0
            if spec[0] == "chest": swing = 30.0
            elif spec[0] == "head": swing = 45.0
            elif str(spec[0]).begins_with("hand") or str(spec[0]).begins_with("foot"): swing = 35.0
            elif str(spec[0]).begins_with("upper"): swing = 95.0
            joint.swing_span = deg_to_rad(swing)
            joint.twist_span = deg_to_rad(30.0)
            physics_root.add_child(joint)
            joint.global_position = start
            joint.node_a = joint.get_path_to(bodies[spec[3]])
            joint.node_b = joint.get_path_to(body)
            joint.exclude_nodes_from_collision = true
    for name in ["DEF-spine","DEF-spine.001"]: anchors[name] = "pelvis"
    for name in ["DEF-spine.003","DEF-spine.004","DEF-spine.005","ORG-spine.003","ORG-spine.004"]: anchors[name] = "chest"
    for name in ["ORG-spine.005","ORG-spine.006"]: anchors[name] = "head"
    bindings.clear()
    for i in range(skeleton.get_bone_count()):
        var ancestor := i
        var part := "pelvis"
        while ancestor >= 0:
            var title := skeleton.get_bone_name(ancestor)
            if anchors.has(title):
                part = anchors[title]
                break
            ancestor = skeleton.get_bone_parent(ancestor)
        var body: RigidBody3D = bodies[part]
        bindings.append({"bone":i,"body":body,"offset":body.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(i)})
    head_body = bodies["head"]
    camera_offset = head_body.global_transform.affine_inverse()*initial_camera
    update_pose()
func update_pose() -> void:
    if not active or not is_instance_valid(skeleton): return
    var inverse := skeleton.global_transform.affine_inverse()
    for binding in bindings:
        var body: RigidBody3D = binding["body"]
        skeleton.set_bone_global_pose(binding["bone"],inverse*body.get_global_transform_interpolated()*binding["offset"])
func death_camera_transform() -> Transform3D:
    return head_body.get_global_transform_interpolated()*camera_offset if is_instance_valid(head_body) else initial_camera
func stop() -> void:
    generation += 1
    active = false
    if is_instance_valid(skeleton):
        for i in range(saved_poses.size()): skeleton.set_bone_pose(i,saved_poses[i])
    if is_instance_valid(physics_root) and not physics_root.is_queued_for_deletion(): physics_root.queue_free()
    physics_root = null
    head_body = null
    bodies.clear()
    bindings.clear()
    saved_poses.clear()
func _exit_tree() -> void:
    if is_instance_valid(physics_root) and not physics_root.is_queued_for_deletion(): physics_root.queue_free()




