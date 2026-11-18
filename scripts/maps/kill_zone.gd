extends Area3D
## Falling out of a map uses the same elimination and round rules as combat.
func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body.has_method("receive_attack"):
		var blade := body.get_node_or_null("Camera3D/BladeHolder")
		if blade != null and blade.has_method("cancel_actions"):
			blade.cancel_actions()
		body.receive_attack(body.global_position, 100000.0)
