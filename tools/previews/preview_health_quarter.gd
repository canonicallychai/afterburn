extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(640, 480)
    var background := ColorRect.new()
    background.color = Color("111a27")
    root.add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var meter := Control.new()
    meter.set_script(load("res://scripts/ui/player_health_meter.gd"))
    root.add_child(meter)
    meter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    meter.offset_left = 24
    meter.offset_right = 224
    meter.offset_top = -224
    meter.offset_bottom = -24
    meter.set_health(95)
    meter._process(0.1)
    meter.set_process(false)
    for i in range(5): await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/health-quarter-preview.png")
    quit()
