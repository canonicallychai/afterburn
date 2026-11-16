extends SceneTree

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    root.size = Vector2i(1280, 720)
    var background := ColorRect.new()
    background.color = Color("19273d")
    root.add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var red := ColorRect.new()
    red.color = Color(1, 0, 0, 0.5)
    background.add_child(red)
    red.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var skull := preload("res://scripts/ui/death_skull.gd").new()
    background.add_child(skull)
    skull.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    skull.set_remaining_fraction(0.6, 1.99)
    assert(skull.ring_opacity == 1.0 and skull.fill_fraction == 0.0)
    skull.set_remaining_fraction(0.6, 2.0)
    assert(skull.ring_opacity == 1.0 and skull.fill_fraction == 0.0)
    skull.set_remaining_fraction(0.5, 2.5)
    assert(skull.fill_fraction < 0.445 and skull.fill_fraction > 0.3)
    skull.set_remaining_fraction(0.4, 3.0)
    assert(is_equal_approx(skull.fill_fraction, 0.6))
    assert(skull.PIXEL_ROWS.size() == skull.GRID_HEIGHT)
    for row in skull.PIXEL_ROWS:
        assert(row.length() == skull.GRID_WIDTH)
    await process_frame
    await RenderingServer.frame_post_draw
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.get_texture().get_image().save_png("res://artifacts/captures/death-skull.png")
    quit()
