extends Node3D
## Render geometry to an opaque union mask, then composite the fill once per POV.
const LIFETIME := 0.5
const HIT_COLOR := Color("c42b47")
@export_range(0.05, 2.0) var lifetime: float = LIFETIME
@export var hit_color: Color = HIT_COLOR
@export_range(0.0, 1.0) var background_opacity: float = 0.5
var visual_root: Node3D
var mask_bounds: AABB
var source_meshes: Array[MeshInstance3D] = []
var overlays: Array[MeshInstance3D] = []
var material: ShaderMaterial
var age: float = LIFETIME
var health_fraction: float = 1.0
var mask_host: SubViewport
var mask_root: Node3D
var mask_material: StandardMaterial3D
var mask_environment: Environment
var skeletons: Dictionary = {}
var views: Dictionary = {}

func setup(model_root: Node3D) -> void:
    _release_resources()
    source_meshes.clear()
    visual_root = model_root
    mask_bounds = AABB()
    process_priority = 120 # Follow character poses and all camera renderers.
    material = ShaderMaterial.new()
    material.shader = preload("res://scripts/combat/damage_fill.gdshader")
    mask_host = SubViewport.new()
    mask_host.name = "DamageMaskWorld"
    mask_host.set_meta("damage_fill_viewport", true)
    mask_host.size = Vector2i.ONE
    mask_host.world_3d = World3D.new()
    mask_host.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(mask_host)
    mask_root = Node3D.new()
    mask_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    mask_host.add_child(mask_root)
    mask_material = StandardMaterial3D.new()
    mask_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mask_material.albedo_color = Color.WHITE
    mask_material.disable_fog = true
    mask_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    mask_environment = Environment.new()
    mask_environment.background_mode = Environment.BG_COLOR
    mask_environment.background_color = Color.BLACK
    mask_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    if visual_root is MeshInstance3D:
        _collect_mesh(visual_root)
    for source in visual_root.find_children("*", "MeshInstance3D", true, false):
        _collect_mesh(source)
    var has_bounds := false
    for source in source_meshes:
        var box: AABB = visual_root.global_transform.affine_inverse() * source.global_transform * source.get_aabb()
        mask_bounds = mask_bounds.merge(box) if has_bounds else box
        has_bounds = true
        var mask := MeshInstance3D.new()
        mask.name = "DamageFillMask"
        mask.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        mask.set_meta("damage_fill_mask", true)
        mask.mesh = source.mesh
        mask.skin = source.skin
        mask.layers = source.layers
        mask.material_override = mask_material
        mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mask.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
        mask_root.add_child(mask)
        var rig := source.get_node_or_null(source.skeleton) as Skeleton3D
        if rig != null and source.skin != null:
            var copy := _copy_skeleton(rig)
            mask.skeleton = mask.get_path_to(copy)
        overlays.append(mask)
    clear()

func _collect_mesh(source: MeshInstance3D) -> void:
    if source.mesh != null and not source.has_meta("damage_fill_mask"):
        source_meshes.append(source)

func _copy_skeleton(source: Skeleton3D) -> Skeleton3D:
    var id := source.get_instance_id()
    if skeletons.has(id):
        return skeletons[id]["copy"]
    var copy := Skeleton3D.new()
    copy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    mask_root.add_child(copy)
    for bone in range(source.get_bone_count()):
        copy.add_bone(source.get_bone_name(bone))
    for bone in range(source.get_bone_count()):
        copy.set_bone_parent(bone, source.get_bone_parent(bone))
        copy.set_bone_rest(bone, source.get_bone_rest(bone))
        copy.set_bone_pose(bone, source.get_bone_pose(bone))
    skeletons[id] = {"source": source, "copy": copy}
    return copy

func set_health(fraction: float) -> void:
    health_fraction = clampf(fraction, 0.0, 1.0)
    _update_material()

func show_damage(current_health: float, maximum_health: float) -> void:
    flash(clampf(current_health / maxf(maximum_health, 0.001), 0.0, 1.0))

func flash(fraction: float = -1.0) -> void:
    if fraction >= 0.0:
        health_fraction = clampf(fraction, 0.0, 1.0)
    age = 0.0 if health_fraction > 0.0 else lifetime
    _update_material()

func clear() -> void:
    health_fraction = 1.0
    age = lifetime
    _update_material()

func _process(delta: float) -> void:
    age = minf(age + delta, lifetime)
    _update_material()

