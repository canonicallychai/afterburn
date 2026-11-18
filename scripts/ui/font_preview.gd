extends Control

const FONT_FILES := [
    "bitpop.otf", "Jupiteroid-Bold.ttf", "OverusedGrotesk-Medium.otf",
    "N4NOOSE-Macaroni.ttf", "n4noose.ttf", "N4NOOSE-Block.ttf", "Dotsies.ttf",
]
const DEFAULT_TEXT := "AFTERBURN / Ready to deploy\nThe quick brown fox jumps over the lazy dog.\nABCDEFGHIJKLMNOPQRSTUVWXYZ\nabcdefghijklmnopqrstuvwxyz\n0123456789 !? @#$% &* () [] +-= / :;"

var samples: Array[Label] = []
var sample_input: TextEdit
var size_label: Label

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var background := ColorRect.new()
    background.color = Color("080d16")
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 24)
    add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    var header := HBoxContainer.new()
    column.add_child(header)
    var title := Label.new()
    title.text = "FONT PREVIEW / 7 FONTS"
    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", Color("59e5ed"))
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var back := Button.new()
    back.text = "Back to menu (Esc)"
    back.pressed.connect(_back)
    header.add_child(back)

    sample_input = TextEdit.new()
    sample_input.custom_minimum_size.y = 90
    sample_input.text = DEFAULT_TEXT
    sample_input.placeholder_text = "Type your own sample text…"
    sample_input.text_changed.connect(_update_text)
    column.add_child(sample_input)

    var controls := HBoxContainer.new()
    controls.add_theme_constant_override("separation", 16)
    column.add_child(controls)
    size_label = Label.new()
    size_label.text = "Size: 28 px"
    controls.add_child(size_label)
    var slider := HSlider.new()
    slider.min_value = 12
    slider.max_value = 72
    slider.step = 1
    slider.value = 28
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(_update_size)
    controls.add_child(slider)
    var reset := Button.new()
    reset.text = "Reset text"
    reset.pressed.connect(func():
        sample_input.text = DEFAULT_TEXT
        _update_text()
    )
    controls.add_child(reset)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    column.add_child(scroll)
    var cards := VBoxContainer.new()
    cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    cards.add_theme_constant_override("separation", 16)
    scroll.add_child(cards)
    for filename in FONT_FILES:
        var panel := PanelContainer.new()
        var style := StyleBoxFlat.new()
        style.bg_color = Color("131d2b")
        style.set_corner_radius_all(8)
        style.content_margin_left = 20
        style.content_margin_right = 20
        style.content_margin_top = 16
        style.content_margin_bottom = 16
        panel.add_theme_stylebox_override("panel", style)
        cards.add_child(panel)
        var content := VBoxContainer.new()
        content.add_theme_constant_override("separation", 12)
        panel.add_child(content)
        var name_label := Label.new()
        name_label.text = filename
        name_label.add_theme_color_override("font_color", Color("59e5ed"))
        content.add_child(name_label)
        var sample := Label.new()
        sample.add_theme_font_override("font", load("res://assets/fonts/cicadamata/" + filename))
        sample.add_theme_font_size_override("font_size", 28)
        sample.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        sample.text = DEFAULT_TEXT
        content.add_child(sample)
        samples.append(sample)

func _update_text() -> void:
    for sample in samples:
        sample.text = sample_input.text

func _update_size(value: float) -> void:
    size_label.text = "Size: %d px" % int(value)
    for sample in samples:
        sample.add_theme_font_size_override("font_size", int(value))

func _input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _back()

func _back() -> void:
    get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn")
