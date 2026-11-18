extends Node

# A 1600 x 900 canvas gives every HUD element a shared 20% size increase at 1080p.
const REFERENCE_SIZE := Vector2i(1600, 900)
var embedded_viewport: SubViewport

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var window := get_tree().root
    window.content_scale_size = REFERENCE_SIZE
    window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
    window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
    window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL

func _process(_delta: float) -> void:
    var scene := get_tree().current_scene
    if not is_instance_valid(scene):
        return
    var viewport := scene.get_viewport()
    if viewport == embedded_viewport:
        return
    if is_instance_valid(embedded_viewport):
        embedded_viewport.size_changed.disconnect(_resize_embedded)
    embedded_viewport = viewport as SubViewport
    if is_instance_valid(embedded_viewport):
        embedded_viewport.size_changed.connect(_resize_embedded)
        _resize_embedded()

func _resize_embedded() -> void:
    if not is_instance_valid(embedded_viewport):
        return
    # Keep a fixed 16:9 canvas; resize the image to the host window.
    if embedded_viewport.size_2d_override != REFERENCE_SIZE:
        embedded_viewport.size_2d_override = REFERENCE_SIZE
    embedded_viewport.size_2d_override_stretch = true
