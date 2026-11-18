extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(1100,700)
    var world := Node3D.new()
    root.add_child(world)
    var environment := WorldEnvironment.new()
    environment.environment = Environment.new()
    environment.environment.background_mode = Environment.BG_COLOR
    environment.environment.background_color = Color("233140")
    environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.environment.ambient_light_color = Color.WHITE
    environment.environment.ambient_light_energy = 0.8
    world.add_child(environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-40,-30,0)
    world.add_child(sun)
    var camera := Camera3D.new()
    world.add_child(camera)
    camera.position = Vector3(3,2.4,-5)
    camera.look_at(Vector3(0,1.2,0))
    camera.fov = 42
    for i in range(2):
        var avatar = load("res://scripts/player/animation/world_character.gd").new()
        world.add_child(avatar)
        avatar.position.x = -0.9 if i == 0 else 0.9
        avatar.set_body_layer(1)
        for frame in range(35):
            avatar.update_locomotion(Vector3.ZERO,true,false,1.0/60.0)
            avatar.update_gun_sequence(true,0.75 if i == 0 else 1.045,1.5166667,1.0/60.0)
            avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
    for i in range(6): await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/world-gun.png")
    quit()
