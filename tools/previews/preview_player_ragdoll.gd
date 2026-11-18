extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(1400,900)
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    for actor in scene.players: actor.death_state_seconds = 20.0
    for i in range(5): await process_frame
    scene.toggle_pov()
    scene.toggle_hitboxes()
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    p1.position = Vector3(0,0.05,2)
    p2.position = Vector3(0,0.05,-1)
    p1.camera_pitch = -0.40
    for i in range(4): await process_frame
    p2.receive_attack(p1.camera.global_position,150,p1)
    for i in range(85):
        await physics_frame
        await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/player-ragdoll.png")
    quit()

