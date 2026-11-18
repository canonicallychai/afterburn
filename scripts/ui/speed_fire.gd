extends ColorRect

const FIRE_SHADER := preload("res://scripts/ui/speed_fire.gdshader")
@export var ignition_speed: float = 0.0
@export var full_fire_speed: float = 45.0
@export var response: float = 3.5
@export var fade_response: float = 1.6
@export var fade_delay: float = 0.65
var hold_remaining: float = 0.0
var player: CharacterBody3D
var intensity: float = 0.0
var fire_material: ShaderMaterial

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    z_index = -1
    fire_material = ShaderMaterial.new()
    fire_material.shader = FIRE_SHADER
    material = fire_material
    _sync_geometry()
    resized.connect(_sync_geometry)

func target_intensity(speed: float) -> float:
    return smoothstep(ignition_speed, maxf(ignition_speed + 0.01, full_fire_speed), speed)

func _sync_geometry() -> void:
    var dial = get_parent()
    fire_material.set_shader_parameter("rect_size", size)
    fire_material.set_shader_parameter("center_in_rect", dial.size * 0.5 - position)
    fire_material.set_shader_parameter("radius", dial.radius)
    fire_material.set_shader_parameter("start_angle", deg_to_rad(dial.start_degrees))
    fire_material.set_shader_parameter("arc_angle", deg_to_rad(dial.arc_degrees))

func _process(delta: float) -> void:
    if not is_instance_valid(player):
        return
    var dead: bool = is_instance_valid(player.death_state) and player.death_state.active
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    var target := 0.0 if dead else target_intensity(speed)
    var elapsed := maxf(delta, 0.0)
    var easing_time := elapsed
    var rate := response
    if dead:
        hold_remaining = 0.0
    elif target >= intensity:
        hold_remaining = fade_delay
    else:
        # Spend only the time beyond the hold period on the slower cooldown.
        easing_time = maxf(0.0, elapsed - hold_remaining)
        hold_remaining = maxf(0.0, hold_remaining - elapsed)
        rate = fade_response
    intensity = lerpf(intensity, target, 1.0 - exp(-rate * easing_time))
    if absf(intensity - target) < 0.001:
        intensity = target
    fire_material.set_shader_parameter("intensity", intensity)
    visible = intensity > 0.0
