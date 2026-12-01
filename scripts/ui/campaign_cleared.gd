extends CanvasLayer

const STYLE = preload("res://scripts/ui/menu_style.gd")

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 2100
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.25)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)
    var panel := ColorRect.new()
    panel.color = Color(0, 0, 0, 0.7)
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.anchor_bottom = 1.0
    panel.offset_left = -140
    panel.offset_right = 140
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.add_child(panel)
    panel.pivot_offset = Vector2(140, 0)
    panel.resized.connect(func(): panel.pivot_offset = Vector2(panel.size.x * 0.5, 0))
    var title := Label.new()
    title.name = "Title"
    title.text = "CAMPAIGN\nCLEARED"
    title.anchor_right = 1.0
    title.offset_top = 64
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_override("font", preload("res://assets/fonts/OverusedGrotesk-Medium.otf"))
    title.add_theme_font_size_override("font_size", 112)
    title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.add_child(title)
    var positioner := CenterContainer.new()
    positioner.anchor_right = 1.0
    positioner.anchor_top = 0.62
    positioner.anchor_bottom = 0.62
    positioner.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.add_child(positioner)
    var main_menu := STYLE.make_button("MAIN MENU", 36, false, true)
    main_menu.name = "MainMenuButton"
    main_menu.custom_minimum_size.x = 400
    main_menu.pressed.connect(func():
        get_tree().paused = false
        get_node("/root/LevelTransition").change_level("res://scenes/ui/title_screen.tscn")
    )
    positioner.add_child(main_menu)
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    panel.scale.x = 0.0
    var incoming := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    incoming.tween_property(panel, "scale:x", 1.0, 0.38)
    STYLE.animate_text(self, [title, main_menu], true)
