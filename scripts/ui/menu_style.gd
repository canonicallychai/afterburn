extends RefCounted

const MENU_FONT = preload("res://assets/fonts/bitpop.otf")
const MENU_BUTTON = preload("res://scripts/ui/typing_menu_button.gd")
const PIXEL_BUTTON_EDGE = preload("res://scripts/ui/pixel_button_edge.gd")
const TEXT_INSET := 16.0
static func make_button(caption: String, font_size: int, mirrored: bool = false, centered: bool = false) -> Button:
    var button := MENU_BUTTON.new()
    button.name = caption.capitalize().replace(" ", "") if not caption.is_empty() else "MenuButton"
    button.text = caption
    button.alignment = HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
    if centered:
        button.alignment = HORIZONTAL_ALIGNMENT_CENTER
    button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.add_theme_font_override("font", MENU_FONT)
    button.add_theme_font_size_override("font_size", font_size)
    for state in ["font_color", "font_focus_color"]:
        button.add_theme_color_override(state, Color.WHITE)
    button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))
    for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
        button.add_theme_color_override(state, Color.BLACK)

    # Equal insets in every state keep the text still as menu buttons fill the shared width.
    for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
        var style := StyleBoxFlat.new()
        style.bg_color = Color.TRANSPARENT if state in ["normal", "disabled"] else Color.WHITE
        style.content_margin_left = 72 if mirrored or centered else TEXT_INSET
        style.content_margin_right = 72 if centered or not mirrored else TEXT_INSET
        style.content_margin_top = 10
        style.content_margin_bottom = 10
        button.add_theme_stylebox_override(state, style)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = Color.WHITE
    focus.set_border_width_all(2)
    button.add_theme_stylebox_override("focus", focus)
    var edge := Control.new()
    edge.set_script(PIXEL_BUTTON_EDGE)
    edge.mirrored = mirrored
    edge.both_sides = centered
    edge.name = "PixelEdge"
    edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    edge.show_behind_parent = true
    button.add_child(edge)
    return button


static func _collect_menu_text(node: Node, controls: Array[Control]) -> void:
    if node.get_meta("skip_typing", false):
        return
    if node is Label or node is Button:
        controls.append(node)
    for child in node.get_children():
        _collect_menu_text(child, controls)

static func animate_text(owner: Node, roots: Array, appearing: bool) -> void:
    var controls: Array[Control] = []
    var entries: Array[Dictionary] = []
    var longest_duration := 0.0
    for root in roots:
        _collect_menu_text(root, controls)
    # Keep each text box fixed while characters change, including right-aligned buttons.
    for control in controls:
        var duration := randf_range(0.11, 0.18)
        var delay := entries.size() * 0.045 + randf_range(0.0, 0.035)
        longest_duration = maxf(longest_duration, delay + duration)
        entries.append({"control": control, "text": control.get("text"), "minimum": control.custom_minimum_size, "duration": duration, "delay": delay})
        control.custom_minimum_size = control.size.max(control.get_combined_minimum_size())
        if control is Button:
            control.call("set_menu_typing", true)
    if appearing:
        for entry in entries:
            entry.control.set("text", "")
        for root in roots:
            root.show()
    var typing := owner.create_tween()
    typing.tween_method(func(elapsed: float):
        for entry in entries:
            var full_text: String = entry.text
            var progress := clampf((elapsed - float(entry.delay)) / float(entry.duration), 0.0, 1.0)
            var count := roundi(full_text.length() * (progress if appearing else 1.0 - progress))
            entry.control.set("text", full_text.left(count))
    , 0.0, longest_duration, longest_duration)
    await typing.finished
    if not appearing:
        for root in roots:
            root.hide()
    for entry in entries:
        entry.control.set("text", entry.text)
        entry.control.custom_minimum_size = entry.minimum
        if entry.control is Button:
            entry.control.call("set_menu_typing", false)


