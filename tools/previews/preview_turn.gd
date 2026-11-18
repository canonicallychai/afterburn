extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(1000, 650)
    var world := Node3D.new()
    root.add_child(world)
    var camera := Camera3D.new()
    world.add_child(camera)
    camera.position = Vector3(3, 2.5, -6)
    camera.look_at(Vector3(0, 1, 0))
    camera.cull_mask = 0xFFFFF
    camera.fov = 38.0
    var light := DirectionalLight3D.new()
    world.add_child(light)
    light.rotation_degrees = Vector3(-40, -30, 0)
    light.light_energy = 1.5
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.background_mode = Environment.BG_COLOR
    env.environment.background_color = Color(0.15, 0.18, 0.22)
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color.WHITE
    env.environment.ambient_light_energy = 0.6
    world.add_child(env)
    for i in range(2):
        var avatar = load("res://scripts/player/animation/world_character.gd").new()
        world.add_child(avatar)
        avatar.position.x = -1.0 if i == 0 else 1.0
        var actor := Node3D.new()
        world.add_child(actor)
        actor.position = avatar.position
        avatar.reparent(actor)
        avatar.reset_turn_in_place(0.0)
        avatar.update_turn_in_place(0.0, 0.0, true, false, true, 1.0 / 60.0)
        for frame in range(7):
            actor.rotation.y = deg_to_rad(65.0 if i == 0 else -65.0)
            avatar.update_turn_in_place(actor.rotation.y, 0.0, true, false, true, 1.0 / 60.0)
            avatar.update_locomotion(Vector3.ZERO, true, false, 1.0 / 60.0)
            avatar.update_aim(0.0, actor.global_basis.x, 1.0 / 60.0)
    for i in range(6): await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/turn-preview.png")
    quit()




