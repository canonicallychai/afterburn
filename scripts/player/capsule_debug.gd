extends Node3D
## Visualize the actual physics capsule, never a second collision object.
var collision: CollisionShape3D
var enabled: bool = true
var shell: MeshInstance3D
var wire: MeshInstance3D
var displayed_radius: float = -1.0
var displayed_height: float = -1.0
var debug_color: Color = Color.CYAN
var body_layer: int = 1

func _ready() -> void:
    collision = get_parent() as CollisionShape3D
    shell = MeshInstance3D.new()
    shell.name = "CapsuleFill"
    shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    shell.layers = body_layer
    var fill := StandardMaterial3D.new()
    fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    fill.albedo_color = Color(debug_color, 0.10)
    shell.material_override = fill
    add_child(shell)
    wire = MeshInstance3D.new()
    wire.name = "CapsuleWire"
    wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    wire.layers = body_layer
    var outline := StandardMaterial3D.new()
    outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    outline.albedo_color = debug_color
    outline.no_depth_test = true
    wire.material_override = outline
    add_child(wire)
    sync_shape()

func _process(_delta: float) -> void:
    sync_shape()

func sync_shape() -> void:
    visible = enabled and not collision.disabled
    var capsule := collision.shape as CapsuleShape3D
    if capsule == null:
        hide()
        return
    if is_equal_approx(displayed_radius, capsule.radius) and is_equal_approx(displayed_height, capsule.height):
        return
    displayed_radius = capsule.radius
    displayed_height = capsule.height
    var mesh := CapsuleMesh.new()
    mesh.radius = capsule.radius
    mesh.height = capsule.height
    mesh.radial_segments = 32
    mesh.rings = 12
    shell.mesh = mesh
    var lines := ImmediateMesh.new()
    lines.surface_begin(Mesh.PRIMITIVE_LINES)
    var half_cylinder := maxf(capsule.height * 0.5 - capsule.radius, 0.0)
    for y in [-half_cylinder, 0.0, half_cylinder]:
        for segment in range(48):
            var angle := TAU * segment / 48.0
            var next := TAU * (segment + 1) / 48.0
            lines.surface_add_vertex(Vector3(cos(angle) * capsule.radius, y, sin(angle) * capsule.radius))
            lines.surface_add_vertex(Vector3(cos(next) * capsule.radius, y, sin(next) * capsule.radius))
    for meridian in range(8):
        var angle := TAU * meridian / 8.0
        var radial := Vector3(cos(angle), 0, sin(angle))
        lines.surface_add_vertex(radial * capsule.radius + Vector3.UP * half_cylinder)
        lines.surface_add_vertex(radial * capsule.radius - Vector3.UP * half_cylinder)
        for hemisphere in [-1.0, 1.0]:
            for segment in range(12):
                var angle_a := PI * 0.5 * segment / 12.0
                var angle_b := PI * 0.5 * (segment + 1) / 12.0
                lines.surface_add_vertex(radial * cos(angle_a) * capsule.radius + Vector3.UP * hemisphere * (half_cylinder + sin(angle_a) * capsule.radius))
                lines.surface_add_vertex(radial * cos(angle_b) * capsule.radius + Vector3.UP * hemisphere * (half_cylinder + sin(angle_b) * capsule.radius))
    lines.surface_end()
    wire.mesh = lines
