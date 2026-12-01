extends "res://scripts/enemies/campaign_enemy.gd"

const CLAW_SLASH := preload("res://scripts/combat/claw_slash.gd")

enum MeleePhase {
	READY,
	WINDUP,
	CUT,
	RECOVERY
}

@export_group("Melee Attack")
@export var melee_range: float = 3.0
@export var attack_damage: float = 25.0
@export var windup_seconds: float = 0.45
@export var cut_seconds: float = 0.2
@export var recovery_seconds: float = 0.65

var melee_phase: MeleePhase = MeleePhase.READY
var phase_timer: float = 0.0
var hit_resolved: bool = false
var swing_side: float = 1.0
var claw_effect: Node3D

## Heights of the attack origin and claw slash. They shrink with the body.
var attack_height: float = 1.2
var slash_height: float = 1.1

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_dead:
		return

	_update_melee(delta)

func _avatar_variant() -> String:
	return "pursuer"

func _setup_avatar() -> void:
	super._setup_avatar()
	if avatar != null and avatar.has_method("get_model_height"):
		_fit_to_model(avatar.get_model_height())

## Sizes the hitbox, health bar and attack to a shorter body (the Sapper Bot),
## so shots and slashes line up with what the player sees.
func _fit_to_model(height: float) -> void:
	if height <= 0.0:
		return
	# The capsule resource is shared by every enemy instance: copy it first.
	var capsule := (collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	capsule.height = maxf(height + 0.1, capsule.radius * 2.0)
	collision.shape = capsule
	collision.position.y = capsule.height * 0.5
	visual.position.y = collision.position.y
	health_bar.position.y = height + 0.3
	attack_height = height * 0.6
	slash_height = height * 0.55

## Maps the attack phases onto the shared swing clock (0 to 0.5): the windup
## holds the anticipation, the cut crosses the hit window at 0.26, recovery is
## follow-through. The body's lights heat up across the windup so the player
## can read when to parry.
func _update_avatar_actions(delta: float) -> void:
	var swing_time := 0.0
	var heat := 0.0

	match melee_phase:
		MeleePhase.WINDUP:
			var t := 1.0 - phase_timer / maxf(windup_seconds, 0.001)
			swing_time = lerpf(0.0, 0.18, t)
			heat = t
		MeleePhase.CUT:
			var t := 1.0 - phase_timer / maxf(cut_seconds, 0.001)
			swing_time = lerpf(0.18, 0.34, t)
			heat = 1.0
		MeleePhase.RECOVERY:
			var t := 1.0 - phase_timer / maxf(recovery_seconds, 0.001)
			swing_time = lerpf(0.34, 0.5, t)
			heat = 1.0 - t

	var swinging := melee_phase != MeleePhase.READY
	avatar.update_sword_swing(swinging, swing_time, 0 if swing_side > 0.0 else 1, delta)
	avatar.set_tell(heat)

func _update_melee(delta: float) -> void:
	if not is_instance_valid(current_target):
		_reset_attack()
		return
	
	if melee_phase == MeleePhase.READY:
		if _player_in_melee_range(current_target) and _has_line_of_sight(current_target):
			_start_windup()
		return
	
	phase_timer = maxf(phase_timer - delta, 0.0)
	
	match melee_phase:
		MeleePhase.WINDUP:
			if phase_timer <= 0.0:
				_start_cut()
		
		MeleePhase.CUT:
			if not hit_resolved and phase_timer <= cut_seconds * 0.5:
				hit_resolved = true
				_try_hit(current_target)
			if phase_timer <= 0.0:
				_start_recovery()
		
		MeleePhase.RECOVERY:
			if phase_timer <= 0.0:
				melee_phase = MeleePhase.READY

func _start_windup() -> void:
	melee_phase = MeleePhase.WINDUP
	phase_timer = windup_seconds
	hit_resolved = false
	swing_side = -swing_side
	
	visual.rotation.z = swing_side * deg_to_rad(12.0)
	
	print("Pursuer: windup")

func _start_cut() -> void:
	melee_phase = MeleePhase.CUT
	phase_timer = cut_seconds
	
	visual.rotation.z = -swing_side * deg_to_rad(9.0)
	_spawn_claw_slash()
	print("Pursuer: claw slash")

func _start_recovery() -> void:
	melee_phase = MeleePhase.RECOVERY
	phase_timer = recovery_seconds
	visual.rotation.z = 0.0
	
	print("Pursuer: recovery")

func _player_in_melee_range(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	var toward: Vector3 = player.global_position - global_position
	toward.y = 0.0
	
	return toward.length() <= melee_range

func _try_hit(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	if not _player_in_melee_range(player):
		return
	if not _has_line_of_sight(player):
		return
	
	var direction: Vector3 = player.global_position - global_position
	direction.y = 0.0
	
	if direction.length_squared() < 0.0001:
		return
	
	direction = direction.normalized()
	
	if (-global_basis.z).dot(direction) < 0.35:
		return
	
	var receiver := player.get_node_or_null("CombatReceiver")
	if receiver == null:
		return
	
	var attack_origin: Vector3 = (global_position + Vector3.UP * attack_height - global_basis.z * 0.6)
	receiver.receive_shot(attack_origin, attack_damage, self)
	print("Pursuer: melee hit resolved")

func _spawn_claw_slash() -> void:
	if is_instance_valid(claw_effect):
		claw_effect.queue_free()
	
	claw_effect = CLAW_SLASH.new()
	claw_effect.name = "ClawSlash"
	add_child(claw_effect)
	
	var effect_transform := Transform3D(global_basis, global_position + Vector3.UP * slash_height)
	claw_effect.setup(effect_transform, swing_side)

func _update_movement(delta: float) -> void:
	if melee_phase != MeleePhase.READY:
		velocity.x = 0.0
		velocity.z = 0.0
		
		if is_on_floor():
			velocity.y = -0.1
		else:
			velocity.y -= gravity * delta
		
		move_and_slide()
		return
	
	super._update_movement(delta)

func _reset_attack() -> void:
	melee_phase = MeleePhase.READY
	phase_timer = 0.0
	hit_resolved = false
	
	visual.rotation.z = 0.0
	
	if is_instance_valid(claw_effect):
		claw_effect.queue_free()
	claw_effect = null

func die() -> void:
	if is_dead:
		return
	
	_reset_attack()
	super.die()
