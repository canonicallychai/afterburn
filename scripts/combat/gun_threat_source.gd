extends Node
## Reusable source for the directional gun-warning HUD.
## Add as a child of any gun/user and supply its world actor and activity check.
var source: Node3D
var activity: Callable
var timing: Callable
func _init(actor: Node3D = null, is_active: Callable = Callable(), sequence_timing: Callable = Callable()) -> void:
    source = actor
    activity = is_active
    timing = sequence_timing
func _ready() -> void:
    add_to_group("gun_threat_sources")
func is_active_for(observer: Node3D) -> bool:
    return is_instance_valid(source) and source.is_inside_tree() and source != observer and activity.is_valid() and bool(activity.call())
func get_source_position() -> Vector3:
    return source.global_position
func get_source_id() -> int:
    return source.get_instance_id()
func get_sequence_timing() -> Dictionary:
    return timing.call() if timing.is_valid() else {}
