extends RefCounted

# Construct every curve from square cells with a finer grid than the crosshair.
const PIXEL_SIZE: float = 3.0
static var circle_cells: Dictionary = {}

static func draw_circle_outline(canvas: Control, center: Vector2, radius: float, color: Color, _width: float) -> void:
    if radius <= 0.0:
        return
    # A fixed 33-by-33 pixel-art circle. Only its overall display scale changes.
    # Target circles share this pattern, including during lock-on animation.
    var cell_radius := 16
    var cell_width := 1
    var cell_size := radius / float(cell_radius)
    var key := Vector2i(cell_radius, cell_width)
    if not circle_cells.has(key):
        var cells: Dictionary = {}
        # Midpoint circle construction: integer horizontal/vertical steps only.
        for ring in range(cell_width):
            var x := maxi(1, cell_radius - ring)
            var y := 0
            var error := 1 - x
            while x >= y:
                for point in [Vector2i(x, y), Vector2i(y, x), Vector2i(-y, x), Vector2i(-x, y), Vector2i(-x, -y), Vector2i(-y, -x), Vector2i(y, -x), Vector2i(x, -y)]:
                    cells[point] = true
                y += 1
                if error < 0:
                    error += 2 * y + 1
                else:
                    x -= 1
                    error += 2 * (y - x) + 1
        if circle_cells.size() >= 256:
            circle_cells.clear()
        circle_cells[key] = cells.keys()
    for point: Vector2i in circle_cells[key]:
        canvas.draw_rect(Rect2(center + Vector2(point) * cell_size - Vector2.ONE * cell_size * 0.5, Vector2.ONE * cell_size), color)

static func draw_lock_outline(canvas: Control, center: Vector2, radius: float, color: Color, rotation: float = 0.0) -> void:
    if radius <= 0.0:
        return
    # Rasterize the rotating shape onto square screen-aligned cells. Rotating
    # polygons would turn pixels into diamonds and lose the stepped silhouette.
    var cell_size := radius / 16.0
    var inner_radius := 12.0
    var tick_end := 24.0
    for row in range(-25, 26):
        for column in range(-25, 26):
            var cell := Vector2(column, row)
            var distance := cell.length()
            var ring := distance >= inner_radius and distance <= 16.0
            var local := cell.rotated(-rotation)
            var along := maxf(absf(local.x), absf(local.y))
            var across := minf(absf(local.x), absf(local.y))
            var tick := along >= 14.0 and along <= tick_end and across <= 2.0
            if ring or tick:
                canvas.draw_rect(Rect2(center + cell * cell_size - Vector2.ONE * cell_size * 0.5, Vector2.ONE * cell_size), color)

static func draw(canvas: Control, center: Vector2, radius: float, start: float, end: float, _segments: int, color: Color, width: float, _antialiased: bool = false, taper: bool = false, reveal: float = 1.14) -> void:
    var span := end - start
    if span <= 0.0 or radius <= 0.0 or color.a <= 0.0:
        return
    # Keep cells at a fixed screen size even when the canvas is scaled.
    var screen_scale := maxf(canvas.get_screen_transform().x.length(), 0.001)
    var pixel_size := PIXEL_SIZE / screen_scale
    var thickness := maxf(width, pixel_size)
    var outer := radius + thickness * 0.5
    var inner := maxf(0.0, radius - thickness * 0.5)
    var extent := ceili(outer / pixel_size)
    # Rasterize in the shape's own coordinates, then transform its pixel cells.
    # Partial arcs carry their grid with their orientation; circles keep a stable grid.
    var grid_rotation := (start + end) * 0.5 if span < TAU - 0.001 else 0.0
    var local_start := start - grid_rotation
    var grid_transform := Transform2D(grid_rotation, center)
    var viewport := canvas.get_viewport_rect()
    for row in range(-extent, extent):
        var y := (float(row) + 0.5) * pixel_size
        if absf(y) > outer:
            continue
        var outer_x := sqrt(maxf(0.0, outer * outer - y * y))
        var inner_x := sqrt(maxf(0.0, inner * inner - y * y))
        var column := floori(-outer_x / pixel_size)
        var last := ceili(outer_x / pixel_size)
        while column < last:
            var x := (float(column) + 0.5) * pixel_size
            if x > -inner_x and x < inner_x:
                column = maxi(column + 1, floori(inner_x / pixel_size))
                continue
            column += 1
            var offset := Vector2(x, y)
            var distance := offset.length()
            if distance < inner or distance > outer:
                continue
            var angle := fposmod(offset.angle() - local_start, TAU)
            if span < TAU - 0.001 and angle > span:
                continue
            var along := absf(angle / span * 2.0 - 1.0)
            var tint := color
            if taper:
                var local_width := thickness * pow(maxf(0.0, 1.0 - along), 0.65)
                if absf(distance - radius) > local_width * 0.5:
                    continue
                tint.a *= 1.0 - smoothstep(reveal - 0.14, reveal, along)
            if tint.a <= 0.0:
                continue
            var half_pixel := Vector2.ONE * pixel_size * 0.5
            var pixel_center := grid_transform * offset
            if not viewport.grow(pixel_size).has_point(pixel_center):
                continue
            canvas.draw_colored_polygon(PackedVector2Array([
                grid_transform * (offset - half_pixel),
                grid_transform * (offset + Vector2(half_pixel.x, -half_pixel.y)),
                grid_transform * (offset + half_pixel),
                grid_transform * (offset + Vector2(-half_pixel.x, half_pixel.y))
            ]), tint)
