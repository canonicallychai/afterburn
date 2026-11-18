extends Control

@export var radius: float = 120.0
@export var line_width: float = 3.0
@export var pixel_size: float = 2.0
@export var outline_color := Color.WHITE
@export var start_degrees: float = 90.0
@export var arc_degrees: float = 240.0
@export_range(1, 120) var tick_divisions: int = 20
@export var tick_width: float = 1.5
@export var tick_length: float = 5.0
@export var major_tick_length: float = 9.0
@export_range(1, 12) var major_tick_every: int = 5

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)
    var edge := Control.new()
    edge.name = "CircleEdge"
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    edge.z_index = 2
    add_child(edge)
    edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    edge.draw.connect(_draw_edge.bind(edge))
    edge.resized.connect(edge.queue_redraw)

func _draw() -> void:
    var center := size * 0.5
    var start := deg_to_rad(start_degrees)
    var arc := deg_to_rad(arc_degrees)
    var inner := radius - line_width * 0.5
    for index in range(tick_divisions + 1):
        var angle := start + arc * float(index) / maxi(1, tick_divisions)
        var direction := Vector2.from_angle(angle)
        var length := major_tick_length if index % maxi(1, major_tick_every) == 0 else tick_length
        draw_line(center + direction * (inner - length), center + direction * (inner + 0.5), outline_color, tick_width, true)

func _draw_edge(edge: Control) -> void:
    var start := deg_to_rad(start_degrees)
    var cap_extension := atan2(tick_width * 0.5 + 0.25, radius)
    edge.draw_arc(edge.size * 0.5, radius, start - cap_extension, start + deg_to_rad(arc_degrees) + cap_extension, 256, outline_color, line_width, true)
