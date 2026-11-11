extends MeshInstance3D

var start_point: Vector3
var end_point: Vector3
var lifetime: float = 0.05
var age: float = 0.0
var tracer_material: StandardMaterial3D
var glow_material: ShaderMaterial
const IMPACT_EFFECT_LAYER: int = 1 << 18

func setup(from: Vector3, to: Vector3, duration: float, width: float) -> void:
    start_point = from
    end_point = to
    lifetime = maxf(duration, 0.001)
    var segment := to - from
    var length := segment.length()
    if length <= 0.001:
        queue_free()
        return
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    layers = 1 | IMPACT_EFFECT_LAYER
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = width * 0.7
    cylinder.bottom_radius = width * 0.12
    cylinder.height = length
    cylinder.radial_segments = 6
    mesh = cylinder
    tracer_material = StandardMaterial3D.new()
    tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tracer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    tracer_material.albedo_color = Color.WHITE
    tracer_material.emission_enabled = true
    tracer_material.emission = Color.WHITE
    tracer_material.emission_energy_multiplier = 2.0
    material_override = tracer_material
    var head := MeshInstance3D.new()
    var spike := CylinderMesh.new()
    spike.height = minf(length * 0.3, 0.8)
    spike.top_radius = 0.0
    spike.bottom_radius = width * 1.2
    head.mesh = spike
    head.material_override = tracer_material
    head.position.y = length * 0.5 - spike.height * 0.5
    head.layers = layers
    head.cast_shadow = SHADOW_CASTING_SETTING_OFF
    add_child(head)
    var glow := MeshInstance3D.new()
    glow.mesh = cylinder
    glow_material = ShaderMaterial.new()
    glow_material.shader = preload("res://scripts/weapons/soft_particle_glow.gdshader")
    glow.material_override = glow_material
    glow.scale = Vector3(2.2, 1, 2.2)
    glow.layers = layers
    glow.cast_shadow = SHADOW_CASTING_SETTING_OFF
    add_child(glow)
    global_position = (from + to) * 0.5
    global_basis = Basis(Quaternion(Vector3.UP, segment / length))

func _process(delta: float) -> void:
    age += delta
    if age >= lifetime:
        queue_free()
    elif tracer_material != null:
        var remaining := 1.0 - age / lifetime
        tracer_material.albedo_color.a = remaining
        glow_material.set_shader_parameter("opacity", remaining * 0.16)
        var thickness := lerpf(0.35, 1.15, remaining)
        scale = Vector3(thickness, 1.0, thickness)
