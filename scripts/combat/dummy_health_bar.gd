extends Node3D

@onready var fill_mesh: MeshInstance3D = $Fill
var fraction: float = 1.0
var fill_material: ShaderMaterial
var _follow_target: Node3D
var _anchor: Transform3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow_target = get_parent() as Node3D
	_anchor = transform
	# Follow the rendered actor position, independently of its physics-tick turns.
	set_as_top_level(true)
	process_priority = 1000
	fill_material = ShaderMaterial.new()
	fill_material.shader = preload("res://scripts/combat/enemy_health_bar.gdshader")
	fill_mesh.material_override = fill_material
	set_health(1.0, 1.0)

## How high above its actor the bar floats; a shorter body wants it lower.
## Once ready the bar is top-level, so its own position no longer follows.
func set_height(height: float) -> void:
	_anchor.origin.y = height
	if not is_node_ready():
		position.y = height

func set_health(current: float, maximum: float) -> void:
	fraction = clampf(current / maxf(maximum, 0.001), 0.0, 1.0)
	fill_mesh.visible = fraction > 0.0
	fill_material.set_shader_parameter("fill", fraction)
	fill_material.set_shader_parameter("tint", Color("c42b47").lerp(Color(0.2, 0.9, 0.45), fraction))

func _process(_delta: float) -> void:
	fill_material.set_shader_parameter("seed", float(Engine.get_physics_frames() / 3) + float(get_instance_id() % 10000))
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(_follow_target):
		var actor_transform := _follow_target.get_global_transform_interpolated()
		global_position = actor_transform * _anchor.origin
	if camera != null:
		global_basis = camera.global_basis.orthonormalized()
