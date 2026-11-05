extends Node3D

signal swing_started(index: int)
signal target_hit(target: Node)

@export var melee_damage: float = 50.0
@export var melee_range: float = 6.0
@export var melee_width: float = 2.2
@export var melee_height: float = 2.0
@export_flags_3d_physics var melee_collision_mask: int = 1

const SWING_SECONDS: float = 0.5
const HIT_SECONDS: float = 0.22
const PARRY_SWING_CANCEL_SECONDS: float = 0.25
const RETURN_SECONDS: float = 0.5
const HIDDEN_POSITION := Vector3(0.6, -1.15, -0.35)
const HIDDEN_ROTATION := Vector3(-0.4, -0.2, -0.65)
const REST_POSITION := Vector3(0.43, -0.34, -0.55)
const REST_ROTATION := Vector3(-0.139626, -0.174533, -0.087266)
const WINDUP_POSITIONS := [Vector3(0.05, 0.12, -0.7), Vector3(0.82, 0.12, -0.7)]
const WINDUP_ROTATIONS := [Vector3(-0.2, -0.2, -0.55), Vector3(-0.2, 0.2, -2.58)]
const FOLLOW_POSITIONS := [Vector3(0.82, -0.48, -0.62), Vector3(0.0, -0.48, -0.62)]
const FOLLOW_ROTATIONS := [Vector3(0.1, 0.25, -3.7), Vector3(0.1, -0.25, 0.5)]

var swing_active: bool = false
var swing_elapsed: float = 0.0
var swing_index: int = 0
var next_swing_index: int = 0
var swing_start_hand: Vector3 = REST_POSITION
var swing_start_rotation: Vector3 = REST_ROTATION
var queued_swing: bool = false
var pending_strikes: Array[Transform3D] = []
var gun_active: bool = false
var returning: bool = false
var return_elapsed: float = 0.0
var parry_active: bool = false
var parry_elapsed: float = 0.0
var parry_success_active: bool = false
var parry_success_elapsed: float = 0.0
var success_start_hand: Vector3
var success_start_rotation: Vector3
const HAND_PIVOT := Vector3(0.12, 0, 0)
const SUCCESS_SECONDS: float = 0.5
const PARRY_RECOVERY_SECONDS: float = 0.6
const SUCCESS_FOLLOW_POSITION := Vector3(0.85, -0.2, -0.65)
const SUCCESS_FOLLOW_ROTATION := Vector3(0.25, 0.35, -2.1)
const PARRY_SECONDS: float = 1.0
const PARRY_WINDOW: float = 0.4
const PARRY_POSITION := Vector3(0.55, -0.12, -0.65)
const PARRY_ROTATION := Vector3(0.15, -0.1, -0.32)

func _ready() -> void:
    _rest()
    var gun := get_node_or_null("../WeaponHolder")
    if gun != null:
        gun.sequence_started.connect(_on_gun_started)
        gun.sequence_finished.connect(_on_gun_finished)

func _on_gun_started() -> void:
    gun_active = true
    returning = false
    swing_active = false
    parry_active = false
    parry_success_active = false
    queued_swing = false
    pending_strikes.clear()
    visible = false
    position = HIDDEN_POSITION
    rotation = HIDDEN_ROTATION

func _on_gun_finished() -> void:
    gun_active = false
    returning = true
    return_elapsed = 0.0
    position = HIDDEN_POSITION
    rotation = HIDDEN_ROTATION
    visible = true

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("blade_parry") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        request_parry()
        get_viewport().set_input_as_handled()
    if event.is_action_pressed("blade_swing") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        request_swing()
        get_viewport().set_input_as_handled()

func request_swing() -> void:
    if gun_active or returning:
        return
    if parry_active:
        if parry_elapsed < PARRY_WINDOW + PARRY_SWING_CANCEL_SECONDS:
            return
        parry_active = false
    if parry_success_active:
        if parry_success_elapsed < PARRY_SWING_CANCEL_SECONDS:
            return
        parry_success_active = false
    if swing_active:
        queued_swing = true # Buffer at most one click for a fluid alternating combo.
    else:
        _start_swing()

func request_parry() -> void:
    if gun_active or returning or parry_active or parry_success_active:
        return
    swing_active = false
    queued_swing = false
    pending_strikes.clear()
    parry_active = true
    parry_elapsed = 0.0

