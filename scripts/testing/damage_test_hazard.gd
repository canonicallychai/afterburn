extends Area3D

@export var damage_amount: float = 10.0


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage_amount)
