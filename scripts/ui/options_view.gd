extends Control

signal back_requested

const STYLE = preload("res://scripts/ui/menu_style.gd")
const ROW = preload("res://scripts/ui/setting_row.gd")
const FPS := [30, 60, 120, 144, 180, 240, 0]
const AUDIO_LEVELS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
var graphics: Node
var draft: Dictionary
var baseline: Dictionary
var rows: Dictionary = {}
var apply_button: Button
var back_button: Button
var title: Label
var list: VBoxContainer
var transitioning := false
var _dirty := false
var _apply_revision := 0
var _fullscreen_mode := 1
var status: Label

func _ready() -> void:
    graphics = get_node("/root/GraphicsSettings")
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    title = Label.new()
    title.text = "OPTIONS"
    title.anchor_right = 1.0
    title.offset_top = 64
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_override("font", preload("res://assets/fonts/OverusedGrotesk-Medium.otf"))
    title.add_theme_font_size_override("font_size", 144)
    add_child(title)
    list = VBoxContainer.new()
    list.anchor_left = 0.5
    list.anchor_right = 0.5
    list.anchor_top = 0.28
    list.anchor_bottom = 0.28
    list.offset_left = -400
    list.offset_right = 400
    list.grow_horizontal = Control.GROW_DIRECTION_BOTH
    list.add_theme_constant_override("separation", 4)
    add_child(list)
    rows.window_mode = _row("FULLSCREEN: ", "OFF", ["ON", "OFF"], false)
    rows.vsync = _row("VSYNC: ", "ON", ["ON", "OFF"], false)
    rows.fps_limit = _row("FPS LIMIT: ", "INF", ["30", "60", "120", "144", "180", "240", "INF"], true)
    rows.show_fps = _row("FPS COUNT: ", "OFF", ["ON", "OFF"], false)
    var volume_labels: Array[String] = []
    for level in AUDIO_LEVELS:
        volume_labels.append(str(level))
    rows.volume = _row("VOLUME: ", "10", volume_labels, true)
    rows.music_volume = _row("MUSIC: ", "10", volume_labels, true)
    rows.sfx_volume = _row("SOUND EFFECTS: ", "10", volume_labels, true)
    var resolutions: Array[String] = []
    for resolution in graphics.RESOLUTIONS:
        resolutions.append("%d X %d" % [resolution.x, resolution.y])
    rows.resolution = _row("RESOLUTION: ", resolutions[0], resolutions, true)
    for key in ["window_mode", "vsync", "show_fps"]:
        rows[key].pressed.connect(_toggle.bind(key))
    for key in ["fps_limit", "volume", "music_volume", "sfx_volume", "resolution"]:
        rows[key].cycle_requested.connect(func(step: int): _cycle(key, step))
    var gap := Control.new()
    gap.custom_minimum_size.y = 18
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    list.add_child(gap)
    apply_button = _row("", "APPLY", ["APPLY"], false)
    apply_button.pressed.connect(_apply)
    apply_button.hide()
    back_button = _row("", "BACK", ["BACK"], false)
    back_button.pressed.connect(func():
        if not transitioning:
            back_requested.emit()
    )
    status = Label.new()
    status.anchor_left = 0.5
    status.anchor_right = 0.5
    status.anchor_top = 1.0
    status.anchor_bottom = 1.0
    status.offset_left = -400
    status.offset_right = 400
    status.offset_top = -30
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status.add_theme_font_override("font", preload("res://assets/fonts/bitpop.otf"))
    status.add_theme_font_size_override("font_size", 16)
    add_child(status)
    hide()

func _row(prefix: String, value: String, values: Array, cycle: bool) -> Button:
    var row = STYLE.make_button("", 22, false, true)
    row.set_script(ROW)
    row.size_flags_horizontal = Control.SIZE_FILL
    var strings: Array[String] = []
    strings.assign(values)
    row.configure(prefix, value, strings, cycle)
    row.custom_minimum_size.y = 44
    for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
        var style := row.get_theme_stylebox(state).duplicate() as StyleBoxFlat
        style.content_margin_left = 52
        style.content_margin_right = 52
        style.content_margin_top = 6
        style.content_margin_bottom = 6
        row.add_theme_stylebox_override(state, style)
    list.add_child(row)
    return row

func enter() -> void:
    transitioning = true
    baseline = graphics.values.duplicate()
    draft = baseline.duplicate()
    _fullscreen_mode = int(draft.window_mode) if draft.window_mode != 0 else 1
    for key in rows:
        rows[key].set_value(_value_text(key))
    _dirty = false
    _apply_revision += 1
    apply_button.hide()
    status.text = ""
    show()
    STYLE.animate_text(self, [title], true)
    var index := 0
    for key in rows:
        rows[key].animate_row(true, index * 0.035 + randf_range(0.0, 0.02))
        index += 1
    back_button.animate_row(true, 0.28)
    await get_tree().create_timer(0.5).timeout
    transitioning = false

func exit() -> void:
    transitioning = true
    _apply_revision += 1
    STYLE.animate_text(self, [title], false)
    var index := 0
    for key in rows:
        rows[key].animate_row(false, index * 0.035)
        index += 1
    if apply_button.visible:
        apply_button.animate_row(false, 0.24)
    back_button.animate_row(false, 0.28)
    await get_tree().create_timer(0.5).timeout
    hide()
    draft = baseline.duplicate()
    transitioning = false

func _toggle(key: String) -> void:
    if transitioning or rows[key].typing:
        return
    if key == "window_mode":
        draft[key] = _fullscreen_mode if draft[key] == 0 else 0
    else:
        draft[key] = not draft[key]
    rows[key].change_value(_value_text(key))
    _update_dirty()

func _cycle(key: String, step: int) -> void:
    if transitioning or rows[key].typing:
        return
    var values: Array
    match key:
        "fps_limit": values = FPS
        "volume", "music_volume", "sfx_volume": values = AUDIO_LEVELS
        "resolution": values = graphics.RESOLUTIONS
    var index := values.find(draft[key])
    draft[key] = values[posmod(index + step, values.size())]
    rows[key].change_value(_value_text(key))
    _update_dirty()

func _value_text(key: String) -> String:
    match key:
        "window_mode": return "ON" if draft[key] != 0 else "OFF"
        "vsync", "show_fps": return "ON" if draft[key] else "OFF"
        "fps_limit": return "INF" if draft[key] == 0 else str(draft[key])
        "volume", "music_volume", "sfx_volume": return str(draft[key])
        "resolution": return "%d X %d" % [draft[key].x, draft[key].y]
    return ""

func _update_dirty() -> void:
    var dirty := draft != baseline
    if dirty == _dirty:
        return
    _dirty = dirty
    _apply_revision += 1
    var revision := _apply_revision
    await apply_button.animate_row(dirty)
    if revision != _apply_revision:
        apply_button.visible = _dirty

func _apply() -> void:
    if transitioning or apply_button.typing or not _dirty:
        return
    var result: Error = graphics.apply_settings(draft)
    if result != OK:
        status.text = "COULD NOT SAVE SETTINGS"
        return
    baseline = graphics.values.duplicate()
    draft = baseline.duplicate()
    status.text = ""
    _update_dirty()
