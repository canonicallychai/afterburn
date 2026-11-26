extends Node3D
## 3D character body for campaign enemies. Reuses the player's rig and its
## code-driven animation layers, tinted per enemy type, and is driven from the
## enemy's movement and attack state every frame. Collision, AI and damage stay
## on the enemy; this node is presentation only.

const AVATAR := preload("res://scripts/player/animation/world_character.gd")
const RAGDOLL := preload("res://scripts/player/animation/player_ragdoll.gd")
const DAMAGE_FILL := preload("res://scripts/combat/damage_fill.gd")
const PURSUER_TINT := Color(0.92, 0.34, 0.3)
const GUNNER_TINT := Color(0.96, 0.7, 0.32)
const GUN_SEQUENCE_SECONDS := 1.52

## How long a defeated enemy's ragdoll stays before the body is removed.
@export var corpse_seconds: float = 8.0

var enemy: CharacterBody3D
var avatar: Node3D
var ragdoll: Node
var hit_feedback: Node3D
var corpse_remaining: float = 0.0
var swing_active: bool = false
var swing_elapsed: float = 0.0
var gun_active: bool = false
var gun_elapsed: float = 0.0
var aim_pitch: float = 0.0


func setup(owner_enemy: CharacterBody3D, tint: Color) -> void:
	enemy = owner_enemy
	avatar = AVATAR.new()
	avatar.name = "Character"
	add_child(avatar)
	avatar.set_body_layer(1)
	avatar.set_team_tint(tint)
	avatar.reset_turn_in_place(enemy.global_rotation.y)
	ragdoll = RAGDOLL.new()
	ragdoll.name = "Ragdoll"
	add_child(ragdoll)
	hit_feedback = DAMAGE_FILL.new()
	hit_feedback.name = "HitFeedback"
	add_child(hit_feedback)
	hit_feedback.setup(avatar.model)


## Builds the tinted materials once, at level load, so the first encounter does
## not stall while the character textures are converted. Works on a model that
## never enters the scene tree, so nothing else notices it.
static func warm_up() -> void:
	var sample: Node3D = AVATAR.new()
	var model: Node = AVATAR.MODEL.instantiate()
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var original: Material = mesh.get_active_material(surface)
			for tint in [PURSUER_TINT, GUNNER_TINT]:
				sample._tinted_material(original, tint)
	model.free()
	sample.free()


func animate(delta: float) -> void:
	if not is_instance_valid(avatar) or not avatar.visible:
		return
	if ragdoll.active:
		ragdoll.update_pose()
		corpse_remaining -= delta
		if corpse_remaining <= 0.0:
			remove_corpse()
		return
	var grounded := enemy.is_on_floor()
	var flat := avatar.global_basis.inverse() * Vector3(enemy.velocity.x, 0.0, enemy.velocity.z)
	avatar.update_turn_in_place(enemy.global_rotation.y, Vector2(flat.x, flat.z).length(), grounded, false, true, delta)
	avatar.update_locomotion(avatar.global_basis.inverse() * enemy.velocity, grounded, false, delta, true, false, Vector3.ZERO)
	avatar.update_sword_swing(swing_active, swing_elapsed, 0, delta)
	avatar.update_sword_parry(false, false, 0.0, delta)
	avatar.update_gun_sequence(gun_active, gun_elapsed, GUN_SEQUENCE_SECONDS, delta)
	avatar.update_aim(aim_pitch, enemy.global_basis.x, delta)


func flash_damage(health: float, maximum: float) -> void:
	hit_feedback.show_damage(health, maximum)


## Hands the body to physics like a player knockout, then removes it later.
func die(push: Vector3) -> void:
	swing_active = false
	gun_active = false
	hit_feedback.clear()
	avatar.katana_attachment.hide()
	avatar.gun_pose.attachment.hide()
	ragdoll.start(avatar, null, enemy.velocity, push)
	corpse_remaining = corpse_seconds


func remove_corpse() -> void:
	avatar.hide()
	ragdoll.stop()


func meshes() -> Array[MeshInstance3D]:
	return hit_feedback.source_meshes
