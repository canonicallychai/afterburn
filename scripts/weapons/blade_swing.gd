extends Node3D

signal swing_started(index: int)
signal target_hit(target: Node)
signal stability_increased(locked: bool)
signal parry_rejected

@export var melee_damage: float = 25.0
@export_range(0.0, 90.0) var parry_half_angle_degrees: float = 35.0
@export var melee_range: float = 4.0
@export var melee_width: float = 4.5
@export var melee_close_radius: float = 1.75
@export_range(0.0, 120.0) var melee_close_half_angle_degrees: float = 100.0
@export var melee_height: float = 4.0
@export_flags_3d_physics var melee_collision_mask: int = 1

const SWING_SECONDS: float = 0.5
const HIT_SECONDS: float = 0.22
const HIT_END_SECONDS: float = 0.34
const PARRY_SWING_CANCEL_SECONDS: float = 0.25
const HIT_SLASH := preload("res://scripts/weapons/blade_hit_slash.gd")

var swing_active: bool = false
var network_replica := false
var predicting_local := false
var swing_elapsed: float = 0.0
var swing_index: int = 0
var next_swing_index: int = 0
var queued_swing: bool = false
var pending_strikes: Array[Dictionary] = []
var swing_damaged_ids: Dictionary = {}
var previous_swing_aim := Transform3D.IDENTITY
var gun_active: bool = false
var parry_active: bool = false
var parry_elapsed: float = 0.0
var parry_success_active: bool = false
var parry_success_elapsed: float = 0.0
@export var stability_recovery_seconds: float = 4.0
var stability: float = 0.0
var stability_locked: bool = false
var parry_failure_recorded: bool = false
var stability_idle_seconds: float = 0.0
@export var stability_decay_delay: float = 3.0
@export var stability_decay_per_second: float = 0.1
const SUCCESS_SECONDS: float = 0.5
const PARRY_RECOVERY_SECONDS: float = 0.6
const PARRY_SECONDS: float = 32.0 / 60.0
const PARRY_STARTUP: float = 4.0 / 60.0
const PARRY_WINDOW: float = 30.0 / 60.0

func _ready() -> void:
    _rest()
    var meter := Control.new()
    meter.name = "StabilityMeter"
    meter.set_script(preload("res://scripts/ui/stability_meter.gd"))
    meter.weapon = self
    get_parent().get_parent().get_node("HUD").add_child(meter)
    meter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
    if network_replica: return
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
    if network_replica: return
    if stability_locked:
        parry_rejected.emit()
        return
    if gun_active or parry_active or (parry_success_active and not $Blade.return_active):
        return
    parry_success_active = false
    swing_active = false
    queued_swing = false
    pending_strikes.clear()
    parry_active = true
    parry_elapsed = 0.0
    parry_failure_recorded = false
    $Blade.play_parry()

func can_parry(source: Vector3) -> bool:
    if stability_locked or not parry_active or parry_elapsed < PARRY_STARTUP or parry_elapsed >= PARRY_WINDOW:
        return false
    var camera := get_parent() as Camera3D
    var toward := (source - camera.global_position).normalized()
    return (-camera.global_basis.z).dot(toward) >= cos(deg_to_rad(parry_half_angle_degrees))

func successful_parry() -> void:
    if not parry_active:
        return
    parry_active = false
    parry_success_active = true
    parry_success_elapsed = 0.0
    $Blade.play_parry_success()



func get_parry_impact_point(source: Vector3) -> Vector3:
    return $Blade.get_impact_point(source)

func _start_swing() -> void:
    swing_active = true
    swing_elapsed = 0.0
    swing_index = next_swing_index
    swing_damaged_ids = {}
    previous_swing_aim = get_parent().global_transform
    next_swing_index = 1 - next_swing_index
    $Blade.play_swing(swing_index)
    swing_started.emit(swing_index)

func _process(delta: float) -> void:
    if network_replica:
        _process_network_pose(delta)
        return
    _update_stability(delta)
    if gun_active:
        return
    if parry_success_active:
        var previous_success := parry_success_elapsed
        parry_success_elapsed = minf(parry_success_elapsed + delta, SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS)
        if previous_success < SUCCESS_SECONDS:
            $Blade.sample_parry_success(parry_success_elapsed / SUCCESS_SECONDS)
            if parry_success_elapsed >= SUCCESS_SECONDS:
                $Blade.play_return()
        if parry_success_elapsed >= SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS:
            parry_success_active = false
        return
    if parry_active:
        parry_elapsed = minf(parry_elapsed + delta, PARRY_SECONDS)
        if parry_elapsed >= PARRY_WINDOW and not parry_failure_recorded:
            parry_failure_recorded = true
            _record_failed_parry()
        $Blade.sample_parry(parry_elapsed / PARRY_SECONDS)
        if parry_elapsed >= PARRY_SECONDS:
            parry_active = false
            $Blade.play_return()
        return
    if not swing_active:
        return
    var previous := swing_elapsed
    swing_elapsed = minf(swing_elapsed + delta, SWING_SECONDS)
    $Blade.sample_swing(swing_elapsed)
    var current_aim: Transform3D = get_parent().global_transform
    if previous < HIT_END_SECONDS and swing_elapsed >= HIT_SECONDS:
        var elapsed_step := maxf(delta, 0.000001)
        var begin_weight := clampf((HIT_SECONDS - previous) / elapsed_step, 0.0, 1.0)
        var end_weight := clampf((HIT_END_SECONDS - previous) / elapsed_step, 0.0, 1.0)
        pending_strikes.append({"from": previous_swing_aim.interpolate_with(current_aim, begin_weight), "to": previous_swing_aim.interpolate_with(current_aim, end_weight), "damaged": swing_damaged_ids, "index": swing_index})
    previous_swing_aim = current_aim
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

