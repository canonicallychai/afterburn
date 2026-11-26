extends Node3D
## Shared third-person representation. Local ownership only changes visuals.
@export var locally_controlled: bool = false
@export var character_height: float = 1.95
@export var eye_height: float = 1.65
const LOCAL_BODY_LAYER := 1 << 12
const REMOTE_BODY_LAYER := 1 << 13
const MODEL := preload("res://assets/characters/player/playercharacter.glb")
var model: Node3D
var fitted_bounds: AABB
var fitted_eye_height: float
var head_bounds: Array[AABB] = []
@export var aim_response: float = 16.0
@export var max_aim_pitch_degrees: float = 65.0
var skeleton: Skeleton3D
var aim_pitch: float = 0.0
var aim_bones: Array[int] = []
var aim_weights: Array[float] = []
var base_rotations: Array[Quaternion] = []
var shoulder_root: int = -1
var shoulder_base: Transform3D
var chest_base: Transform3D
@export var locomotion_response: float = 14.0
@export var max_run_cycles_per_second: float = 3.5
@export var stride_height_ratio: float = 0.5
@export var foot_lift_height_ratio: float = 0.10
var locomotion_weight: float = 0.0
var locomotion_phase: float = 0.0
var locomotion_direction := Vector3.FORWARD
var locomotion_model_base := Vector3.ZERO
var locomotion_legs: Array[Dictionary] = []
@export var idle_breath_cycles_per_second: float = 0.28
@export var idle_sway_height_ratio: float = 0.006
var idle_phase: float = 0.0
var idle_weight: float = 0.0
@export var jump_pose_response: float = 18.0
@export var jump_tuck_height_ratio: float = 0.25
@export var landing_duration: float = 0.30
var air_weight: float = 0.0
var jump_rise: float = 0.0
var landing_time: float = 0.0
var landing_strength: float = 0.0
var landing_compression: float = 0.0
var was_airborne: bool = false
var last_fall_speed: float = 0.0
@export var slide_pose_response: float = 16.0
@export var slide_drop_height_ratio: float = 0.53
var slide_weight: float = 0.0
var slide_direction := Vector3.FORWARD
@export var dash_lean_degrees: float = 38.0
@export var dash_pose_response: float = 32.0
var dash_weight: float = 0.0
var dash_pose_direction := Vector3.FORWARD
var katana_reference: Node3D
var katana_reference_rig: Skeleton3D
var katana_reference_animation: AnimationPlayer
var katana_arm_bones: Array[Vector2i] = []
var katana_arm_base_poses: Dictionary = {}
var left_arm_idle_reference: Dictionary = {}
var katana_attachment: BoneAttachment3D
var katana_hold_time: float = 0.0
var sword_swing_active: bool = false
var sword_swing_elapsed: float = 0.0
var sword_swing_index: int = 0
var sword_swing_weight: float = 0.0
var sword_body_twist: float = 0.0
var sword_swing_poses: Dictionary = {}
var sword_shoulder_angles := Vector3.ZERO
var sword_body_lean: float = 0.0
var sword_shoulder_bases: Dictionary = {}
var parry_active: bool = false
var parry_success: bool = false
var parry_elapsed: float = 0.0
var parry_weight: float = 0.0
var parry_body_twist: float = 0.0
var parry_body_lean: float = 0.0
var parry_shoulder_angles := Vector3.ZERO
var parry_arm_poses: Dictionary = {}
var gun_pose: Node3D
@export var turn_threshold_degrees: float = 28.0
@export var turn_step_seconds: float = 0.23
@export var instant_turn_angle_degrees: float = 90.0
var lower_body_yaw: float = 0.0
var large_turn_remaining: float = 0.0
var large_turn_velocity: float = 0.0
var turn_aim_twist: float = 0.0
var turn_initialized: bool = false
var turn_planted: bool = false
var turn_step_active: bool = false
var turn_step_elapsed: float = 0.0
var turn_step_leg: int = 0
var turn_steps_remaining: int = 0
var turn_start_yaw: float = 0.0
var turn_target_yaw: float = 0.0
var turn_foot_start := Vector3.ZERO
var turn_foot_target := Vector3.ZERO
var turn_foot_start_yaw: float = 0.0
var turn_feet: Array[Vector3] = []
var turn_foot_yaws: Array[float] = []
var turn_step_lift: float = 0.0

func _configure_aim() -> void:
    var rigs := model.find_children("*", "Skeleton3D", true, false)
    if rigs.is_empty():
        return
    skeleton = rigs[0]
    # Use deform bones: Blender's control constraints are not evaluated in Godot.
    var names := ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-spine.004", "DEF-spine.005", "DEF-spine.006"]
    var weights := [0.16, 0.24, 0.20, 0.15, 0.15, 0.10]
    for i in range(names.size()):
        var bone := skeleton.find_bone(names[i])
        if bone >= 0:
            aim_bones.append(bone)
            aim_weights.append(weights[i])
            base_rotations.append(skeleton.get_bone_pose_rotation(bone))
    # This Rigify export puts shoulders on a separate control branch.
    # Move that branch with the chest so arms remain connected to the torso.
    shoulder_root = skeleton.find_bone("ORG-spine.003")
    var chest := skeleton.find_bone("DEF-spine.003")
    if shoulder_root >= 0 and chest >= 0:
        shoulder_base = skeleton.get_bone_global_pose(shoulder_root)
        chest_base = skeleton.get_bone_global_pose(chest)

