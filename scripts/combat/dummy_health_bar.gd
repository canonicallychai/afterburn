extends Node3D

@onready var fill_mesh: MeshInstance3D = $Fill
var fraction: float = 1.0
var fill_material: StandardMaterial3D

func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    fill_material = StandardMaterial3D.new()
    fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fill_mesh.material_override = fill_material
    set_health(1.0, 1.0)

func set_health(current: float, maximum: float) -> void:
    fraction = clampf(current / maxf(maximum, 0.001), 0.0, 1.0)
    fill_mesh.visible = fraction > 0.0
    fill_mesh.scale.x = maxf(fraction, 0.001)
    fill_mesh.position.x = -0.9 * (1.0 - fraction)
    fill_material.albedo_color = Color(1.0, 0.18, 0.1).lerp(Color(0.2, 0.9, 0.45), fraction)

func _process(_delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if camera != null:
        global_basis = camera.global_basis.orthonormalized()
