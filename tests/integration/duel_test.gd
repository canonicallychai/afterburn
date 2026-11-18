extends SceneTree
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, description: String) -> void:
    if condition:
        print("PASS: ", description)
    else:
        failures += 1
        push_error(description)

func frames(count: int) -> void:
    for i in range(count):
        await physics_frame
        await process_frame

func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    await frames(4)
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    var p1_id: int = p1.get_instance_id()
    var p2_id: int = p2.get_instance_id()
    check(p1.controlled and not p2.controlled, "Only Player 1 initially owns input")
    check(p1.camera.current and not p2.camera.current, "Main camera belongs to controlled player")
    check(p1.avatar.team_monochrome and p2.avatar.team_monochrome, "Both POVs see their opponent in monochrome")
    for actor in [p1, p2]:
        var materials_grayscale := true
        for mesh in actor.hit_feedback.source_meshes:
            for surface in range(mesh.mesh.get_surface_count()):
                var material: BaseMaterial3D = mesh.get_active_material(surface)
                materials_grayscale = materials_grayscale and is_equal_approx(material.albedo_color.r, material.albedo_color.g) and is_equal_approx(material.albedo_color.g, material.albedo_color.b)
                if material.albedo_texture != null:
                    var texture := material.albedo_texture.get_image()
                    var sample := texture.get_pixel(texture.get_width() / 2, texture.get_height() / 2)
                    materials_grayscale = materials_grayscale and is_equal_approx(sample.r, sample.g) and is_equal_approx(sample.g, sample.b)
        check(materials_grayscale, "Opponent materials and texture samples are monochrome for player %d" % actor.side)
    check(p1.avatar.model.find_children("*", "Skeleton3D", true, false).size() > 0, "Uploaded skeleton is preserved")
    check(is_equal_approx(p1.standing_camera_height, 1.9625) and is_equal_approx(p2.standing_camera_height, 1.9625), "Both cameras sit slightly below model eye level")
    check(is_equal_approx(p1.avatar.fitted_eye_height, p1.standing_camera_height + p1.camera_eye_level_drop), "Lower camera preserves full character size")
    check((p1.camera.cull_mask & scene.AVATAR.LOCAL_BODY_LAYER) == 0 and (p2.camera.cull_mask & scene.AVATAR.REMOTE_BODY_LAYER) == 0, "Each camera excludes its owner's body")
    check(p1.avatar.visible and p2.avatar.visible, "Both bodies remain in world for the other camera")
    for actor in [p1, p2]:
        var shape: CapsuleShape3D = actor.collision.shape
        check(shape.radius > 0.25 and shape.radius < 0.30 and shape.height > 2.0 and shape.height < 2.3, "Larger character retains a tight capsule fit")
        check(is_equal_approx(actor.collision.position.y - shape.height * 0.5, 0.0), "Capsule rests at model feet")
        check(is_equal_approx(shape.height, actor.standing_height) and is_equal_approx(actor.standing_shape.radius, shape.radius), "Standing and clearance shapes use fitted capsule")
        actor.hitbox_overlay.sync_shape()
        check(actor.hitbox_overlay.visible and actor.hitbox_overlay.shell.mesh.height == shape.height and actor.hitbox_overlay.shell.mesh.radius == shape.radius, "Debug overlay uses actual collision dimensions")
        check(actor.hitbox_overlay.get_parent() == actor.collision, "Debug overlay inherits exact collision transform")
    check(p1.collision.shape != p2.collision.shape, "Players have independent capsule resources")
    scene.toggle_hitboxes()
    check(not p1.hitbox_overlay.visible and not p2.hitbox_overlay.visible and not scene.hitbox_info.visible, "H hides hitboxes and dimension readout")
    scene.toggle_hitboxes()
    check(p1.hitbox_overlay.visible and p2.hitbox_overlay.visible, "H restores hitbox overlays")
    p2.is_sliding = true
    p2._update_slide_posture()
    p2.hitbox_overlay.sync_shape()
    check(is_equal_approx(p2.hitbox_overlay.displayed_height, p2.slide_height) and is_equal_approx(p2.hitbox_overlay.global_position.y, p2.collision.global_position.y), "Overlay follows live sliding capsule height and center")
    p2.is_sliding = false
    p2._update_slide_posture()
    p2.hitbox_overlay.sync_shape()
    var p1_renderer = p1.get_node("Camera3D/ViewmodelRenderer")
    var p2_renderer = p2.get_node("Camera3D/ViewmodelRenderer")
    check(p1_renderer.presentation_enabled and not p2_renderer.presentation_enabled, "Only active viewmodel renderer draws overlays")
    check((p1_renderer.view_camera.cull_mask & p2_renderer.viewmodel_layer) == 0, "First-person weapon layers are isolated by player")
    for actor in [p1, p2]:
        var gun = actor.get_node("Camera3D/WeaponHolder")
        var blade = actor.get_node("Camera3D/BladeHolder")
        check(gun.is_processing_unhandled_input() == actor.controlled and blade.is_processing_unhandled_input() == actor.controlled, "Weapon input ownership matches player %d" % actor.side)
        for canvas in actor.find_children("*", "CanvasLayer", true, false):
            if not actor.controlled:
                check(not canvas.visible, "Inactive HUD/overlay stays hidden: " + str(canvas.name))
    check(not scene.pov_panel.visible and scene.pov_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "POV starts hidden without rendering")
    scene.toggle_pov()
    check(scene.pov_panel.visible and scene.pov_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "POV toggle enables rendering")
    scene._sync_pov()
    check(scene.pov_camera.global_transform.is_equal_approx(p2.camera.global_transform), "Inset follows inactive player's actual camera")
    check((scene.pov_camera.cull_mask & scene.AVATAR.LOCAL_BODY_LAYER) != 0 and (scene.pov_camera.cull_mask & scene.AVATAR.REMOTE_BODY_LAYER) == 0, "Inset sees other body and excludes owner's body")
    var lock_entry: Dictionary = p1.get_node("Camera3D/WeaponHolder").get_aim_targets()[0]
    check(is_equal_approx(lock_entry["radius"], p2.get_aim_screen_radius(p1.camera)), "Aim-assist circle fits opponent without extra margin")
    var capsule_circle: Dictionary = p2.get_capsule_screen_circle(p1.camera)
    check(is_equal_approx(lock_entry["target_radius"], capsule_circle["radius"] * 2.5), "Fixed lock reticle is 2.5 times capsule width")
    check(lock_entry["target_screen"].is_equal_approx(p1.camera.unproject_position(p2.get_aim_point())), "All circles use model midpoint")
    var original_capsule_height: float = p2.collision.shape.height
    p2.collision.shape.height = p2.slide_height
    var low_circle: Dictionary = p2.get_capsule_screen_circle(p1.camera)
    check(is_equal_approx(low_circle["radius"], capsule_circle["radius"]), "Lock circle width is independent of capsule height")
    p2.collision.shape.height = original_capsule_height
    var query := PhysicsRayQueryParameters3D.create(Vector3(0, 1, 0), Vector3(0, 1, -8))
    var hit: Dictionary = p2.get_world_3d().direct_space_state.intersect_ray(query)
    check(hit.get("collider") == p2, "Persistent second player receives weapon raycasts")
    var outside_x: float = p2.collision.shape.radius + 0.03
    var outside_query := PhysicsRayQueryParameters3D.create(p2.global_position + Vector3(outside_x, 0.9, 2), p2.global_position + Vector3(outside_x, 0.9, -2))
    var outside_hit: Dictionary = p2.get_world_3d().direct_space_state.intersect_ray(outside_query)
    check(outside_hit.get("collider") != p2, "Ray outside tight capsule does not count as player hit")
    var avatar = p1.avatar
    var rig: Skeleton3D = avatar.skeleton
    var chest_bone := rig.find_bone("DEF-spine.003")
    var leg_bone := rig.find_bone("DEF-thigh.L")
    var leg_pose := rig.get_bone_pose(leg_bone)
    var neutral_chest := rig.get_bone_global_pose(chest_bone)
    avatar.update_aim(0.6, p1.global_basis.x, 1.0)
    var aimed_chest := rig.get_bone_global_pose(chest_bone)
    check(not aimed_chest.basis.is_equal_approx(neutral_chest.basis), "Vertical aim bends spine")
    var chest_delta: Transform3D = aimed_chest * avatar.chest_base.affine_inverse()
    check(rig.get_bone_global_pose(avatar.shoulder_root).is_equal_approx(chest_delta * avatar.shoulder_base), "Shoulder branch stays connected to chest")
    check(rig.get_bone_pose(leg_bone).is_equal_approx(leg_pose), "Aiming leaves legs unchanged")
    avatar.update_aim(0.6, p1.global_basis.x, 1.0)
    check(rig.get_bone_global_pose(chest_bone).is_equal_approx(aimed_chest), "Aim does not accumulate rotation")
    avatar.update_aim(10.0, p1.global_basis.x, 1.0)
    check(avatar.aim_pitch <= deg_to_rad(avatar.max_aim_pitch_degrees), "Extreme pitch stays clamped")
    avatar.update_aim(0.0, p1.global_basis.x, 1.0)
    check(rig.get_bone_global_pose(chest_bone).is_equal_approx(neutral_chest), "Looking level restores spine")
    p1.position = Vector3(2, 0, 3)
    p2.position = Vector3(-3, 0, -2)
    p1.rotation.y = 0.4
    p2.rotation.y = -0.2
    p1.camera_pitch = 0.5
    p2.camera_pitch = -0.3
    p1.velocity = Vector3(1, 2, 3)
    p2.velocity = Vector3(-1, 0, 2)
    p1.dash_charges = 1
    p2.dash_charges = 2
    p1.combat.health = 85
    p2.combat.health = 125
    var gun1 = p1.get_node("Camera3D/WeaponHolder")
    var gun2 = p2.get_node("Camera3D/WeaponHolder")
    gun1.ammo_charge = 50
    gun2.ammo_charge = 175
    gun1.shot_cooldown_remaining = 0.7
    gun2.shot_cooldown_remaining = 1.2
    p1.is_sliding = true
    p1._update_camera_follow(0)
    p2._update_camera_follow(0)
    var transform1: Transform3D = p1.global_transform
    var transform2: Transform3D = p2.global_transform
    var camera1: Transform3D = p1.camera.global_transform
    var camera2: Transform3D = p2.camera.global_transform
    scene.switch_sides()
    check(scene.player == p2 and scene.opponent == p1 and p1.get_instance_id() == p1_id and p2.get_instance_id() == p2_id, "Switch transfers ownership between same persistent instances")
    check(p1.global_transform.is_equal_approx(transform1) and p2.global_transform.is_equal_approx(transform2), "Swap does not move or rotate either player")
    check(p1.camera.global_transform.is_equal_approx(camera1) and p2.camera.global_transform.is_equal_approx(camera2), "Swap does not change either camera's pose")
    check(p1.velocity == Vector3(1, 2, 3) and p2.velocity == Vector3(-1, 0, 2) and p1.is_sliding, "Swap preserves velocity and posture")
    check(p1.health == 85 and p2.health == 125 and gun1.ammo_charge == 50 and gun2.ammo_charge == 175, "Each player keeps their health and ammo")
    check(p1.dash_charges == 1 and p2.dash_charges == 2 and is_equal_approx(gun1.shot_cooldown_remaining, 0.7) and is_equal_approx(gun2.shot_cooldown_remaining, 1.2), "Swap preserves charges and weapon cooldowns")
    check(p2.controlled and not p1.controlled and p2.camera.current and not p1.camera.current, "Input and main camera transfer to Player 2")
    check(p2_renderer.presentation_enabled and p1_renderer.presentation_enabled and p2.get_node("HUD").custom_viewport == root and p1.get_node("HUD").custom_viewport == scene.pov_view, "Both HUDs and viewmodels render into their respective POVs")
    check(p1.avatar.team_monochrome and p2.avatar.team_monochrome, "Opponent stays monochrome in main and inset POV after swapping")
    check(scene.pov_camera.global_transform.is_equal_approx(camera1), "Inset switches to now inactive player's existing POV")
    check((scene.pov_camera.cull_mask & scene.AVATAR.REMOTE_BODY_LAYER) != 0 and (scene.pov_camera.cull_mask & scene.AVATAR.LOCAL_BODY_LAYER) == 0, "Inset body visibility follows its camera owner")
    var input_event := InputEventMouseMotion.new()
    input_event.relative = Vector2(100, 100)
    p1._unhandled_input(input_event)
    check(p1.global_transform.is_equal_approx(transform1) and is_equal_approx(p1.camera_pitch, 0.5), "Inactive player ignores mouse input")
    var parry_event := InputEventAction.new()
    parry_event.action = "blade_parry"
    parry_event.pressed = true
    Input.parse_input_event(parry_event)
    check(not p1.get_node("Camera3D/BladeHolder").parry_active, "Inactive player ignores combat input")
    scene.switch_sides()
    check(scene.player == p1 and p1.global_transform.is_equal_approx(transform1) and p2.global_transform.is_equal_approx(transform2), "Switching back preserves original actors in place")
    scene.reset_round()
    p1.combat.health = 150
    p2.combat.health = 150
    p1.get_node("Camera3D/BladeHolder").parry_active = false
    p2.get_node("Camera3D/BladeHolder").parry_active = false
    p2.apply_damage(50, p2.get_aim_point(), Vector3.BACK)
    check(is_equal_approx(p2.hit_feedback.health_fraction, 2.0 / 3.0) and is_zero_approx(p2.hit_feedback.age), "Damage triggers remaining-health fill")
    var overlays_bound: bool = p2.hit_feedback.overlays.size() == p2.hit_feedback.source_meshes.size()
    for index in range(p2.hit_feedback.overlays.size()):
        var overlay: MeshInstance3D = p2.hit_feedback.overlays[index]
        var source: MeshInstance3D = p2.hit_feedback.source_meshes[index]
        var mask_rig := overlay.get_node_or_null(overlay.skeleton) as Skeleton3D
        var source_rig := source.get_node_or_null(source.skeleton) as Skeleton3D
        overlays_bound = overlays_bound and overlay.visible == source.is_visible_in_tree() and overlay.skin == source.skin and overlay.layers == source.layers
        if source.skin != null:
            overlays_bound = overlays_bound and mask_rig != null and mask_rig != source_rig and mask_rig.get_bone_count() == source_rig.get_bone_count() and mask_rig.global_transform.is_equal_approx(source_rig.get_global_transform_interpolated())
    check(overlays_bound, "Isolated mask geometry mirrors source skin, pose, and POV layers")
    p2.hit_feedback._process(0.51)
    check(not p2.hit_feedback.overlays[0].visible, "Health fill fades after half a second")
    check(p2.health == 100 and p1.health == 150, "Damage affects only the hit player's health")
    p2.apply_damage(100, p2.get_aim_point(), Vector3.BACK)
    check(p2.hit_feedback.health_fraction == 0 and not p2.hit_feedback.overlays[0].visible, "Lethal hit clears health fill")
    p1_renderer.flash_kill(p2)
    var silhouettes: Array[Node] = []
    for child in root.get_children():
        if child.get_script() == load("res://scripts/weapons/kill_silhouette.gd"):
            silhouettes.append(child)
    check(silhouettes.size() == p2.hit_feedback.source_meshes.size() and p1_renderer.shot_blackout.visible, "Kill flash includes all character meshes")
    check(silhouettes[0].skin == p2.hit_feedback.source_meshes[0].skin and silhouettes[0].get_node_or_null(silhouettes[0].skeleton) == p2.hit_feedback.source_meshes[0].get_node_or_null(p2.hit_feedback.source_meshes[0].skeleton), "Kill silhouette retains skeleton binding")
    check(p2.avatar.visible and p2.ragdoll.active and scene.kills[0] == 1, "Elimination starts visible ragdoll and scores for other player")
    p2.apply_damage(100, p2.get_aim_point(), Vector3.BACK)
    check(scene.kills[0] == 1, "Dead player cannot score twice")
    p2.combat.heal(75)
    check(p2.health == 0, "Delayed kill healing cannot revive an eliminated player")
    scene.switch_sides()
    check(p2.health == 0 and p2.avatar.visible and p2.ragdoll.active and p2.respawn_remaining > 0, "Taking control of eliminated player does not revive or reset them")
    await frames(2)
    check(not p2.hitbox_overlay.visible, "Disabled dead player has no active capsule overlay")
    await frames(315)
    check(p2.hit_feedback.health_fraction == 1 and not p2.hit_feedback.overlays[0].visible, "Respawn resets health feedback")
    check(p2.health == 150 and p2.avatar.visible and not p2.collision.disabled, "Same persistent player respawns with health and collision")
    check(p2.get_node("Camera3D/WeaponHolder").is_processing_unhandled_input(), "Controlled player's input returns after respawn")
    # Exercise the existing weapon queries against the other persistent actor.
    scene.reset_round()
    if scene.player != p1:
        scene.switch_sides()
    p1.get_node("Camera3D/BladeHolder").parry_active = false
    p2.get_node("Camera3D/BladeHolder").parry_active = false
    p1.position = Vector3(0, 0.05, 2)
    p2.position = Vector3(0, 0.05, -2)
    await frames(3)
    p1.get_node("Camera3D/BladeHolder")._resolve_strike(p1.camera.global_transform)
    check(p2.health == 125 and p1.health == 150, "Sword query damages other persistent actor without self damage")
    gun1._queue_hitscan()
    gun1._physics_process(0)
    check(p2.health == 75, "Revolver query damages other persistent actor")
    scene.switch_sides()
    p2.get_node("Camera3D/BladeHolder")._resolve_strike(p2.camera.global_transform)
    check(p1.health == 125, "Second player's sword uses their own camera and combat state")
    gun2._queue_hitscan()
    gun2._physics_process(0)
    check(p1.health == 75, "Second player's revolver uses their own camera")
    scene.toggle_pov()
    check(not scene.pov_panel.visible and scene.pov_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Hiding POV stops rendering")
    if DisplayServer.get_name() != "headless":
        scene.reset_round()
        scene.toggle_pov()
        p1.position = Vector3(0, 0.05, 2)
        p2.position = Vector3(0, 0.05, -2)
        await frames(75)
        scene.toggle_hitboxes()
        p1.camera_roll = 0.35
        p2.camera_roll = -0.35
        p1.apply_damage(75, p1.get_aim_point(), Vector3.BACK)
        p2.apply_damage(75, p2.get_aim_point(), Vector3.BACK)
        await frames(2)
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/captures/duel-preview.png")
    scene.queue_free()
    await frames(2)
    quit(1 if failures else 0)








