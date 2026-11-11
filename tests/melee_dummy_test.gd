extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, message: String) -> void:
    if value:
        print("PASS: ", message)
    else:
        failures += 1
        push_error(message)

func settle() -> void:
    await physics_frame
    await process_frame

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.position = Vector3(0, 0, 10)
    player.set_process(false)
    player.set_physics_process(false)
    player._reset_camera_follow()
    var receiver = player.get_node("CombatReceiver")
    var blade = player.get_node("Camera3D/BladeHolder")
    var gun = player.get_node("Camera3D/WeaponHolder")
    blade.set_process(false)
    var enemy = load("res://scenes/combat/melee_dummy.tscn").instantiate()
    enemy.position = Vector3(0, 1.25, 0)
    root.add_child(enemy)
    enemy.set_process(false)
    enemy.set_physics_process(false)
    await settle()
    check(not enemy.has_node("SwordPivot") and not enemy.has_node("Katana"), "Melee dummy has no katana or weapon rig")
    enemy._physics_process(0.1)
    check(not enemy.attack_active, "Distant player does not trigger swings")
    player.position.z = 3.0
    player._reset_camera_follow()
    await settle()
    enemy._physics_process(0.0)
    check(enemy.attack_active, "Close player triggers a claw swing")
    var rest: Transform3D = enemy.body_mesh.transform
    enemy._physics_process(0.29)
    check(receiver.health == 150.0 and not rest.is_equal_approx(enemy.body_mesh.transform), "Body windup telegraphs the claw attack without premature damage")
    enemy._physics_process(0.12)
    check(receiver.health == 125.0, "Claw cut deals 25 damage in range")
    check(is_instance_valid(enemy.claw_effect) and enemy.claw_effect.get_child_count() == 3, "Each swing creates three parallel claw slash arcs")
    enemy.claw_effect.set_process(false)
    enemy.claw_effect._process(0.12)
    check(enemy.claw_effect.slash_material.albedo_color.a < 1.0, "Claw arcs fade during their brief lifetime")
    enemy._physics_process(0.1)
    check(receiver.health == 125.0, "A swing damages the player only once")
    enemy._physics_process(0.4)
    check(not enemy.attack_active and enemy.cooldown_remaining > 0.0, "Swing has a recovery and cooldown")
    enemy._physics_process(0.5)
    check(enemy.attack_active, "Enemy repeats swings while the player stays close")
    player.position.z = 10.0
    await settle()
    enemy._physics_process(0.41)
    check(receiver.health == 125.0, "Moving out of range during windup dodges the swing")
    enemy._reset_dummy()
    player.position.z = 3.0
    player._reset_camera_follow()
    var wall := StaticBody3D.new()
    var collision := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(4, 4, 0.3)
    collision.shape = box
    wall.add_child(collision)
    wall.position = Vector3(0, 1.5, 1.5)
    root.add_child(wall)
    await settle()
    enemy._physics_process(0.1)
    enemy._try_hit(player)
    check(not enemy.attack_active and receiver.health == 125.0, "Walls block melee activation and damage")
    wall.queue_free()
    await settle()
    gun._set_ammo_charge(0.0)
    blade.request_parry()
    enemy._physics_process(0.0)
    blade._process(0.41)
    enemy._physics_process(0.41)
    check(receiver.health == 125.0 and receiver.blocked_shots == 1 and gun.ammo_charge == 50.0, "Facing parry blocks the claw cut and grants its normal ammo reward")
    enemy.apply_damage(150.0, enemy.global_position, Vector3.UP)
    enemy._physics_process(1.0)
    check(not enemy.attack_active and (not is_instance_valid(enemy.claw_effect) or enemy.claw_effect.is_queued_for_deletion()), "Death clears the claw effect and stops attacking")
    enemy._process(enemy.respawn_seconds)
    check(enemy.health == 150.0 and not enemy.attack_active, "Respawn restores the claw fighter ready to attack")
    print("Melee dummy failures: ", failures)
    quit(0 if failures == 0 else 1)
