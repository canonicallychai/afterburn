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

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_process(false)
    player.set_physics_process(false)
    var receiver = player.get_node("CombatReceiver")
    var meter = receiver.health_meter
    var gun = player.get_node("Camera3D/WeaponHolder")
    var blade = player.get_node("Camera3D/BladeHolder")
    for node in [receiver, meter, gun, blade]:
        node.set_process(false)
        node.set_physics_process(false)
    var rear: Vector3 = player.camera.global_position + player.camera.global_basis.z * 10.0
    check(receiver.health == 150.0 and player.has_node("HUD/InstrumentViewport/InstrumentCluster/HealthMeter"), "Player starts with 150 HP and its health meter")
    var dial = player.get_node("HUD/InstrumentViewport/InstrumentCluster/BottomCircle")
    check((meter.get_global_transform() * (meter.size * 0.5)).is_equal_approx(dial.get_global_transform() * (dial.size * 0.5)) and meter.arc_degrees == dial.arc_degrees and meter.start_degrees == dial.start_degrees and meter.bar_radius + meter.bar_width * 0.5 < dial.radius - dial.line_width * 0.5 - dial.major_tick_length, "Health is a concentric inner arc with clearance for the outer speedometer ticks")
    check(player.has_node("HUD/StabilityMeter"), "Health bar coexists with stability meter")
    receiver.receive_shot(rear, 100.0)
    check(receiver.health == 50.0 and meter.damage_back_health == 150.0 and meter.displayed_health == 50.0, "Damage snaps solid HP bar down instantly while faint trail retains previous HP")
    check(meter.glow_color == Color("c42b47") and meter.glow_remaining > 0.0, "Damage triggers C42B47 red glow")
    meter._process(0.2)
    check(meter.displayed_health == 50.0 and meter.damage_back_health == 150.0, "Faint damage trail holds its old percentage during the visible delay")
    meter._process(0.2)
    check(meter.displayed_health == 50.0 and meter.damage_back_health > 50.0 and meter.damage_back_health < 150.0, "Only the faint red trail eases down after damage")
    meter._process(1.0)
    receiver.heal(75.0)
    meter._process(0.2)
    check(receiver.health == 125.0 and meter.leading_health == 125.0 and meter.displayed_health == 50.0, "Healing snaps green to the new percentage while red waits through the visible delay")
    check(meter.glow_color == meter.HEAL_GREEN and meter.glow_remaining > 0.0, "Healing uses green glow")
    meter._process(0.2)
    check(meter.leading_health > meter.displayed_health and meter.displayed_health > 50.0, "Green healing bar leads the delayed red bar")
    meter._process(1.0)
    check(meter.displayed_health == 125.0, "HP animation settles at actual health")
    receiver.receive_shot(rear, 85.0)
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    dummy.max_health = 50.0
    dummy.position = Vector3(0, 1.25, -4)
    root.add_child(dummy)
    dummy.set_process(false)
    await physics_frame
    await process_frame
    var renderer = player.get_node("Camera3D/ViewmodelRenderer")
    renderer.set_process(false)
    blade._resolve_strike(player.camera.global_transform)
    check(dummy.health == 25.0 and receiver.health == 40.0, "Nonlethal 25-damage slash grants no kill healing")
    check(not renderer.shot_blackout.visible, "Nonlethal sword hits do not trigger the kill flash")
    blade._resolve_strike(player.camera.global_transform)
    check(receiver.health == 115.0 and dummy.health == 0.0, "Confirmed blade kill restores exactly 75 HP")
    check(renderer.shot_blackout.visible, "Lethal sword strikes trigger the kill flash")
    renderer._process(0.2)
    dummy._reset_dummy()
    await physics_frame
    await process_frame
    receiver.receive_shot(rear, 85.0)
    gun.start_sequence()
    gun._process(1.0)
    gun._physics_process(1.0 / 60.0)
    check(receiver.health == 105.0 and dummy.health == 0.0, "Confirmed gun kill restores exactly 75 HP")
    check(renderer.shot_blackout.visible, "Lethal gunshots trigger the kill flash")
    gun._physics_process(1.0 / 60.0)
    check(receiver.health == 105.0, "One kill cannot heal twice")
    receiver.heal(75.0)
    check(receiver.health == 150.0, "Healing never exceeds 150 HP")
    print("Player health failures: ", failures)
    quit(0 if failures == 0 else 1)
