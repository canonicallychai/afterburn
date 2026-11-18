extends Node3D
## Full-body gun presentation, driven by the existing combat sequence clock.
const REFERENCE := preload("res://scenes/weapons/animated_revolver.tscn")
const FLASH := preload("res://scenes/weapons/muzzle_flash.tscn")
var character: Node3D
var reference: Node3D
var rig: Skeleton3D
var attachment: BoneAttachment3D
var weapon: MeshInstance3D
var flash: CPUParticles3D
var active: bool = false
var elapsed: float = 0.0
var duration: float = 1.52
var weight: float = 0.0
var body_lean: float = 0.0
var recoil: float = 0.0
var arm_bones: Array[Vector2i] = []
var finger_bones: Array[Vector2i] = []
var sampled_arms: Dictionary = {}
var sampled_fingers: Dictionary = {}
var shot_count: int = 0
var steady_barrel_direction := Vector3.FORWARD
func setup(owner_character: Node3D) -> void:
    character = owner_character
    reference = REFERENCE.instantiate()
    add_child(reference)
    reference.visible = false
    reference.set_process(false)
    rig = reference.skeleton
    reference.sample(0.75)
    var hand := rig.find_bone("DEF-hand.R")
    for source in range(rig.get_bone_count()):
        var title := rig.get_bone_name(source)
        var target: int = character.skeleton.find_bone(title)
        if target < 0: continue
        if (title.ends_with(".R") or ".R." in title) and title.begins_with("DEF-") and ("upper_arm" in title or "forearm" in title or "hand" in title):
            arm_bones.append(Vector2i(source,target))
        var ancestor := rig.get_bone_parent(source)
        while ancestor >= 0 and ancestor != hand: ancestor = rig.get_bone_parent(ancestor)
        if ancestor == hand:
            finger_bones.append(Vector2i(source,target))
            if not character.katana_arm_base_poses.has(target):
                character.katana_arm_base_poses[target] = character.skeleton.get_bone_pose(target)
    attachment = BoneAttachment3D.new()
    attachment.name = "RevolverGrip"
    attachment.bone_name = "DEF-hand.R"
    character.skeleton.add_child(attachment)
    weapon = reference.gun.duplicate() as MeshInstance3D
    weapon.name = "WorldRevolver"
    for child in weapon.get_children(): child.free()
    attachment.add_child(weapon)
    var muzzle := Marker3D.new()
    muzzle.position = reference.get_muzzle().position
    weapon.add_child(muzzle)
    flash = FLASH.instantiate()
    muzzle.add_child(flash)
    _sample_reference(0.75)
    steady_barrel_direction = (rig.get_bone_global_pose(hand).basis.orthonormalized() * weapon.transform.basis * Vector3.BACK).normalized()
    attachment.visible = false
func _sample_reference(time: float) -> void:
    reference.sample(time)
    for pair in arm_bones: sampled_arms[pair.y] = rig.get_bone_global_pose(pair.x).basis.orthonormalized()
    for pair in finger_bones: sampled_fingers[pair.y] = rig.get_bone_pose(pair.x)
    var hand := rig.get_bone_global_pose(rig.find_bone("DEF-hand.R"))
    hand.basis = hand.basis.orthonormalized()
    weapon.transform = (rig.global_transform * hand).affine_inverse() * reference.gun.global_transform
func update_sequence(is_active: bool, time: float, total: float, delta: float) -> void:
    var previous := elapsed if active and time >= elapsed else -1.0
    active = is_active
    elapsed = maxf(time,0.0)
    duration = total
    weight = lerpf(weight,1.0 if active else 0.0,1.0-exp(-(24.0 if active else 12.0)*delta))
    if weight < 0.001: weight = 0.0
    if active: _sample_reference(clampf(elapsed,0.0,duration))
    var since_shot := elapsed - 1.0
    recoil = exp(-maxf(since_shot,0.0)*22.0) if active and since_shot >= 0.0 else 0.0
    var brace := smoothstep(0.12,0.5,elapsed) if active else 0.0
    body_lean = lerpf(body_lean,deg_to_rad(-3.0*brace+5.0*recoil),1.0-exp(-25.0*delta))
    attachment.visible = active and elapsed >= 0.08
    character.katana_attachment.visible = not active
    if active and previous < 1.0 and elapsed >= 1.0:
        shot_count += 1
        flash.layers = weapon.layers
        flash.restart()
        flash.emitting = true
func apply_pose() -> void:
    if weight < 0.001: return
    var skeleton: Skeleton3D = character.skeleton
    var chest := skeleton.find_bone("DEF-spine.003")
    var chest_motion: Transform3D = skeleton.get_bone_global_pose(chest) * character.chest_base.affine_inverse()
    for pair in arm_bones:
        var pose := skeleton.get_bone_global_pose(pair.y)
        var target: Basis = chest_motion.basis * sampled_arms[pair.y]
        pose.basis = Basis(pose.basis.get_rotation_quaternion().slerp(target.get_rotation_quaternion(),weight)).scaled(pose.basis.get_scale())
        skeleton.set_bone_global_pose(pair.y,pose)
    for pair in finger_bones:
        skeleton.set_bone_pose(pair.y,skeleton.get_bone_pose(pair.y).interpolate_with(sampled_fingers[pair.y],weight))
    # Correct the reference's camera-only framing at the wrist. A fixed hold
    # alignment preserves the authored firing kick instead of cancelling recoil.
    var hand := skeleton.find_bone("DEF-hand.R")
    var baseline := (chest_motion.basis * steady_barrel_direction).normalized()
    var world_aim := Basis(character.global_basis.x,character.aim_pitch) * (-character.global_basis.z)
    var desired := (skeleton.global_basis.inverse() * world_aim).normalized()
    var ready := smoothstep(0.18,0.5,elapsed) * weight
    var wrist := skeleton.get_bone_global_pose(hand)
    wrist.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(baseline,desired),ready)) * wrist.basis
    skeleton.set_bone_global_pose(hand,wrist)
    attachment.transform = skeleton.get_bone_global_pose(hand)
    attachment.force_update_transform()

