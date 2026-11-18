extends SceneTree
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
        await physics_frame
        await process_frame
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    scene.rounds_to_win = 2
    for actor in scene.players: actor.death_state_seconds = 0.1
    await frames(4)
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    var gun1 = p1.get_node("Camera3D/WeaponHolder")
    var gun2 = p2.get_node("Camera3D/WeaponHolder")
    var blade1 = p1.get_node("Camera3D/BladeHolder")
    var blade2 = p2.get_node("Camera3D/BladeHolder")
    check(gun1.ammo_charge == 0 and gun2.ammo_charge == 0, "Both duel players start empty")
    p1.set_external_input_enabled(true)
    p2.set_external_input_enabled(true)
    p1.submit_input({"move": Vector2(-1, 0)})
    p2.submit_input({"move": Vector2(-1, 0)})
    await frames(6)
    check(p1.position.x < -0.1 and p2.position.x > 0.1, "Two independent input providers move both players simultaneously")
    p1.submit_input({"look": Vector2(0.2, 0.1)})
    p2.submit_input({"look": Vector2(-0.3, -0.2)})
    check(is_equal_approx(p1.camera_pitch, 0.1) and is_equal_approx(p2.camera_pitch, -0.2), "Look commands update each player's own aim")
    var p2_pose: Transform3D = p2.global_transform
    scene.switch_sides()
    check(p1.external_input_enabled and p2.external_input_enabled and p2.global_transform.is_equal_approx(p2_pose), "Changing viewing POV does not change external input ownership")
    p2.submit_input({"dash": true})
    await frames(2)
    check(p2.dash_charges == 2, "External dash command consumes one charge")
    await frames(2)
    check(p2.dash_charges == 2, "Dash edge is not replayed on later ticks")
    p2.submit_input({"move": Vector2(1, 0)})
    await frames(20)
    check(p2.external_move == Vector2.ZERO, "Missing input releases held movement after timeout")
    p2.submit_input({"move": Vector2(NAN, 0), "look": Vector2(INF, 0)})
    check(p2.external_move == Vector2.ZERO and p2.rotation.is_finite(), "Invalid vector inputs cannot corrupt player transforms")
    scene.reset_round()
    p1.position = Vector3(0, 0.05, 1.5)
    p2.position = Vector3(0, 0.05, -1.5)
    p1.reset_physics_interpolation()
    p2.reset_physics_interpolation()
    await frames(4)
    p2.submit_input({"parry": true})
    p1.submit_input({"swing": true})
    await frames(25)
    check(p2.health == 150 and p2.combat.blocked_shots == 1, "Independent input commands resolve an actual sword/parry exchange")
    scene.reset_round()
    gun1.add_ammo_charge(200) # Provision ammo for the gun parry scenario.
    gun2._set_ammo_charge(0)
    p1.submit_input({"fire": true})
    await frames(55)
    p2.submit_input({"parry": true})
    await frames(20)
    check(p2.health == 150 and p2.combat.blocked_shots == 1 and gun2.ammo_charge == 50, "Timed command-driven gunshot is parried by the other player")
    check(gun1.ammo_charge == 100, "Command-driven shot consumes ammo once without a blocked-hit reward")
    scene.reset_round()
    gun1.pending_shots.append({})
    blade1.pending_strikes.append({})
    gun2._set_ammo_charge(0)
    blade2.stability = 1.0
    blade2.stability_locked = true
    p2.receive_attack(p1.camera.global_position, 150, p1)
    check(scene.phase == scene.MatchPhase.ROUND_OVER and scene.kills == [1, 0], "Knockout scores exactly one round for the winner")
    check(not p1.combat_enabled and not p2.combat_enabled and gun1.pending_shots.is_empty() and blade1.pending_strikes.is_empty(), "Round end stops both actors and clears queued attacks")
    p1.receive_attack(p2.camera.global_position, 150, p2)
    p1.submit_input({"swing": true, "move": Vector2.ONE})
    check(p1.health == 150 and scene.kills == [1, 0] and p1.pending_external_actions.is_empty(), "Late damage and commands cannot change a finished round")
    await frames(12)
    check(scene.phase == scene.MatchPhase.ACTIVE and scene.kills == [1, 0], "Round countdown starts next round while retaining score")
    check(p1.health == 150 and p2.health == 150 and gun1.ammo_charge == 0 and gun2.ammo_charge == 0 and not blade2.stability_locked, "New round restores health and stability with no ammo")
    check(p1.dash_charges == 3 and p2.dash_charges == 3 and not gun1.sequence_active and not blade1.swing_active and not blade2.parry_active, "New round resets charges and combat actions")
    check(p1.position.z > 4.9 and p2.position.z < -4.9 and p1.combat.health_meter.displayed_health == 150, "New round restores spawn positions and immediately full HUD")
    p2.receive_attack(p1.camera.global_position, 150, p1)
    check(scene.phase == scene.MatchPhase.MATCH_OVER and scene.kills == [2, 0], "Reaching target score finishes match")
    await frames(15)
    check(scene.phase == scene.MatchPhase.MATCH_OVER and not p1.combat_enabled, "Finished match stays stopped until rematch")
    if DisplayServer.get_name() != "headless":
        await frames(3)
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/captures/duel-match-preview.png")
    var restart := InputEventKey.new()
    restart.keycode = KEY_R
    restart.pressed = true
    scene._unhandled_key_input(restart)
    check(scene.phase == scene.MatchPhase.ACTIVE and scene.kills == [0, 0] and p1.health == 150 and p2.health == 150, "R starts a clean rematch")
    scene.queue_free()
    await frames(2)
    quit(1 if failures else 0)

