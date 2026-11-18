extends SceneTree
const FILL := preload("res://scripts/combat/damage_fill.gd")
var failures := 0
func _initialize() -> void:
    run.call_deferred()
func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error(message)
func frames(count: int) -> void:
    for i in range(count):
        await process_frame
func pixel_at(image: Image, camera: Camera3D, world: Vector3) -> Color:
    var point := camera.unproject_position(world)
    point *= Vector2(image.get_size()) / camera.get_viewport().get_visible_rect().size
    return image.get_pixel(roundi(point.x), roundi(point.y))
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(640, 480)
    var scene := Node3D.new()
    root.add_child(scene)
    current_scene = scene
    var camera := Camera3D.new()
    camera.position.z = 6
    scene.add_child(camera)
    camera.current = true
    var environment := WorldEnvironment.new()
    environment.environment = Environment.new()
    environment.environment.background_mode = Environment.BG_COLOR
    environment.environment.background_color = Color.BLACK
    environment.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    scene.add_child(environment)
    var model := Node3D.new()
    scene.add_child(model)
    for x in [-0.5, 0.5]:
        var mesh := MeshInstance3D.new()
        var box := BoxMesh.new()
        box.size = Vector3(2, 2, 0.4)
        mesh.mesh = box
        mesh.position = Vector3(x, 0, x * 0.2)
        var black := StandardMaterial3D.new()
        black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        black.albedo_color = Color.BLACK
        mesh.material_override = black
        model.add_child(mesh)
    var inset := SubViewport.new()
    inset.size = Vector2i(240, 160)
    inset.world_3d = scene.get_world_3d()
    inset.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    scene.add_child(inset)
    var inset_camera := Camera3D.new()
    inset.add_child(inset_camera)
    inset_camera.position.z = 6
    inset_camera.rotation.z = 0.35
    inset_camera.current = true
    var fill := FILL.new()
    scene.add_child(fill)
    fill.setup(model)
    fill.hit_color = Color.RED
    fill.flash(0.1)
    fill.set_process(false)
    check(fill.views.size() == 2, "Each POV receives exactly one composite for the whole enemy")
    var view: Dictionary = fill.views[camera.get_instance_id()]
    check(view["viewport"].world_3d != camera.get_world_3d(), "Mask is rendered in an isolated world")
    if DisplayServer.get_name() != "headless":
        await frames(6)
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        var left := pixel_at(image, camera, Vector3(-1.1, 0.4, 0))
        var overlap := pixel_at(image, camera, Vector3(0, 0.4, 0))
        var right := pixel_at(image, camera, Vector3(1.1, 0.4, 0))
        print("MASK PIXELS: ", left, " / ", overlap, " / ", right)
        check(absf(left.r - overlap.r) < 0.02 and absf(right.r - overlap.r) < 0.02, "Overlapping meshes have exactly the same opacity as single meshes")
        check(overlap.r > 0.2 and overlap.r < 0.9 and overlap.g < 0.02, "Background is translucent red, not an opaque skin")
        var inset_view: Dictionary = fill.views[inset_camera.get_instance_id()]
        check(inset_view["image"].size == Vector2(240, 160), "Inset composite matches its own viewport dimensions")
        check(inset_view["camera"].global_transform.is_equal_approx(inset_camera.global_transform), "Mask camera matches rotated inset without interpolation lag")
        var inset_image := inset.get_texture().get_image()
        var inset_pixel := pixel_at(inset_image, inset_camera, Vector3(0, 0.4, 0))
        check(absf(inset_pixel.r - overlap.r) < 0.02, "Inset also composites the silhouette at exactly fifty percent opacity")
        var filled := pixel_at(image, camera, Vector3(0, -0.94, 0))
        check(filled.r > 0.98, "Remaining-health foreground stays fully opaque")
        image.save_png("res://artifacts/captures/damage-fill-flat-preview.png")
        var mask: Image = view["viewport"].get_texture().get_image()
        var center: Color = mask.get_pixel(mask.get_width() / 2, mask.get_height() / 2)
        check(center.r > 0.99, "Union mask stays opaque white at mesh overlaps")
        fill._process(0.4)
        await frames(3)
        await RenderingServer.frame_post_draw
        var fading := pixel_at(root.get_texture().get_image(), camera, Vector3(0, 0.4, 0))
        check(absf(fading.r - 0.25) < 0.02, "Fade uniformly reduces background from fifty to twenty-five percent")
    fill.clear()
    check(not view["layer"].visible and view["viewport"].render_target_update_mode == SubViewport.UPDATE_DISABLED, "Expired effect disables both compositing and mask rendering")
    scene.queue_free()
    await frames(2)
    quit(1 if failures else 0)
