extends SceneTree

var failures: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func run() -> void:
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    root.add_child(dummy)
    dummy.set_process(false)
    check(is_equal_approx(dummy.health, 150.0) and is_equal_approx(dummy.health_bar.fraction, 1.0), "Dummy starts with 150 HP and a full bar")
    check(dummy.status_label.text == "‹  THE HUSK  ›" and dummy.role_label.text == "—  TRAINING SHELL  —", "Enemy has a stylized title and role above its health bar")
    check(dummy.status_label.visible and dummy.status_label.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "Enemy title is visible and faces the camera")
    check(not dummy.hit_feedback.visible, "Overlay is hidden before the first hit")
    dummy.apply_damage(50.0, Vector3(0, 1, 0), Vector3.BACK)
    check(is_equal_approx(dummy.health, 100.0) and is_equal_approx(dummy.health_bar.fraction, 2.0 / 3.0), "50 damage removes one third of the health bar")
    check(root.get_node_or_null("DamageNumber") == null, "Hits do not create floating damage numbers")
    var overlay = dummy.hit_feedback
    overlay.set_process(false)
    check(overlay.overlays[0].mesh == dummy.body_mesh.mesh and overlay.overlays[0].global_transform.is_equal_approx(dummy.body_mesh.global_transform), "Health overlay matches the dummy mesh and transform")
    check(overlay.material.get_shader_parameter("fill_color").is_equal_approx(Color("c42b47")), "Health silhouette uses C42B47")
    check(is_equal_approx(overlay.health_fraction, 2.0 / 3.0), "Health silhouette drains to two thirds after 50 damage")
    check(overlay.visible, "Damage shows the remaining-health silhouette")
    overlay._process(0.25)
    check(is_equal_approx(overlay.material.get_shader_parameter("fill_color").a, 1.0), "Hit overlay holds full opacity initially")
    overlay._process(0.15)
    check(overlay.material.get_shader_parameter("fill_color").a < 1.0 and overlay.visible, "Hit overlay fades near the end")
    overlay._process(0.11)
    check(not overlay.visible, "Hit overlay disappears after half a second")
    dummy.apply_damage(50.0, Vector3.ZERO, Vector3.BACK)
    check(is_equal_approx(overlay.health_fraction, 1.0 / 3.0), "Second hit drains the silhouette to one third")
    check(overlay.visible and is_zero_approx(overlay.age) and is_equal_approx(overlay.material.get_shader_parameter("fill_color").a, 1.0), "Another hit restarts the flash at full opacity")
    dummy.apply_damage(50.0, Vector3.ZERO, Vector3.BACK)
    await process_frame
    check(is_zero_approx(dummy.health) and not dummy.health_bar.fill_mesh.visible and not dummy.body_mesh.visible, "Third hit empties the bar and destroys the dummy")
    check(not dummy.status_label.visible and not dummy.role_label.visible, "Death hides enemy nameplate")
    check(not is_instance_valid(dummy.hit_feedback) or not dummy.hit_feedback.is_visible_in_tree(), "Lethal hit clears the silhouette instead of displaying an overlay")
    dummy._process(2.0)
    await process_frame
    check(is_equal_approx(dummy.health, 150.0) and is_equal_approx(dummy.health_bar.fraction, 1.0) and dummy.body_mesh.visible, "Respawn restores full health and the full bar")
    check(dummy.status_label.visible and dummy.role_label.visible, "Respawn restores enemy nameplate")
    check(not dummy.hit_feedback.visible and is_equal_approx(dummy.hit_feedback.health_fraction, 1.0), "Respawn resets health fill and keeps the overlay hidden")
    var camera := Camera3D.new()
    root.add_child(camera)
    camera.current = true
    camera.rotation.y = PI / 3.0
    dummy.health_bar._process(0.0)
    check(dummy.health_bar.global_basis.is_equal_approx(camera.global_basis), "Health bar faces the viewing camera")
    var low_hp = load("res://scenes/combat/training_dummy.tscn").instantiate()
    low_hp.max_health = 50.0
    root.add_child(low_hp)
    low_hp.set_process(false)
    check(low_hp.health == 50.0, "Low-health dummy starts at 50 HP")
    low_hp.apply_damage(50.0, Vector3.ZERO, Vector3.BACK)
    check(low_hp.health == 0.0, "One 50-damage gun hit kills the 50 HP dummy")
    check(not low_hp.hit_feedback.visible and is_zero_approx(low_hp.hit_feedback.health_fraction), "One-hit kill empties and hides the health overlay")
    var arena = load("res://scenes/testing/combat_test.tscn").instantiate()
    check(arena.get_node("LowHealthDummy").max_health == 50.0, "Combat arena includes the extra 50 HP target")
    arena.free()
    print("Dummy feedback failures: ", failures)
    quit(0 if failures == 0 else 1)
