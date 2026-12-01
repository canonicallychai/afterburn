extends SceneTree

const ORB = preload("res://scripts/combat/enemy_orb.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func enemy_at(position: Vector3) -> Node3D:
    var enemy = load("res://scenes/enemies/campaign_orb_enemy.tscn").instantiate()
    root.add_child(enemy)
    enemy.position = position
    enemy.set_physics_process(false)
    return enemy

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_physics_process(false)
    var blade = player.get_node("Camera3D/BladeHolder")
    blade.set_process(false)
    var receiver = player.get_node("CombatReceiver")
    var shooter = enemy_at(Vector3(0, 0, -6))
    var nearby = enemy_at(Vector3(1.0, 0, -6))
    var distant = enemy_at(Vector3(4, 0, -6))
    await physics_frame
    await physics_frame

    shooter.fire_at(player)
    var orb = shooter.active_orb
    check(orb != null and is_equal_approx(orb.speed, 48.0), "Ranged enemy launches a fast orb")
    check(is_equal_approx(receiver.health, receiver.MAX_HEALTH), "Launching causes no instant damage")
    check(orb._mesh.mesh.get_faces().size() == 288, "Orb has 96 flat triangular faces")
    orb.age = 0.0
    orb._process(0.0)
    var first_scale: Vector3 = orb._mesh.scale
    orb.age = 0.15
    orb._process(0.0)
    check(not orb._mesh.scale.is_equal_approx(first_scale), "Traveling orb visibly pulses")
    var initial_direction: Vector3 = orb.direction
    player.position.x = 2.0
    check(orb.direction == initial_direction, "Orb does not home after launch")
    player.position.x = 0.0
    orb.cancel()
    await process_frame

    orb = ORB.new()
    orb.shooter = shooter
    root.add_child(orb)
    orb.position = Vector3(0, 1, -2)
    orb.direction = Vector3.BACK
    orb.set_physics_process(false)
    blade.parry_active = true
    blade.parry_elapsed = blade.PARRY_STARTUP + 0.01
    for step in range(60):
        if not is_instance_valid(orb) or orb._finished:
            break
        orb._physics_process(0.025)
    check(receiver.blocked_shots == 1, "Incoming orb uses the real blade parry window")
    check(receiver.parry_sound.playing and receiver.parry_sound.bus == "SFX", "Reflecting an orb plays the successful-parry sound")
    check(is_equal_approx(receiver.health, receiver.MAX_HEALTH), "Parry prevents player damage")
    check(shooter.health == 20.0, "Reflected orb damages its original shooter")
    check(nearby.health == 20.0, "Small reflected blast damages nearby enemies")
    check(distant.health == distant.max_health, "Enemies outside the blast remain unharmed")

    var directed = ORB.new()
    root.add_child(directed)
    directed.set_physics_process(false)
    player.get_node("Camera3D").rotation.y = PI * 0.5
    directed.reflect_from(player, Vector3(0, 1, -1))
    check(directed.direction.is_equal_approx(-player.get_node("Camera3D").global_basis.z), "Reflection follows camera look rather than returning automatically")
    directed.cancel()
    player.get_node("Camera3D").rotation.y = 0

    # A failed parry detonates once, with small splash damage to the player.
    blade.parry_active = false
    var hostile = ORB.new()
    root.add_child(hostile)
    hostile.set_physics_process(false)
    hostile.position = Vector3(0, 1, -2)
    hostile.direction = Vector3.BACK
    for step in range(30):
        if hostile._finished:
            break
        hostile._physics_process(0.025)
    check(receiver.health == receiver.MAX_HEALTH - hostile.damage, "Unparried orb deals one blast of player damage")

    var wall := StaticBody3D.new()
    var wall_collision := CollisionShape3D.new()
    var wall_shape := BoxShape3D.new()
    wall_shape.size = Vector3(4, 4, 0.2)
    wall_collision.shape = wall_shape
    wall.add_child(wall_collision)
    root.add_child(wall)
    wall.position = Vector3(0, 1, -1)
    await physics_frame
    await physics_frame
    var covered_health: float = receiver.health
    var wall_orb = ORB.new()
    root.add_child(wall_orb)
    wall_orb.set_physics_process(false)
    wall_orb.position = Vector3(0, 1, -2)
    wall_orb.direction = Vector3.BACK
    wall_orb._physics_process(0.5)
    check(wall_orb._finished and wall_orb.position.z < -1.0, "Swept projectile collision cannot tunnel through a thin wall")
    check(receiver.health == covered_health, "Blast does not damage the player through cover")
    var expiring = ORB.new()
    root.add_child(expiring)
    expiring.set_physics_process(false)
    expiring._physics_process(expiring.lifetime)
    check(expiring._finished and expiring._hostile_finished, "Expired orbs finish their lifecycle")
    receiver.parry_sound.stop()
    await process_frame
    print("Total failures: ", failures)
    quit(1 if failures else 0)