func can_parry(source: Vector3) -> bool:
    if not parry_active or parry_elapsed >= PARRY_WINDOW:
        return false
    var camera := get_parent() as Camera3D
    var toward := (source - camera.global_position).normalized()
    return (-camera.global_basis.z).dot(toward) >= 0.5

func successful_parry() -> void:
    if not parry_active:
        return
    parry_active = false
    parry_success_active = true
    parry_success_elapsed = 0.0
    success_start_rotation = rotation
    success_start_hand = position + basis * HAND_PIVOT - Basis.from_euler(REST_ROTATION) * HAND_PIVOT

func _set_hand_pose(hand_position: Vector3, hand_rotation: Vector3) -> void:
    rotation = hand_rotation
    # The hand travels through space while the rigid blade rotates around the grip.
    position = hand_position - basis * HAND_PIVOT + Basis.from_euler(REST_ROTATION) * HAND_PIVOT

func _apply_success_pose(elapsed: float) -> void:
    if elapsed < SUCCESS_SECONDS:
        var cut := smoothstep(0.0, 1.0, elapsed / SUCCESS_SECONDS)
        var hand := success_start_hand.bezier_interpolate(success_start_hand + Vector3(-0.25, 0.18, -0.22), SUCCESS_FOLLOW_POSITION + Vector3(-0.05, 0.2, -0.2), SUCCESS_FOLLOW_POSITION, cut)
        var wrist := success_start_rotation.lerp(SUCCESS_FOLLOW_ROTATION, cut)
        _set_hand_pose(hand, wrist)
    else:
        var recovery := smoothstep(0.0, 1.0, (elapsed - SUCCESS_SECONDS) / PARRY_RECOVERY_SECONDS)
        _set_hand_pose(SUCCESS_FOLLOW_POSITION.lerp(REST_POSITION, recovery), Quaternion.from_euler(SUCCESS_FOLLOW_ROTATION).slerp(Quaternion.from_euler(REST_ROTATION), recovery).get_euler())

func get_parry_impact_point(source: Vector3) -> Vector3:
    var mesh := get_node("Blade/Blade") as MeshInstance3D
    var box := mesh.mesh as BoxMesh
    var edge_start := mesh.to_global(Vector3(-box.size.x * 0.5, box.size.y * 0.5, 0))
    var edge_end := mesh.to_global(Vector3(box.size.x * 0.5, box.size.y * 0.5, 0))
    var camera := get_parent() as Camera3D
    return Geometry3D.get_closest_points_between_segments(source, camera.global_position, edge_start, edge_end)[1]

func _start_swing() -> void:
    swing_start_hand = position + basis * HAND_PIVOT - Basis.from_euler(REST_ROTATION) * HAND_PIVOT
    swing_start_rotation = rotation
    swing_active = true
    swing_elapsed = 0.0
    swing_index = next_swing_index
    next_swing_index = 1 - next_swing_index
    _apply_swing_pose(0.0)
    swing_started.emit(swing_index)

func _process(delta: float) -> void:
    if gun_active:
        return
    if parry_success_active:
        parry_success_elapsed = minf(parry_success_elapsed + delta, SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS)
        _apply_success_pose(parry_success_elapsed)
        if parry_success_elapsed >= SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS:
            parry_success_active = false
            _rest()
        return
    if parry_active:
        parry_elapsed = minf(parry_elapsed + delta, PARRY_SECONDS)
        var blend := 1.0 - pow(1.0 - clampf(parry_elapsed / 0.1, 0.0, 1.0), 3.0)
        if parry_elapsed > PARRY_WINDOW:
            blend = 1.0 - smoothstep(PARRY_WINDOW, PARRY_SECONDS, parry_elapsed)
        position = REST_POSITION.lerp(PARRY_POSITION, blend)
        rotation = REST_ROTATION.lerp(PARRY_ROTATION, blend)
        if parry_elapsed >= PARRY_SECONDS:
            parry_active = false
            _rest()
        return
    if returning:
        return_elapsed = minf(return_elapsed + delta, RETURN_SECONDS)
        var progress := smoothstep(0.0, 1.0, return_elapsed / RETURN_SECONDS)
        position = HIDDEN_POSITION.lerp(REST_POSITION, progress)
        rotation = Quaternion.from_euler(HIDDEN_ROTATION).slerp(Quaternion.from_euler(REST_ROTATION), progress).get_euler()
        if return_elapsed >= RETURN_SECONDS:
            returning = false
            _rest()
        return
    if not swing_active:
        return
    var previous := swing_elapsed
    swing_elapsed = minf(swing_elapsed + delta, SWING_SECONDS)
    if previous < HIT_SECONDS and swing_elapsed >= HIT_SECONDS:
        var camera := get_parent() as Camera3D
        if camera != null:
            pending_strikes.append(camera.global_transform)
    if swing_elapsed >= SWING_SECONDS:
        var overflow := maxf(previous + delta - SWING_SECONDS, 0.0)
        _rest()
        if queued_swing:
            queued_swing = false
            _start_swing()
            if overflow > 0.0:
                _process(overflow)
    else:
        _apply_swing_pose(swing_elapsed)

