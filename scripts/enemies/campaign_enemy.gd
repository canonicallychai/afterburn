extends CharacterBody3D

signal damaged(amount: float, remaining_health: float)
signal defeated(enemy: Node3D)
signal target_acquired(player: Node3D)
signal target_lost(player: Node3D)
signal ai_state_changed(previous_state: int, new_state: int)

enum AIState {
	IDLE,
	PURSUING
}

const SAPPER_AVATAR := preload("res://scripts/enemies/sapper_avatar.gd")
const ALIEN_AVATAR := preload("res://scripts/enemies/alien_avatar.gd")

## Replace the capsule with an animated body: the crawling Sapper Bot for the
## Pursuer, the rifle-carrying alien for the Gunner. The plain enemy stays a
## capsule.
@export var use_enemy_model: bool = true
@export var max_health: float = 100.0
@export var detection_range: float = 18.0
@export var disengage_range: float = 25.0
@export var line_of_sight_timeout: float = 1.5
@export_group("Movement")
@export var pursuit_speed: float = 8.0
@export var stopping_distance: float = 2.5
@export var gravity: float = 56.0

@onready var collision: CollisionShape3D = $Collision
@onready var visual: MeshInstance3D = $Visual
@onready var health_bar: Node3D = $HealthBar

var health: float = 0.0
var is_dead: bool = false
var debug_one_hit: bool = false
var current_target: Node3D = null
var time_without_sight: float = 0.0
var ai_state: AIState = AIState.IDLE
var avatar: Node3D = null

func _ready() -> void:
	health = maxf(max_health, 1.0)
	health_bar.set_health(health, health)
	add_to_group("aim_targets")
	_setup_avatar()

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_update_targeting(delta)
	_update_ai_state()
	_update_movement(delta)
	_update_avatar(delta)

## Which body this enemy type uses; empty keeps the capsule.
func _avatar_variant() -> String:
	return ""

func _setup_avatar() -> void:
	var variant := _avatar_variant()
	if not use_enemy_model or variant.is_empty():
		return
	avatar = SAPPER_AVATAR.new() if variant == "pursuer" else ALIEN_AVATAR.new()
	avatar.name = "EnemyModel"
	avatar.variant = variant
	add_child(avatar)
	# The capsule node stays for its transform and telegraph tilt; it just
	# stops drawing.
	visual.mesh = null

func _update_avatar(delta: float) -> void:
	if avatar == null:
		return
	var motion := get_real_velocity()
	var grounded := is_on_floor()
	var local_motion := global_basis.inverse() * motion
	avatar.update_turn_in_place(global_rotation.y, Vector2(local_motion.x, local_motion.z).length(), grounded, false, true, delta)
	local_motion = avatar.global_basis.inverse() * motion
	avatar.update_locomotion(local_motion, grounded, false, delta, true, false, Vector3.ZERO)
	_update_avatar_actions(delta)
	# Aim runs last: it also applies the weapon and swing poses for the frame.
	avatar.update_aim(_avatar_aim_pitch(), global_basis.x, delta)

## Subclasses drive their attack animation and crack glow here.
func _update_avatar_actions(_delta: float) -> void:
	pass

## Spine pitch in radians; negative leans forward.
func _avatar_aim_pitch() -> float:
	return 0.0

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
		if toward_player.length() > stopping_distance:
			move_direction = toward_player.normalized()
	
	velocity.x = move_direction.x * pursuit_speed
	velocity.z = move_direction.z * pursuit_speed
	
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta
	
	move_and_slide()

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
	var destination: Vector3 = target_point(player)

	var ray := PhysicsRayQueryParameters3D.create(origin, destination, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)

	return not hit.is_empty() and hit["collider"] == player

## Where sight and shots aim at a player: the middle of its collider. A fixed
## height would pass over a sliding player, whose collider is half as tall.
func target_point(player: Node3D) -> Vector3:
	var shape := player.get("collision") as CollisionShape3D
	if shape == null:
		shape = player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		return shape.global_position
	return player.global_position + Vector3.UP

func get_aim_point() -> Vector3:
	return collision.global_position

func get_aim_visual_radius() -> float:
	return 0.9

func is_aim_target_active() -> bool:
	return not is_dead

func get_hit_feedback_meshes() -> Array[MeshInstance3D]:
	if avatar != null:
		return avatar.get_body_meshes()
	return [visual]

func apply_damage(amount: float, hit_position: Vector3, _hit_normal: Vector3) -> void:
	if is_dead or amount <= 0.0:
		return
	var dealt: float = health if debug_one_hit else minf(amount, health)
	health = maxf(health - dealt, 0.0)
	health_bar.set_health(health, maxf(max_health, 1.0))
	damaged.emit(dealt, health)

	if health <= 0.0:
		die()
	elif avatar != null and avatar.has_method("flinch"):
		avatar.flinch(hit_position)

func die() -> void:
	if is_dead:
		return
	is_dead = true
	_lose_target()
	remove_from_group("aim_targets")
	visual.hide()
	if avatar != null:
		# Animated bodies play their own death and hide themselves after.
		if avatar.has_method("play_death"):
			avatar.play_death()
		else:
			if avatar.has_method("break_apart"):
				avatar.break_apart()
			avatar.hide()
	health_bar.hide()
	collision.set_deferred("disabled", true)
	defeated.emit(self)
