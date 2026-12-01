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
func arm(blade: Node, elapsed: float) -> void:
    blade.parry_active = false
    blade.parry_success_active = false
    blade.swing_active = false
    blade.gun_active = false
    blade.stability_locked = false
    blade.request_parry()
    blade._process(elapsed)
func fire(gun: Node) -> void:
    gun._queue_hitscan()
    gun._physics_process(0)
func run() -> void:
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    await frames(3)
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    check((p1.get_node("Camera3D/ViewmodelRenderer").view_camera.cull_mask & (1 << 16)) != 0, "Parry sparks remain visible with isolated weapon layers")
    p1.position = Vector3(0, 0.05, 1.5)
    p2.position = Vector3(0, 0.05, -1.5)
    for actor in [p1, p2]:
        actor.set_physics_process(false)
        actor.set_process(false)
        actor.reset_physics_interpolation()
        actor._update_camera_follow(0)
        actor.get_node("Camera3D/BladeHolder").set_process(false)
        actor.get_node("Camera3D/WeaponHolder").set_process(false)
    await frames(2)
    for actor in [p1, p2]:
        actor.camera.global_position = actor.global_position + Vector3.UP * actor.standing_camera_height
        actor._sync_camera_orientation()
    for defender in [p1, p2]:
        if scene.player != defender:
            scene.switch_sides()
        var attacker = p2 if defender == p1 else p1
        var blade = defender.get_node("Camera3D/BladeHolder")
        var attack_blade = attacker.get_node("Camera3D/BladeHolder")
        var attack_gun = attacker.get_node("Camera3D/WeaponHolder")
        var defend_gun = defender.get_node("Camera3D/WeaponHolder")
        var label := "Player %d: " % defender.side
        defender.combat.health = 150
        defender.hit_feedback.clear()
        attack_gun._set_ammo_charge(25)
        defend_gun._set_ammo_charge(0)
        var rewards := [0]
        var count_hit := func(_gun: bool) -> void: rewards[0] += 1
        attack_gun.successful_hit.connect(count_hit)
        arm(blade, blade.PARRY_STARTUP + 0.01)
        var blocked_before: int = defender.combat.blocked_shots
        fire(attack_gun)
        check(defender.health == 150 and defender.combat.blocked_shots == blocked_before + 1, label + "front gunshot is parried")
        check(defender.combat.parry_sound is AudioStreamPlayer and defender.combat.parry_sound.volume_db == -10.0, label + "parry feedback is a softer flat HUD sound")
        check(defender.combat.parry_sound.playing and defender.combat.parry_sound.bus == "SFX", label + "successful parry plays the cleaned sound through SFX")
        check(blade.parry_success_active and defend_gun.ammo_charge == 50, label + "gun parry plays success and grants defender ammo")
        check(rewards[0] == 0 and attack_gun.ammo_charge == 25 and defender.hit_feedback.age == defender.hit_feedback.LIFETIME, label + "blocked gunshot grants no attacker hit reward or red damage flash")
        arm(blade, blade.PARRY_STARTUP + 0.01)
        var hits := {}
        attack_blade._resolve_strike(attacker.camera.global_transform, hits)
        check(defender.health == 150 and blade.parry_success_active, label + "front sword strike is parried")
        check(rewards[0] == 0 and attack_gun.ammo_charge == 25 and defend_gun.ammo_charge == 100, label + "sword parry rewards defender only")
        attack_blade._resolve_strike(attacker.camera.global_transform, hits)
        check(defender.health == 150 and defend_gun.ammo_charge == 100, label + "blocked swing cannot hit again in same strike")
        defender.combat.parry_sound.stop()
        arm(blade, 0.0)
        fire(attack_gun)
        check(not defender.combat.parry_sound.playing, label + "failed parry startup does not play success audio")
        check(defender.health == 100, label + "gunshot during parry startup still damages")
        defender.combat.health = 150
        arm(blade, blade.PARRY_WINDOW + 0.01)
        attack_blade._resolve_strike(attacker.camera.global_transform)
        check(defender.health == 125, label + "sword after parry window still damages")
        defender.combat.health = 150
        var original_rotation: Vector3 = defender.rotation
        defender.rotate_y(PI)
        defender._sync_camera_orientation()
        arm(blade, blade.PARRY_STARTUP + 0.01)
        fire(attack_gun)
        check(defender.health == 100, label + "parry does not block a shot from behind")
        defender.rotation = original_rotation
        defender._sync_camera_orientation()
        blade.parry_active = false
        attack_gun.successful_hit.disconnect(count_hit)
    scene.queue_free()
    await frames(2)
    quit(1 if failures else 0)