func update_aim(pitch: float, world_right: Vector3, delta: float) -> void:
    if skeleton == null or aim_bones.is_empty():
        return
    var limit := deg_to_rad(max_aim_pitch_degrees)
    aim_pitch = lerpf(aim_pitch, clampf(pitch, -limit, limit), 1.0 - exp(-aim_response * delta))
    # Body yaw is inherited from the mouse-controlled player root. Express pitch
    # around the camera's right axis, accounting for the imported rig orientation.
    var rig_right := (skeleton.global_basis.inverse() * world_right).normalized()
    for i in range(aim_bones.size()):
        var bone := aim_bones[i]
        var bone_right := (skeleton.get_bone_global_rest(bone).basis.inverse() * rig_right).normalized()
        var breath_pitch := deg_to_rad(1.5) * sin(idle_phase) * idle_weight
        var jump_pitch := deg_to_rad(lerpf(-5.0, 11.0, jump_rise)) * air_weight + deg_to_rad(10.0) * landing_compression
        var slide_pitch := deg_to_rad(-24.0) * slide_weight
        var dash_pitch := deg_to_rad(dash_lean_degrees) * dash_pose_direction.z * dash_weight
        var rig_forward := (skeleton.global_basis.inverse() * -global_basis.z).normalized()
        var bone_forward := (skeleton.get_bone_global_rest(bone).basis.inverse() * rig_forward).normalized()
        var dash_roll := Quaternion(bone_forward, deg_to_rad(34.0) * dash_pose_direction.x * dash_weight * aim_weights[i])
        var bone_up := (skeleton.get_bone_global_rest(bone).basis.inverse() * (skeleton.global_basis.inverse() * Vector3.UP).normalized()).normalized()
        var twist := Quaternion(bone_up, (turn_aim_twist + sword_body_twist + parry_body_twist) * aim_weights[i])
        var gun_lean: float = gun_pose.body_lean if gun_pose != null else 0.0
        skeleton.set_bone_pose_rotation(bone, base_rotations[i] * twist * dash_roll * Quaternion(bone_right, (aim_pitch + breath_pitch + jump_pitch + slide_pitch + dash_pitch + sword_body_lean + parry_body_lean + gun_lean) * aim_weights[i]))
    if shoulder_root >= 0:
        var chest := skeleton.find_bone("DEF-spine.003")
        var chest_delta := skeleton.get_bone_global_pose(chest) * chest_base.affine_inverse()
        skeleton.set_bone_global_pose(shoulder_root, chest_delta * shoulder_base)
    _update_katana_hold(delta)


func _ready() -> void:
    model = MODEL.instantiate()
    add_child(model)
    var bounds: Array[AABB] = []
    _collect_bounds(model, Transform3D.IDENTITY, bounds)
    if not bounds.is_empty():
        var combined: AABB = bounds[0]
        for box in bounds.slice(1):
            combined = combined.merge(box)
        var factor := character_height / maxf(combined.size.y, 0.001)
        if not head_bounds.is_empty():
            var head: AABB = head_bounds[0]
            var source_eye := head.position.y + head.size.y * 0.65
            factor = eye_height / maxf(source_eye - combined.position.y, 0.001)
            fitted_eye_height = (source_eye - combined.position.y) * factor
        model.scale = Vector3.ONE * factor
        model.position = -Vector3(combined.get_center().x, combined.position.y, combined.get_center().z) * factor
        fitted_bounds = AABB(Vector3(-combined.size.x * factor / 2.0, 0, -combined.size.z * factor / 2.0), combined.size * factor)
    # Correct the imported mesh facing without rotating either POV or player body.
    model.rotate_y(PI)
    model.position = model.position.rotated(Vector3.UP, PI)
    _configure_aim()
    _configure_locomotion()
    _configure_katana_hold()
    gun_pose = preload("res://scripts/player/animation/world_gun_pose.gd").new()
    add_child(gun_pose)
    gun_pose.setup(self)
    set_local_owner(locally_controlled)

func set_local_owner(is_local: bool) -> void:
    locally_controlled = is_local
    # Both bodies exist in the shared world; each camera excludes its own body.
    visible = true
    set_body_layer(LOCAL_BODY_LAYER if is_local else REMOTE_BODY_LAYER)

func set_body_layer(body_layer: int) -> void:
    for mesh in find_children("*", "MeshInstance3D", true, false):
        mesh.layers = body_layer

func _collect_bounds(node: Node, parent_transform: Transform3D, result: Array[AABB]) -> void:
    var accumulated := parent_transform
    if node is Node3D:
        accumulated = parent_transform * node.transform
    if node is MeshInstance3D and node.mesh != null:
        var box: AABB = accumulated * node.get_aabb()
        result.append(box)
        if str(node.name).ends_with("Head"):
            head_bounds.append(box)
    for child in node.get_children():
        _collect_bounds(child, accumulated, result)

# Instance overrides preserve imported materials and camera-owned viewmodels.
var team_monochrome: bool = false
var original_materials: Dictionary = {}
static var monochrome_materials: Dictionary = {}
static var grayscale_textures: Dictionary = {}

func set_team_monochrome(enabled: bool) -> void:
    team_monochrome = enabled
    for mesh in model.find_children("*", "MeshInstance3D", true, false):
        for surface in range(mesh.mesh.get_surface_count()):
            var key := "%d:%d" % [mesh.get_instance_id(), surface]
            if not original_materials.has(key):
                original_materials[key] = mesh.get_active_material(surface)
            var original: Material = original_materials[key]
            mesh.set_surface_override_material(surface, _monochrome_material(original) if enabled else original)

func _monochrome_material(original: Material) -> Material:
    var key := original.get_instance_id() if original != null else 0
    if monochrome_materials.has(key):
        return monochrome_materials[key]
    var tinted: BaseMaterial3D
    if original is BaseMaterial3D:
        tinted = original.duplicate()
    else:
        tinted = StandardMaterial3D.new()
    # Desaturate copies without changing source textures or viewmodel materials.
    if tinted.albedo_texture != null:
        tinted.albedo_texture = _grayscale_texture(tinted.albedo_texture)
    var brightness := tinted.albedo_color.get_luminance()
    tinted.albedo_color = Color(brightness, brightness, brightness, tinted.albedo_color.a)
    if tinted.emission_enabled:
        var emission_brightness := tinted.emission.get_luminance()
        tinted.emission = Color(emission_brightness, emission_brightness, emission_brightness)
        if tinted.emission_texture != null:
            tinted.emission_texture = _grayscale_texture(tinted.emission_texture)
    monochrome_materials[key] = tinted
    return tinted

var team_tint := Color.WHITE
static var tinted_materials: Dictionary = {}

## Grayscale copies multiplied by `tint`, used to mark campaign enemy types.
## White restores the imported materials. Copies are shared between bodies.
func set_team_tint(tint: Color) -> void:
    team_tint = tint
    team_monochrome = false
    for mesh in model.find_children("*", "MeshInstance3D", true, false):
        for surface in range(mesh.mesh.get_surface_count()):
            var key := "%d:%d" % [mesh.get_instance_id(), surface]
            if not original_materials.has(key):
                original_materials[key] = mesh.get_active_material(surface)
            var original: Material = original_materials[key]
            mesh.set_surface_override_material(surface, original if tint == Color.WHITE else _tinted_material(original, tint))

