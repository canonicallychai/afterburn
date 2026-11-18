extends Control

const NEEDLE_BLUE := Color("459dff")
@export var maximum_speed: float = 60.0
@export var needle_width: float = 4.0
@export var hand_length: float = 24.0
@export var minimum_base_radius: float = 0.0
@export var easing_response: float = 10.0
var player: CharacterBody3D
var speed: float = 0.0
var displayed_speed: float = 0.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    z_index = 1
    resized.connect(queue_redraw)

func _process(delta: float) -> void:
    if not is_instance_valid(player):
        return
    speed = Vector2(player.velocity.x, player.velocity.z).length()
    var target := clampf(speed, 0.0, maximum_speed)
    var previous := displayed_speed
    displayed_speed = lerpf(displayed_speed, target, 1.0 - exp(-easing_response * maxf(delta, 0.0)))
    if absf(displayed_speed - target) < 0.01:
        displayed_speed = target
    if not is_equal_approx(previous, displayed_speed):
        queue_redraw()

func needle_angle() -> float:
    var dial = get_parent()
    var tip_radius: float = maxf(1.0, dial.radius - dial.line_width * 0.5 + 0.5)
    var base_radius := maxf(1.0, maxf(minimum_base_radius, tip_radius - hand_length))
    var sweep: float = deg_to_rad(dial.arc_degrees)
    var margin := minf(sweep * 0.25, atan2(needle_width * 0.5 + 0.5, base_radius))
    var fill := clampf(displayed_speed / maxf(maximum_speed, 0.001), 0.0, 1.0)
    return deg_to_rad(dial.start_degrees) + margin + (sweep - margin * 2.0) * fill

func _draw() -> void:
    var dial = get_parent()
    var center := size * 0.5
    var direction := Vector2.from_angle(needle_angle())
    var length: float = maxf(0.0, dial.radius - dial.line_width * 0.5 + 0.5)
    var base := clampf(maxf(minimum_base_radius, length - hand_length), 0.0, length)
    draw_line(center + direction * base, center + direction * length, NEEDLE_BLUE, needle_width, true)
