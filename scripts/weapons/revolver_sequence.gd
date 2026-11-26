extends Node3D

signal shot_fired
signal tracer_spawned(from: Vector3, to: Vector3)
signal shot_resolved(hit: Dictionary)
signal sequence_started
signal sequence_finished
signal enemy_killed
## Presentation-only kill notice for sounds, hit-stop and replays. Emitted with
## enemy_killed, and by the online guest for replicated kills, where
## enemy_killed's healing must not run.
signal kill_confirmed
signal successful_hit(is_gun: bool)

@export var hitscan_damage: float = 50.0
@export var hitscan_range: float = 200.0
@export_flags_3d_physics var hitscan_collision_mask: int = 1
@export var tracer_lifetime: float = 0.1
@export var tracer_width: float = 0.06
@export var aim_assist_size_multiplier: float = 1.0
@export var lock_capsule_size_multiplier: float = 2.5
@export var aim_detection_size_multiplier: float = 1.4

const SHOT_TRACER := preload("res://scripts/weapons/shot_tracer.gd")
const TARGET_OVERLAY := preload("res://scripts/weapons/revolver_target_overlay.gd")
const AMMO_METER := preload("res://scripts/ui/revolver_ammo_meter.gd")
var ammo_charge: float = 0.0
var network_replica := false
var predicting_local := false
var predicted_flash := false
var confirmed_flash := false
var ammo_display: Control
var shot_cooldown_remaining: float = 0.0

@onready var muzzle: Marker3D = $Revolver.get_muzzle()
@onready var muzzle_flash: CPUParticles3D = $Revolver.get_muzzle_flash()

const DRAW_SECONDS: float = 0.5
const HOLD_SECONDS: float = 0.5
var total_seconds: float = 1.52
var sequence_active: bool = false
var sequence_elapsed: float = 0.0
var pending_shots: Array[Dictionary] = []


func _ready() -> void:
    var threat := preload("res://scripts/combat/gun_threat_source.gd").new(get_parent().get_parent(), Callable(self, "is_gun_threat_active"), Callable(self, "get_gun_threat_timing"))
    add_child(threat)
    total_seconds = $Revolver.get_duration()
    ammo_display = Control.new()
    ammo_display.name = "AmmoMeter"
    ammo_display.set_script(AMMO_METER)
    get_parent().get_parent().get_node("HUD").add_child(ammo_display)
    _attach_ammo_to_health.call_deferred()
    ammo_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ammo_display.set_charge(ammo_charge)
    var blade := get_node_or_null("../BladeHolder")
    if blade != null:
        blade.target_hit.connect(_on_blade_hit)
    _hide_weapon()
    var layer := CanvasLayer.new()
    layer.name = "TargetOverlay"
    layer.layer = 20 # Draw targeting UI after the world-only screen filters.
    add_child(layer)
    var overlay := TARGET_OVERLAY.new()
    overlay.weapon = self
    layer.add_child(overlay)

func _attach_ammo_to_health() -> void:
    var health_meter := get_parent().get_parent().get_node("HUD/InstrumentViewport/InstrumentCluster/HealthMeter") as Control
    ammo_display.reparent(health_meter.get_parent(), false)
    health_meter.item_rect_changed.connect(_position_ammo_beside_dial.bind(health_meter))
    _position_ammo_beside_dial(health_meter)

func _position_ammo_beside_dial(health_meter: Control) -> void:
    var ammo_size := Vector2(ammo_display.bar_width * 2.0 + ammo_display.bar_gap, ammo_display.bar_height)
    ammo_display.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    ammo_display.size = ammo_size
    var dial := get_parent().get_parent().get_node("HUD/InstrumentViewport/InstrumentCluster/BottomCircle") as Control
    var center := dial.position + dial.size * dial.scale * 0.5
    ammo_display.scale = dial.scale
    ammo_display.position = center + Vector2(12.0, dial.radius + dial.line_width * 0.5 - ammo_size.y) * dial.scale

func is_aiming() -> bool:
    return sequence_active and sequence_elapsed < DRAW_SECONDS + HOLD_SECONDS

func is_gun_threat_active() -> bool:
    var receiver := get_parent().get_parent().get_node_or_null("CombatReceiver")
    return is_aiming() and (receiver == null or receiver.health > 0.0)

func get_gun_threat_timing() -> Dictionary:
    return {"elapsed": sequence_elapsed, "duration": total_seconds, "shot_time": DRAW_SECONDS + HOLD_SECONDS}

func get_aim_targets() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    var camera := get_parent() as Camera3D
    if camera == null:
        return result
    for target in get_tree().get_nodes_in_group("aim_targets"):
        if target == camera.get_parent():
            continue
        if not target.has_method("get_aim_point") or not target.has_method("is_aim_target_active") or not target.is_aim_target_active():
            continue
        var point: Vector3 = target.get_aim_point()
        if camera.is_position_behind(point) or camera.global_position.distance_to(point) > hitscan_range:
            continue
        var screen := camera.unproject_position(point)
        var body_radius: float = target.get_aim_visual_radius() if target.has_method("get_aim_visual_radius") else 1.0
        var body_edge := camera.unproject_position(point + camera.global_basis.y * body_radius)
        var lock_radius := screen.distance_to(body_edge)
        if target.has_method("get_aim_screen_radius"):
            lock_radius = target.get_aim_screen_radius(camera)
        var assist_radius := lock_radius * aim_assist_size_multiplier
        var crosshair := camera.get_viewport().get_visible_rect().size * 0.5
        if screen.distance_to(crosshair) > assist_radius * aim_detection_size_multiplier:
            continue
        if target.has_method("get_capsule_screen_circle"):
            var capsule: Dictionary = target.get_capsule_screen_circle(camera)
            lock_radius = capsule["radius"]
        else:
            var collider := target.get_node_or_null("Collision") as CollisionShape3D
            if collider != null:
                var width_radius := body_radius
                if collider.shape is CapsuleShape3D:
                    width_radius = collider.shape.radius
                elif collider.shape is BoxShape3D:
                    width_radius = collider.shape.size.x * 0.5
                var width_edge := camera.unproject_position(point + camera.global_basis.x * width_radius)
                lock_radius = screen.distance_to(width_edge)
        result.append({"id": target.get_instance_id(), "point": point, "screen": screen, "radius": assist_radius, "target_radius": lock_radius * lock_capsule_size_multiplier, "target_screen": screen})
    return result


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("use_revolver") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        start_sequence()
        get_viewport().set_input_as_handled()


