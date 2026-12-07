extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if ok:
        print("PASS: ", message)
    else:
        failures += 1
        push_error(message)

func frames(count: int) -> void:
    for i in range(count):
        await physics_frame
        await process_frame

func wait_for_death_condition(
    condition: Callable,
    timeout_ms: int = 10000
) -> bool:
    var deadline := Time.get_ticks_msec() + timeout_ms

    while not condition.call():
        if Time.get_ticks_msec() >= deadline:
            return false

        await physics_frame

    return true

func run() -> void:
    var scene = load("res://scenes/testing/combat_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene

    await frames(5)

    var first = scene.get_node("Player")
    var second = load("res://scenes/player/first_person_player.tscn").instantiate()

    second.position = Vector3(7, 0.05, 0)
    scene.add_child(second)

    await frames(4)

    var combat1 = first.get_node("CombatReceiver")
    var combat2 = second.get_node("CombatReceiver")

    # Verify independent death state ownership.
    check(
        first.death_state.get_parent() == first
        and second.death_state.get_parent() == second,
        "Every ordinary player instance owns its death state"
    )

    check(
        first.death_state != second.death_state,
        "Player instances have independent death state components"
    )

    # Kill the first player through the combat system.
    combat1.receive_shot(
        first.camera.global_position + Vector3.BACK * 5,
        150.0
    )

    check(
        combat1.health == 0.0
        and first.death_state.active,
        "Training player enters death instead of instantly refilling health"
    )

    check(
        not second.death_state.active
        and combat2.health == 150.0,
        "One player's death does not kill or tint another instance"
    )

    check(
        first.death_overlay.visible
        and not second.death_overlay.visible
        and is_equal_approx(first.death_tint.color.a, 0.5),
        "Shared death state owns the red overlay"
    )

    check(
        not first._has_movement_control()
        and not first.get_node("Camera3D/WeaponHolder").is_processing_unhandled_input(),
        "Shared state disables movement and weapon input"
    )

    combat1.heal(150.0)

    check(
        combat1.health == 0.0,
        "Healing cannot bypass universal death state"
    )

    # Verify the configured death duration.
    check(
        is_equal_approx(first.death_state_seconds, 5.0)
        and is_equal_approx(second.death_state_seconds, 5.0),
        "Both players use the intended five-second death duration"
    )

    # Wait for approximately two seconds of the first player's
    # countdown instead of assuming a fixed number of frames.
    var reached_midpoint := await wait_for_death_condition(
        func() -> bool:
            return first.death_state.remaining <= 3.0
    )

    check(
        reached_midpoint and first.death_state.active,
        "First player remains dead during its countdown"
    )

    if not reached_midpoint or not first.death_state.active:
        scene.free()
        quit(1)
        return

    check(
        first.ragdoll.active
        and first.ragdoll.bodies.size() == 15
        and combat1.health == 0.0,
        "Training player uses the same physical ragdoll and five-second timer"
    )

    # Kill the second player while the first remains dead.
    second.death_state.enter()

    check(
        combat2.health == 0.0
        and second.death_state.active,
        "Shared state can also be entered directly by other game systems"
    )

    check(
        second.death_state.remaining > first.death_state.remaining + 1.0,
        "Death timers belong to individual instances"
    )

    # Observe the first player's automatic respawn.
    var first_respawned := await wait_for_death_condition(
        func() -> bool:
            return not first.death_state.active
    )

    check(
        first_respawned
        and combat1.health == 150.0
        and not first.death_overlay.visible,
        "Ordinary player respawns automatically after its own countdown"
    )

    # The second player's independent timer should still be running.
    check(
        combat2.health == 0.0
        and second.death_state.active
        and second.death_state.remaining > 0.0,
        "Other player's later death continues independently"
    )

    # Observe the second player's automatic respawn.
    var second_respawned := await wait_for_death_condition(
        func() -> bool:
            return not second.death_state.active
    )

    check(
        second_respawned
        and combat2.health == 150.0,
        "Second instance independently respawns through shared lifecycle"
    )

    # Verify that ordinary player input is restored.
    check(
        first._has_movement_control() == (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
        and first.get_node("Camera3D/WeaponHolder").is_processing_unhandled_input(),
        "Shared respawn restores ordinary player input"
    )

    scene.free()
    quit(failures)