extends Area3D

signal triggered

var encounter: Node = null
var has_triggered: bool = false
var is_armed: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func set_encounter(manager: Node) -> void:
	encounter = manager

func _on_body_entered(body: Node3D) -> void:
	print(
	name,
	" entered by ", body.name,
	" | Armed: ", is_armed
	)
	if not is_armed:
		return
	if has_triggered:
		return
	
	if not body.is_in_group("combat_player"):
		return
	
	if not is_instance_valid(encounter):
		push_error("Encounter trigger has no manager")
		return
	
	if not encounter.has_method("start_encounter"):
		push_error("Assigned node cannot start encounters")
		return
	
	has_triggered = true
	encounter.start_encounter()
	triggered.emit()
	print("Campaign encounter trigger activated")

func arm() -> void:
	if has_triggered:
		return
	is_armed = true
	for body in get_overlapping_bodies():
		_on_body_entered(body)
