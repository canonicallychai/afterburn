extends Node3D

const LIFETIME: float = 0.24
var age: float = 0.0
var slash_material: StandardMaterial3D
var start_position: Vector3
var forward: Vector3

func setup(attack_transform: Transform3D, side: float) -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    forward = -attack_transform.basis.z.normalized()
    start_position = attack_transform.origin + Vector3.UP * 0.2 + forward * 1.3
    global_transform = Transform3D(attack_transform.basis * Basis(Vector3.BACK, deg_to_rad(40.0 * side)), start_position)
    slash_material = StandardMaterial3D.new()
    slash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    slash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    slash_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    slash_material.emission_enabled = true
    slash_material.emission = Color.WHITE
    slash_material.emission_energy_multiplier = 2.0
    for claw in range(3):
        var ribbon := MeshInstance3D.new()
        ribbon.name = "Claw" + str(claw + 1)
        ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        for segment in range(32):
            var a := float(segment) / 32.0
            var b := float(segment + 1) / 32.0
            for corner: Vector2 in [Vector2(a, -1), Vector2(a, 1), Vector2(b, 1), Vector2(a, -1), Vector2(b, 1), Vector2(b, -1)]:
                var arc := sin(corner.x * PI)
                var x := lerpf(-1.5, 1.5, corner.x)
                var y := arc * 0.45 + (claw - 1) * 0.26 + corner.y * 0.055 * arc
                surface.add_vertex(Vector3(x, y, -arc * 0.6))
        ribbon.mesh = surface.commit()
        ribbon.material_override = slash_material
        add_child(ribbon)

func _process(delta: float) -> void:
    age += delta
    if age >= LIFETIME:
        queue_free()
        return
    var progress := age / LIFETIME
    global_position = start_position + forward * 0.45 * (1.0 - pow(1.0 - progress, 3.0))
    slash_material.albedo_color.a = 1.0 - smoothstep(0.15, 1.0, progress)
