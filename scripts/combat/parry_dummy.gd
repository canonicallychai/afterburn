extends "res://scripts/combat/training_dummy.gd"

const GUN := preload("res://scenes/weapons/revolver_viewmodel.tscn")
const TRACER := preload("res://scripts/weapons/shot_tracer.gd")
@export var shot_interval: float = 1.5
var firing: bool = false
var shot_elapsed: float = 0.0
var gun: Node3D
var shots_fired: int = 0

func _ready() -> void:
    super._ready()
    var threat := preload("res://scripts/combat/gun_threat_source.gd").new(self, Callable(self, "is_gun_threat_active"), Callable(self, "get_gun_threat_timing"))
    add_child(threat)
    gun = GUN.instantiate()
    gun.position = Vector3(0.8, 0.5, -0.8)
    add_child(gun)
    _update_display()

func is_gun_threat_active() -> bool:
    return firing and health > 0.0

func get_gun_threat_timing() -> Dictionary:
    return {"elapsed": shot_elapsed, "duration": shot_interval, "shot_time": shot_interval, "cycle": shots_fired}

func apply_melee_hit(_amount: float, _point: Vector3, _normal: Vector3) -> void:
    _show_hit_feedback()
    firing = not firing
    shot_elapsed = 0.0
    _update_display()

func _update_display() -> void:
    super._update_display()
    role_label.text = "—  GUNSLINGER · " + ("ACTIVE" if firing else "DORMANT") + "  —"

func _physics_process(delta: float) -> void:
    if health <= 0.0:
        firing = false
        shot_elapsed = 0.0
        return
    var player := get_tree().get_first_node_in_group("combat_player") as Node3D
    if player == null:
        return
    var camera := player.get_node("Camera3D") as Camera3D
    gun.look_at(camera.global_position, Vector3.UP)
    if not firing:
        return
    shot_elapsed += delta
    if shot_elapsed >= shot_interval:
        shot_elapsed = fmod(shot_elapsed, shot_interval)
        fire_at(player)

func fire_at(player: Node3D) -> void:
    var camera := player.get_node("Camera3D") as Camera3D
    var muzzle := gun.get_node("Muzzle") as Marker3D
    var origin := muzzle.global_position
    var audio := get_node_or_null("/root/AudioManager")
    if audio != null:
        audio.play_at(&"revolver_shot", origin)
    var destination := camera.global_position - Vector3.UP * 0.35
    var direction := (destination - origin).normalized()
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 200.0, 1, [get_rid()])
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    var endpoint: Vector3 = hit["position"] if not hit.is_empty() else origin + direction * 200.0
    var blocked := false
    if not hit.is_empty() and hit["collider"] == player:
        var receiver := player.get_node("CombatReceiver")
        if receiver.receive_shot(origin, 50.0, self):
            blocked = true
            endpoint = receiver.last_parry_point
    var tracer := TRACER.new()
    tracer.name = "EnemyShotTracer"
    get_tree().root.add_child(tracer)
    tracer.setup(origin, endpoint, 0.05, 0.06)
    if blocked:
        # Render the deflected shot with the blade so its endpoint is not hidden by the arms.
        tracer.layers = 1 << 19
        for geometry in tracer.find_children("*", "GeometryInstance3D", true, false):
            geometry.layers = 1 << 19
    var flash := gun.get_node("Muzzle/MuzzleFlash") as CPUParticles3D
    flash.lifetime = 0.065
    flash.restart()
    flash.emitting = true
    shots_fired += 1

