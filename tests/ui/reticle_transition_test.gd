extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        push_error(message)
        failures += 1

func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    change_scene_to_file("res://scenes/testing/combat_test.tscn")
    for i in range(4):
        await process_frame
    paused = true
    var reticle: Control = current_scene.get_node("Player/HUD/Reticle")
    var weapon: Node = current_scene.get_node("Player/Camera3D/WeaponHolder")
    weapon.add_ammo_charge(200.0)
    var initial_left: Vector2 = reticle.chevrons[0].position
    var initial_right: Vector2 = reticle.chevrons[1].position
    weapon.sequence_active = true
    weapon.sequence_elapsed = 0.0
    reticle._process(0.0375)
    check(reticle.chevrons[0].position.x > initial_left.x and reticle.chevrons[1].position.x < initial_right.x, "Brackets slide toward each other without flipping")
    reticle._process(0.0375)
    check(is_equal_approx(reticle.aim_progress, 0.5), "Aim transition reaches halfway after .075 seconds")
    reticle._process(0.075)
    check(reticle.chevrons[0].position.x > reticle.chevrons[1].position.x and reticle.chevrons[0].scale == Vector2.ONE, "Brackets exchange sides in .15 seconds, keeping their original shapes")
    check(absf(reticle.chevrons[0].position.x - reticle.chevrons[1].position.x) < absf(initial_left.x - initial_right.x), "Gun spacing is tighter than sword spacing")
    check(reticle.get_child_count() == 2, "Reticle contains only the two brackets without shadow nodes")
    if DisplayServer.get_name() != "headless":
        for i in range(4):
            await process_frame
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/captures/gun-reticle.png")
    weapon.sequence_elapsed = weapon.DRAW_SECONDS + weapon.HOLD_SECONDS + 0.01
    reticle._process(0.15)
    check(is_zero_approx(reticle.aim_progress) and reticle.chevrons[0].position == initial_left, "Firing recovery slides brackets back and hides the dot")
    weapon.sequence_active = false
    reticle._process(0.0)
    print("Reticle transition failures: ", failures)
    quit(0 if failures == 0 else 1)
