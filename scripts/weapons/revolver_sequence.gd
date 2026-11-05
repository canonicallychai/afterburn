extends Node3D

signal shot_fired
signal shot_resolved(hit: Dictionary)
signal sequence_started
signal sequence_finished

@export var hitscan_damage: float = 50.0
@export var hitscan_range: float = 200.0
@export_flags_3d_physics var hitscan_collision_mask: int = 1
@export var tracer_lifetime: float = 0.05
@export var tracer_width: float = 0.012
@export var aim_assist_radius: float = 3.2
@export var aim_detection_radius: float = 4.5

const SHOT_TRACER := preload("res://scripts/weapons/shot_tracer.gd")
const TARGET_OVERLAY := preload("res://scripts/weapons/revolver_target_overlay.gd")

@onready var muzzle: Marker3D = $Revolver/Muzzle
@onready var muzzle_flash: CPUParticles3D = $Revolver/Muzzle/MuzzleFlash

const DRAW_SECONDS: float = 0.5
const HOLD_SECONDS: float = 0.5
const FIRE_SECONDS: float = 0.5
const TOTAL_SECONDS: float = DRAW_SECONDS + HOLD_SECONDS + FIRE_SECONDS
const AIM_POSITION := Vector3(-0.23, -0.2, -0.42)
const HIDDEN_POSITION := Vector3(-0.55, -0.95, -0.18)
const AIM_ROTATION := Vector3(-0.05236, -0.139626, 0.20944)
const HIDDEN_ROTATION := Vector3(-1.134464, -0.436332,  -1.48353)

var sequence_active: bool = false
var sequence_elapsed: float = 0.0
var pending_shots: Array[Dictionary] = []


func _ready() -> void:
    _hide_weapon()
    var layer := CanvasLayer.new()
    layer.name = "TargetOverlay"
    add_child(layer)
    var overlay := TARGET_OVERLAY.new()
    overlay.weapon = self
    layer.add_child(overlay)

func is_aiming() -> bool:
    return sequence_active and sequence_elapsed < DRAW_SECONDS + HOLD_SECONDS

func get_aim_targets() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    var camera := get_parent() as Camera3D
    if camera == null:
        return result
    for target in get_tree().get_nodes_in_group("aim_targets"):
        if not target.has_method("get_aim_point") or not target.has_method("is_aim_target_active") or not target.is_aim_target_active():
            continue
        var point: Vector3 = target.get_aim_point()
        if camera.is_position_behind(point) or camera.global_position.distance_to(point) > hitscan_range:
            continue
        var screen := camera.unproject_position(point)
        var detection_edge := camera.unproject_position(point + camera.global_basis.x * aim_detection_radius)
        var crosshair := camera.get_viewport().get_visible_rect().size * 0.5
        if screen.distance_to(crosshair) > screen.distance_to(detection_edge):
            continue
        var edge := camera.unproject_position(point + camera.global_basis.x * aim_assist_radius)
        var body_radius: float = target.get_aim_visual_radius() if target.has_method("get_aim_visual_radius") else 1.0
        var body_edge := camera.unproject_position(point + camera.global_basis.y * body_radius)
        result.append({"id": target.get_instance_id(), "point": point, "screen": screen, "radius": screen.distance_to(edge), "target_radius": screen.distance_to(body_edge)})
    return result


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("use_revolver") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        start_sequence()
        get_viewport().set_input_as_handled()


func start_sequence() -> void:
    if sequence_active:
        return
    sequence_active = true
    sequence_elapsed = 0.0
    sequence_started.emit()
    visible = true
    _apply_pose(0.0)


func _process(delta: float) -> void:
    if not sequence_active:
        return
    var previous_elapsed := sequence_elapsed
    sequence_elapsed = minf(sequence_elapsed + delta, TOTAL_SECONDS)
    if previous_elapsed < DRAW_SECONDS + HOLD_SECONDS and sequence_elapsed >= DRAW_SECONDS + HOLD_SECONDS:
        _apply_pose(DRAW_SECONDS + HOLD_SECONDS)
        _queue_hitscan()
        muzzle_flash.restart()
        muzzle_flash.emitting = true
        shot_fired.emit()
    if sequence_elapsed >= TOTAL_SECONDS:
        _hide_weapon()
        sequence_finished.emit()
        return
    _apply_pose(sequence_elapsed)


