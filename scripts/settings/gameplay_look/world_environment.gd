extends WorldEnvironment
## Reference-inspired lighting, tuned for Afterburn's brighter arena materials.

@export var exposure: float = 1.0
@export var fog_density: float = 0.0015
@export var sky_rotation_speed: float = 0.1

func _ready() -> void:
    environment = environment.duplicate()
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.55, 0.6, 0.7)
    environment.ambient_light_energy = 0.12
    environment.ambient_light_sky_contribution = 0.17
    environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    environment.tonemap_mode = Environment.TONE_MAPPER_ACES
    environment.tonemap_exposure = exposure
    environment.glow_enabled = true
    environment.glow_normalized = true
    environment.glow_intensity = 0.3
    environment.glow_strength = 0.5
    environment.glow_bloom = 0.0
    environment.glow_hdr_threshold = 1.5
    environment.fog_enabled = true
    environment.fog_density = fog_density
    environment.fog_light_color = Color(0.18, 0.2, 0.25)
    environment.fog_light_energy = 0.0
    environment.fog_aerial_perspective = 0.48
    environment.fog_sky_affect = 0.692
    environment.fog_height = 10.39
    environment.volumetric_fog_enabled = true
    environment.volumetric_fog_density = 0.001
    environment.volumetric_fog_emission = Color.BLACK
    environment.volumetric_fog_emission_energy = 0.0
    environment.volumetric_fog_length = 3.0
    environment.volumetric_fog_ambient_inject = 0.05
    environment.volumetric_fog_sky_affect = 0.831

func _process(delta: float) -> void:
    environment.sky_rotation.y = wrapf(environment.sky_rotation.y + sky_rotation_speed * delta, 0.0, TAU)
