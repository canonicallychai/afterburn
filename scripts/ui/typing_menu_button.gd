extends Button

var typing := false
var _restore_disabled := false
var _restore_mouse := Control.MOUSE_FILTER_STOP
var _restore_focus := Control.FOCUS_ALL
var _restore_disabled_color := Color.WHITE

func set_menu_typing(value: bool) -> void:
    if typing == value:
        return
    typing = value
    if value:
        _restore_disabled = disabled
        _restore_mouse = mouse_filter
        _restore_focus = focus_mode
        _restore_disabled_color = get_theme_color("font_disabled_color")
        var text_color := _restore_disabled_color if disabled else get_theme_color("font_color")
        add_theme_color_override("font_disabled_color", text_color)
        disabled = true
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        focus_mode = Control.FOCUS_NONE
        release_focus()
    else:
        disabled = _restore_disabled
        mouse_filter = _restore_mouse
        focus_mode = _restore_focus
        add_theme_color_override("font_disabled_color", _restore_disabled_color)

func set_menu_disabled(value: bool) -> void:
    if typing:
        _restore_disabled = value
    else:
        disabled = value

func set_menu_interaction(mouse: int, focus: int) -> void:
    if typing:
        _restore_mouse = mouse
        _restore_focus = focus
    else:
        mouse_filter = mouse
        focus_mode = focus

func set_menu_disabled_color(color: Color) -> void:
    if typing:
        _restore_disabled_color = color
    else:
        add_theme_color_override("font_disabled_color", color)

