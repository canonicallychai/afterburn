extends Area3D

@export var damage_amount: float = 50.0


func _on_body_entered(body: Node3D) -> void:
	var receiver := body.get_node_or_null("CombatReceiver")
	if receiver != null and receiver.has_method("take_damage"):
		receiver.take_damage(damage_amount)
