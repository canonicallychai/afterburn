extends "res://scripts/ui/typing_menu_button.gd"

signal cycle_requested(step: int)

var prefix_label: Label
var value_label: Label
var left_arrow: Label
var right_arrow: Label
var cycle := false
var _value_tween: Tween
var _row_tween: Tween

func configure(prefix: String, value: String, values: Array[String], arrows: bool) -> void:
    cycle = arrows
    text = ""
    custom_minimum_size.y = 56
    var line := HBoxContainer.new()
    line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    line.alignment = BoxContainer.ALIGNMENT_CENTER
    line.add_theme_constant_override("separation", 0)
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(line)
    prefix_label = _label(prefix, line)
    left_arrow = _label(" < " if arrows else "", line)
    value_label = _label(value, line)
    var font := get_theme_font("font")
    var font_size := get_theme_font_size("font_size")
    var width := 0.0
    for option in values:
        width = maxf(width, font.get_string_size(option, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
    value_label.custom_minimum_size.x = width
    right_arrow = _label(" > " if arrows else "", line)
    set_meta("skip_typing", true)

func _label(caption: String, parent: Node) -> Label:
    var label := Label.new()
    label.text = caption
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_override("font", get_theme_font("font"))
    label.add_theme_font_size_override("font_size", get_theme_font_size("font_size"))
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label

func _process(_delta: float) -> void:
    if not is_instance_valid(value_label):
        return
    var highlighted := not disabled and (is_hovered() or is_pressed())
    var color := Color.BLACK if highlighted else Color.WHITE
    for label in [prefix_label, left_arrow, value_label, right_arrow]:
        label.add_theme_color_override("font_color", color)

func _gui_input(event: InputEvent) -> void:
    if not cycle or disabled or typing:
        return
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        var point: Vector2 = get_global_transform() * event.position
        if left_arrow.get_global_rect().grow(6).has_point(point):
            cycle_requested.emit(-1)
        elif right_arrow.get_global_rect().grow(6).has_point(point):
            cycle_requested.emit(1)
        accept_event()

func animate_row(appearing: bool, delay: float = 0.0) -> void:
    if is_instance_valid(_row_tween):
        _row_tween.kill()
    if is_instance_valid(_value_tween):
        _value_tween.kill()
    set_menu_typing(true)
    var labels := [prefix_label, left_arrow, value_label, right_arrow]
    var total := 0
    for label in labels:
        total += label.text.length()
        label.visible_characters = 0 if appearing else -1
    show()
    var tween := create_tween()
    _row_tween = tween
    if delay > 0.0:
        tween.tween_interval(delay)
    tween.tween_method(func(progress: float):
        var remaining := roundi(total * (progress if appearing else 1.0 - progress))
        for label in labels:
            label.visible_characters = clampi(remaining, 0, label.text.length())
            remaining -= label.text.length()
    , 0.0, 1.0, randf_range(0.11, 0.18))
    await tween.finished
    if not appearing:
        hide()
    for label in labels:
        label.visible_characters = -1
    set_menu_typing(false)

func change_value(value: String) -> void:
    if is_instance_valid(_value_tween):
        _value_tween.kill()
    set_menu_typing(true)
    var previous := value_label.text
    _value_tween = create_tween()
    _value_tween.tween_method(func(count: float): value_label.visible_characters = roundi(count), float(previous.length()), 0.0, 0.08)
    _value_tween.tween_callback(func():
        value_label.text = value
        value_label.visible_characters = 0
    )
    _value_tween.tween_method(func(count: float): value_label.visible_characters = roundi(count), 0.0, float(value.length()), 0.1)
    await _value_tween.finished
    value_label.visible_characters = -1
    set_menu_typing(false)

func set_value(value: String) -> void:
    value_label.text = value
    value_label.visible_characters = -1
