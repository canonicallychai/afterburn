extends SceneTree
## Run with a graphics device to additionally verify UI pixels are unchanged.

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, description: String) -> void:
    if condition:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func settle() -> void:
    for i in range(4):
        await process_frame

func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    change_scene_to_file("res://scenes/testing/combat_test.tscn")
    await settle()
    paused = true
    var camera: Camera3D = current_scene.get_node("Player/Camera3D")
    var look: CanvasLayer = camera.get_node("GameplayLook")
    var renderer: Node = camera.get_node("ViewmodelRenderer")
    var world_ui: Node = camera.get_node("WorldUIRenderer")
    check(world_ui.overlay.layer > look.layer and (camera.cull_mask & world_ui.UI_LAYER) == 0, "Floating labels render separately after the filtered world")
    check(not world_ui.elements.is_empty(), "Floating enemy labels and health bars are routed to the clean UI viewport")
    check(current_scene.get_node("Player/HUD").layer > look.layer, "HUD draws after all baseline screen effects")
    check(camera.get_node("WeaponHolder/TargetOverlay").layer > look.layer, "Target markers draw after screen effects")
    check(renderer.overlay.layer < look.layer, "Weapon image is included in the filtered gameplay image")
    check(not renderer.view_camera.environment.fog_enabled and not renderer.view_camera.environment.volumetric_fog_enabled, "World fog does not wash out the weapon viewport")
    check(not camera.attributes.dof_blur_far_enabled and not camera.attributes.dof_blur_near_enabled, "World camera has depth of field disabled")
    check(current_scene.get_node("WorldEnvironment").environment.glow_enabled, "World environment supplies glow")
    if DisplayServer.get_name() != "headless":
        var sun: DirectionalLight3D = current_scene.get_node("Sun")
        var original_energy := sun.light_energy
        sun.light_energy = 0.0
        await settle()
        await RenderingServer.frame_post_draw
        var unlit_weapon: Image = renderer.view.get_texture().get_image()
        sun.light_energy = original_energy
        await settle()
        await RenderingServer.frame_post_draw
        var lit_weapon: Image = renderer.view.get_texture().get_image()
        var lit_pixels := 0
        for y in range(0, lit_weapon.get_height(), 4):
            for x in range(0, lit_weapon.get_width(), 4):
                var lit := lit_weapon.get_pixel(x, y)
                var unlit := unlit_weapon.get_pixel(x, y)
                if lit.a > 0.9 and lit.get_luminance() > unlit.get_luminance() + 0.01:
                    lit_pixels += 1
        check(lit_pixels > 20, "Scene sun visibly illuminates the weapon viewport")
        var ui := CanvasLayer.new()
        ui.layer = 100
        root.add_child(ui)
        var marker := ColorRect.new()
        marker.color = Color(0.2, 0.6, 0.9, 1.0)
        marker.position = Vector2(24, 24)
        marker.size = Vector2(80, 40)
        ui.add_child(marker)
        look.visible = false
        await settle()
        await RenderingServer.frame_post_draw
        var before := root.get_texture().get_image()
        look.visible = true
        await settle()
        await RenderingServer.frame_post_draw
        var after := root.get_texture().get_image()
        var ui_unchanged := true
        var world_changes := 0
        var marker_center := Vector2i(root.get_final_transform() * marker.get_global_transform_with_canvas() * (marker.size * 0.5))
        for y in range(marker_center.y - 8, marker_center.y + 8):
            for x in range(marker_center.x - 8, marker_center.x + 8):
                if before.get_pixel(x, y) != after.get_pixel(x, y):
                    ui_unchanged = false
        for y in range(after.get_height() / 3, after.get_height() * 2 / 3, 8):
            for x in range(after.get_width() / 3, after.get_width() * 2 / 3, 8):
                if before.get_pixel(x, y) != after.get_pixel(x, y):
                    world_changes += 1
        check(ui_unchanged, "Rendered UI pixels are identical with filters enabled and disabled")
        check(world_changes > 20, "Filters visibly affect the gameplay image")
        ui.queue_free()
        await settle()
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/captures/gameplay-look-combat.png")
    else:
        print("SKIP: GPU pixel comparison requires a rendered run")
    var old_look: WeakRef = weakref(look)
    paused = false
    change_scene_to_file("res://scenes/ui/training_select.tscn")
    await settle()
    check(old_look.get_ref() == null, "Returning to the menu frees gameplay filters")
    change_scene_to_file("res://scenes/testing/movement_test.tscn")
    await settle()
    check(current_scene.has_node("Player/Camera3D/GameplayLook"), "Movement training uses the same gameplay look")
    if DisplayServer.get_name() != "headless":
        paused = true
        await settle()
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/captures/gameplay-look-movement.png")
    print("Gameplay look failures: ", failures)
    quit(0 if failures == 0 else 1)
