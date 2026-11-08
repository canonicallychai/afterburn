extends MeshInstance3D

const HIT_COLOR := Color("ff3131")
const LIFETIME: float = 0.5
var age: float = 0.0
var source_mesh: MeshInstance3D
var hit_material: StandardMaterial3D

func setup(source: MeshInstance3D) -> void:
    source_mesh = source
    mesh = source.mesh
    global_transform = source.global_transform
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    hit_material = StandardMaterial3D.new()
    hit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    hit_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    hit_material.no_depth_test = true
    hit_material.disable_fog = true
    hit_material.render_priority = 125
    hit_material.albedo_color = HIT_COLOR
    material_override = hit_material

func _process(delta: float) -> void:
    age += delta
    if age >= LIFETIME:
        queue_free()
        return
    if is_instance_valid(source_mesh):
        global_transform = source_mesh.global_transform
    hit_material.albedo_color.a = 1.0 - smoothstep(0.3, LIFETIME, age)