func _tinted_material(original: Material, tint: Color) -> Material:
    var key := "%d:%s" % [original.get_instance_id() if original != null else 0, tint.to_html()]
    if tinted_materials.has(key):
        return tinted_materials[key]
    var tinted := (_monochrome_material(original) as BaseMaterial3D).duplicate() as BaseMaterial3D
    var base := tinted.albedo_color
    tinted.albedo_color = Color(base.r * tint.r, base.g * tint.g, base.b * tint.b, base.a)
    if tinted.emission_enabled:
        tinted.emission = Color(tinted.emission.r * tint.r, tinted.emission.g * tint.g, tinted.emission.b * tint.b)
    tinted_materials[key] = tinted
    return tinted

func _grayscale_texture(source: Texture2D) -> Texture2D:
    var key := source.get_instance_id()
    if not grayscale_textures.has(key):
        var image := source.get_image()
        if image.is_compressed():
            image.decompress()
        image.convert(Image.FORMAT_RGBA8)
        image.adjust_bcs(1.0, 1.0, 0.0)
        grayscale_textures[key] = ImageTexture.create_from_image(image)
    return grayscale_textures[key]

func get_main_body_bounds() -> AABB:
    # Exclude arms, gloves, hair, and headphones from a locomotion capsule fit.
    var boxes: Array[AABB] = []
    for mesh in model.find_children("*", "MeshInstance3D", true, false):
        var title := str(mesh.name).to_lower()
        if "torso" in title or "boot" in title or "jacket" in title or title.ends_with("head"):
            boxes.append(global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb())
    if boxes.is_empty():
        return fitted_bounds
    var result := boxes[0]
    for box in boxes.slice(1):
        result = result.merge(box)
    return result

func _configure_locomotion() -> void:
    locomotion_model_base = model.position
    if skeleton == null:
        return
    var frame := global_transform.affine_inverse() * skeleton.global_transform
    for suffix in ["L", "R"]:
        var hip := skeleton.find_bone("DEF-thigh." + suffix)
        var knee := skeleton.find_bone("DEF-shin." + suffix)
        var foot := skeleton.find_bone("DEF-foot." + suffix)
        if hip < 0 or knee < 0 or foot < 0:
            continue
        var hip_base := skeleton.get_bone_global_pose(hip)
        var knee_base := skeleton.get_bone_global_pose(knee)
        var foot_base := skeleton.get_bone_global_pose(foot)
        locomotion_legs.append({
            "hip": hip, "knee": knee, "foot": foot,
            "hip_base": hip_base, "knee_base": knee_base, "foot_base": foot_base,
            "hip_pose": skeleton.get_bone_pose(hip),
            "knee_pose": skeleton.get_bone_pose(knee),
            "foot_pose": skeleton.get_bone_pose(foot),
            "ankle": frame * foot_base.origin,
            "upper_length": hip_base.origin.distance_to(knee_base.origin),
            "lower_length": knee_base.origin.distance_to(foot_base.origin),
            "phase_offset": 0.0 if suffix == "L" else PI,
        })

func reset_turn_in_place(facing_yaw: float) -> void:
    lower_body_yaw = facing_yaw
    large_turn_remaining = 0.0
    large_turn_velocity = 0.0
    rotation.y = 0.0
    turn_aim_twist = 0.0
    turn_initialized = true
    turn_planted = false
    turn_step_active = false
    turn_steps_remaining = 0
    turn_step_lift = 0.0

func update_turn_in_place(facing_yaw: float, speed: float, grounded: bool, sliding: bool, enabled: bool, delta: float) -> void:
    if not turn_initialized:
        reset_turn_in_place(facing_yaw)
    var standing := grounded and not sliding and enabled and speed < 0.25
    if standing and absf(angle_difference(lower_body_yaw, facing_yaw)) >= deg_to_rad(maxf(instant_turn_angle_degrees, turn_threshold_degrees + 1.0)):
        var error := angle_difference(lower_body_yaw, facing_yaw)
        large_turn_remaining = angle_difference(turn_target_yaw, facing_yaw) if turn_step_active else error - signf(error) * deg_to_rad(turn_threshold_degrees + 1.0)
    if standing and absf(large_turn_remaining) > 0.0001:
        # Critically damp the extra rotation: ease in and settle without a snap
        # or spring rebound, independently of the currently playing footstep.
        var response := 25.0
        var decay := exp(-response * delta)
        var next_remaining := (large_turn_remaining + (response * large_turn_remaining - large_turn_velocity) * delta) * decay
        large_turn_velocity = (large_turn_velocity + response * (response * large_turn_remaining - large_turn_velocity) * delta) * decay
        _layer_large_turn(large_turn_remaining - next_remaining)
        large_turn_remaining = next_remaining
    elif not standing:
        large_turn_remaining = 0.0
        large_turn_velocity = 0.0
    if not standing:
        turn_planted = false
        turn_step_active = false
        turn_steps_remaining = 0
        turn_step_lift = 0.0
        lower_body_yaw = lerp_angle(lower_body_yaw, facing_yaw, 1.0 - exp(-18.0 * delta))
    else:
        if not turn_planted:
            turn_feet.clear()
            turn_foot_yaws.clear()
            for leg in locomotion_legs:
                turn_feet.append(global_transform * Vector3(leg["ankle"]))
                turn_foot_yaws.append(lower_body_yaw)
            turn_planted = true
        var error := angle_difference(lower_body_yaw, facing_yaw)
        if not turn_step_active and absf(error) > deg_to_rad(turn_threshold_degrees):
            turn_target_yaw = lower_body_yaw + clampf(error, -deg_to_rad(75.0), deg_to_rad(75.0))
            turn_steps_remaining = 2
            turn_step_leg = 0 if error > 0.0 else 1
            _begin_turn_step()
        if turn_step_active:
            # The large-turn layer rotates the complete pose and its foot
            # anchors together. Once it settles, finish the ongoing step toward
            # the latest aim instead of an angle captured before the fast turn.
            if absf(large_turn_remaining) < deg_to_rad(1.0):
                turn_target_yaw = lerp_angle(turn_target_yaw, facing_yaw, 1.0 - exp(-14.0 * delta))
                var ankle: Vector3 = locomotion_legs[turn_step_leg]["ankle"]
                turn_foot_target = global_position + ankle.rotated(Vector3.UP, turn_target_yaw)
            turn_step_elapsed = minf(turn_step_elapsed + delta, turn_step_seconds)
            var progress := turn_step_elapsed / turn_step_seconds
            var ease := smoothstep(0.0, 1.0, progress)
            lower_body_yaw = lerp_angle(turn_start_yaw, turn_target_yaw, ease)
            turn_feet[turn_step_leg] = turn_foot_start.lerp(turn_foot_target, ease)
            turn_step_lift = sin(PI * progress) * fitted_bounds.size.y * 0.065
            turn_foot_yaws[turn_step_leg] = lerp_angle(turn_foot_start_yaw, turn_target_yaw, ease)
            if progress >= 1.0:
                turn_steps_remaining -= 1
                turn_step_active = false
                turn_step_lift = 0.0
                if turn_steps_remaining > 0:
                    turn_step_leg = 1 - turn_step_leg
                    _begin_turn_step()
    rotation.y = angle_difference(facing_yaw, lower_body_yaw)
    turn_aim_twist = clampf(angle_difference(lower_body_yaw, facing_yaw), -deg_to_rad(85.0), deg_to_rad(85.0))

