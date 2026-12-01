extends CanvasLayer

signal phase_changed(phase: String)
signal finished

const DURATION := 0.65
var phase := "idle"
var curtain: ColorRect
var _material: ShaderMaterial

func _ready() -> void:
    layer = 11000
    process_mode = Node.PROCESS_MODE_ALWAYS
    curtain = ColorRect.new()
    curtain.name = "WhiteCurtain"
    curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    curtain.mouse_filter = Control.MOUSE_FILTER_STOP
    var shader := Shader.new()
    shader.code = """shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    // Large screen-space cells give the transition chunky pixelated ends.
    float grid_size = 64.0;
    vec2 pixel = floor(FRAGCOORD.xy / grid_size);
    float width = 1.0 / SCREEN_PIXEL_SIZE.x;
    float distance_from_center = abs(FRAGCOORD.x - width * 0.5);
    float solid_edge = progress * width * 0.5;
    float outside = abs((pixel.x + 0.5) * grid_size - width * 0.5) - solid_edge;
    float noise = fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
    float fringe = grid_size * 5.0 * min(progress * 8.0, 1.0);
    float alpha = distance_from_center <= solid_edge ? 1.0 : step(noise, 0.85 * (1.0 - outside / max(fringe, 0.001))) * step(outside, fringe);
    if (progress <= 0.0) { alpha = 0.0; }
    COLOR = vec4(vec3(1.0), alpha);
}
"""
    _material = ShaderMaterial.new()
    _material.shader = shader
    curtain.material = _material
    add_child(curtain)
    curtain.hide()

func _set_phase(value: String) -> void:
    phase = value
    phase_changed.emit(value)

func _animate(from: float, to: float) -> void:
    var tween := create_tween().set_ignore_time_scale(true)
    tween.tween_method(func(value: float): _material.set_shader_parameter("progress", value), from, to, DURATION).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    await tween.finished

func change_level(path: String) -> void:
    if path.is_empty():
        return
    while phase != "idle":
        await finished
    curtain.show()
    _set_phase("covering")
    await _animate(0.0, 1.0)
    _set_phase("loading")
    var error := get_tree().change_scene_to_file(path)
    if error == OK:
        await get_tree().scene_changed
        # Give the new scene a full frame to settle behind the opaque curtain.
        await get_tree().process_frame
    else:
        push_error("Could not load next campaign level: " + path)
    _set_phase("revealing")
    await _animate(1.0, 0.0)
    curtain.hide()
    _set_phase("idle")
    finished.emit()

# Runtime-built duel arenas use the same persistent curtain as scene files.
func change_to_node(build_scene: Callable) -> void:
    while phase != "idle":
        await finished
    curtain.show()
    _set_phase("covering")
    await _animate(0.0, 1.0)
    _set_phase("loading")
    var scene: Node = build_scene.call()
    if is_instance_valid(scene):
        var previous := get_tree().current_scene
        get_tree().current_scene = null
        if is_instance_valid(previous):
            get_tree().root.remove_child(previous)
            previous.queue_free()
        get_tree().root.add_child(scene)
        get_tree().current_scene = scene
        await get_tree().process_frame
    _set_phase("revealing")
    await _animate(1.0, 0.0)
    curtain.hide()
    _set_phase("idle")
    finished.emit()

# Editor campaign playtests rebuild their embedded level instead of changing scenes.
func run_action(action: Callable) -> void:
    while phase != "idle":
        await finished
    curtain.show()
    _set_phase("covering")
    await _animate(0.0, 1.0)
    _set_phase("loading")
    if action.is_valid():
        action.call()
    await get_tree().process_frame
    await get_tree().process_frame
    _set_phase("revealing")
    await _animate(1.0, 0.0)
    curtain.hide()
    _set_phase("idle")
    finished.emit()
