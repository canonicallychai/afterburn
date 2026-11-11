extends Node3D

# The new GLB owns the arms, gun, grip attachment and all animation tracks.
@export var rig_scale: float = 6.1875
@export var arm_center_position := Vector3(0.06, -0.27, 0.20)
const FLASH := preload("res://scenes/weapons/muzzle_flash.tscn")

@onready var rig: Node3D = $Rig
@onready var skeleton: Skeleton3D = rig.find_child("Skeleton3D", true, false)
@onready var animation: AnimationPlayer = rig.find_child("AnimationPlayer", true, false)
var gun: MeshInstance3D
var attachment: BoneAttachment3D
var attachment_bone_index: int
var clip_time: float = 0.0
var muzzle: Marker3D
var flash: CPUParticles3D

func _ready() -> void:
    attachment = skeleton.get_node("hand_tweak_R")
    attachment_bone_index = skeleton.find_bone(attachment.bone_name)
    gun = attachment.get_node("Cube")
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    animation.play("shoot")
    animation.pause()
    rig.scale = Vector3.ONE * rig_scale
    muzzle = Marker3D.new()
    muzzle.name = "Muzzle"
    gun.add_child(muzzle)
    muzzle.position = _barrel_tip()
    flash = FLASH.instantiate()
    muzzle.add_child(flash)
    sample(1.0)
    # Frame the character's shoulders rather than its weapon or moving wrists.
    var left := skeleton.find_bone("DEF-upper_arm.L")
    var right := skeleton.find_bone("DEF-upper_arm.R")
    assert(left >= 0 and right >= 0, "Shoot rig needs both arm roots for camera framing")
    var left_rest := skeleton.get_bone_global_rest(left).origin
    var right_rest := skeleton.get_bone_global_rest(right).origin
    var skeleton_in_view := global_transform.affine_inverse() * skeleton.global_transform
    var across := (skeleton_in_view.basis * (right_rest - left_rest)).normalized()
    var back := across.cross(Vector3.UP).normalized()
    var up := back.cross(across).normalized()
    rig.basis = Basis(across, up, back).inverse() * rig.basis
    skeleton_in_view = global_transform.affine_inverse() * skeleton.global_transform
    var arm_center := skeleton_in_view * ((left_rest + right_rest) * 0.5)
    rig.position += arm_center_position - arm_center
    for node in rig.find_children("*", "MeshInstance3D", true, false):
        preload("res://scripts/weapons/arm_materials.gd").apply_to(node)
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if node.skin != null:
            node.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
    sample(0.0)

func _barrel_tip() -> Vector3:
    # The exported revolver's barrel points along its mesh-local +Z axis.
    var bounds := gun.get_aabb()
    var minimum := Vector3(INF, INF, INF)
    var maximum := Vector3(-INF, -INF, -INF)
    for surface in gun.mesh.get_surface_count():
        var arrays := gun.mesh.surface_get_arrays(surface)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        for vertex in vertices:
            if vertex.z >= bounds.end.z - 0.02:
                minimum = minimum.min(vertex)
                maximum = maximum.max(vertex)
    return Vector3((minimum.x + maximum.x) * 0.5, (minimum.y + maximum.y) * 0.5, bounds.end.z)

func sample(elapsed: float) -> void:
    clip_time = clampf(elapsed, 0.0, get_duration())
    animation.seek(clip_time, true)
    skeleton.force_update_all_bone_transforms()
    if attachment != null:
        attachment.transform = skeleton.get_bone_global_pose(attachment_bone_index)
        attachment.force_update_transform()

func get_duration() -> float:
    return animation.get_animation("shoot").length

func get_muzzle() -> Marker3D:
    return muzzle

func get_muzzle_flash() -> CPUParticles3D:
    return flash