func _record_failed_parry() -> void:
    if stability_locked:
        return
    stability_idle_seconds = 0.0
    stability = minf(1.0, stability + 1.0 / 3.0)
    if stability >= 0.999:
        stability = 1.0
        stability_locked = true
    stability_increased.emit(stability_locked)

func _update_stability(delta: float) -> void:
    if stability_locked:
        stability = maxf(0.0, stability - delta / maxf(stability_recovery_seconds, 0.001))
        if stability <= 0.00001:
            stability = 0.0
            stability_locked = false
            stability_idle_seconds = 0.0
    else:
        var previous_idle := stability_idle_seconds
        stability_idle_seconds += delta
        var decay_delta := maxf(0.0, stability_idle_seconds - stability_decay_delay) - maxf(0.0, previous_idle - stability_decay_delay)
        stability = maxf(0.0, stability - maxf(stability_decay_per_second, 0.0) * decay_delta)

func _rest() -> void:
    swing_active = false
    position = Vector3.ZERO
    $Blade.play_idle()

func _physics_process(_delta: float) -> void:
    if network_replica: return
    while not pending_strikes.is_empty():
        var strike: Dictionary = pending_strikes.pop_front()
        _resolve_swept_strike(strike["from"], strike["to"], strike["damaged"], strike["index"])

func _resolve_swept_strike(from: Transform3D, to: Transform3D, damaged: Dictionary, index: int) -> void:
    var distance := from.origin.distance_to(to.origin)
    var angle := from.basis.get_rotation_quaternion().angle_to(to.basis.get_rotation_quaternion())
    var steps := maxi(1, maxi(ceili(distance / 0.35), ceili(angle / deg_to_rad(5.0))))
    for step in range(steps + 1):
        _resolve_strike(from.interpolate_with(to, float(step) / steps), damaged, index)

func _resolve_strike(aim: Transform3D, damage_record: Variant = null, strike_index: int = -1) -> void:
    if network_replica: return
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
    var candidates := space.intersect_shape(query, 64)
    var close_shape := SphereShape3D.new()
    close_shape.radius = maxf(melee_close_radius, 0.01)
    query.shape = close_shape
    query.transform = aim
    candidates.append_array(space.intersect_shape(query, 64))
    var damaged_ids: Dictionary = damage_record if damage_record is Dictionary else {}
    for overlap in candidates:
        var target: Node3D = overlap["collider"] as Node3D
        if target == null or not target.has_method("apply_damage") or damaged_ids.has(target.get_instance_id()):
            continue
        if target.has_method("is_aim_target_active") and not target.call("is_aim_target_active"):
            continue
        var target_point := target.global_position
        var collider := target.find_child("Collision", true, false) as CollisionShape3D
        if collider == null:
            collider = target.get_node_or_null("CollisionShape3D") as CollisionShape3D
        if collider != null:
            target_point = collider.global_position
        var toward := target_point - aim.origin
        if toward.length() <= melee_close_radius:
            var local := aim.basis.inverse() * toward
            var horizontal := Vector2(local.x, -local.z)
            if not horizontal.is_zero_approx() and horizontal.normalized().y < cos(deg_to_rad(melee_close_half_angle_degrees)):
                continue
        elif toward.dot(-aim.basis.z) <= 0.0:
            continue
        # The overlap selects candidates; a ray checks reach and blocks hits through walls.
        var ray := PhysicsRayQueryParameters3D.create(aim.origin, target_point, melee_collision_mask, excluded)
        ray.hit_from_inside = true
        var hit := space.intersect_ray(ray)
        if hit.is_empty() or hit["collider"] != target:
            continue
        var hit_position: Vector3 = hit["position"]
        if aim.origin.distance_to(hit_position) > melee_range:
            continue
        damaged_ids[target.get_instance_id()] = true
        if target.has_method("receive_attack"):
            var blocked: bool = target.call("receive_attack", aim.origin, melee_damage, shooter as Node3D)
            if blocked:
                continue
        elif target.has_method("apply_melee_hit"):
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
        slash.setup(aim.basis, target_point, slash_length, (swing_index if strike_index < 0 else strike_index) == 1)
        target_hit.emit(target)

func cancel_actions() -> void:
    swing_active = false
    queued_swing = false
    parry_active = false
    parry_success_active = false
    gun_active = false
    pending_strikes.clear()
    swing_damaged_ids.clear()
    visible = true
    position = Vector3.ZERO
    $Blade.play_idle()

func reset_combat_state() -> void:
    cancel_actions()
    swing_elapsed = 0.0
    swing_index = 0
    next_swing_index = 0
    parry_elapsed = 0.0
    parry_success_elapsed = 0.0
    parry_failure_recorded = false
    stability = 0.0
    stability_locked = false
    stability_idle_seconds = 0.0

func _process_network_pose(delta: float) -> void:
    if gun_active: return
    if parry_success_active:
        parry_success_elapsed = minf(parry_success_elapsed + delta, SUCCESS_SECONDS + PARRY_RECOVERY_SECONDS)
        if parry_success_elapsed < SUCCESS_SECONDS:
            $Blade.sample_parry_success(parry_success_elapsed / SUCCESS_SECONDS)
        elif not $Blade.return_active:
            $Blade.play_return()
    elif parry_active:
        parry_elapsed = minf(parry_elapsed + delta, PARRY_SECONDS)
        $Blade.sample_parry(parry_elapsed / PARRY_SECONDS)
    elif swing_active:
        swing_elapsed = minf(swing_elapsed + delta, SWING_SECONDS)
        $Blade.sample_swing(swing_elapsed)
        if predicting_local and queued_swing and swing_elapsed >= SWING_SECONDS:
            queued_swing = false
            _start_swing()