func _layer_large_turn(offset: float) -> void:
    # Rotate the animation frame as a whole; preserve the current step phase,
    # foot lift, and remaining catch-up rather than restarting the gait.
    lower_body_yaw += offset
    turn_start_yaw += offset
    turn_target_yaw += offset
    for i in range(turn_feet.size()):
        turn_feet[i] = global_position + (turn_feet[i] - global_position).rotated(Vector3.UP, offset)
        turn_foot_yaws[i] += offset
    turn_foot_start = global_position + (turn_foot_start - global_position).rotated(Vector3.UP, offset)
    turn_foot_target = global_position + (turn_foot_target - global_position).rotated(Vector3.UP, offset)
    rotation.y += offset

func _begin_turn_step() -> void:
    turn_step_active = true
    turn_step_elapsed = 0.0
    turn_start_yaw = lower_body_yaw
    turn_foot_start = turn_feet[turn_step_leg]
    turn_foot_start_yaw = turn_foot_yaws[turn_step_leg]
    var ankle: Vector3 = locomotion_legs[turn_step_leg]["ankle"]
    turn_foot_target = global_position + ankle.rotated(Vector3.UP, turn_target_yaw)

func update_locomotion(local_velocity: Vector3, grounded: bool, sliding: bool, delta: float, animation_enabled: bool = true, dashing: bool = false, dash_motion: Vector3 = Vector3.ZERO) -> void:
    if skeleton == null or locomotion_legs.is_empty():
        return
    var horizontal := Vector3(local_velocity.x, 0.0, local_velocity.z)
    var speed := horizontal.length()
    var height := maxf(fitted_bounds.size.y, 0.1)
    var target := clampf(speed / (height * 3.0), 0.0, 1.0) if grounded and not sliding and not dashing and animation_enabled and speed > 0.12 else 0.0
    var blend := 1.0 - exp(-locomotion_response * delta)
    var dash_target := 1.0 if dashing and animation_enabled else 0.0
    dash_weight = lerpf(dash_weight, dash_target, 1.0 - exp(-(dash_pose_response if dash_target > 0.0 else 16.0) * delta))
    if dash_weight < 0.001: dash_weight = 0.0
    if dash_target > 0.0:
        var motion := dash_motion if not dash_motion.is_zero_approx() else local_velocity
        var dash_horizontal := Vector3(motion.x, 0.0, motion.z)
        if dash_horizontal.length_squared() > 0.01:
            var direction_angle := lerp_angle(atan2(dash_pose_direction.x, -dash_pose_direction.z), atan2(dash_horizontal.x, -dash_horizontal.z), 1.0 - exp(-35.0 * delta))
            dash_pose_direction = Vector3(sin(direction_angle), 0.0, -cos(direction_angle))
    var slide_target := 1.0 if sliding and animation_enabled else 0.0
    slide_weight = lerpf(slide_weight, slide_target, 1.0 - exp(-slide_pose_response * delta))
    if slide_weight < 0.001: slide_weight = 0.0
    if sliding and speed > 0.12:
        var pose_direction := horizontal.normalized()
        if pose_direction.z > 0.0:
            pose_direction.z = -pose_direction.z
        slide_direction = slide_direction.lerp(pose_direction, blend).normalized()
    var airborne := not grounded and not sliding and not dashing and animation_enabled
    if grounded and was_airborne:
        landing_time = landing_duration
        landing_strength = clampf(last_fall_speed / 18.0, 0.25, 1.0)
    was_airborne = airborne
    if airborne:
        last_fall_speed = maxf(-local_velocity.y, 0.0)
        landing_time = 0.0
    air_weight = lerpf(air_weight, 1.0 if airborne else 0.0, 1.0 - exp(-jump_pose_response * delta))
    if air_weight < 0.001: air_weight = 0.0
    jump_rise = lerpf(jump_rise, smoothstep(-2.0, 8.0, local_velocity.y), blend)
    landing_time = maxf(landing_time - delta, 0.0) if animation_enabled and not sliding else 0.0
    var landing_progress := 1.0 - landing_time / maxf(landing_duration, 0.001)
    # Fast impact, then a longer recovery; zero at both endpoints.
    landing_compression = sin(PI * pow(landing_progress, 0.45)) * landing_strength if landing_time > 0.0 else 0.0
    locomotion_weight = lerpf(locomotion_weight, target, blend)
    idle_phase = fposmod(idle_phase + TAU * idle_breath_cycles_per_second * delta, TAU)
    var idle_target := (1.0 - smoothstep(0.12, height * 1.2, speed)) if grounded and not sliding and not dashing and animation_enabled else 0.0
    idle_weight = lerpf(idle_weight, idle_target, blend)
    if idle_weight < 0.001:
        idle_weight = 0.0
    if speed > 0.12 and target > 0.0:
        locomotion_direction = locomotion_direction.lerp(horizontal / speed, blend)
    for leg in locomotion_legs:
        skeleton.set_bone_pose(leg["hip"], leg["hip_pose"])
        skeleton.set_bone_pose(leg["knee"], leg["knee_pose"])
        skeleton.set_bone_pose(leg["foot"], leg["foot_pose"])
    if locomotion_weight < 0.001:
        locomotion_weight = 0.0
    if locomotion_weight == 0.0 and idle_weight == 0.0 and air_weight == 0.0 and landing_compression == 0.0 and slide_weight == 0.0 and dash_weight == 0.0:
        model.position = locomotion_model_base
        return
    var frequency := minf(speed / (height * 1.2), max_run_cycles_per_second)
    if target > 0.0:
        locomotion_phase = fposmod(locomotion_phase + TAU * frequency * delta, TAU)
    # Subtle visual hip dip; gameplay capsule and first-person camera are untouched.
    model.position = locomotion_model_base - Vector3.UP * height * 0.012 * locomotion_weight * (0.5 + 0.5 * cos(locomotion_phase * 2.0))
    # Shift the body gently over planted feet. The same leg solver blends idle
    # and strides, so changing states never replaces the pose abruptly.
    model.position += Vector3(
        sin(idle_phase) * height * idle_sway_height_ratio,
        -(0.5 + 0.5 * sin(idle_phase)) * height * 0.004,
        0.0
    ) * idle_weight * (1.0 - locomotion_weight)
    model.position.y -= height * 0.085 * landing_compression
    model.position.y -= height * 0.012 * (turn_step_lift / maxf(height * 0.065, 0.001))
    model.position += (Vector3.DOWN * height * slide_drop_height_ratio - slide_direction * height * 0.06) * slide_weight
    model.position += (dash_pose_direction * height * 0.025 - Vector3.UP * height * 0.045) * dash_weight
    var frame := global_transform.affine_inverse() * skeleton.global_transform
    var stance_fraction := 0.55
    var stride := minf(speed / maxf(frequency, 0.01) * stance_fraction, height * stride_height_ratio)
    var direction := locomotion_direction.normalized() if not locomotion_direction.is_zero_approx() else Vector3.FORWARD
    # Side steps stay narrower than forward strides to keep the legs readable.
    var travel_direction := Vector3(direction.x * 0.65, 0.0, direction.z)
    for leg in locomotion_legs:
        var phase := fposmod(locomotion_phase + float(leg["phase_offset"]), TAU) / TAU
        var travel: float
        var lift := 0.0
        if phase < stance_fraction:
            travel = lerpf(0.5, -0.5, phase / stance_fraction)
        else:
            var swing := (phase - stance_fraction) / (1.0 - stance_fraction)
            travel = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, swing))
            lift = sin(swing * PI) * height * foot_lift_height_ratio
        var ankle: Vector3 = leg["ankle"]
        var target_ankle := ankle + (travel_direction * travel * stride + Vector3.UP * lift) * locomotion_weight
        # A leading knee and trailing leg create a readable action silhouette.
        # Release the tuck around the apex to reach toward the landing.
        var lead := 1.0 if float(leg["phase_offset"]) == 0.0 else 0.25
        var air_offset := Vector3(
            signf(ankle.x) * height * 0.025,
            height * lerpf(0.025 * lead, jump_tuck_height_ratio * lead * 1.25, jump_rise),
            height * lerpf(-0.045 if lead == 1.0 else 0.055, 0.12 * lead, jump_rise)
        )
        target_ankle = target_ankle.lerp(ankle + air_offset, air_weight)
        # Seated slide: both boots reach forward, with one knee slightly bent.
        # The leading leg reaches full extension with its toes pointing upward.
        var slide_lead := float(leg["phase_offset"]) == 0.0
        var knee_pole := Vector3.FORWARD
        var slide_ankle := ankle + slide_direction * height * (0.45 if slide_lead else 0.33)
        slide_ankle.x += signf(ankle.x) * height * 0.045
        slide_ankle.y += height * 0.005
        if slide_lead:
            var hip_base: Transform3D = leg["hip_base"]
            var hip_position := frame * hip_base.origin
            var reach := (float(leg["upper_length"]) + float(leg["lower_length"])) * frame.basis.get_scale().x
            var extended_direction := slide_direction * reach
            extended_direction.y = height * 0.08 - hip_position.y
            slide_ankle = hip_position + extended_direction.normalized() * reach
        else:
            # Raised knee silhouette: thigh climbs from the seated hip, shin
            # drops toward the forward planted boot (rather than folding sideways).
            var hip_base: Transform3D = leg["hip_base"]
            var hip_position := frame * hip_base.origin
            slide_ankle = hip_position + slide_direction * height * 0.40
            slide_ankle.y = ankle.y
            knee_pole = knee_pole.lerp(Vector3.UP, slide_weight).normalized()
        target_ankle = target_ankle.lerp(slide_ankle, slide_weight)
        # Staggered trailing legs make the burst readable in every direction,
        # rather than rapidly cycling the running gait at dash speed.
        var dash_trail := 0.12 if slide_lead else 0.23
        var dash_lift := 0.06 if slide_lead else 0.13
        var dash_ankle := ankle - dash_pose_direction * height * dash_trail + Vector3.UP * height * dash_lift
        target_ankle = target_ankle.lerp(dash_ankle, dash_weight)
        # Keep lateral steps on their own side of the body instead of crossing feet.
        if ankle.x < 0.0:
            target_ankle.x = minf(target_ankle.x, ankle.x * 0.35)
        else:
            target_ankle.x = maxf(target_ankle.x, ankle.x * 0.35)
        var leg_index := 0 if float(leg["phase_offset"]) == 0.0 else 1
        if turn_planted:
            var planted := turn_feet[leg_index]
            if turn_step_active and leg_index == turn_step_leg:
                planted.y += turn_step_lift
            target_ankle = global_transform.affine_inverse() * planted
        _pose_leg(leg, frame.affine_inverse() * target_ankle, (frame.basis.inverse() * knee_pole).normalized(), slide_weight if slide_lead else 0.0)
        if turn_planted:
            var planted_foot := skeleton.get_bone_global_pose(leg["foot"])
            var foot_base: Transform3D = leg["foot_base"]
            var foot_turn := Basis(Vector3.UP, angle_difference(lower_body_yaw, turn_foot_yaws[leg_index]))
            planted_foot.basis = frame.basis.inverse() * foot_turn * frame.basis * foot_base.basis
            skeleton.set_bone_global_pose(leg["foot"], planted_foot)
        if slide_weight > 0.0:
            # Preserve the authored ankle angle on both slide legs.
            var knee_base: Transform3D = leg["knee_base"]
            var foot_base: Transform3D = leg["foot_base"]
            var knee_pose := skeleton.get_bone_global_pose(leg["knee"])
            var foot_pose := skeleton.get_bone_global_pose(leg["foot"])
            var shin_rotation := Quaternion(
                (foot_base.origin - knee_base.origin).normalized(),
                (foot_pose.origin - knee_pose.origin).normalized()
            )
            foot_pose.basis = Basis(Quaternion.IDENTITY.slerp(shin_rotation, slide_weight)) * foot_base.basis
            skeleton.set_bone_global_pose(leg["foot"], foot_pose)