func _apply_swing_pose(elapsed: float) -> void:
    var windup_position: Vector3 = WINDUP_POSITIONS[swing_index]
    var windup_rotation: Vector3 = WINDUP_ROTATIONS[swing_index]
    var follow_position: Vector3 = FOLLOW_POSITIONS[swing_index]
    var follow_rotation: Vector3 = FOLLOW_ROTATIONS[swing_index]
    if elapsed < 0.1:
        var ease_out := 1.0 - pow(1.0 - elapsed / 0.1, 3.0)
        position = swing_start_hand.lerp(windup_position, ease_out)
        rotation = Quaternion.from_euler(swing_start_rotation).slerp(Quaternion.from_euler(windup_rotation), ease_out).get_euler()
    elif elapsed < 0.3:
        var cut := smoothstep(0.0, 1.0, (elapsed - 0.1) / 0.2)
        position = windup_position.bezier_interpolate(windup_position + Vector3(0, 0.04, -0.45), follow_position + Vector3(0, 0.03, -0.45), follow_position, cut)
        # Roll follows the chosen overhead arc; pitch carries the blade forward over the grip.
        rotation = windup_rotation.lerp(follow_rotation, cut)
        rotation.x -= sin(cut * PI) * 0.85
    else:
        var recovery := smoothstep(0.0, 1.0, (elapsed - 0.3) / 0.2)
        position = follow_position.lerp(REST_POSITION, recovery)
        rotation = Quaternion.from_euler(follow_rotation).slerp(Quaternion.from_euler(REST_ROTATION), recovery).get_euler()
    _set_hand_pose(position, rotation)

func _rest() -> void:
    swing_active = false
    position = REST_POSITION
    rotation = REST_ROTATION

func _physics_process(_delta: float) -> void:
    while not pending_strikes.is_empty():
        _resolve_strike(pending_strikes.pop_front())

func _resolve_strike(aim: Transform3D) -> void:
    var shooter: Node = get_parent()
    while shooter != null and not shooter is CollisionObject3D:
        shooter = shooter.get_parent()
    var excluded: Array[RID] = []
    if shooter is CollisionObject3D:
        excluded.append(shooter.get_rid())
    var shape := BoxShape3D.new()
    shape.size = Vector3(melee_width, melee_height, melee_range)
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = shape
    query.transform = aim.translated_local(Vector3(0, 0, -melee_range * 0.5))
    query.collision_mask = melee_collision_mask
    query.exclude = excluded
    var space := get_world_3d().direct_space_state
    var damaged_ids: Dictionary = {}
    for overlap in space.intersect_shape(query, 64):
        var target: Node3D = overlap["collider"] as Node3D
        if target == null or not target.has_method("apply_damage") or damaged_ids.has(target.get_instance_id()):
            continue
        var target_point := target.global_position
        var collider := target.find_child("Collision", true, false) as CollisionShape3D
        if collider != null:
            target_point = collider.global_position
        if (target_point - aim.origin).dot(-aim.basis.z) <= 0.0:
            continue
        # The overlap selects candidates; a ray checks reach and blocks hits through walls.
        var ray := PhysicsRayQueryParameters3D.create(aim.origin, target_point, melee_collision_mask, excluded)
        var hit := space.intersect_ray(ray)
        if hit.is_empty() or hit["collider"] != target:
            continue
        var hit_position: Vector3 = hit["position"]
        if aim.origin.distance_to(hit_position) > melee_range:
            continue
        damaged_ids[target.get_instance_id()] = true
        if target.has_method("apply_melee_hit"):
            target.call("apply_melee_hit", melee_damage, hit_position, hit["normal"])
        else:
            target.call("apply_damage", melee_damage, hit_position, hit["normal"])
        target_hit.emit(target)
