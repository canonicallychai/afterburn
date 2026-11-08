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
    var meter := Control.new()
    meter.set_script(preload("res://scripts/ui/revolver_ammo_meter.gd"))
    root.add_child(meter)
    meter.set_process(false)
    meter.set_charge(0.0)
    meter.set_charge(75.0)
    check(meter.displayed_charge == 0.0, "Charge changes ease rather than snapping")
    meter._process(0.02)
    check(meter.displayed_charge == 0.0, "Ammo changes wait briefly before moving")
    meter._process(0.08)
    check(meter.displayed_charge > 60.0 and meter.displayed_charge < 75.0, "Meter responds quickly to charge gain")
    meter.set_charge(100.0)
    for i in range(18):
        meter._process(1.0 / 60.0)
    check(meter.glow_remaining[0] > 0.0 and meter.glow_remaining[1] == 0.0, "Only the newly completed bullet segment glows")
    meter._process(0.4)
    check(meter.glow_remaining[0] == 0.0, "Completion glow is brief")
    meter.set_charge(200.0)
    for i in range(18):
        meter._process(1.0 / 60.0)
    check(meter.glow_remaining[1] > 0.0 and meter.glow_remaining[0] == 0.0, "Second bullet completion does not retrigger the first segment")
    meter.set_charge(100.0)
    meter._process(0.05)
    check(meter.displayed_charge > 100.0 and meter.displayed_charge < 200.0 and meter.glow_remaining[1] == 0.0, "Spending ammo smoothly eases down after its delay and clears spent glow")
    for i in range(30):
        meter._process(1.0 / 60.0)
    meter.set_charge(200.0)
    for i in range(30):
        meter._process(1.0 / 60.0)
    meter.set_charge(100.0)
    meter.set_charge(200.0)
    meter._process(0.02)
    check(meter.displayed_charge == 200.0, "Same-frame spend and kill refund retain the initial visual delay")
    var lowest := 200.0
    var refilled_glow := false
    for i in range(60):
        meter._process(1.0 / 60.0)
        lowest = minf(lowest, meter.displayed_charge)
        refilled_glow = refilled_glow or (meter.displayed_charge > 199.0 and meter.glow_remaining[1] > 0.0)
    check(lowest <= 100.5, "Kill refund still shows the bullet being spent before replenishing it")
    check(meter.displayed_charge == 200.0 and refilled_glow, "Kill refund animates back to full and triggers segment completion glow")
    print("Ammo meter failures: ", failures)
    quit(0 if failures == 0 else 1)
