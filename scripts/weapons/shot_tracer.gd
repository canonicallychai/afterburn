extends MeshInstance3D

var start_point: Vector3
var end_point: Vector3
var lifetime: float = 0.05
var age: float = 0.0
var tracer_material: StandardMaterial3D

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
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = width * 0.5
    cylinder.bottom_radius = width * 0.5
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
    global_position = (from + to) * 0.5
    global_basis = Basis(Quaternion(Vector3.UP, segment / length))

func _process(delta: float) -> void:
    age += delta
    if age >= lifetime:
        queue_free()
    elif tracer_material != null:
        tracer_material.albedo_color.a = 1.0 - age / lifetime
