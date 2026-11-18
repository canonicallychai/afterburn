extends MeshInstance3D

var remaining: float = 0.2

func setup(source: MeshInstance3D, duration: float) -> void:
    mesh = source.mesh
    skin = source.skin
    var rig := source.get_node_or_null(source.skeleton)
    if rig != null:
        skeleton = get_path_to(rig)
    for blend in range(source.get_blend_shape_count()):
        set_blend_shape_value(blend, source.get_blend_shape_value(blend))
    global_transform = source.global_transform
    remaining = duration
    layers = 1 << 17
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var white := StandardMaterial3D.new()
    white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    white.albedo_color = Color.WHITE
    white.no_depth_test = true
    white.disable_fog = true
    material_override = white

func _process(delta: float) -> void:
    remaining -= delta
    if remaining <= 0.0:
        queue_free()