func start_sequence() -> void:
    if network_replica: return
    var blade := get_node_or_null("../BladeHolder")
    if sequence_active or shot_cooldown_remaining > 0.0 or ammo_charge < 100.0 or (blade != null and blade.swing_active):
        return
    sequence_active = true
    shot_cooldown_remaining = total_seconds + (blade.get_node("Blade").return_clip.length if blade != null else 0.0)
    sequence_elapsed = 0.0
    sequence_started.emit()
    visible = true
    _apply_pose(0.0)


func _process(delta: float) -> void:
    if network_replica:
        shot_cooldown_remaining = maxf(0.0, shot_cooldown_remaining-delta)
        if sequence_active:
            var before := sequence_elapsed
            sequence_elapsed = minf(sequence_elapsed + delta, total_seconds)
            _apply_pose(sequence_elapsed)
            if predicting_local and before < DRAW_SECONDS+HOLD_SECONDS and sequence_elapsed >= DRAW_SECONDS+HOLD_SECONDS and not confirmed_flash:
                predicted_flash = true
                muzzle_flash.restart()
                muzzle_flash.emitting = true
                shot_fired.emit()
            if sequence_elapsed >= total_seconds: visible = false
        return
    shot_cooldown_remaining = maxf(0.0, shot_cooldown_remaining - delta)
    if not sequence_active:
        return
    var previous_elapsed := sequence_elapsed
    sequence_elapsed = minf(sequence_elapsed + delta, total_seconds)
    if previous_elapsed < DRAW_SECONDS + HOLD_SECONDS and sequence_elapsed >= DRAW_SECONDS + HOLD_SECONDS:
        _set_ammo_charge(ammo_charge - 100.0)
        _apply_pose(DRAW_SECONDS + HOLD_SECONDS)
        _queue_hitscan()
        muzzle_flash.restart()
        muzzle_flash.lifetime = 0.1
        muzzle_flash.emitting = true
        shot_fired.emit()
    if sequence_elapsed >= total_seconds:
        _apply_pose(total_seconds)
        _hide_weapon()
        sequence_finished.emit()
        return
    _apply_pose(sequence_elapsed)


func _apply_pose(elapsed: float) -> void:
    position = Vector3.ZERO
    rotation = Vector3.ZERO
    $Revolver.sample(elapsed)

func _hide_weapon() -> void:
    sequence_active = false
    visible = false
    position = Vector3.ZERO
    rotation = Vector3.ZERO


func _queue_hitscan() -> void:
    if network_replica: return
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
    if network_replica: return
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
                var damageable: bool = not target.has_method("is_aim_target_active") or target.call("is_aim_target_active")
                if damageable:
                    var blocked := false
                    if target.has_method("receive_attack"):
                        blocked = target.call("receive_attack", origin, hitscan_damage, shooter as Node3D)
                    else:
                        target.call("apply_damage", hitscan_damage, hit["position"], hit["normal"])
                    if not blocked:
                        _reward_damage(target, 50.0, true)
        var endpoint: Vector3 = hit["position"] if not hit.is_empty() else origin + direction * hitscan_range
        _spawn_tracer(shot["muzzle"], endpoint)
        shot_resolved.emit(hit)



func _set_ammo_charge(value: float) -> void:
    ammo_charge = clampf(value, 0.0, 200.0)
    if ammo_display != null:
        ammo_display.set_charge(ammo_charge)

func add_ammo_charge(amount: float) -> void:
    _set_ammo_charge(ammo_charge + maxf(amount, 0.0))

func _hit_killed_target(target: Object) -> bool:
    return not is_instance_valid(target) or (target.has_method("is_aim_target_active") and not target.call("is_aim_target_active"))

func _on_blade_hit(target: Node) -> void:
    _reward_damage(target, 25.0)

func _reward_damage(target: Object, hit_charge: float, is_gun: bool = false) -> void:
    successful_hit.emit(is_gun)
    var killed := _hit_killed_target(target)
    add_ammo_charge(100.0 if killed else hit_charge)
    if killed:
        get_parent().get_node("ViewmodelRenderer").flash_kill(target)
        enemy_killed.emit()
        kill_confirmed.emit()

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
    tracer_spawned.emit(from, to)
    var effect := SHOT_TRACER.new()
    effect.name = "ShotTracer"
    var scene: Node = get_tree().current_scene
    if scene == null:
        scene = get_tree().root
    scene.add_child(effect)
    effect.setup(from, to, tracer_lifetime, tracer_width)

func cancel_actions() -> void:
    pending_shots.clear()
    var was_active := sequence_active
    _hide_weapon()
    muzzle_flash.emitting = false
    if was_active:
        sequence_finished.emit()

func reset_combat_state() -> void:
    cancel_actions()
    sequence_elapsed = 0.0
    shot_cooldown_remaining = 0.0
    _set_ammo_charge(0.0)