func _pose_leg(leg: Dictionary, target: Vector3, pole: Vector3, extension: float = 0.0) -> void:
    var hip_base: Transform3D = leg["hip_base"]
    var knee_base: Transform3D = leg["knee_base"]
    var foot_base: Transform3D = leg["foot_base"]
    var upper: float = leg["upper_length"]
    var lower: float = leg["lower_length"]
    var offset := target - hip_base.origin
    var distance := clampf(offset.length(), absf(upper - lower) + 0.001, (upper + lower) * lerpf(0.999, 1.0, extension))
    var axis := offset.normalized()
    var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
    var bend := sqrt(maxf(0.0, upper * upper - along * along))
    var knee_direction := (pole - axis * pole.dot(axis)).normalized()
    var knee_target := hip_base.origin + axis * along + knee_direction * bend
    var ankle_target := hip_base.origin + axis * distance
    var hip_rotation := Quaternion((knee_base.origin - hip_base.origin).normalized(), (knee_target - hip_base.origin).normalized())
    var hip_pose := hip_base
    hip_pose.basis = Basis(hip_rotation) * hip_base.basis
    skeleton.set_bone_global_pose(leg["hip"], hip_pose)
    var knee_pose := skeleton.get_bone_global_pose(leg["knee"])
    var knee_rotation := Quaternion((foot_base.origin - knee_base.origin).normalized(), (ankle_target - knee_target).normalized())
    knee_pose.basis = Basis(knee_rotation) * knee_base.basis
    skeleton.set_bone_global_pose(leg["knee"], knee_pose)
    # Preserve the authored foot orientation rather than pointing toes into the floor.
    var foot_pose := skeleton.get_bone_global_pose(leg["foot"])
    foot_pose.basis = foot_base.basis
    skeleton.set_bone_global_pose(leg["foot"], foot_pose)

