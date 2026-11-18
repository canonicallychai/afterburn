extends SceneTree
const OVERLAY := preload("res://scripts/weapons/revolver_target_overlay.gd")
class TestGun:
    extends Node3D
    signal sequence_started
    const DRAW_SECONDS := 0.5
    const HOLD_SECONDS := 0.5
    var sequence_elapsed := 0.0
    var aiming := true
    var entries: Array[Dictionary] = []
    func is_aiming() -> bool: return aiming
    func get_aim_targets() -> Array[Dictionary]: return entries.duplicate()
var failures := 0
func _initialize() -> void:
    run.call_deferred()
func check(value: bool, message: String) -> void:
    if value: print("PASS: ", message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var first := Node.new()
    var second := Node.new()
    root.add_child(first)
    root.add_child(second)
    var gun := TestGun.new()
    root.add_child(gun)
    var overlay := OVERLAY.new()
    overlay.weapon = gun
    gun.add_child(overlay)
    overlay.set_process(false)
    var center := root.get_visible_rect().size * 0.5
    var a := {"id": first.get_instance_id(), "screen": center, "radius": 100.0, "target_radius": 30.0}
    var b := {"id": second.get_instance_id(), "screen": center, "radius": 100.0, "target_radius": 30.0}
    gun.entries.assign([a])
    overlay._process(0)
    check(is_zero_approx(overlay.lock_times[a.id]), "New target starts spin")
    overlay._process(0.2)
    check(overlay.lock_times[a.id] > 0 and overlay.lock_times[a.id] < overlay.spin_duration, "First acquisition animates normally")
    gun.entries.clear()
    overlay._process(0)
    gun.entries.assign([a])
    overlay._process(0)
    check(overlay.lock_times[a.id] == overlay.spin_duration and is_zero_approx(overlay.lock_speed_rps(a)), "Reacquiring interrupted target shows fully locked state")
    gun.entries.assign([b])
    overlay._process(0)
    check(is_zero_approx(overlay.lock_times[b.id]), "Different unseen target plays its own spin")
    gun.entries.assign([a])
    overlay._process(0)
    check(overlay.lock_times[a.id] == overlay.spin_duration, "Returning from another target does not replay spin")
    gun.aiming = false
    overlay._process(0)
    gun.aiming = true
    gun.sequence_started.emit()
    overlay._process(0)
    check(is_zero_approx(overlay.lock_times[a.id]), "New Q sequence resets memory and replays spin for the same target")
    var other := OVERLAY.new()
    other.weapon = gun
    gun.add_child(other)
    other.set_process(false)
    other._process(0)
    check(is_zero_approx(other.lock_times[a.id]), "Separate gun overlay has independent target memory")
    gun.entries.clear()
    first.free()
    overlay._process(0)
    check(not overlay.seen_targets.has(a.id), "Freed targets are removed without retaining enemy objects")
    gun.queue_free()
    second.queue_free()
    await process_frame
    quit(1 if failures else 0)
