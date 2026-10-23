class_name ShootingTarget
extends StaticBody3D
## Practice target for the gun. Takes damage, breaks, then respawns.

signal destroyed

@export var max_health: float = 50.0
@export var respawn_time: float = 2.0
## Side-to-side travel in meters. 0 keeps the target still.
@export var move_distance: float = 0.0
@export var move_speed: float = 1.5

@onready var mesh: MeshInstance3D = $Mesh
@onready var collision: CollisionShape3D = $Collision
@onready var health_label: Label3D = $HealthLabel

var health: float
var _start_position: Vector3
var _time: float = 0.0
var _material: StandardMaterial3D
var _base_color: Color


func _ready() -> void:
	health = max_health
	_start_position = position
	# Each target gets its own material so only the one you hit flashes.
	_material = mesh.get_active_material(0).duplicate()
	mesh.material_override = _material
	_base_color = _material.albedo_color
	_update_label()


func _physics_process(delta: float) -> void:
	if move_distance > 0.0:
		_time += delta
		position = _start_position + Vector3.RIGHT * sin(_time * move_speed) * move_distance * 0.5


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	_update_label()
	_show_damage_number(amount)

	_material.albedo_color = Color.WHITE
	var flash := create_tween()
	flash.tween_property(_material, "albedo_color", _base_color, 0.15)

	if health <= 0.0:
		_break()


func _break() -> void:
	collision.set_deferred("disabled", true)
	health_label.visible = false
	destroyed.emit()

	var tween := create_tween()
	tween.tween_property(mesh, "scale", Vector3.ZERO, 0.15)
	tween.tween_interval(respawn_time)
	tween.tween_callback(_respawn)


func _respawn() -> void:
	health = max_health
	collision.set_deferred("disabled", false)
	health_label.visible = true
	_update_label()
	create_tween().tween_property(mesh, "scale", Vector3.ONE, 0.2)


func _update_label() -> void:
	health_label.text = "%d" % ceili(health)


func _show_damage_number(amount: float) -> void:
	var label := Label3D.new()
	label.text = "%d" % roundi(amount)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 48
	label.outline_size = 8
	label.pixel_size = 0.01
	label.modulate = Color(1.0, 0.75, 0.2)
	get_tree().current_scene.add_child(label)
	label.global_position = health_label.global_position + Vector3(randf_range(-0.4, 0.4), 0.2, 0.0)

	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + 1.0, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(label.queue_free)