func _configure_katana_hold() -> void:
    if skeleton == null:
        return
    for suffix in ["L", "R"]:
        var shoulder := skeleton.find_bone("ORG-shoulder." + suffix)
        if shoulder >= 0:
            sword_shoulder_bases[shoulder] = skeleton.get_bone_pose(shoulder)
    katana_reference = preload("res://scenes/weapons/blade_viewmodel.tscn").instantiate()
    add_child(katana_reference)
    katana_reference.visible = false
    katana_reference.set_process(false)
    katana_reference_rig = katana_reference.get_node("Rig/rig/Skeleton3D")
    katana_reference_animation = katana_reference.animation
    katana_reference_animation.pause()
    # The two exports share Rigify deform bones. Copy rotations only, retaining
    # the full-body shoulder positions and limb proportions.
    for source_bone in range(katana_reference_rig.get_bone_count()):
        var title := katana_reference_rig.get_bone_name(source_bone)
        if not title.begins_with("DEF-"):
            continue
        if not ("upper_arm" in title or "forearm" in title or "hand" in title or "thumb" in title or "f_" in title or "palm" in title):
            continue
        var target_bone := skeleton.find_bone(title)
        if target_bone >= 0:
            katana_arm_bones.append(Vector2i(source_bone, target_bone))
            katana_arm_base_poses[target_bone] = skeleton.get_bone_pose(target_bone)
    var source_blade: MeshInstance3D = katana_reference.blade_mesh
    var hand := katana_reference_rig.find_bone("DEF-hand.R")
    var hand_transform := katana_reference_rig.global_transform * katana_reference_rig.get_bone_global_pose(hand)
    katana_attachment = BoneAttachment3D.new()
    katana_attachment.name = "KatanaGrip"
    katana_attachment.bone_name = "DEF-hand.R"
    skeleton.add_child(katana_attachment)
    var weapon_rig := source_blade.get_parent().duplicate() as Skeleton3D
    weapon_rig.name = "WorldKatana"
    katana_attachment.add_child(weapon_rig)
    weapon_rig.transform = hand_transform.affine_inverse() * source_blade.get_parent().global_transform
    _configure_left_arm_idle()
    _update_katana_hold(0.0)

func _configure_left_arm_idle() -> void:
    var reference := preload("res://assets/characters/player/poses/left_arm_idle.tres")
    for title: String in reference.bone_poses:
        var bone := skeleton.find_bone(title)
        if bone >= 0:
            left_arm_idle_reference[bone] = reference.bone_poses[title]
            if not katana_arm_base_poses.has(bone):
                katana_arm_base_poses[bone] = skeleton.get_bone_pose(bone)
