extends Node

const SAVE_PATH := "user://graphics.cfg"
const DEFAULTS := {
    "vsync": true,
    "fps_limit": 0,
    "window_mode": 0,
    "resolution": Vector2i(1920, 1080),
    "render_scale": 1.0,
    "msaa": 0,
    "show_fps": false,
    "volume": 10,
    "music_volume": 10,
    "sfx_volume": 10,
}
const FPS_LIMITS := [30, 60, 120, 144, 180, 240, 0]
const RESOLUTIONS := [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const RENDER_SCALES := [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]

var values: Dictionary = DEFAULTS.duplicate()
var menu: CanvasLayer
var fps_label: Label
var fps_refresh_remaining: float = 0.0
var last_display_note: String = ""


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var config := ConfigFile.new()
    var has_saved_settings := config.load(SAVE_PATH) == OK
    if has_saved_settings:
        for key in DEFAULTS:
            values[key] = config.get_value("graphics", key, DEFAULTS[key])
    values = validate(values)
    var hud := CanvasLayer.new()
    hud.layer = 90
    add_child(hud)
    fps_label = Label.new()
    fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    fps_label.offset_left = -180.0
    fps_label.offset_right = -20.0
    fps_label.offset_top = 16.0
    fps_label.offset_bottom = 44.0
    fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    fps_label.add_theme_font_size_override("font_size", 18)
    fps_label.add_theme_color_override("font_shadow_color", Color.BLACK)
    fps_label.add_theme_constant_override("shadow_offset_x", 1)
    fps_label.add_theme_constant_override("shadow_offset_y", 1)
    hud.add_child(fps_label)
    apply_settings(values, false)
    if not has_saved_settings and values["window_mode"] == 0 and DisplayServer.get_name() != "headless":
        get_tree().root.mode = Window.MODE_MAXIMIZED


func validate(candidate: Dictionary) -> Dictionary:
    var clean := DEFAULTS.duplicate()
    for key in ["vsync", "show_fps"]:
        if candidate.get(key) is bool:
            clean[key] = candidate[key]
    if candidate.get("fps_limit") in FPS_LIMITS:
        clean["fps_limit"] = candidate["fps_limit"]
    if candidate.get("window_mode") in [0, 1, 2]:
        clean["window_mode"] = candidate["window_mode"]
    if candidate.get("resolution") in RESOLUTIONS:
        clean["resolution"] = candidate["resolution"]
    if candidate.get("render_scale") in RENDER_SCALES:
        clean["render_scale"] = candidate["render_scale"]
    if candidate.get("msaa") in [0, 1, 2, 3]:
        clean["msaa"] = candidate["msaa"]
    for key in ["volume", "music_volume", "sfx_volume"]:
        if candidate.get(key) is int and candidate[key] >= 0 and candidate[key] <= 10:
            clean[key] = candidate[key]
    return clean


func apply_settings(candidate: Dictionary, save_to_disk: bool = true) -> Error:
    values = validate(candidate)
    _apply_audio()
    Engine.max_fps = values["fps_limit"]
    var window := get_tree().root
    window.content_scale_size = Vector2i(1600, 900)
    window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
    window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
    window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
    window.scaling_3d_scale = float(values["render_scale"])
    window.msaa_3d = int(values["msaa"]) as Viewport.MSAA
    # Apply to the scene viewport as well when the game is hosted in a SubViewport.
    var scene: Node = get_tree().current_scene
    if is_instance_valid(scene) and scene.get_viewport() != window:
        scene.get_viewport().scaling_3d_scale = float(values["render_scale"])
        scene.get_viewport().msaa_3d = int(values["msaa"]) as Viewport.MSAA
    last_display_note = ""
    if DisplayServer.get_name() != "headless":
        var selected_mode: int = values["window_mode"]
        match selected_mode:
            0:
                if window.mode != Window.MODE_WINDOWED:
                    window.mode = Window.MODE_WINDOWED
                window.size = values["resolution"]
            1:
                window.mode = Window.MODE_FULLSCREEN
            2:
                window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
        var vsync_mode: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED
        DisplayServer.window_set_vsync_mode(vsync_mode, window.get_window_id())
        if DisplayServer.window_get_vsync_mode(window.get_window_id()) != vsync_mode:
            last_display_note = "The current window did not accept VSync. Try standalone play."
        var expected_mode := Window.MODE_WINDOWED
        if selected_mode == 1:
            expected_mode = Window.MODE_FULLSCREEN
        elif selected_mode == 2:
            expected_mode = Window.MODE_EXCLUSIVE_FULLSCREEN
        if window.mode != expected_mode:
            last_display_note += " Display mode is controlled by the host window; try standalone play."
    if is_instance_valid(fps_label):
        fps_label.visible = values["show_fps"]
        fps_refresh_remaining = 0.0
        fps_label.text = "%d FPS" % Engine.get_frames_per_second()
    if not save_to_disk:
        return OK
    var config := ConfigFile.new()
    for key in values:
        config.set_value("graphics", key, values[key])
    return config.save(SAVE_PATH)


func _apply_audio() -> void:
    var levels := {"Master": values.volume, "Music": values.music_volume, "SFX": values.sfx_volume}
    for bus_name in levels:
        var index := AudioServer.get_bus_index(bus_name)
        if index < 0:
            AudioServer.add_bus()
            index = AudioServer.bus_count - 1
            AudioServer.set_bus_name(index, bus_name)
            AudioServer.set_bus_send(index, "Master")
        var level: int = levels[bus_name]
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(level) / 10.0, 0.0001)))
        AudioServer.set_bus_mute(index, level == 0)


func open_menu() -> void:
    if is_instance_valid(menu):
        return
    menu = load("res://scenes/ui/graphics_menu.tscn").instantiate()
    get_tree().root.add_child(menu)


func _process(delta: float) -> void:
    if not is_instance_valid(fps_label) or not fps_label.visible:
        return
    fps_refresh_remaining -= delta
    if fps_refresh_remaining <= 0.0:
        fps_refresh_remaining = 0.25
        fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func runtime_summary() -> String:
    var sync_text := "unverified (headless)"
    if DisplayServer.get_name() != "headless":
        sync_text = "Off" if DisplayServer.window_get_vsync_mode(get_tree().root.get_window_id()) == DisplayServer.VSYNC_DISABLED else "On"
    var limit_text := "Unlimited" if Engine.max_fps == 0 else str(Engine.max_fps)
    return "Active: VSync %s | FPS cap %s | Volume %d | Music %d | Sound effects %d" % [sync_text, limit_text, values.volume, values.music_volume, values.sfx_volume]
