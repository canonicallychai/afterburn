extends Node3D


@export var rig_scale: float = 6.1875
@export var arm_center_position := Vector3(0.06, -0.27, 0.20)
@export var slide_tilt_degrees: float = 8.0
@export var sway_target_response: float = 8.0
@export var sway_stiffness: float = 65.0
@export var sway_damping: float = 11.0
@export var mouse_tilt_degrees: float = 8.0
@export var jump_dip_distance: float = 0.32
@export var fall_lift_distance: float = 0.24
@export var vertical_sway_stiffness: float = 80.0
@export var vertical_sway_damping: float = 12.0
var vertical_offset: float = 0.0
var vertical_velocity: float = 0.0
var pending_mouse_tilt: float = 0.0
var sway_target: float = 0.0
var sway_angle: float = 0.0
var sway_velocity: float = 0.0
@onready var rig: Node3D = $Rig
var animation: AnimationPlayer
var blade_mesh: MeshInstance3D
const IDLE_RIG := preload("res://katana idle.glb")
const SWING_RIG := preload("res://katana swing.glb")
const RETURN_RIG := preload("res://katana return.glb")
var idle_clip: StringName
var rest_transform: Transform3D
var swing_clip: Animation
var swinging: bool = false
var return_clip: Animation
var return_active: bool = false
var imported_bone_poses: Dictionary = {}

func _ready() -> void:
    var skeleton := rig.get_node("rig/Skeleton3D") as Skeleton3D
    animation = rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
    # Imported clips may omit constant channels; retain their original bone values.
    for bone_rig: Skeleton3D in rig.find_children("*", "Skeleton3D", true, false):
        var poses: Array[Transform3D] = []
        for bone in bone_rig.get_bone_count():
            poses.append(bone_rig.get_bone_pose(bone))
        imported_bone_poses[bone_rig] = poses
    rig.scale = Vector3.ONE * rig_scale
    var idle_animation := _load_rig_clip(IDLE_RIG)
    idle_animation.loop_mode = Animation.LOOP_LINEAR
    var idle_library := AnimationLibrary.new()
    idle_library.add_animation("loop", idle_animation)
    animation.add_animation_library("idle", idle_library)
    idle_clip = &"idle/loop"
    animation.play(idle_clip, 0.0)
    animation.advance(0.0)
    if skeleton != null:
        var left := skeleton.find_bone("DEF-upper_arm.L")
        var right := skeleton.find_bone("DEF-upper_arm.R")
        if left >= 0 and right >= 0:
            var left_rest := skeleton.get_bone_global_rest(left).origin
            var right_rest := skeleton.get_bone_global_rest(right).origin
            var skeleton_in_view := global_transform.affine_inverse() * skeleton.global_transform
            var across := (skeleton_in_view.basis * (right_rest - left_rest)).normalized()
            var back := across.cross(Vector3.UP).normalized()
            var up := back.cross(across).normalized()
            rig.basis = Basis(across, up, back).inverse() * rig.basis
            skeleton_in_view = global_transform.affine_inverse() * skeleton.global_transform
            rig.position += arm_center_position - skeleton_in_view * ((left_rest + right_rest) * 0.5)
    for node in rig.find_children("*", "MeshInstance3D", true, false):
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if node.name == "Cube":
            blade_mesh = node
        if node.skin != null:
            node.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
    rest_transform = rig.transform
    swing_clip = _load_rig_clip(SWING_RIG)
    var swing_library := AnimationLibrary.new()
    swing_library.add_animation("cut", swing_clip)
    animation.add_animation_library("swing", swing_library)
    return_clip = _load_rig_clip(RETURN_RIG)
    var return_library := AnimationLibrary.new()
    return_library.add_animation("recover", return_clip)
    animation.add_animation_library("return", return_library)
    animation.animation_finished.connect(_on_animation_finished)

func play_return() -> void:
    swinging = false
    return_active = true
    _reset_idle_sway()
    rig.transform = rest_transform
    animation.stop()
    _restore_imported_bone_poses()
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
    animation.play("return/recover", 0.0)
    animation.advance(0.0)

func _on_animation_finished(clip: StringName) -> void:
    if clip == &"return/recover" and return_active:
        play_idle()

func _load_rig_clip(scene: PackedScene) -> Animation:
    var source := scene.instantiate()
    var source_player := source.find_child("AnimationPlayer", true, false) as AnimationPlayer
    var combined := Animation.new()
    combined.length = 0.001
    # New exports contain separate arm and weapon actions and Blender helpers.
    # Merge actions, retaining only bone tracks present in the gameplay rig.
    for clip_name in source_player.get_animation_list():
        if clip_name == "RESET":
            continue
        var clip := source_player.get_animation(clip_name)
        combined.length = maxf(combined.length, clip.length)
        for track in clip.get_track_count():
            var path := clip.track_get_path(track)
            # Godot adds static tracks for the other action's skeleton; ignore them.
            if clip_name == "rigAction" and not str(path).begins_with("rig/"):
                continue
            if clip_name == "ArmatureAction" and not str(path).begins_with("Armature/"):
                continue
            var target := rig.get_node_or_null(NodePath(path.get_concatenated_names())) as Skeleton3D
            if target == null or path.get_subname_count() != 1 or target.find_bone(path.get_subname(0)) < 0:
                continue
            clip.copy_track(track, combined)
    source.free()
    return combined


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        pending_mouse_tilt += event.relative.x

