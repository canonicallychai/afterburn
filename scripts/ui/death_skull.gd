extends Control
## The reference's 15 by 16 pixel layout, rendered without smoothing.
const PIXEL_ROWS: Array[String] = [
    ".##.........##.",
    "###.........###",
    "####.......####",
    "..#..#####..#..",
    "....#######....",
    "...#########...",
    "...##..#..##...",
    "...#...#...#...",
    "...##.###.##...",
    "....###.###....",
    "...#########...",
    ".....#####.....",
    "..#..#.#.#..#..",
    "####.......####",
    "###.........###",
    ".##.........##.",
]
const GRID_WIDTH := 15
const GRID_HEIGHT := 16
const MAX_CELL_SIZE := 10
const RING_DELAY := 2.0
const RING_CATCHUP_SECONDS := 1.0
var fill_fraction: float = 0.0
var ring_opacity: float = 1.0
var ring_cells: Array[Vector3] = []
var cached_cell_size: int = -1

func set_remaining_fraction(value: float, elapsed: float = 0.0) -> void:
    var actual_remaining := clampf(value, 0.0, 1.0)
    var catchup := clampf((elapsed - RING_DELAY) / RING_CATCHUP_SECONDS, 0.0, 1.0)
    # Cubic ease-out catches the moving timer, then follows it exactly.
    var eased := 1.0 - pow(1.0 - catchup, 3.0)
    fill_fraction = (1.0 - actual_remaining) * eased
    ring_opacity = 1.0
    queue_redraw()

func _cache_ring(cell: int) -> void:
    if cached_cell_size == cell:
        return
    cached_cell_size = cell
    ring_cells.clear()
    # Clear the outermost crossbones corners before adding a two-cell gap.
    var radius := Vector2(GRID_WIDTH, GRID_HEIGHT).length() * cell * 0.5 + cell * 1.5
    var pixel := 3.0
    var half_width := 7.5
    var extent := ceili((radius + half_width) / pixel)
    for y in range(-extent, extent):
        for x in range(-extent, extent):
            var point := (Vector2(x, y) + Vector2.ONE * 0.5) * pixel
            if absf(point.length() - radius) <= half_width:
                ring_cells.append(Vector3(point.x, point.y, fposmod(point.angle() + PI * 0.5, TAU)))

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)

func _draw() -> void:
    var cell := maxi(1, mini(MAX_CELL_SIZE, int(minf(size.x, size.y) * 0.23 / GRID_HEIGHT)))
    var skull_cell := maxi(1, int(cell * 0.75))
    var origin := ((size - Vector2(GRID_WIDTH, GRID_HEIGHT) * skull_cell) * 0.5).floor()
    _cache_ring(cell)
    var center := (size * 0.5).floor()
    for point in ring_cells:
        if ring_opacity > 0.0 and fill_fraction > 0.0 and point.z <= TAU * fill_fraction:
            draw_rect(Rect2(center + Vector2(point.x, point.y) - Vector2.ONE * 1.5, Vector2.ONE * 3.0), Color(1.0, 1.0, 1.0, ring_opacity))
    for y in GRID_HEIGHT:
        for x in GRID_WIDTH:
            if PIXEL_ROWS[y][x] == "#":
                draw_rect(Rect2(origin + Vector2(x, y) * skull_cell, Vector2.ONE * skull_cell), Color.WHITE)

