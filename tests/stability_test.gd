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
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_process(false)
    player.set_physics_process(false)
    var blade = player.get_node("Camera3D/BladeHolder")
    blade.set_process(false)
    var meter = player.get_node("HUD/StabilityMeter")
    meter.set_process(false)
    check(blade.stability == 0.0 and meter.modulate.a == 0.0, "Stability starts empty and invisible")
    blade.request_parry()
    blade._process(blade.PARRY_STARTUP)
    blade.successful_parry()
    blade._process(blade.SUCCESS_SECONDS + blade.PARRY_RECOVERY_SECONDS)
    check(blade.stability == 0.0, "Successful parries add no stability")
    blade._record_failed_parry()
    check(meter.glow_color == Color.WHITE and meter.glow_remaining > 0.0, "Partial stability increments flash white")
    blade._update_stability(3.0)
    check(is_equal_approx(blade.stability, 1.0 / 3.0), "Partial stability holds for three seconds after a miss")
    blade._update_stability(1.0)
    check(is_equal_approx(blade.stability, 1.0 / 3.0 - 0.1), "Partial stability decays at ten percentage points per second")
    blade._record_failed_parry()
    var after_miss: float = blade.stability
    blade._update_stability(2.9)
    check(is_equal_approx(blade.stability, after_miss), "Another failed parry restarts the decay delay")
    blade._update_stability(0.2)
    check(is_equal_approx(blade.stability, after_miss - 0.01), "Decay only counts time after the delay boundary")
    blade.stability = 0.0
    blade.stability_idle_seconds = 0.0
    for miss in 3:
        blade.request_parry()
        blade._process(blade.PARRY_WINDOW)
        check(absf(blade.stability - float(miss + 1) / 3.0) < 0.0001, "Each failed parry adds exactly one third")
        var recorded: float = blade.stability
        blade._process(0.001)
        check(blade.stability <= recorded, "A missed window cannot count twice")
        if miss < 2:
            blade._process(blade.PARRY_SECONDS - blade.parry_elapsed)
    check(blade.stability_locked, "Three failures disable parrying")
    check(meter.bar_color() == Color("c42b47") and meter.glow_color == Color("c42b47"), "Lockout turns the bar and final increment glow red")
    meter._process(0.1)
    check(is_equal_approx(meter.modulate.a, 0.7) and meter.displayed_fill > 0.0, "Stability fades in quickly at 70 percent opacity")
    blade._process(blade.PARRY_SECONDS - blade.parry_elapsed)
    blade.request_parry()
    check(not blade.parry_active, "New parries are rejected during lockout")
    meter._process(0.025)
    check(meter.shake_remaining > 0.0 and meter.shake_offset.length() > 0.0, "Rejected parry briefly shakes the stability meter")
    var before: float = blade.stability
    blade._record_failed_parry()
    check(is_equal_approx(blade.stability, before), "Stability cannot refill during recovery")
    blade.stability = 1.0
    blade._update_stability(2.0)
    check(is_equal_approx(blade.stability, 0.5) and blade.stability_locked, "Full stability takes two seconds to drain halfway")
    blade._update_stability(2.0)
    check(blade.stability == 0.0 and not blade.stability_locked, "Four-second recovery restores parrying")
    meter._process(0.25)
    meter._process(0.4)
    check(meter.modulate.a == 0.0 and meter.glow_remaining == 0.0 and meter.shake_offset.is_zero_approx(), "Empty stability fades away and its temporary feedback settles")
    blade.request_parry()
    check(blade.parry_active, "Parry works after recovery")
    print("Stability failures: ", failures)
    quit(0 if failures == 0 else 1)