func _apply_pose(elapsed: float) -> void:
    if elapsed < DRAW_SECONDS:
        var progress := elapsed / DRAW_SECONDS
        var eased := 1.0 - pow(1.0 - progress, 3.0)
        position = HIDDEN_POSITION.bezier_interpolate(Vector3(-0.65, -0.45, -0.25), Vector3(-0.16, -0.1, -0.48), AIM_POSITION, eased)
        rotation = HIDDEN_ROTATION.lerp(AIM_ROTATION, eased)
        rotation += Vector3(0.12, -0.25, -0.2) * sin(progress * PI)
    elif elapsed < DRAW_SECONDS + HOLD_SECONDS:
        position = AIM_POSITION
        rotation = AIM_ROTATION
    else:
        var fire_time := elapsed - DRAW_SECONDS - HOLD_SECONDS
        if fire_time < 0.06:
            var kick := sin((fire_time / 0.06) * PI * 0.5)
            position = AIM_POSITION + Vector3(-0.02, 0.035, 0.13) * kick
            rotation = AIM_ROTATION + Vector3(0.34, -0.05, 0.1) * kick
        elif fire_time < 0.2:
            var recover := smoothstep(0.0, 1.0, (fire_time - 0.06) / 0.14)
            position = (AIM_POSITION + Vector3(-0.02, 0.035, 0.13)).lerp(AIM_POSITION, recover)
            rotation = (AIM_ROTATION + Vector3(0.34, -0.05, 0.1)).lerp(AIM_ROTATION, recover)
        else:
            var lower := smoothstep(0.0, 1.0, (fire_time - 0.2) / 0.3)
            position = AIM_POSITION.lerp(HIDDEN_POSITION, lower)
            rotation = AIM_ROTATION.lerp(HIDDEN_ROTATION, lower)


func _hide_weapon() -> void:
    sequence_active = false
    visible = false
    position = HIDDEN_POSITION
    rotation = HIDDEN_ROTATION


func _queue_hitscan() -> void:
    var aim_camera := get_parent() as Camera3D
    if aim_camera == null:
        return
    var screen_center := aim_camera.get_viewport().get_visible_rect().size * 0.5
    var origin := aim_camera.project_ray_origin(screen_center)
    var direction := aim_camera.project_ray_normal(screen_center)
    var closest := INF
    for target in get_aim_targets():
        var distance: float = screen_center.distance_to(target["screen"])
        if distance <= target["radius"] and distance < closest:
            closest = distance
            direction = (target["point"] - origin).normalized()
    # Sample aim at the one-second firing instant, not when Q was first pressed.
    pending_shots.append({
        "origin": origin,
        "direction": direction,
        "muzzle": muzzle.global_position
    })


func _physics_process(_delta: float) -> void:
    # Resolve on the next physics tick, where direct-space queries are safe.
    while not pending_shots.is_empty():
        var shot: Dictionary = pending_shots.pop_front()
        var origin: Vector3 = shot["origin"]
        var direction: Vector3 = shot["direction"]
        var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * hitscan_range, hitscan_collision_mask)
        var shooter: Node = get_parent()
        while shooter != null and not shooter is CollisionObject3D:
            shooter = shooter.get_parent()
        if shooter is CollisionObject3D:
            query.exclude = [shooter.get_rid()]
        var hit := get_world_3d().direct_space_state.intersect_ray(query)
        if not hit.is_empty():
            var target: Object = hit["collider"]
            if is_instance_valid(target) and target.has_method("apply_damage"):
                target.call("apply_damage", hitscan_damage, hit["position"], hit["normal"])
        var endpoint: Vector3 = hit["position"] if not hit.is_empty() else origin + direction * hitscan_range
        _spawn_tracer(shot["muzzle"], endpoint)
        shot_resolved.emit(hit)


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
    var effect := SHOT_TRACER.new()
    effect.name = "ShotTracer"
    var scene: Node = get_tree().current_scene
    if scene == null:
        scene = get_tree().root
    scene.add_child(effect)
    effect.setup(from, to, tracer_lifetime, tracer_width)