func _update_katana_hold(delta: float) -> void:
    if katana_reference_rig == null:
        return
    # Global branch rotations also change local translations on this split-bone
    # rig. Rebuild from the authored local pose before applying this frame's
    # layers, otherwise those translations accumulate into stretching limbs.
    for bone: int in katana_arm_base_poses:
        skeleton.set_bone_pose(bone, katana_arm_base_poses[bone])
    katana_hold_time = fposmod(katana_hold_time + delta, katana_reference_animation.get_animation(katana_reference.idle_clip).length)
    katana_reference.play_idle()
    katana_reference_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    katana_reference_animation.seek(katana_hold_time, true)
    var idle_poses: Dictionary = {}
    for pair in katana_arm_bones:
        idle_poses[pair.y] = katana_reference_rig.get_bone_global_pose(pair.x).basis
    if sword_swing_active:
        katana_reference.play_swing(0)
        # Hold the anticipation longer, accelerate across the actual hit window,
        # then spend the remaining time on follow-through.
        var sample_time: float
        if sword_swing_elapsed < 0.18:
            sample_time = lerpf(0.0, 0.16, smoothstep(0.0, 0.18, sword_swing_elapsed))
        elif sword_swing_elapsed < 0.34:
            sample_time = lerpf(0.16, 0.40, smoothstep(0.18, 0.34, sword_swing_elapsed))
        else:
            sample_time = lerpf(0.40, 0.43, smoothstep(0.34, 0.50, sword_swing_elapsed))
        katana_reference.sample_swing(sample_time)
        var mirror := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3.BACK)
        for pair in katana_arm_bones:
            var sampled := katana_reference_rig.get_bone_global_pose(pair.x).basis
            if sword_swing_index == 1:
                sampled = mirror * sampled * mirror
            sword_swing_poses[pair.y] = sampled
    var swing_target := 1.0 - smoothstep(0.41, 0.50, sword_swing_elapsed) if sword_swing_active else 0.0
    sword_swing_weight = lerpf(sword_swing_weight, swing_target, 1.0 - exp(-(35.0 if sword_swing_active else 10.0) * delta))
    if parry_active or parry_success:
        if parry_success:
            katana_reference.play_parry_success()
            katana_reference.sample_parry_success(clampf(parry_elapsed / 0.5, 0.0, 1.0))
        else:
            katana_reference_animation.stop()
            katana_reference._restore_imported_bone_poses()
            katana_reference_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
            katana_reference_animation.play("parry/block", 0.0)
            var clip_time := parry_elapsed if parry_elapsed <= 26.0 / 60.0 else 26.0 / 60.0 + (parry_elapsed - 26.0 / 60.0) * 2.0
            katana_reference_animation.seek(minf(clip_time, katana_reference.parry_clip.length), true)
        for pair in katana_arm_bones:
            var title := skeleton.get_bone_name(pair.y)
            if title.ends_with(".R") or ".R." in title:
                parry_arm_poses[pair.y] = katana_reference_rig.get_bone_global_pose(pair.x).basis
    var chest := skeleton.find_bone("DEF-spine.003")
    var chest_motion := skeleton.get_bone_global_pose(chest) * chest_base.affine_inverse()
    var frame := global_transform.affine_inverse() * skeleton.global_transform
    var rig_right := (frame.basis.inverse() * Vector3.RIGHT).normalized()
    var rig_up := (frame.basis.inverse() * Vector3.UP).normalized()
    var rig_forward := (frame.basis.inverse() * Vector3.FORWARD).normalized()
    var shoulder_angles := sword_shoulder_angles + parry_shoulder_angles
    var shoulder_motion := Basis(Quaternion(rig_up, shoulder_angles.y)) * Basis(Quaternion(rig_right, shoulder_angles.x)) * Basis(Quaternion(rig_forward, shoulder_angles.z))
    for shoulder: int in sword_shoulder_bases:
        skeleton.set_bone_pose(shoulder, sword_shoulder_bases[shoulder])
        var shoulder_pose := skeleton.get_bone_global_pose(shoulder)
        var amount := 1.0 if skeleton.get_bone_name(shoulder).ends_with(".R") else -0.30
        var rotation := Basis(Quaternion.IDENTITY.slerp(shoulder_motion.get_rotation_quaternion(), amount))
        shoulder_pose.basis = rotation * shoulder_pose.basis
        skeleton.set_bone_global_pose(shoulder, shoulder_pose)
    for pair in katana_arm_bones:
        var target_pose := skeleton.get_bone_global_pose(pair.y)
        var idle_basis: Basis = idle_poses[pair.y]
        var swing_basis: Basis = sword_swing_poses.get(pair.y, idle_basis)
        var arm_basis := Basis(idle_basis.get_rotation_quaternion().slerp(swing_basis.get_rotation_quaternion(), sword_swing_weight)).scaled(idle_basis.get_scale().lerp(swing_basis.get_scale(), sword_swing_weight))
        if parry_arm_poses.has(pair.y):
            var parry_basis: Basis = parry_arm_poses[pair.y]
            arm_basis = Basis(arm_basis.get_rotation_quaternion().slerp(parry_basis.get_rotation_quaternion(), parry_weight)).scaled(arm_basis.get_scale().lerp(parry_basis.get_scale(), parry_weight))
        target_pose.basis = chest_motion.basis * arm_basis
        var title := skeleton.get_bone_name(pair.y)
        var shoulder_amount := 1.0 if title.ends_with(".R") else -0.30
        target_pose.basis = Basis(Quaternion.IDENTITY.slerp(shoulder_motion.get_rotation_quaternion(), shoulder_amount)) * target_pose.basis
        skeleton.set_bone_global_pose(pair.y, target_pose)
    _curl_sword_elbow()
    _animate_guard_arms()
    if parry_weight > 0.001:
        var upper := skeleton.find_bone("DEF-upper_arm.R")
        var elbow := skeleton.find_bone("DEF-forearm.R")
        var direction := (skeleton.get_bone_global_pose(elbow).origin - skeleton.get_bone_global_pose(upper).origin).normalized()
        var lower_direction := (direction - rig_up * 0.55).normalized()
        _rotate_arm_branch(upper, Basis(Quaternion.IDENTITY.slerp(Quaternion(direction, lower_direction), parry_weight)))
        var wrist := skeleton.find_bone("DEF-hand.R")
        var wrist_pose := skeleton.get_bone_global_pose(wrist)
        wrist_pose.basis = Basis(Quaternion(rig_up, deg_to_rad(-35.0) * parry_weight)) * wrist_pose.basis
        skeleton.set_bone_global_pose(wrist, wrist_pose)
    if gun_pose != null:
        gun_pose.apply_pose()

func update_gun_sequence(active: bool, elapsed: float, duration: float, delta: float) -> void:
    if gun_pose != null:
        gun_pose.update_sequence(active,elapsed,duration,delta)

func _rotate_arm_branch(root_bone: int, rotation: Basis) -> void:
    var pivot := skeleton.get_bone_global_pose(root_bone).origin
    var adjustment := Transform3D(rotation, pivot - rotation * pivot)
    var poses: Dictionary = {}
    for pair in katana_arm_bones:
        var ancestor := pair.y
        while ancestor >= 0 and ancestor != root_bone:
            ancestor = skeleton.get_bone_parent(ancestor)
        if ancestor == root_bone:
            poses[pair.y] = skeleton.get_bone_global_pose(pair.y)
    for bone: int in poses:
        skeleton.set_bone_global_pose(bone, adjustment * poses[bone])

