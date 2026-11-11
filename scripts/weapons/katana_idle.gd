extends Node3D


@export var rig_scale: float = 6.1875
@export var arm_center_position := Vector3(0.06, -0.27, 0.20)
@export var parry_forward_distance: float = 0.75
@export var slide_tilt_degrees: float = 8.0
@export var slide_pose_rotation_degrees := Vector3(0.0, 65.0, 0.0)
@export var slide_pose_position := Vector3(-0.10, 0.0, 0.35)
@export var slide_pose_seconds: float = 0.25
@export var slide_hand_shake_distance := Vector3(0.007, 0.011, 0.005)
@export var slide_hand_shake_degrees := Vector3(0.3, 0.2, 0.4)
var slide_pose_weight: float = 0.0
var slide_pose_from: float = 0.0
var slide_pose_target: float = 0.0
var slide_pose_elapsed: float = 0.0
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
const IDLE_RIG := preload("res://assets/weapons/models/katana idle.glb")
const SWING_RIG := preload("res://assets/weapons/models/katana swing.glb")
const RETURN_RIG := preload("res://assets/weapons/models/katana return.glb")
const PARRY_RIG := preload("res://assets/weapons/models/katana parry.glb")
const PARRY_SUCCESS_RIG := preload("res://assets/weapons/models/katana parry success.glb")
const KATANA_MATERIALS := {
    "blade": preload("res://assets/weapons/materials/katana_blade.tres"),
    "blade glow": preload("res://assets/weapons/materials/katana_blade_glow.tres"),
    "primary color": preload("res://assets/weapons/materials/katana_primary.tres"),
    "handle": preload("res://assets/weapons/materials/katana_handle.tres"),
    "handle2": preload("res://assets/weapons/materials/katana_handle_secondary.tres"),
}
var parry_success_clip: Animation
var last_impact_edge := PackedVector3Array()
var parry_clip: Animation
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
        preload("res://scripts/weapons/arm_materials.gd").apply_to(node)
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if node.name == "Cube":
            blade_mesh = node
            for surface in node.mesh.get_surface_count():
                var imported: Material = node.mesh.surface_get_material(surface)
                if imported != null:
                    var material_name := imported.resource_name.to_lower().replace("_", " ")
                    if KATANA_MATERIALS.has(material_name):
                        node.set_surface_override_material(surface, KATANA_MATERIALS[material_name])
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
    parry_clip = _load_rig_clip(PARRY_RIG)
    parry_clip.loop_mode = Animation.LOOP_NONE
    var parry_library := AnimationLibrary.new()
    parry_library.add_animation("block", parry_clip)
    animation.add_animation_library("parry", parry_library)
    parry_success_clip = _load_rig_clip(PARRY_SUCCESS_RIG)
    parry_success_clip.loop_mode = Animation.LOOP_NONE
    parry_library.add_animation("success", parry_success_clip)
    animation.animation_finished.connect(_on_animation_finished)

func play_return() -> void:
    swinging = false
    return_active = true
    _reset_idle_sway(true)
    rig.transform = rest_transform
    animation.stop()
    _restore_imported_bone_poses()
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
    animation.play("return/recover", 0.0, return_clip.length / 0.5)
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
        _advance_slide_pose(player.is_sliding, delta)
    elif return_active and not holder.gun_active and not holder.parry_active and not holder.parry_success_active:
        _advance_slide_pose(player.is_sliding, delta)
    else:
        _reset_idle_sway()
    if not holder.gun_active:
        # Independent frequencies and phases keep the hands from tracking the camera shake.
        var t: float = player.slide_shake_phase * TAU
        var hand_motion: Vector3 = Vector3(
            sin(t * 0.79 + 2.3) * 0.85 + sin(t * 1.43 + 0.6) * 0.15,
            sin(t * 1.07 + 0.4) * 0.85 + sin(t * 1.81 + 2.7) * 0.15,
            sin(t * 0.67 + 1.8) * 0.85 + sin(t * 1.57 + 1.1) * 0.15
        ) * player.slide_shake_strength
        var hand_twist: Vector3 = Vector3(
            sin(t * 0.89 + 1.2), sin(t * 0.73 + 2.8), sin(t * 1.13 + 0.8)
        ) * player.slide_shake_strength
        position += hand_motion * slide_hand_shake_distance
        rotation += hand_twist * slide_hand_shake_degrees * (PI / 180.0)

func _advance_slide_pose(sliding: bool, delta: float) -> void:
    var target := 1.0 if sliding else 0.0
    if target != slide_pose_target:
        slide_pose_from = slide_pose_weight
        slide_pose_target = target
        slide_pose_elapsed = 0.0
    slide_pose_elapsed = minf(slide_pose_elapsed + delta, maxf(slide_pose_seconds, 0.001))
    var progress := smoothstep(0.0, maxf(slide_pose_seconds, 0.001), slide_pose_elapsed)
    slide_pose_weight = lerpf(slide_pose_from, slide_pose_target, progress)
    _apply_slide_pose()

