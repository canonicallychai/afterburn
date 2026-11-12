extends MeshInstance3D

const HIT_COLOR := Color("c42b47")
const LIFETIME: float = 0.5
var age: float = LIFETIME
var source_mesh: MeshInstance3D
var hit_material: ShaderMaterial
var health_fraction: float = 1.0
var screen_bounds := Rect2()

func setup(source: MeshInstance3D) -> void:
    source_mesh = source
    mesh = source.mesh
    global_transform = source.global_transform
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    hit_material = ShaderMaterial.new()
    hit_material.shader = preload("res://scripts/combat/enemy_health_fill.gdshader")
    # Draw before transparent particles, tracers, and slash effects (priority 0).
    hit_material.render_priority = -1
    hit_material.set_shader_parameter("fill_color", HIT_COLOR)
    material_override = hit_material

func set_health(fraction: float) -> void:
    health_fraction = clampf(fraction, 0.0, 1.0)
    hit_material.set_shader_parameter("health_fraction", health_fraction)
    visible = health_fraction > 0.0 and age < LIFETIME

func flash() -> void:
    age = 0.0
    hit_material.set_shader_parameter("fill_color", HIT_COLOR)
    visible = health_fraction > 0.0
    _update_screen_bounds()

func clear() -> void:
    age = LIFETIME
    hide()

func _process(delta: float) -> void:
    age = minf(age + delta, LIFETIME)
    if age >= LIFETIME:
        hide()
        return
    if is_instance_valid(source_mesh):
        global_transform = source_mesh.global_transform
    _update_screen_bounds()
    var color := HIT_COLOR
    color.a = 1.0 - smoothstep(0.3, LIFETIME, age)
    hit_material.set_shader_parameter("fill_color", color)

func _update_screen_bounds() -> void:
    var camera := get_viewport().get_camera_3d()
    if camera == null or not is_instance_valid(source_mesh):
        return
    global_transform = source_mesh.global_transform
    # Fit a screen-aligned rectangle around the entire mesh, including at close range.
    # The silhouette itself masks the width; only height determines the health level.
    var bounds := mesh.get_aabb()
    var minimum := Vector2(INF, INF)
    var maximum := Vector2(-INF, -INF)
    var camera_inverse := camera.global_transform.affine_inverse()
    for index in range(8):
        var point := camera_inverse * (global_transform * bounds.get_endpoint(index))
        point.z = minf(point.z, -maxf(camera.near, 0.001))
        var screen_point := camera.unproject_position(camera.global_transform * point)
        minimum = minimum.min(screen_point)
        maximum = maximum.max(screen_point)
    screen_bounds = Rect2(minimum, maximum - minimum)
    var viewport_height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
    hit_material.set_shader_parameter("screen_top", minimum.y / viewport_height)
    hit_material.set_shader_parameter("screen_bottom", maximum.y / viewport_height)
