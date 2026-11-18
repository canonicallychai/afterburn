extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(1400,900)
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    for i in range(6): await process_frame
    scene.toggle_hitboxes()
    scene.toggle_pov()
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    p1.combat.health = 120.0
    p1.combat.health_meter.reset_health(120.0)
    p2.combat.health = 45.0
    p2.combat.health_meter.reset_health(45.0)
    p2.get_node("Camera3D/WeaponHolder").ammo_charge = 50.0
    p2.dash_charges = 1
    for i in range(12): await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/dual-pov-hud.png")
    quit()
