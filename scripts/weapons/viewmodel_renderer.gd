extends Node

# Share the world for lighting and transforms, but render viewmodels over its finished image.
const VIEWMODEL_LAYER: int = 1 << 19
const IMPACT_EFFECT_LAYER: int = 1 << 18
const KILL_SILHOUETTE_LAYER: int = 1 << 17
const COMBAT_PARTICLE_LAYER: int = 1 << 16
@export_flags_3d_render var viewmodel_layer: int = VIEWMODEL_LAYER
var presentation_enabled: bool = true
var main_camera: Camera3D
var view_camera: Camera3D
var view: SubViewport
var overlay: CanvasLayer
var effect_view: SubViewport
var effect_camera: Camera3D
var effect_overlay: CanvasLayer
const SHOT_FLASH_SECONDS: float = 0.12
const SHOT_FLASH_OPACITY: float = 1.0
var shot_flash_remaining: float = 0.0
var shot_blackout: CanvasLayer
var black: ColorRect

func _ready() -> void:
    main_camera = get_parent() as Camera3D
    # Camera visibility also culls Light3D instances. Keep scene lights visible
    # in the weapon viewport while leaving world geometry on its own layers.
    get_tree().node_added.connect(_include_scene_light)
    for light in get_tree().root.find_children("*", "Light3D", true, false):
        _include_scene_light(light)
    main_camera.cull_mask &= ~(VIEWMODEL_LAYER | IMPACT_EFFECT_LAYER | KILL_SILHOUETTE_LAYER | COMBAT_PARTICLE_LAYER)
    for path in ["BladeHolder", "WeaponHolder"]:
        var holder := main_camera.get_node(path)
        for geometry in holder.find_children("*", "GeometryInstance3D", true, false):
            geometry.layers = viewmodel_layer
            if viewmodel_layer == VIEWMODEL_LAYER and (geometry is CPUParticles3D or geometry is GPUParticles3D):
                geometry.layers |= COMBAT_PARTICLE_LAYER
    view = SubViewport.new()
    view.name = "ViewmodelViewport"
    view.world_3d = main_camera.get_world_3d()
    view.transparent_bg = true
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    view.msaa_3d = get_viewport().msaa_3d
    add_child(view)
    view_camera = Camera3D.new()
    view_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    view_camera.cull_mask = viewmodel_layer | COMBAT_PARTICLE_LAYER
    view_camera.near = 0.005
    view_camera.current = true
    var environment := main_camera.get_world_3d().environment
    view_camera.environment = environment.duplicate() if environment != null else Environment.new()
    view_camera.environment.background_mode = Environment.BG_CLEAR_COLOR
    view_camera.environment.fog_enabled = false
    view_camera.environment.volumetric_fog_enabled = false
    # A transparent background has no automatic reflection source for polished metals.
    view_camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    if view_camera.environment.sky == null:
        var reflection_sky := Sky.new()
        reflection_sky.sky_material = ProceduralSkyMaterial.new()
        view_camera.environment.sky = reflection_sky
    # Keep the reference glow profile inherited from the scene environment;
    # a separate weapon boost overexposes the blade's emissive strip.
    view.add_child(view_camera)
    overlay = CanvasLayer.new()
    overlay.name = "ViewmodelOverlay"
    overlay.layer = 0 # Gameplay HUD and impact effects remain above the weapon image.
    add_child(overlay)
    var image := TextureRect.new()
    image.texture = view.get_texture()
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_SCALE
    overlay.add_child(image)
    shot_blackout = CanvasLayer.new()
    shot_blackout.layer = 1024 # Cover every gameplay and HUD layer.
    shot_blackout.visible = false
    add_child(shot_blackout)
    black = ColorRect.new()
    black.color = Color.BLACK
    black.mouse_filter = Control.MOUSE_FILTER_IGNORE
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shot_blackout.add_child(black)
    effect_view = SubViewport.new()
    effect_view.name = "ImpactEffectsViewport"
    effect_view.world_3d = main_camera.get_world_3d()
    effect_view.transparent_bg = true
    effect_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(effect_view)
    effect_camera = Camera3D.new()
    effect_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    effect_camera.cull_mask = KILL_SILHOUETTE_LAYER | IMPACT_EFFECT_LAYER | COMBAT_PARTICLE_LAYER
    effect_camera.near = 0.005
    effect_camera.environment = view_camera.environment.duplicate()
    effect_camera.environment.glow_enabled = false
    effect_camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    effect_camera.environment.tonemap_exposure = 1.0
    effect_view.add_child(effect_camera)
    effect_camera.current = true
    effect_overlay = CanvasLayer.new()
    effect_overlay.layer = 1025 # Only killed-enemy silhouettes appear above black.
    effect_overlay.visible = false
    add_child(effect_overlay)
    var effect_image := TextureRect.new()
    effect_image.texture = effect_view.get_texture()
    effect_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    effect_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    effect_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    effect_image.stretch_mode = TextureRect.STRETCH_SCALE
    effect_overlay.add_child(effect_image)
    get_viewport().size_changed.connect(_resize)
    _resize()
    process_priority = 100 # Follow the player camera after its interpolation and recoil update.
    _process(0.0)

func _include_scene_light(node: Node) -> void:
    if node is Light3D:
        node.layers |= viewmodel_layer
        node.light_cull_mask |= viewmodel_layer

func _resize() -> void:
    view.size = Vector2i(get_viewport().get_visible_rect().size).max(Vector2i.ONE)
    effect_view.size = view.size

func set_presentation_enabled(enabled: bool) -> void:
    presentation_enabled = enabled
    overlay.visible = enabled
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
    set_impact_active(shot_flash_remaining > 0.0)

func set_impact_active(active: bool) -> void:
    active = active and presentation_enabled
    shot_blackout.visible = active
    effect_overlay.visible = active
    effect_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func flash_kill(target: Object = null) -> void:
    shot_flash_remaining = SHOT_FLASH_SECONDS
    black.color = Color.BLACK
    if is_instance_valid(target) and target is Node3D:
        var bodies: Array[MeshInstance3D] = []
        if target.has_method("get_hit_feedback_meshes"):
            bodies.assign(target.get_hit_feedback_meshes())
        else:
            var body := target.get_node_or_null("Mesh") as MeshInstance3D
            if body != null:
                bodies.append(body)
        for body in bodies:
            var silhouette := MeshInstance3D.new()
            silhouette.set_script(preload("res://scripts/weapons/kill_silhouette.gd"))
            get_tree().root.add_child(silhouette)
            silhouette.setup(body, SHOT_FLASH_SECONDS)
    set_impact_active(true)

func _process(delta: float) -> void:
    if shot_flash_remaining > 0.0:
        shot_flash_remaining = maxf(shot_flash_remaining - delta, 0.0)
        if shot_flash_remaining <= 0.0:
            set_impact_active(false)
    if not presentation_enabled:
        return
    view_camera.global_transform = main_camera.global_transform
    view_camera.fov = main_camera.fov
    view_camera.keep_aspect = main_camera.keep_aspect
    view_camera.h_offset = main_camera.h_offset
    view_camera.v_offset = main_camera.v_offset
    view.msaa_3d = get_viewport().msaa_3d
    effect_camera.global_transform = view_camera.global_transform
    effect_camera.fov = view_camera.fov
    effect_camera.keep_aspect = view_camera.keep_aspect
    effect_camera.h_offset = view_camera.h_offset
    effect_camera.v_offset = view_camera.v_offset
    effect_view.msaa_3d = view.msaa_3d
