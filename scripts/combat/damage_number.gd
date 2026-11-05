extends Label3D

var age: float = 0.0
var lifetime: float = 0.75
var start_position: Vector3

func _ready() -> void:
    billboard = BaseMaterial3D.BILLBOARD_ENABLED
    font_size = 64
    pixel_size = 0.015
    outline_size = 8
    no_depth_test = true
    render_priority = 127
    outline_render_priority = 126
    modulate = Color(1.0, 0.8, 0.3, 1.0)
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func setup(amount: float, at: Vector3) -> void:
    text = str(roundi(amount))
    start_position = at
    global_position = at

func _process(delta: float) -> void:
    age += delta
    if age >= lifetime:
        queue_free()
        return
    var progress := age / lifetime
    global_position = start_position + Vector3.UP * progress * 0.9
    var pop := 0.85 + 0.25 * sin(minf(progress * 4.0, 1.0) * PI * 0.5)
    scale = Vector3.ONE * pop
    modulate.a = 1.0 - smoothstep(0.25, 1.0, progress)
