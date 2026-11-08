extends Node3D

signal swing_started(index: int)
signal target_hit(target: Node)

@export var melee_damage: float = 25.0
@export var melee_range: float = 6.0
@export var melee_width: float = 2.2
@export var melee_height: float = 2.0
@export_flags_3d_physics var melee_collision_mask: int = 1

const SWING_SECONDS: float = 0.5
const HIT_SECONDS: float = 0.22
const PARRY_SWING_CANCEL_SECONDS: float = 0.25
const HIT_SLASH := preload("res://scripts/weapons/blade_hit_slash.gd")

var swing_active: bool = false
var swing_elapsed: float = 0.0
var swing_index: int = 0
var next_swing_index: int = 0
var queued_swing: bool = false
var pending_strikes: Array[Transform3D] = []
var gun_active: bool = false
var parry_active: bool = false
var parry_elapsed: float = 0.0
var parry_success_active: bool = false
var parry_success_elapsed: float = 0.0
const SUCCESS_SECONDS: float = 0.5
const PARRY_RECOVERY_SECONDS: float = 0.6
const PARRY_SECONDS: float = 1.0
const PARRY_WINDOW: float = 32.0 / 60.0

func _ready() -> void:
    _rest()
    var gun := get_node_or_null("../WeaponHolder")
    if gun != null:
        gun.sequence_started.connect(_on_gun_started)
        gun.sequence_finished.connect(_on_gun_finished)

func _on_gun_started() -> void:
    gun_active = true
    swing_active = false
    parry_active = false
    parry_success_active = false
    queued_swing = false
    pending_strikes.clear()
    visible = false
    position = Vector3.ZERO
    $Blade.play_idle()

func _on_gun_finished() -> void:
    gun_active = false
    visible = true
    $Blade.play_return()

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("blade_parry") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        request_parry()
        get_viewport().set_input_as_handled()
    if event.is_action_pressed("blade_swing") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        request_swing()
        get_viewport().set_input_as_handled()

func request_swing() -> void:
    if gun_active:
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
    if gun_active or parry_active or parry_success_active:
        return
    swing_active = false
    queued_swing = false
    pending_strikes.clear()
    parry_active = true
    parry_elapsed = 0.0
    $Blade.play_idle()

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



func get_parry_impact_point(source: Vector3) -> Vector3:
    return $Blade.get_impact_point(source)

func _start_swing() -> void:
    swing_active = true
    swing_elapsed = 0.0
    swing_index = next_swing_index
    next_swing_index = 1 - next_swing_index
    $Blade.play_swing(swing_index)
    swing_started.emit(swing_index)

func _process(delta: float) -> void:
    if gun_active:
        return
    if parry_success_active:
        parry_success_elapsed = minf(parry_success_elapsed + delta, SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS)
        if parry_success_elapsed >= SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS:
            parry_success_active = false
            _rest()
        return
    if parry_active:
        parry_elapsed = minf(parry_elapsed + delta, PARRY_SECONDS)
        if parry_elapsed >= PARRY_SECONDS:
            parry_active = false
            _rest()
        return
    if not swing_active:
        return
    var previous := swing_elapsed
    swing_elapsed = minf(swing_elapsed + delta, SWING_SECONDS)
    $Blade.sample_swing(swing_elapsed)
    if previous < HIT_SECONDS and swing_elapsed >= HIT_SECONDS:
        var camera := get_parent() as Camera3D
        if camera != null:
            pending_strikes.append(camera.global_transform)
    if swing_elapsed >= SWING_SECONDS:
        var overflow := maxf(previous + delta - SWING_SECONDS, 0.0)
        if queued_swing:
            queued_swing = false
            _start_swing()
            if overflow > 0.0:
                _process(overflow)
        else:
            swing_active = false
            $Blade.play_return()

func _rest() -> void:
    swing_active = false
    position = Vector3.ZERO
    $Blade.play_idle()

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
        if target.has_method("is_aim_target_active") and not target.call("is_aim_target_active"):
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
        var slash := MeshInstance3D.new()
        slash.set_script(HIT_SLASH)
        var world := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
        world.add_child(slash)
        var slash_length := 2.6
        if target.has_method("get_aim_visual_radius"):
            slash_length = clampf(float(target.call("get_aim_visual_radius")) * 2.2, 1.0, 4.0)
        slash.setup(aim.basis, target_point, slash_length, swing_index == 1)
        target_hit.emit(target)
