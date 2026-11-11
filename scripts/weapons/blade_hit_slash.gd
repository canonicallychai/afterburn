extends MeshInstance3D

const LIFETIME: float = 0.16
var age: float = 0.0
var slash_material: StandardMaterial3D

func setup(view_basis: Basis, hit_center: Vector3, length: float, mirrored: bool) -> void:
    layers = 1 | (1 << 18)
    length *= 3.0
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    global_transform = Transform3D(view_basis * Basis(Vector3.BACK, deg_to_rad(30.0 if mirrored else -30.0)), hit_center)
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    # A tapered straight cut crossing the enemy, rather than a range arc.
    var points := PackedVector3Array([
        Vector3(-length * 0.5, 0, -0.12), Vector3(0, 0.12, 0), Vector3(length * 0.5, 0, 0.12),
        Vector3(-length * 0.5, 0, -0.12), Vector3(length * 0.5, 0, 0.12), Vector3(0, -0.12, 0)
    ])
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for point in points:
        surface.add_vertex(point)
    mesh = surface.commit()
    slash_material = StandardMaterial3D.new()
    slash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    slash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    slash_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    # Keep the whole cut visible through the enemy's body.
    slash_material.no_depth_test = true
    slash_material.emission_enabled = true
    slash_material.emission = Color.WHITE
    slash_material.emission_energy_multiplier = 2.0
    material_override = slash_material

func _process(delta: float) -> void:
    age += delta
    if age >= LIFETIME:
        queue_free()
        return
    var progress := age / LIFETIME
    slash_material.albedo_color.a = 1.0 - smoothstep(0.1, 1.0, progress)
    scale.x = lerpf(0.85, 1.08, 1.0 - pow(1.0 - progress, 3.0))
    scale.y = 1.0 - progress * 0.8
