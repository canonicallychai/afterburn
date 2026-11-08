extends SceneTree
var failures := 0
func _initialize() -> void:
    run.call_deferred()
func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1
func run() -> void:
    var arena = load("res://scenes/testing/combat_test.tscn").instantiate()
    root.add_child(arena)
    var player = arena.get_node("Player")
    player.set_process(false)
    player.set_physics_process(false)
    var blade = player.get_node("Camera3D/BladeHolder")
    blade.set_process(false)
    var receiver = player.get_node("CombatReceiver")
    var ammo_gun = player.get_node("Camera3D/WeaponHolder")
    ammo_gun._set_ammo_charge(25.0)
    receiver.set_process(false)
    var dummy = arena.get_node("ParryDummy")
    dummy.set_physics_process(false)
    dummy.set_process(false)
    await physics_frame
    await process_frame
    var front: Vector3 = player.camera.global_position - player.camera.global_basis.z * 10.0
    var rear: Vector3 = player.camera.global_position + player.camera.global_basis.z * 10.0
    blade.request_swing()
    blade.request_parry()
    check(blade.parry_active and not blade.swing_active, "Parry interrupts swing")
    check(blade.can_parry(front) and not blade.can_parry(rear), "Immediate parry protects front only")
    check(receiver.receive_shot(front, 50.0) and receiver.health == 150.0 and not player.get_node("Camera3D/ViewmodelRenderer").shot_blackout.visible, "Front parry blocks damage without a screen flash")
    check(ammo_gun.ammo_charge == 75.0, "Successful parry grants 50 percent ammo charge")
    var sparks = root.get_node("ParrySparks")
    sparks.set_physics_process(false)
    check(sparks.particles.size() == 22, "Successful parry emits a burst of physical sparks")
    var first = sparks.particles[0]
    var initial: Vector3 = first["node"].global_position
    var velocity: Vector3 = first["velocity"]
    sparks._physics_process(0.01)
    check(not first["node"].global_position.is_equal_approx(initial) and first["velocity"].y < velocity.y, "Sparks scatter with velocity and gravity")
    receiver.receive_shot(rear, 50.0)
    check(receiver.health == 100.0, "Rear shot bypasses parry")
    check(ammo_gun.ammo_charge == 75.0, "Unblocked hit grants no parry ammo")
    check(blade.parry_success_active and not blade.parry_active and not blade.can_parry(front), "Success cancels original parry window and starts deflection")
    var start_hand: Vector3 = blade.position
    var start_rotation: Vector3 = blade.rotation
    blade._process(0.249)
    blade.request_swing()
    check(not blade.swing_active, "Success blocks swings before 0.25 seconds")
    blade._process(0.001)
    check(blade.position.is_equal_approx(start_hand) and blade.rotation.is_equal_approx(start_rotation), "Successful parry no longer applies legacy procedural movement")
    blade._process(0.25)
    check(blade.parry_success_active and is_equal_approx(blade.parry_success_elapsed, 0.5), "Half-second deflection flows into parry recovery")
    blade._process(0.6)
    check(not blade.parry_success_active and blade.transform.is_equal_approx(Transform3D.IDENTITY), "Deflection recovery eases back to rest")
    blade.request_parry()
    blade._process(blade.PARRY_WINDOW - 0.001)
    check(blade.can_parry(front), "Window stays open until just before frame 32 at 60 FPS")
    blade._process(0.002)
    check(not blade.can_parry(front) and blade.parry_active, "Window closes at frame 32 at 60 FPS")
    blade.request_swing()
    check(not blade.swing_active, "Recovery blocks swinging")
    blade._process(blade.PARRY_SECONDS - blade.PARRY_WINDOW - 0.001)
    check(not blade.parry_active and blade.transform.is_equal_approx(Transform3D.IDENTITY), "Parry returns to rest after one second")
    blade.request_parry()
    blade._process(blade.PARRY_WINDOW + blade.PARRY_SWING_CANCEL_SECONDS - 0.001)
    blade.request_swing()
    check(not blade.swing_active, "Normal recovery blocks cancel before its first 0.25 seconds")
    blade._process(0.0011)
    var cancel_pose: Transform3D = blade.transform
    blade.request_swing()
    check(blade.swing_active and not blade.parry_active, "Normal recovery allows swing after 0.25 seconds")
    check(blade.transform.is_equal_approx(cancel_pose), "Cancel blends into swing from current pose without snapping")
    blade._process(0.5)
    blade.pending_strikes.clear()
    blade.request_parry()
    blade.successful_parry()
    blade._process(0.25)
    blade.request_swing()
    check(blade.swing_active and not blade.parry_success_active, "Success deflection allows swing at 0.25 seconds")
    blade._process(0.5)
    blade.pending_strikes.clear()
    dummy.apply_melee_hit(50.0, Vector3.ZERO, Vector3.UP)
    check(dummy.firing, "Melee activates firing dummy")
    dummy._physics_process(1.5)
    check(dummy.shots_fired == 1 and receiver.health == 50.0, "Active dummy automatically aims and hits player")
    dummy.apply_melee_hit(50.0, Vector3.ZERO, Vector3.UP)
    dummy._physics_process(2.0)
    check(not dummy.firing and dummy.shots_fired == 1, "Second melee hit stops shooting")
    var strike := Transform3D(Basis.IDENTITY, dummy.global_position + Vector3(0, 0, 4))
    blade._resolve_strike(strike)
    check(dummy.firing and dummy.health == 150.0, "Real melee strike toggles dummy without destroying it")
    blade.request_parry()
    ammo_gun._set_ammo_charge(190.0)
    dummy.fire_at(player)
    check(ammo_gun.ammo_charge == 200.0, "Parry ammo reward respects the two-bullet cap")
    check(receiver.health == 50.0 and receiver.blocked_shots == 2, "Parry blocks the dummy's actual hitscan shot")
    var edge_mesh = blade.get_node("Blade").blade_mesh
    var local_hit: Vector3 = edge_mesh.to_local(receiver.last_parry_point)
    check(edge_mesh.get_aabb().grow(0.001).has_point(local_hit), "Parry contact lies on the imported katana bounds")
    var redirected := false
    for child in root.get_children():
        if child.get_script() == preload("res://scripts/weapons/shot_tracer.gd"):
            if child.end_point.is_equal_approx(receiver.last_parry_point):
                redirected = true
    check(redirected, "Enemy tracer terminates at blade impact instead of player body")
    var gun = player.get_node("Camera3D/WeaponHolder")
    gun.start_sequence()
    check(not blade.parry_active and not blade.parry_success_active and not blade.visible, "Drawing gun cancels parry")
    blade.request_parry()
    check(not blade.parry_active, "Parry cannot start during gun sequence")
    print("Parry failures: ", failures)
    quit(0 if failures == 0 else 1)
