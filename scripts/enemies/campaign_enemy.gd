extends CharacterBody3D

const ENEMY_BODY := preload("res://scripts/enemies/enemy_body.gd")

signal damaged(amount: float, remaining_health: float)
signal defeated(enemy: Node3D)
signal target_acquired(player: Node3D)
signal target_lost(player: Node3D)
signal ai_state_changed(previous_state: int, new_state: int)

enum AIState {
	IDLE,
	PURSUING
}

@export var max_health: float = 100.0
@export var detection_range: float = 18.0
@export var disengage_range: float = 25.0
@export var line_of_sight_timeout: float = 1.5
@export_group("Movement")
@export var pursuit_speed: float = 8.0
@export var stopping_distance: float = 2.5
@export var gravity: float = 56.0
## Steps that would drop further than this are refused, so enemies stop at ledges.
@export var max_step_down: float = 1.5
## Falling below this height counts as a defeat, so a fall cannot stall an encounter.
@export var fall_out_height: float = -20.0

@onready var collision: CollisionShape3D = $Collision
@onready var visual: MeshInstance3D = $Visual
@onready var health_bar: Node3D = $HealthBar

var health: float = 0.0
var is_dead: bool = false
var current_target: Node3D = null
var time_without_sight: float = 0.0
var ai_state: AIState = AIState.IDLE
## The visible 3D character. The capsule Visual stays hidden as the old placeholder.
var body: Node3D

func _ready() -> void:
	health = maxf(max_health, 1.0)
	health_bar.set_health(health, health)
	add_to_group("aim_targets")
	visual.hide()
	body = ENEMY_BODY.new()
	body.name = "Body"
	add_child(body)
	body.setup(self, body_tint())

## Each enemy type wears its own colour; pursuers are red.
func body_tint() -> Color:
	return ENEMY_BODY.PURSUER_TINT

func _process(delta: float) -> void:
	if is_instance_valid(body):
		body.aim_pitch = _pitch_toward(current_target)
		body.animate(delta)

func _pitch_toward(target: Node3D) -> float:
	if is_dead or not is_instance_valid(target):
		return 0.0
	var offset := target.global_position - global_position
	return atan2(offset.y, maxf(Vector2(offset.x, offset.z).length(), 0.01))

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if global_position.y < fall_out_height:
		die()
		return
	_update_targeting(delta)
	_update_ai_state()
	_update_movement(delta)

func _update_targeting(delta: float) -> void:
	if is_dead:
		return
	if is_instance_valid(current_target):
		var distance := global_position.distance_to(current_target.global_position)
		if distance > maxf(disengage_range, detection_range):
			_lose_target()
			return
		if _has_line_of_sight(current_target):
			time_without_sight = 0.0
		else:
			time_without_sight += delta
			if time_without_sight >= line_of_sight_timeout:
				_lose_target()
		return
	
	current_target =  null
	var player := get_tree().get_first_node_in_group("combat_player") as Node3D
	if player == null:
		return
	
	var distance := global_position.distance_to(player.global_position)
	if distance <= detection_range and _has_line_of_sight(player):
		current_target = player
		time_without_sight = 0.0
		target_acquired.emit(player)
		print("Campaign enemy acquired player")

func _update_ai_state() -> void:
	var next_state: AIState = AIState.IDLE
	
	if is_instance_valid(current_target):
		next_state = AIState.PURSUING
	if next_state == ai_state:
		return
	
	var previous_state: AIState = ai_state
	ai_state = next_state
	
	ai_state_changed.emit(previous_state, ai_state)
	print("Enemy AI state: ", AIState.keys()[ai_state])

func _update_movement(delta: float) -> void:
	var move_direction := Vector3.ZERO
	
	if ai_state == AIState.PURSUING and is_instance_valid(current_target):
		var toward_player: Vector3 = (current_target.global_position - global_position)
		toward_player.y = 0.0
		
		if toward_player.length_squared() > 0.0001:
			look_at(global_position + toward_player, Vector3.UP)
		if toward_player.length() > stopping_distance and _has_ground_ahead(toward_player):
			move_direction = toward_player.normalized()
	
	velocity.x = move_direction.x * pursuit_speed
	velocity.z = move_direction.z * pursuit_speed
	
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta
	
	move_and_slide()

## Probes the floor just ahead; a missing floor means a ledge, so stay put.
func _has_ground_ahead(direction: Vector3) -> bool:
	direction.y = 0.0
	if direction.is_zero_approx() or not is_on_floor():
		return true
	var probe := global_position + direction.normalized() * 0.9 + Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * (0.5 + max_step_down), 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _lose_target() -> void:
	var previous_target := current_target
	current_target = null
	
	if is_instance_valid(previous_target):
		target_lost.emit(previous_target)
		print("Campaign enemy lost player")

func _has_line_of_sight(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	
	var origin: Vector3 = collision.global_position
	var destination: Vector3 = player.global_position + Vector3.UP
	
	var ray := PhysicsRayQueryParameters3D.create(origin, destination, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	
	return not hit.is_empty() and hit["collider"] == player

func get_aim_point() -> Vector3:
	return collision.global_position

func get_aim_visual_radius() -> float:
	return 0.9

func is_aim_target_active() -> bool:
	return not is_dead

func get_hit_feedback_meshes() -> Array[MeshInstance3D]:
	if is_instance_valid(body) and not body.meshes().is_empty():
		return body.meshes()
	return [visual]

func apply_damage(amount: float, _hit_position: Vector3, _hit_normal: Vector3) -> void:
	if is_dead or amount <= 0.0:
		return
	var dealt: float = minf(amount, health)
	health = maxf(health - dealt, 0.0)
	health_bar.set_health(health, maxf(max_health, 1.0))
	if is_instance_valid(body):
		body.flash_damage(health, maxf(max_health, 1.0))
	damaged.emit(dealt, health)

	if health <= 0.0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	_lose_target()
	remove_from_group("aim_targets")
	visual.hide()
	health_bar.hide()
	collision.set_deferred("disabled", true)
	if is_instance_valid(body):
		body.die(_knockback())
	defeated.emit(self)

## Defeated bodies fall away from the player, like a player knockout.
func _knockback() -> Vector3:
	var away := global_basis.z
	var player := get_tree().get_first_node_in_group("combat_player") as Node3D
	if player != null:
		away = global_position - player.global_position
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = global_basis.z
	return away.normalized() * 9.0 + Vector3.UP * 3.0
