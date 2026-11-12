extends Control

const PIXEL_ARCS := preload("res://scripts/ui/pixel_arcs.gd")

const LIFETIME: float = 2.0
const DAMAGE_RED := Color("c42b47")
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

func _draw() -> void:
    if not is_instance_valid(camera):
        return
    var center := size * 0.5
    var radius := minf(120.0, minf(size.x, size.y) * 0.22)
    for hit in hits:
        var direction := direction_to(hit["position"])
        var angle := direction.angle()
        var color := DAMAGE_RED
        var age: float = hit["age"]
        var reveal := smoothstep(0.0, 0.08, age)
        var fade_progress := clampf((age - 1.35) / (LIFETIME - 1.35), 0.0, 1.0)
        var reach := reveal * (1.0 - pow(fade_progress, 2.0)) * 1.14
        color.a = smoothstep(0.0, 0.14, reach)
        PIXEL_ARCS.draw(self, center, radius, angle - 0.85, angle + 0.85, 64, DAMAGE_RED, 10.0, false, true, reach)
        var tangent := Vector2(-direction.y, direction.x)
        draw_colored_polygon(PackedVector2Array([
            center + direction * (radius + 13.0),
            center + direction * (radius + 1.0) + tangent * 6.0,
            center + direction * (radius + 1.0) - tangent * 6.0
        ]), color)
