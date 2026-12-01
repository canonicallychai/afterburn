extends RefCounted

static func seed_for(canvas: CanvasItem) -> float:
    return float(Engine.get_physics_frames() / 3) + float(canvas.get_instance_id() % 10000)

static func draw(canvas: Control, rect: Rect2, fill: float, color: Color, seed: float, centered: bool = false, vertical: bool = false, pixel_size: float = 3.0, edge_cells: float = 3.0) -> void:
    fill = clampf(fill, 0.0, 1.0)
    if fill <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
        return
    var length := rect.size.y if vertical else rect.size.x
    var breadth := rect.size.x if vertical else rect.size.y
    var columns := maxi(1, ceili(length / pixel_size))
    var rows := maxi(1, ceili(breadth / pixel_size))
    var cell := Vector2(length / columns, breadth / rows)
    var begin := length * (1.0 - fill) * 0.5 if centered else 0.0
    var end := begin + length * fill
    _rect(canvas, rect, Rect2(begin, 0.0, end - begin, breadth), color, vertical)
    for row in range(rows):
        for column in range(columns):
            var left := float(column) * cell.x
            var right := left + cell.x
            if centered and left + cell.x * 0.5 < length * 0.5:
                right = minf(right, begin)
            else:
                left = maxf(left, end)
            if right <= left:
                continue
            var distance := maxf(begin - right, left - end) / cell.x
            if distance >= edge_cells:
                continue
            var noise := cell_noise(column, row, seed)
            if noise < 0.85 * (1.0 - distance / maxf(edge_cells, 0.001)):
                _rect(canvas, rect, Rect2(left, float(row) * cell.y, right - left, cell.y), color, vertical)

static func _rect(canvas: Control, bounds: Rect2, cell: Rect2, color: Color, vertical: bool) -> void:
    if vertical:
        canvas.draw_rect(Rect2(bounds.position + Vector2(cell.position.y, bounds.size.y - cell.end.x), Vector2(cell.size.y, cell.size.x)), color)
    else:
        canvas.draw_rect(Rect2(bounds.position + cell.position, cell.size), color)

static func cell_noise(column: int, row: int, seed: float) -> float:
    return fposmod(sin((float(column) + seed) * 12.9898 + (float(row) + seed) * 78.233) * 438.5453, 1.0)

static func angular_distance(angle: float, center: float) -> float:
    return absf(wrapf(angle - center, -PI, PI))

static func draw_circular_bar(canvas: Control, center: Vector2, radius: float, width: float, color: Color, spans: Array[Dictionary], seed: float, track_opacity: float = 0.0, pixel_size: float = 3.0, end_slant: float = 0.3, triangular: bool = false, edge_cells: float = 3.0, clip_angles: Vector2 = Vector2(-INF, INF)) -> void:
    if radius <= 0.0 or width <= 0.0 or pixel_size <= 0.0:
        return
    var inner := maxf(0.0, radius - width * 0.5)
    var outer := radius + width * 0.5
    var extent := ceili(outer / pixel_size)
    var track_alpha := 0.0
    for span in spans:
        track_alpha = maxf(track_alpha, span["opacity"] * track_opacity)
    for row in range(-extent, extent + 1):
        var y := float(row) * pixel_size
        if absf(y) > outer:
            continue
        var last := floori(sqrt(maxf(0.0, outer * outer - y * y)) / pixel_size)
        var hole := ceili(sqrt(maxf(0.0, inner * inner - y * y)) / pixel_size)
        var column := -last
        while column <= last:
            # Skip the empty middle of the ring instead of scanning its disk.
            if column > -hole and column < hole:
                column = hole
                continue
            var point := Vector2(column, row) * pixel_size
            column += 1
            var distance := point.length()
            if distance < inner or distance > outer:
                continue
            var angle := point.angle()
            if angle < clip_angles.x or angle > clip_angles.y:
                continue
            var alpha := track_alpha
            var radial_progress := clampf((distance - inner) / maxf(width, 0.001), 0.0, 1.0)
            for span in spans:
                if span["half_span"] <= 0.0:
                    continue
                # Wider at the inner edge, narrower at the outer edge. The
                # randomized pixel fringe follows this diagonal end boundary.
                var edge_scale: float = span.get("edge_scale", 1.0)
                var slant_offset := width * end_slant * (1.0 - radial_progress * 2.0) * edge_scale
                var half_extent := float(span["half_span"]) * radius
                if triangular:
                    half_extent *= 1.0 - radial_progress
                    slant_offset = 0.0
                var outside := (angular_distance(angle, span["angle"]) * radius - half_extent - slant_offset) / pixel_size
                var fringe := (edge_cells * (1.0 - radial_progress) if triangular else edge_cells) * edge_scale
                var filled := outside <= 0.0
                if outside > 0.0 and outside < fringe:
                    # The same three-cell random edge used by the stability bar.
                    var arc_column := floori(angle * radius / pixel_size)
                    var radial_row := floori((distance - inner) / pixel_size)
                    filled = cell_noise(arc_column, radial_row, seed) < 0.85 * (1.0 - outside / maxf(fringe, 0.001))
                if filled:
                    # Overlapping hits share a bar; opacity does not stack.
                    alpha = maxf(alpha, span["opacity"])
            if alpha > 0.0:
                canvas.draw_rect(Rect2(center + point - Vector2.ONE * pixel_size * 0.5, Vector2.ONE * pixel_size), Color(color, color.a * alpha))
