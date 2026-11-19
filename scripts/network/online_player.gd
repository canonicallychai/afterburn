extends "res://scripts/player/duel_player.gd"
var replica := false
var network_grounded := false

func receive_attack(source: Vector3, amount: float, attacker: Node3D = null) -> bool:
	return true if replica else super.receive_attack(source, amount, attacker)

func apply_damage(amount: float, hit_position: Vector3, hit_normal: Vector3) -> void:
	if not replica:
		super.apply_damage(amount, hit_position, hit_normal)

func _physics_process(delta: float) -> void:
	if not replica:
		super._physics_process(delta)

func _presentation_velocity() -> Vector3:
	return velocity if replica else get_real_velocity()

func _presentation_grounded() -> bool:
	return network_grounded if replica else is_on_floor()
