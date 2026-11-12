extends RefCounted

const GLOW_SHADER := preload("res://scripts/ui/outer_glow.gdshader")

static func begin(canvas: Control, center: Vector2 = Vector2.INF, content_size: Vector2 = Vector2.ZERO) -> void:
    if center == Vector2.INF:
        center = canvas.size * 0.5
    var glow := canvas.get_node_or_null("OuterGlow") as ColorRect
    if glow == null:
        glow = ColorRect.new()
        glow.name = "OuterGlow"
        glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
        glow.show_behind_parent = true
        var shader := ShaderMaterial.new()
        shader.shader = GLOW_SHADER
        glow.material = shader
        canvas.add_child(glow)
    var extent := Vector2(maxf(192.0, canvas.size.x + 64.0), maxf(192.0, canvas.size.y + 64.0)) if canvas.size.x < 400.0 else Vector2(192, 192)
    extent = extent.max(content_size + Vector2.ONE * 64.0)
    glow.position = center - extent * 0.5
    glow.set_meta("draw_center", center)
    glow.size = extent
    glow.material.set_shader_parameter("rect_size", extent)
    glow.visible = false
    glow.set_meta("lines", [])
    glow.set_meta("line_info", [])
    glow.set_meta("arcs", [])
    glow.set_meta("arc_strength", [])
    glow.material.set_shader_parameter("line_count", 0)
    glow.material.set_shader_parameter("arc_count", 0)

static func arc(canvas: Control, center: Vector2, radius: float, start: float, end: float, _segments: int, color: Color, width: float) -> void:
    var glow := canvas.get_node("OuterGlow") as ColorRect
    var arcs: Array = glow.get_meta("arcs")
    var strengths: Array = glow.get_meta("arc_strength")
    arcs.append(Vector4(radius, start, end, width))
    strengths.append(color.a)
    glow.set_meta("arcs", arcs.duplicate())
    glow.set_meta("arc_strength", strengths.duplicate())
    glow.material.set_shader_parameter("arc_count", arcs.size())
    while arcs.size() < 2:
        arcs.append(Vector4.ZERO)
        strengths.append(0.0)
    glow.material.set_shader_parameter("arcs", arcs)
    glow.material.set_shader_parameter("arc_strength", strengths)
    glow.material.set_shader_parameter("glow_color", Color(color.r, color.g, color.b))
    glow.material.set_shader_parameter("arc_center", center - Vector2(glow.get_meta("draw_center")))
    glow.visible = true

static func polyline(canvas: Control, points: PackedVector2Array, color: Color, width: float) -> void:
    var glow := canvas.get_node("OuterGlow") as ColorRect
    var lines: Array = glow.get_meta("lines")
    var info: Array = glow.get_meta("line_info")
    for index in points.size() - 1:
        var a := points[index] - Vector2(glow.get_meta("draw_center"))
        var b := points[index + 1] - Vector2(glow.get_meta("draw_center"))
        lines.append(Vector4(a.x, a.y, b.x, b.y))
        info.append(Vector2(width, color.a))
    glow.set_meta("lines", lines.duplicate())
    glow.set_meta("line_info", info.duplicate())
    glow.material.set_shader_parameter("line_count", lines.size())
    while lines.size() < 12:
        lines.append(Vector4.ZERO)
        info.append(Vector2.ZERO)
    glow.material.set_shader_parameter("lines", lines)
    glow.material.set_shader_parameter("line_info", info)
    glow.material.set_shader_parameter("glow_color", Color(color.r, color.g, color.b))
    glow.visible = true