func _animate_guard_arms() -> void:
    var guard := 1.0 - sword_swing_weight
    if guard < 0.001:
        return
    var frame := global_transform.affine_inverse() * skeleton.global_transform
    var right := (frame.basis.inverse() * Vector3.RIGHT).normalized()
    var forward := (frame.basis.inverse() * Vector3.FORWARD).normalized()
    var breath := sin(idle_phase)
    var step := sin(locomotion_phase)
    var free_arm := skeleton.find_bone("DEF-upper_arm.L")
    var holding_arm := skeleton.find_bone("DEF-upper_arm.R")
    # Keep the weapon readable; the free arm counter-swings with the stride.
    var chest := skeleton.find_bone("DEF-spine.003")
    var chest_pose := skeleton.get_bone_global_pose(chest)
    # The reference shares this exact rig. Apply its LOCAL joint transforms so
    # every child inherits its parent's bend once, including split arm bones
    # and finger chains. Global orientation overrides distort those chains.
    for bone: int in left_arm_idle_reference:
        var reference_pose: Transform3D = left_arm_idle_reference[bone]
        skeleton.set_bone_pose(bone, skeleton.get_bone_pose(bone).interpolate_with(reference_pose, guard))
    var free_sway := step * 25.0 * locomotion_weight + breath * 2.0 * idle_weight
    free_sway += dash_pose_direction.z * 24.0 * dash_weight
    _rotate_arm_branch(free_arm, Basis(Quaternion(right, deg_to_rad(free_sway) * guard)))
    guard *= 1.0 - parry_weight
    var holding_pitch := -step * 3.5 * locomotion_weight + breath * 1.2 * idle_weight
    holding_pitch += dash_pose_direction.z * 5.0 * dash_weight
    _rotate_arm_branch(holding_arm, Basis(Quaternion(right, deg_to_rad(holding_pitch) * guard)))
    var elbow := skeleton.find_bone("DEF-forearm.R")
    var hand := skeleton.find_bone("DEF-hand.R")
    var rig_up := (frame.basis.inverse() * Vector3.UP).normalized()
    var upper_direction := (skeleton.get_bone_global_pose(elbow).origin - skeleton.get_bone_global_pose(holding_arm).origin).normalized()
    var lowered_upper := (upper_direction * 0.45 - rig_up * 0.90 + right * 0.25).normalized()
    _rotate_arm_branch(holding_arm, Basis(Quaternion.IDENTITY.slerp(Quaternion(upper_direction, lowered_upper), guard)))
    var forearm_direction := (skeleton.get_bone_global_pose(hand).origin - skeleton.get_bone_global_pose(elbow).origin).normalized()
    var raised_forearm := (forearm_direction + rig_up * 0.45).normalized()
    _rotate_arm_branch(elbow, Basis(Quaternion.IDENTITY.slerp(Quaternion(forearm_direction, raised_forearm), guard)))

func update_sword_parry(active: bool, success: bool, elapsed: float, delta: float) -> void:
    parry_active = active
    parry_success = success
    parry_elapsed = maxf(elapsed, 0.0)
    var target := 0.0
    if success:
        target = 1.0 - smoothstep(0.40, 0.70, parry_elapsed)
    elif active:
        target = 1.0 - smoothstep(26.0 / 60.0, 32.0 / 60.0, parry_elapsed)
    var blend := 1.0 - exp(-30.0 * delta)
    parry_weight = lerpf(parry_weight, target, blend)
    if parry_weight < 0.001: parry_weight = 0.0
    var deflect := sin(PI * clampf(parry_elapsed / 0.35, 0.0, 1.0)) if success else 0.0
    parry_body_twist = lerpf(parry_body_twist, deg_to_rad(-12.0 + 26.0 * deflect) * target, blend)
    parry_body_lean = lerpf(parry_body_lean, deg_to_rad(-6.0 + 8.0 * deflect) * target, blend)
    parry_shoulder_angles = parry_shoulder_angles.lerp(Vector3(-12.0, 8.0 + 12.0 * deflect, 8.0) * (PI / 180.0) * target, blend)

func _curl_sword_elbow() -> void:
    var curl_weight := maxf(sword_swing_weight, parry_weight)
    if curl_weight < 0.001:
        return
    var upper := skeleton.find_bone("DEF-upper_arm.R")
    var elbow := skeleton.find_bone("DEF-forearm.R")
    var hand := skeleton.find_bone("DEF-hand.R")
    var pivot := skeleton.get_bone_global_pose(elbow).origin
    var upper_direction := (pivot - skeleton.get_bone_global_pose(upper).origin).normalized()
    var forearm_direction := (skeleton.get_bone_global_pose(hand).origin - pivot).normalized()
    var current_bend := acos(clampf(upper_direction.dot(forearm_direction), -1.0, 1.0))
    var curl := maxf(deg_to_rad(85.0) - current_bend, 0.0) * curl_weight
    var axis := forearm_direction.cross(-upper_direction).normalized()
    if axis.is_zero_approx():
        return
    var rotation := Basis(Quaternion(axis, curl))
    var adjustment := Transform3D(rotation, pivot - rotation * pivot)
    var poses: Dictionary = {}
    # Capture first, then move the whole forearm branch together so the hand,
    # fingers, and sword retain their grip without shortening either arm bone.
    for pair in katana_arm_bones:
        var ancestor := pair.y
        while ancestor >= 0 and ancestor != elbow:
            ancestor = skeleton.get_bone_parent(ancestor)
        if ancestor == elbow:
            poses[pair.y] = skeleton.get_bone_global_pose(pair.y)
    for bone: int in poses:
        skeleton.set_bone_global_pose(bone, adjustment * poses[bone])

func update_sword_swing(active: bool, elapsed: float, _index: int, delta: float) -> void:
    sword_swing_active = active
    sword_swing_elapsed = clampf(elapsed, 0.0, 0.5)
    sword_swing_index = 0
    var progress := sword_swing_elapsed / 0.5
    var twist := 0.0
    var lean := 0.0
    var shoulder_angles := Vector3.ZERO
    if active:
        # Coil during startup, drive the shoulders through the damage window,
        # then retain a little follow-through for the return to guard.
        if progress < 0.36:
            var coil := smoothstep(0.0, 0.36, progress)
            twist = lerpf(0.0, -35.0, coil)
            lean = lerpf(0.0, -7.0, coil)
            shoulder_angles = Vector3(-15.0, -14.0, 12.0) * coil
        elif progress < 0.68:
            var cut := smoothstep(0.36, 0.68, progress)
            twist = lerpf(-35.0, 85.0, cut)
            lean = lerpf(-7.0, 12.0, cut)
            shoulder_angles = Vector3(-15.0, -14.0, 12.0).lerp(Vector3(12.0, 42.0, -10.0), cut)
        else:
            var follow := smoothstep(0.82, 1.0, progress)
            twist = lerpf(85.0, 0.0, follow)
            lean = lerpf(12.0, 0.0, follow)
            shoulder_angles = Vector3(12.0, 42.0, -10.0).lerp(Vector3.ZERO, follow)
    var response := 1.0 - exp(-30.0 * delta)
    sword_body_twist = lerpf(sword_body_twist, deg_to_rad(twist), response)
    sword_body_lean = lerpf(sword_body_lean, deg_to_rad(lean), response)
    sword_shoulder_angles = sword_shoulder_angles.lerp(shoulder_angles * (PI / 180.0), response)













































