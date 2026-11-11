extends Control

@export var gun_dot_radius: float = 1.25
@export var gun_arc_radius: float = 10.0
@export var gun_arc_width: float = 2.0
@export var gun_arc_degrees: float = 85.0
@export var dash_center_gap: float = 48.0
@export var chevron_width: float = 9.0
@export var chevron_half_height: float = 8.0
@export var chevron_thickness: float = 4.0
var charges: int = 3
var gun_active: bool = false
var displayed_dash_fill: float = 1.0
var chevrons: Array[ColorRect] = []
@onready var player: Node = get_parent().get_parent()
@onready var weapon: Node = player.get_node("Camera3D/WeaponHolder")

func _ready() -> void:
    modulate.a = 0.9
    resized.connect(queue_redraw)
    for side in [-1.0, 1.0]:
        var chevron := ColorRect.new()
        chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var shader := ShaderMaterial.new()
        shader.shader = preload("res://scripts/ui/dash_chevron.gdshader")
        shader.set_shader_parameter("side", side)
        chevron.material = shader
        add_child(chevron)
        chevrons.append(chevron)
    _update_chevrons()

func _process(delta: float) -> void:
    charges = clampi(player.dash_charges, 0, 3)
    gun_active = weapon.sequence_active
    var recharge: float = clampf(player.dash_recharge_elapsed / maxf(player.dash_recharge_seconds, 0.001), 0.0, 1.0) if charges < 3 else 0.0
    var fill := (float(charges) + recharge) / 3.0
    displayed_dash_fill = lerpf(displayed_dash_fill, fill, 1.0 - exp(-18.0 * delta))
    if fill <= 0.0 and displayed_dash_fill < 0.001:
        displayed_dash_fill = 0.0
    _update_chevrons()
    queue_redraw()

func _update_chevrons() -> void:
    var padding := chevron_thickness * 0.5 * Vector2(chevron_width, chevron_half_height).length() / maxf(chevron_half_height, 0.001) + 1.0
    var extent := Vector2(chevron_width + padding * 2.0, (chevron_half_height + padding) * 2.0)
    for index in chevrons.size():
        var chevron := chevrons[index]
        var side := -1.0 if index == 0 else 1.0
        var tip := size * 0.5 + Vector2(side * dash_center_gap, 0.0)
        chevron.position = tip - Vector2(padding if side > 0.0 else extent.x - padding, extent.y * 0.5)
        chevron.size = extent
        chevron.visible = not gun_active
        chevron.material.set_shader_parameter("rect_size", extent)
        chevron.material.set_shader_parameter("chevron_width", chevron_width)
        chevron.material.set_shader_parameter("half_height", chevron_half_height)
        chevron.material.set_shader_parameter("thickness", chevron_thickness)
        chevron.material.set_shader_parameter("fill", displayed_dash_fill)

func _draw() -> void:
    var center := size * 0.5
    if not gun_active:
        return
    draw_circle(center, gun_dot_radius, Color.WHITE, true, -1.0, true)
    var half_span := deg_to_rad(gun_arc_degrees) * 0.5
    var filled_span := half_span * clampf(displayed_dash_fill, 0.0, 1.0)
    for angle in [0.0, PI]:
        draw_arc(center, gun_arc_radius, angle - half_span, angle + half_span, 32, Color(1, 1, 1, 0.3), gun_arc_width, true)
        if filled_span > 0.001:
            draw_arc(center, gun_arc_radius, angle - filled_span, angle + filled_span, 32, Color.WHITE, gun_arc_width, true)
