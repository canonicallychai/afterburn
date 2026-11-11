extends Node
## Draw floating labels and health bars after world postprocessing as well.

const UI_LAYER := 1 << 15
const HEALTH_BAR := preload("res://scripts/combat/dummy_health_bar.gd")
var camera: Camera3D
var ui_camera: Camera3D
var view: SubViewport
var overlay: CanvasLayer
var elements: Array[GeometryInstance3D] = []

func _ready() -> void:
    camera = get_parent() as Camera3D
    camera.cull_mask &= ~UI_LAYER
    view = SubViewport.new()
    view.name = "WorldUIViewport"
    view.world_3d = camera.get_world_3d()
    view.transparent_bg = true
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(view)
    ui_camera = Camera3D.new()
    ui_camera.cull_mask = UI_LAYER
    ui_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    ui_camera.environment = Environment.new()
    ui_camera.environment.background_mode = Environment.BG_CLEAR_COLOR
    ui_camera.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    view.add_child(ui_camera)
    ui_camera.current = true
    overlay = CanvasLayer.new()
    overlay.name = "WorldUIOverlay"
    overlay.layer = 2
    add_child(overlay)
    var image := TextureRect.new()
    image.texture = view.get_texture()
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_SCALE
    overlay.add_child(image)
    image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    get_viewport().size_changed.connect(_resize)
    get_tree().node_added.connect(_consider)
    _resize()
    _collect.call_deferred()
    process_priority = 110
    _process(0.0)

func _collect() -> void:
    for node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
        _register(node)

func _consider(node: Node) -> void:
    if node is GeometryInstance3D:
        _register.call_deferred(node)

func _register(node: Node) -> void:
    if not is_instance_valid(node) or not node.is_inside_tree():
        return
    if not (node is Label3D or (node is MeshInstance3D and node.get_parent().get_script() == HEALTH_BAR)):
        return
    if node in elements:
        return
    elements.append(node)
    node.layers = UI_LAYER

func _resize() -> void:
    view.size = Vector2i(get_viewport().get_visible_rect().size).max(Vector2i.ONE)

func _update_occlusion(element: GeometryInstance3D) -> void:
    if not element.is_visible_in_tree():
        return
    if element is Label3D and element.no_depth_test:
        element.layers = UI_LAYER
        return
    # The UI viewport has no world depth. Keep walls from revealing labels through them.
    var query := PhysicsRayQueryParameters3D.create(camera.global_position, element.global_position)
    var player := camera.get_parent() as CollisionObject3D
    if player != null:
        query.exclude = [player.get_rid()]
    var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
    element.layers = UI_LAYER if hit.is_empty() else 0

func _process(_delta: float) -> void:
    ui_camera.global_transform = camera.global_transform
    ui_camera.fov = camera.fov
    ui_camera.near = camera.near
    ui_camera.far = camera.far
    ui_camera.keep_aspect = camera.keep_aspect
    ui_camera.h_offset = camera.h_offset
    ui_camera.v_offset = camera.v_offset
    view.msaa_3d = get_viewport().msaa_3d

func _physics_process(_delta: float) -> void:
    for i in range(elements.size() - 1, -1, -1):
        if not is_instance_valid(elements[i]):
            elements.remove_at(i)
        else:
            _update_occlusion(elements[i])