func _update_material() -> void:
    var active := is_instance_valid(visual_root) and health_fraction > 0.0 and age < lifetime
    visible = active
    if material == null:
        return
    var color := hit_color
    color.a *= 1.0 - smoothstep(lifetime * 0.6, lifetime, age)
    material.set_shader_parameter("fill_color", color)
    material.set_shader_parameter("health_fraction", health_fraction)
    material.set_shader_parameter("background_opacity", background_opacity)
    for index in range(overlays.size()):
        var source := source_meshes[index]
        var mask := overlays[index]
        mask.visible = active and is_instance_valid(source) and source.is_visible_in_tree()
        if not is_instance_valid(source):
            continue
        mask.global_transform = source.get_global_transform_interpolated()
        mask.layers = source.layers
        for blend in range(source.get_blend_shape_count()):
            mask.set_blend_shape_value(blend, source.get_blend_shape_value(blend))
    for id in views.keys():
        var view: Dictionary = views[id]
        if not is_instance_valid(view["source_camera"]):
            view["layer"].queue_free()
            view["viewport"].queue_free()
            views.erase(id)
            continue
        view["layer"].hide()
        view["viewport"].render_target_update_mode = SubViewport.UPDATE_DISABLED
    if not active:
        return
    for binding in skeletons.values():
        var source: Skeleton3D = binding["source"]
        var copy: Skeleton3D = binding["copy"]
        if not is_instance_valid(source):
            continue
        copy.global_transform = source.get_global_transform_interpolated()
        for bone in range(source.get_bone_count()):
            copy.set_bone_pose(bone, source.get_bone_pose(bone))
    _sync_views()

func _sync_views() -> void:
    for camera: Camera3D in get_tree().root.find_children("*", "Camera3D", true, false):
        if camera.has_meta("damage_fill_camera") or not camera.is_current():
            continue
        var target_viewport := camera.get_viewport()
        if target_viewport is SubViewport and target_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
            continue
        var sees_model := false
        for source in source_meshes:
            if is_instance_valid(source) and source.is_visible_in_tree() and (source.layers & camera.cull_mask) != 0:
                sees_model = true
                break
        if not sees_model:
            continue
        var id := camera.get_instance_id()
        if not views.has(id):
            views[id] = _create_view(camera)
        var view: Dictionary = views[id]
        var size := Vector2i(target_viewport.get_visible_rect().size).max(Vector2i.ONE)
        view["viewport"].size = size
        view["image"].position = Vector2.ZERO
        view["image"].size = Vector2(size)
        view["viewport"].msaa_3d = target_viewport.msaa_3d
        view["viewport"].render_target_update_mode = SubViewport.UPDATE_ALWAYS
        var mask_camera: Camera3D = view["camera"]
        mask_camera.global_transform = camera.global_transform
        mask_camera.projection = camera.projection
        mask_camera.fov = camera.fov
        mask_camera.size = camera.size
        mask_camera.near = camera.near
        mask_camera.far = camera.far
        mask_camera.keep_aspect = camera.keep_aspect
        mask_camera.h_offset = camera.h_offset
        mask_camera.v_offset = camera.v_offset
        mask_camera.cull_mask = camera.cull_mask
        var shader: ShaderMaterial = view["material"]
        shader.set_shader_parameter("fill_color", material.get_shader_parameter("fill_color"))
        shader.set_shader_parameter("health_fraction", health_fraction)
        shader.set_shader_parameter("background_opacity", background_opacity)
        shader.set_shader_parameter("fill_bounds", _screen_bounds(mask_camera))
        view["layer"].show()

func _create_view(camera: Camera3D) -> Dictionary:
    var viewport := SubViewport.new()
    viewport.name = "DamageMaskViewport"
    viewport.set_meta("damage_fill_viewport", true)
    viewport.world_3d = mask_host.world_3d
    viewport.gui_disable_input = true
    viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(viewport)
    var mask_camera := Camera3D.new()
    mask_camera.set_meta("damage_fill_camera", true)
    mask_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    mask_camera.environment = mask_environment
    viewport.add_child(mask_camera)
    mask_camera.current = true
    var layer := CanvasLayer.new()
    layer.name = "DamageFillComposite"
    layer.layer = 3 # Above world filtering; below gameplay HUD and kill effects.
    layer.custom_viewport = camera.get_viewport()
    add_child(layer)
    var image := TextureRect.new()
    image.name = "SingleDamageFill"
    image.texture = viewport.get_texture()
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_SCALE
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var shader: ShaderMaterial = material.duplicate()
    image.material = shader
    layer.add_child(image)
    image.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    return {"source_camera": camera, "viewport": viewport, "camera": mask_camera, "layer": layer, "image": image, "material": shader}

func _screen_bounds(camera: Camera3D) -> Vector2:
    var minimum := INF
    var maximum := -INF
    var inverse_camera := camera.global_transform.affine_inverse()
    for corner in range(8):
        var point: Vector3 = inverse_camera * (visual_root.get_global_transform_interpolated() * mask_bounds.get_endpoint(corner))
        point.z = minf(point.z, -maxf(camera.near, 0.001))
        var y := camera.unproject_position(camera.global_transform * point).y
        minimum = minf(minimum, y)
        maximum = maxf(maximum, y)
    return Vector2(minimum, maximum) / maxf(camera.get_viewport().get_visible_rect().size.y, 1.0)

func _release_resources() -> void:
    for view in views.values():
        view["layer"].hide()
        view["viewport"].render_target_update_mode = SubViewport.UPDATE_DISABLED
        view["layer"].queue_free()
        view["viewport"].queue_free()
    views.clear()
    if is_instance_valid(mask_host):
        mask_host.queue_free()
    overlays.clear()
    skeletons.clear()

func _exit_tree() -> void:
    _release_resources()
