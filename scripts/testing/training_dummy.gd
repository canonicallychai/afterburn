class_name TrainingDummy
extends StaticBody3D
## Humanoid training dummy for testing the gun. Wobbles when hit, tracks
## damage and DPS, falls over at 0 health, then stands back up.

signal knocked_down

@export var max_health: float = 100.0
## Seconds without being hit before health refills and stats reset.
@export var reset_delay: float = 3.0
@export var get_up_time: float = 2.0

@export_group("Wobble")
## Tilt per hit, in degrees.
@export var wobble_kick: float = 6.0
@export var wobble_max: float = 25.0
@export var wobble_stiffness: float = 120.0
@export var wobble_damping: float = 8.0

@onready var pivot: Node3D = $Pivot
@onready var collision_body: CollisionShape3D = $CollisionBody
@onready var collision_head: CollisionShape3D = $CollisionHead
@onready var health_label: Label3D = $HealthLabel
@onready var stats_label: Label3D = $StatsLabel

var health: float
var _down: bool = false
var _since_hit: float = 0.0
var _total_damage: float = 0.0
var _hits: int = 0
var _first_hit_time: float = -1.0
var _clock: float = 0.0
# Wobble is a damped spring on the pivot's tilt (x = pitch, y = roll).
var _tilt := Vector2.ZERO
var _tilt_velocity := Vector2.ZERO
var _materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []


func _ready() -> void:
	health = max_health
	# Own copies of the materials so only this dummy flashes.
	for child in pivot.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		var material := mesh.get_active_material(0).duplicate() as StandardMaterial3D
		mesh.material_override = material
		_materials.append(material)
		_base_colors.append(material.albedo_color)
	_update_labels()


func _physics_process(delta: float) -> void:
	_clock += delta

	if not _down:
		var accel := -_tilt * wobble_stiffness - _tilt_velocity * wobble_damping
		_tilt_velocity += accel * delta
		_tilt += _tilt_velocity * delta
		var limit := deg_to_rad(wobble_max)
		_tilt = _tilt.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
		pivot.rotation = Vector3(_tilt.x, pivot.rotation.y, _tilt.y)

	if _hits > 0:
		_since_hit += delta
		if _since_hit >= reset_delay and not _down:
			_reset_stats()


func take_damage(amount: float) -> void:
	if _down:
		return
	if _first_hit_time < 0.0:
		_first_hit_time = _clock
	_since_hit = 0.0
	_hits += 1
	_total_damage += amount
	health = maxf(health - amount, 0.0)

	_flash()
	_show_damage_number(amount)
	_push_away_from_camera()
	_update_labels()

	if health <= 0.0:
		_knock_down()


func _push_away_from_camera() -> void:
	var camera := get_viewport().get_camera_3d()
	var away := Vector3.FORWARD
	if camera:
		away = global_position - camera.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	# Positive pitch leans the top toward +Z, positive roll leans it toward -X.
	var local := global_transform.basis.inverse() * away
	_tilt_velocity += Vector2(local.z, -local.x) * deg_to_rad(wobble_kick) * 10.0


func _knock_down() -> void:
	_down = true
	collision_body.set_deferred("disabled", true)
	collision_head.set_deferred("disabled", true)
	knocked_down.emit()

	var fall_dir := signf(_tilt.x) if absf(_tilt.x) > 0.001 else -1.0
	var tween := create_tween()
	tween.tween_property(pivot, "rotation", Vector3(fall_dir * PI * 0.5, pivot.rotation.y, 0.0), 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(get_up_time)
	tween.tween_property(pivot, "rotation", Vector3(0.0, pivot.rotation.y, 0.0), 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_get_up)


func _get_up() -> void:
	_down = false
	_tilt = Vector2.ZERO
	_tilt_velocity = Vector2.ZERO
	collision_body.set_deferred("disabled", false)
	collision_head.set_deferred("disabled", false)
	_reset_stats()


func _reset_stats() -> void:
	health = max_health
	_hits = 0
	_total_damage = 0.0
	_first_hit_time = -1.0
	_since_hit = 0.0
	_update_labels()


func _update_labels() -> void:
	health_label.text = "%d / %d" % [ceili(health), roundi(max_health)]
	if _hits == 0:
		stats_label.text = "shoot me"
		return
	# Measure DPS from the first hit; use at least 1s so a single shot isn't huge.
	var elapsed := maxf(_clock - _first_hit_time, 1.0)
	stats_label.text = "hits %d   dmg %d   dps %.1f" % [_hits, roundi(_total_damage), _total_damage / elapsed]


func _flash() -> void:
	for i in _materials.size():
		_materials[i].albedo_color = Color.WHITE
		var tween := create_tween()
		tween.tween_property(_materials[i], "albedo_color", _base_colors[i], 0.15)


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