func _apply_slide_pose() -> void:
    var pose := slide_pose_rotation_degrees * (PI / 180.0) * slide_pose_weight
    rotation = Vector3(pose.x, pose.y, sway_angle + pose.z)
    position = Vector3(sway_angle * 0.18, vertical_offset, 0.0) + slide_pose_position * slide_pose_weight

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

func _reset_idle_sway(preserve_slide_pose: bool = false) -> void:
    if not preserve_slide_pose:
        slide_pose_weight = 0.0
        slide_pose_from = 0.0
        slide_pose_target = 0.0
        slide_pose_elapsed = 0.0
    sway_angle = 0.0
    sway_velocity = 0.0
    sway_target = 0.0
    rotation = Vector3.ZERO
    position.x = 0.0
    vertical_offset = 0.0
    vertical_velocity = 0.0
    position.y = 0.0
    _apply_slide_pose()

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

func play_parry() -> void:
    swinging = false
    return_active = false
    _reset_idle_sway()
    rig.transform = rest_transform
    animation.stop()
    _restore_imported_bone_poses()
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    animation.play("parry/block", 0.0)
    sample_parry(0.0)

func play_parry_success() -> void:
    swinging = false
    return_active = false
    _reset_idle_sway()
    rig.transform = rest_transform
    animation.stop()
    _restore_imported_bone_poses()
    animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    animation.play("parry/success", 0.0)
    sample_parry_success(0.0)

func sample_parry_success(progress: float) -> void:
    animation.seek(clampf(progress, 0.0, 1.0) * parry_success_clip.length, true)
    rig.transform = rest_transform
    rig.position.z -= parry_forward_distance * (1.0 - smoothstep(0.7, 1.0, progress))

func sample_parry(progress: float) -> void:
    var holder := get_parent()
    var elapsed: float = clampf(progress, 0.0, 1.0) * holder.PARRY_SECONDS
    var recovery_start := 26.0 / 60.0
    var clip_time := elapsed if elapsed <= recovery_start else recovery_start + (elapsed - recovery_start) * 2.0
    animation.seek(minf(clip_time, parry_clip.length), true)
    var reach := smoothstep(0.0, holder.PARRY_STARTUP / holder.PARRY_SECONDS, progress) * (1.0 - smoothstep(holder.PARRY_WINDOW / holder.PARRY_SECONDS, 1.0, progress))
    rig.transform = rest_transform
    rig.position.z -= parry_forward_distance * reach

func sample_swing(elapsed: float) -> void:
    animation.seek(clampf(elapsed, 0.0, 0.5) / 0.5 * swing_clip.length, true)


func play_idle() -> void:
    return_active = false
    swinging = false
    _reset_idle_sway(true)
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
    var camera := get_viewport().get_camera_3d()
    var destination := camera.global_position if camera != null else global_position
    # Surface 1 is the steel blade; the other surfaces include the grip and guard.
    var arrays := blade_mesh.mesh.surface_get_arrays(1)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
    var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var skeleton := blade_mesh.get_node(blade_mesh.skeleton) as Skeleton3D
    skeleton.force_update_all_bone_transforms()
    var skin := blade_mesh.skin
    var poses: Array[Transform3D] = []
    for bind in skin.get_bind_count():
        var bone := skin.get_bind_bone(bind)
        if bone < 0:
            bone = skeleton.find_bone(skin.get_bind_name(bind))
        poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
    var posed := PackedVector3Array()
    var influences := bones.size() / vertices.size()
    for vertex in vertices.size():
        var point := Vector3.ZERO
        for influence in influences:
            var offset: int = vertex * influences + influence
            point += (poses[bones[offset]] * vertices[vertex]) * weights[offset]
        posed.append(point)
    var nearest := global_position
    var distance := INF
    for triangle in range(0, indices.size(), 3):
        for edge in 3:
            var ia := indices[triangle + edge]
            var ib := indices[triangle + (edge + 1) % 3]
            # The sharpened rim converges at local X=0; exclude broad faces and spine.
            if absf(vertices[ia].x) > 0.00001 or absf(vertices[ib].x) > 0.00001:
                continue
            var a := posed[ia]
            var b := posed[ib]
            var points := Geometry3D.get_closest_points_between_segments(source, destination, a, b)
            var separation := points[0].distance_squared_to(points[1])
            if separation < distance:
                distance = separation
                nearest = points[1]
                last_impact_edge = PackedVector3Array([a, b])
    return nearest