func _process(delta: float) -> void:
    var holder := get_parent()
    var player := holder.get_parent().get_parent()
    var target := 0.0
    var idle: bool = not swinging and not return_active and not holder.gun_active and not holder.parry_active and not holder.parry_success_active
    if idle and player._has_movement_control():
        var mouse_rate: float = pending_mouse_tilt * player.mouse_sensitivity / maxf(delta, 0.000001)
        target = -clampf(mouse_rate / deg_to_rad(720.0), -1.0, 1.0) * deg_to_rad(mouse_tilt_degrees)
        if player.is_sliding:
            target += -Input.get_axis("move_left", "move_right") * deg_to_rad(slide_tilt_degrees)
    pending_mouse_tilt = 0.0
    if idle:
        _advance_idle_sway(target, delta)
        _advance_vertical_sway(player.velocity.y, player.is_on_floor(), delta)
    else:
        _reset_idle_sway()

func _advance_idle_sway(target: float, delta: float) -> void:
    # A softer spring than the camera's (100/12) trails it, then settles naturally.
    var remaining := minf(delta, 0.1)
    while remaining > 0.0:
        var step := minf(remaining, 1.0 / 120.0)
        sway_target = lerpf(sway_target, target, 1.0 - exp(-sway_target_response * step))
        sway_velocity += ((sway_target - sway_angle) * sway_stiffness - sway_velocity * sway_damping) * step
        sway_angle += sway_velocity * step
        remaining -= step
    rotation.z = sway_angle
    position.x = sway_angle * 0.18

func _advance_vertical_sway(upward_speed: float, grounded: bool, delta: float) -> void:
    var target := 0.0
    if not grounded:
        target = -clampf(upward_speed / 18.0, -1.0, 1.0) * (jump_dip_distance if upward_speed > 0.0 else fall_lift_distance)
    var remaining := minf(delta, 0.1)
    while remaining > 0.0:
        var step := minf(remaining, 1.0 / 120.0)
        vertical_velocity += ((target - vertical_offset) * vertical_sway_stiffness - vertical_velocity * vertical_sway_damping) * step
        vertical_offset += vertical_velocity * step
        remaining -= step
    position.y = vertical_offset

func _reset_idle_sway() -> void:
    sway_angle = 0.0
    sway_velocity = 0.0
    sway_target = 0.0
    rotation.z = 0.0
    position.x = 0.0
    vertical_offset = 0.0
    vertical_velocity = 0.0
    position.y = 0.0

func play_swing(index: int) -> void:
    return_active = false
    _reset_idle_sway()
    swinging = true
    rig.transform = rest_transform
    if index == 1:
        # Mirror orientation only; keep the same model origin as idle and swing one.
        rig.basis = Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3.BACK) * rest_transform.basis
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    animation.stop()
    _restore_imported_bone_poses()
    animation.play("swing/cut", 0.0)
    sample_swing(0.0)

func sample_swing(elapsed: float) -> void:
    animation.seek(clampf(elapsed, 0.0, 0.5) / 0.5 * swing_clip.length, true)


func play_idle() -> void:
    return_active = false
    swinging = false
    _reset_idle_sway()
    rig.transform = rest_transform
    animation.stop()
    _restore_imported_bone_poses()
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
    animation.play(idle_clip, 0.0)
    animation.advance(0.0)

func _restore_imported_bone_poses() -> void:
    for bone_rig: Skeleton3D in imported_bone_poses:
        var poses: Array = imported_bone_poses[bone_rig]
        for bone in poses.size():
            bone_rig.set_bone_pose(bone, poses[bone])
        bone_rig.force_update_all_bone_transforms()


func get_impact_point(source: Vector3) -> Vector3:
    if blade_mesh == null:
        return global_position
    var bounds := blade_mesh.get_aabb()
    var axis := bounds.get_longest_axis_index()
    var start := bounds.get_center()
    var end := start
    start[axis] = bounds.position[axis]
    end[axis] = bounds.end[axis]
    var camera := get_viewport().get_camera_3d()
    var destination := camera.global_position if camera != null else global_position
    return Geometry3D.get_closest_points_between_segments(source, destination, blade_mesh.to_global(start), blade_mesh.to_global(end))[1]
