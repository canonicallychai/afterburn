class_name Gun
extends Node3D
## Hitscan gun. Place it under the player's Camera3D.
## Left-click fires a ray from the screen center.

signal fired
signal hit(target: Node, hit_position: Vector3)

@export_group("Shooting")
@export var damage: float = 10.0
## Shots per second.
@export var fire_rate: float = 4.0
## Hold the button to keep firing.
@export var automatic: bool = false
@export var max_range: float = 200.0
## Push applied to RigidBody3D targets.
@export var impact_force: float = 10.0

@export_group("Recoil")
## How far the gun moves back per shot, in meters.
@export var recoil_kick: float = 0.06
## How far the gun tilts up per shot, in degrees.
@export var recoil_pitch: float = 8.0
@export var recoil_recovery: float = 12.0

@export_group("Effects")
@export var flash_time: float = 0.05
@export var impact_lifetime: float = 2.0

@onready var model: Node3D = $Model
@onready var flash_mesh: MeshInstance3D = $Model/Muzzle/FlashMesh
@onready var flash_light: OmniLight3D = $Model/Muzzle/FlashLight

var _cooldown: float = 0.0
var _flash_remaining: float = 0.0
var _was_captured: bool = false
var _rest_position: Vector3
var _rest_pitch: float
var _impact_mesh: SphereMesh


func _ready() -> void:
	_rest_position = model.position
	_rest_pitch = model.rotation.x
	_set_flash(false)

	var impact_material := StandardMaterial3D.new()
	impact_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	impact_material.albedo_color = Color(1.0, 0.55, 0.15)
	_impact_mesh = SphereMesh.new()
	_impact_mesh.radius = 0.04
	_impact_mesh.height = 0.08
	_impact_mesh.material = impact_material


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)

	# Only fire while the mouse is captured, and skip the click that recaptures it.
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var wants_fire := Input.is_action_pressed("shoot") if automatic else Input.is_action_just_pressed("shoot")
	if captured and _was_captured and wants_fire and _cooldown <= 0.0:
		shoot()
	_was_captured = captured

	# Ease back to rest after recoil.
	var t := 1.0 - exp(-recoil_recovery * delta)
	model.position = model.position.lerp(_rest_position, t)
	model.rotation.x = lerp_angle(model.rotation.x, _rest_pitch, t)

	if _flash_remaining > 0.0:
		_flash_remaining -= delta
		if _flash_remaining <= 0.0:
			_set_flash(false)


func shoot() -> void:
	_cooldown = 1.0 / fire_rate
	_flash_remaining = flash_time
	_set_flash(true)
	model.position.z += recoil_kick
	model.rotation.x += deg_to_rad(recoil_pitch)
	fired.emit()

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var aim := -camera.global_transform.basis.z
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + aim * max_range)
	var shooter := _find_shooter()
	if shooter:
		query.exclude = [shooter.get_rid()]

	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return

	var target: Node = result.collider
	var hit_position: Vector3 = result.position
	# Anything with take_damage(amount) can be hurt, e.g. future enemies.
	if target.has_method("take_damage"):
		target.call("take_damage", damage)
	var body := target as RigidBody3D
	if body:
		body.apply_impulse(aim * impact_force, hit_position - body.global_position)

	_spawn_impact(hit_position, result.normal)
	hit.emit(target, hit_position)


func _spawn_impact(hit_position: Vector3, normal: Vector3) -> void:
	var impact := MeshInstance3D.new()
	impact.mesh = _impact_mesh
	impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(impact)
	impact.global_position = hit_position + normal * 0.01

	var tween := impact.create_tween()
	tween.tween_interval(impact_lifetime)
	tween.tween_property(impact, "scale", Vector3.ZERO, 0.2)
	tween.tween_callback(impact.queue_free)


func _set_flash(on: bool) -> void:
	flash_mesh.visible = on
	flash_light.visible = on


func _find_shooter() -> CollisionObject3D:
	var node: Node = get_parent()
	while node:
		if node is CollisionObject3D:
			return node
		node = node.get_parent()
	return null
