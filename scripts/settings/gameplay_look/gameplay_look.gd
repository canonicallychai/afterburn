extends CanvasLayer
## Camera-owned world and weapon filtering. All screen UI must draw above layer 1.

func _ready() -> void:
    layer = 1
    _capture("CaptureWorld")
    _pass("LightStreaks", preload("res://scripts/settings/gameplay_look/anamorphic.gdshader"))
    var camera := get_parent() as Camera3D
    var attributes := CameraAttributesPractical.new()
    attributes.dof_blur_far_enabled = true
    attributes.dof_blur_far_distance = 40.0
    attributes.dof_blur_far_transition = 30.0
    attributes.dof_blur_amount = 0.06
    camera.attributes = attributes

func _capture(label: String) -> void:
    var capture := BackBufferCopy.new()
    capture.name = label
    capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
    add_child(capture)

func _pass(label: String, shader: Shader) -> ShaderMaterial:
    var rect := ColorRect.new()
    rect.name = label
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var material := ShaderMaterial.new()
    material.shader = shader
    rect.material = material
    add_child(rect)
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return material

