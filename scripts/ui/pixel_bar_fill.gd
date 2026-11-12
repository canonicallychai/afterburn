extends RefCounted

static func seed_for(canvas: CanvasItem) -> float:
    return float(Engine.get_physics_frames() / 3) + float(canvas.get_instance_id() % 10000)

static func draw(canvas: Control, rect: Rect2, fill: float, color: Color, seed: float, centered: bool = false, vertical: bool = false, pixel_size: float = 3.0) -> void:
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
            if distance >= 3.0:
                continue
            var noise := fposmod(sin((float(column) + seed) * 12.9898 + (float(row) + seed) * 78.233) * 438.5453, 1.0)
            if noise < 0.85 * (1.0 - distance / 3.0):
                _rect(canvas, rect, Rect2(left, float(row) * cell.y, right - left, cell.y), color, vertical)

static func _rect(canvas: Control, bounds: Rect2, cell: Rect2, color: Color, vertical: bool) -> void:
    if vertical:
        canvas.draw_rect(Rect2(bounds.position + Vector2(cell.position.y, bounds.size.y - cell.end.x), Vector2(cell.size.y, cell.size.x)), color)
    else:
        canvas.draw_rect(Rect2(bounds.position + cell.position, cell.size), color)
