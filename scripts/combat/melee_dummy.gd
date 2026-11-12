extends "res://scripts/combat/training_dummy.gd"

const CLAW_SLASH := preload("res://scripts/combat/claw_slash.gd")
@export var attack_range: float = 4.0
@export var attack_damage: float = 25.0
@export var windup_seconds: float = 0.3
@export var cut_seconds: float = 0.2
@export var recovery_seconds: float = 0.35
@export var attack_cooldown: float = 0.4
var claw_effect: Node3D
var slash_spawned: bool = false
var attack_active: bool = false
var attack_elapsed: float = 0.0
var cooldown_remaining: float = 0.0
var hit_resolved: bool = false
var swing_side: float = 1.0
var swings_started: int = 0

func _physics_process(delta: float) -> void:
    if health <= 0.0:
        return
    cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
    var player := get_tree().get_first_node_in_group("combat_player") as Node3D
    if player == null:
        return
    if attack_active:
        var previous := attack_elapsed
        attack_elapsed += delta
        if not slash_spawned and previous < windup_seconds and attack_elapsed >= windup_seconds:
            slash_spawned = true
            _spawn_claw_slash()
        var hit_time := windup_seconds + cut_seconds * 0.5
        if not hit_resolved and previous < hit_time and attack_elapsed >= hit_time:
            hit_resolved = true
            _try_hit(player)
        if attack_elapsed >= windup_seconds + cut_seconds + recovery_seconds:
            attack_active = false
            cooldown_remaining = attack_cooldown
        _apply_attack_pose()
        return
    var toward := player.global_position - global_position
    toward.y = 0.0
    if toward.length() > 0.01:
        look_at(global_position + toward, Vector3.UP)
    if cooldown_remaining <= 0.0 and _player_in_range(player) and _has_line_of_sight(player):
        attack_active = true
        attack_elapsed = 0.0
        hit_resolved = false
        slash_spawned = false
        swing_side = -swing_side
        swings_started += 1
    _apply_attack_pose()

func _player_in_range(player: Node3D) -> bool:
    var chest := player.global_position + Vector3.UP * 1.25
    return global_position.distance_to(chest) <= attack_range

func _has_line_of_sight(player: Node3D) -> bool:
    var chest := player.global_position + Vector3.UP * 1.25
    var ray := PhysicsRayQueryParameters3D.create(global_position, chest, 1, [get_rid()])
    var hit := get_world_3d().direct_space_state.intersect_ray(ray)
    return not hit.is_empty() and hit["collider"] == player

func _try_hit(player: Node3D) -> void:
    if not _player_in_range(player) or not _has_line_of_sight(player):
        return
    var direction := (player.global_position + Vector3.UP * 1.25 - global_position).normalized()
    if (-global_basis.z).dot(direction) < 0.35:
        return
    # Use the same directional parry, damage feedback and HP handling as enemy gunfire.
    player.get_node("CombatReceiver").receive_shot(global_position + Vector3.UP * 0.25 - global_basis.z * 0.6, attack_damage, self)

func _spawn_claw_slash() -> void:
    if is_instance_valid(claw_effect):
        claw_effect.queue_free()
    claw_effect = Node3D.new()
    claw_effect.name = "ClawSlash"
    claw_effect.set_script(CLAW_SLASH)
    add_child(claw_effect)
    claw_effect.setup(global_transform, swing_side)

func _apply_attack_pose() -> void:
    var lean := 0.0
    if attack_active:
        if attack_elapsed < windup_seconds:
            lean = swing_side * deg_to_rad(8.0) * smoothstep(0.0, 1.0, attack_elapsed / windup_seconds)
        else:
            lean = -swing_side * deg_to_rad(6.0) * (1.0 - smoothstep(windup_seconds, windup_seconds + cut_seconds + recovery_seconds, attack_elapsed))
    body_mesh.rotation.z = lean

func apply_damage(amount: float, hit_position: Vector3, hit_normal: Vector3) -> void:
    super.apply_damage(amount, hit_position, hit_normal)
    if health <= 0.0:
        attack_active = false
        body_mesh.rotation.z = 0.0
        if is_instance_valid(claw_effect):
            claw_effect.queue_free()

func _reset_dummy() -> void:
    super._reset_dummy()
    attack_active = false
    attack_elapsed = 0.0
    cooldown_remaining = 0.0
    slash_spawned = false
    if is_instance_valid(claw_effect):
        claw_effect.queue_free()
    body_mesh.rotation.z = 0.0
