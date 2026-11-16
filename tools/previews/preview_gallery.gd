extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(1400,900)
    var gallery = load("res://scenes/testing/animation_gallery.tscn").instantiate()
    root.add_child(gallery)
    current_scene = gallery
    for i in range(30): await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/animation-gallery.png")
    quit()
