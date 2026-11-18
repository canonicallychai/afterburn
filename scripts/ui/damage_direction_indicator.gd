extends Control

const PIXEL_FILL := preload("res://scripts/ui/pixel_bar_fill.gd")

const LIFETIME: float = 2.0
const DAMAGE_RED := Color("c42b47")
@export var bar_width: float = 13.0
@export var bar_radius: float = 180.0
@export var outer_bar_width: float = 13.0
@export_range(1.0, 15.0) var outer_half_span_degrees: float = 4.0
@export_range(1.0, 180.0) var half_span_degrees: float = 25.0
@export var reveal_seconds: float = 0.12
@export var close_seconds: float = 0.3
@export var fill_pixel_size: float = 3.0
@export_range(0.0, 1.0) var end_slant: float = 0.65
var camera: Camera3D
var hits: Array[Dictionary] = []

func add_hit(position: Vector3, source: Node3D = null) -> void:
    hits.append({"position": position, "source": weakref(source) if is_instance_valid(source) else null, "age": 0.0})
    queue_redraw()

func _process(delta: float) -> void:
    for index in range(hits.size() - 1, -1, -1):
        var hit := hits[index]
        hit["age"] += delta
        if hit["age"] >= LIFETIME:
            hits.remove_at(index)
            continue
        if hit["source"] != null:
            var source = hit["source"].get_ref()
            if is_instance_valid(source) and source.is_inside_tree():
                hit["position"] = source.global_position
    queue_redraw()

func direction_to(source_position: Vector3) -> Vector2:
    var right := camera.global_basis.x
    right.y = 0.0
    right = right.normalized()
    var forward := Vector3.UP.cross(right)
    var toward := source_position - camera.global_position
    var direction := Vector2(toward.dot(right), -toward.dot(forward))
    return direction.normalized() if direction.length_squared() > 0.0001 else Vector2.UP

func fill_progress(age: float) -> float:
    var duration := maxf(reveal_seconds, 0.001)
    var opening := smoothstep(0.0, duration, age)
    var closing := 1.0 - smoothstep(LIFETIME - maxf(close_seconds, 0.001), LIFETIME, age)
    return opening * closing

func fill_half_span(age: float) -> float:
    return deg_to_rad(half_span_degrees) * fill_progress(age)

func hit_opacity(age: float) -> float:
    return 1.0 if age < LIFETIME else 0.0

func hit_span(hit: Dictionary) -> Dictionary:
    return {"angle": direction_to(hit["position"]).angle(), "half_span": fill_half_span(hit["age"]), "opacity": hit_opacity(hit["age"]), "edge_scale": fill_progress(hit["age"])}

func _draw() -> void:
    if not is_instance_valid(camera) or hits.is_empty():
        return
    var center := size * 0.5
    var radius := minf(bar_radius, minf(size.x, size.y) * 0.34)
    var spans: Array[Dictionary] = []
    var outer_spans: Array[Dictionary] = []
    for hit in hits:
        spans.append(hit_span(hit))
        var outer_span := hit_span(hit)
        outer_span["half_span"] = deg_to_rad(outer_half_span_degrees) * fill_progress(hit["age"])
        outer_spans.append(outer_span)
    PIXEL_FILL.draw_circular_bar(self, center, radius, bar_width, DAMAGE_RED, spans, PIXEL_FILL.seed_for(self), 0.0, fill_pixel_size, end_slant, false, 20.0)
    var outer_radius := radius + (bar_width + outer_bar_width) * 0.5
    PIXEL_FILL.draw_circular_bar(self, center, outer_radius, outer_bar_width, DAMAGE_RED, outer_spans, PIXEL_FILL.seed_for(self), 0.0, fill_pixel_size, 0.0, true)
