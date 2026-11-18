extends Control

const PIXEL_ARCS := preload("res://scripts/ui/pixel_arcs.gd")

var weapon: Node3D
@export_range(0.0, 60.0) var spin_start_rps: float = 4.0
@export_range(0.1, 2.0) var spin_duration: float = 0.8
const RED_FADE_SECONDS: float = 0.15
var lock_times: Dictionary = {}
# Per gun instance and Q sequence; reacquiring a target skips its spin.
var seen_targets: Dictionary = {}
var targets: Array[Dictionary] = []

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if weapon != null and weapon.has_signal("sequence_started"):
        weapon.connect("sequence_started", reset_lock_memory)

func reset_lock_memory() -> void:
    seen_targets.clear()
    lock_times.clear()
    targets.clear()
    queue_redraw()

func _process(delta: float) -> void:
    targets.clear()
    for id in seen_targets.keys():
        if not is_instance_valid(seen_targets[id].get_ref()):
            seen_targets.erase(id)
    if weapon == null or not weapon.is_aiming():
        lock_times.clear()
        queue_redraw()
        return
    targets = weapon.get_aim_targets()
    var active: Dictionary = {}
    var crosshair := get_viewport_rect().size * 0.5
    for entry in targets:
        if crosshair.distance_to(entry["screen"]) <= entry["radius"]:
            var id: int = entry["id"]
            if not is_instance_id_valid(id):
                continue
            active[id] = true
            if lock_times.has(id):
                lock_times[id] = minf(float(lock_times[id]) + delta, spin_duration)
            elif seen_targets.has(id):
                lock_times[id] = spin_duration
            else:
                lock_times[id] = 0.0
                seen_targets[id] = weakref(instance_from_id(id))
    for id in lock_times.keys():
        if not active.has(id):
            lock_times.erase(id)
    queue_redraw()

func lock_radius(entry: Dictionary) -> float:
    # Ticks extend to 24 grid cells; reserve a cell for rasterized corners.
    # The complete spinning shape must fit inside the assist radius.
    return minf(entry["target_radius"], maxf(entry["radius"],0.0) * 16.0 / 25.0)

func lock_speed_rps(entry: Dictionary) -> float:
    var progress := clampf(float(lock_times.get(entry["id"], 0.0)) / maxf(spin_duration, 0.001), 0.0, 1.0)
    # A hard initial push, followed by a long, smooth slowdown to zero speed.
    return spin_start_rps * pow(1.0 - progress, 2.0)

func lock_rotation(entry: Dictionary) -> float:
    var duration := maxf(spin_duration, 0.001)
    var progress := clampf(float(lock_times.get(entry["id"], 0.0)) / duration, 0.0, 1.0)
    # Exact integral of speed_rps = start_rps * (1 - t / duration)^2.
    # Time determines the angle, so frame rate cannot change the trajectory.
    var turns := spin_start_rps * duration / 3.0 * (1.0 - pow(1.0 - progress, 3.0))
    return TAU * turns

func lock_center(entry: Dictionary) -> Vector2:
    return entry["screen"]

func lock_color() -> Color:
    var shot_time: float = weapon.DRAW_SECONDS + weapon.HOLD_SECONDS
    var progress := smoothstep(shot_time - RED_FADE_SECONDS, shot_time, weapon.sequence_elapsed)
    return Color.WHITE.lerp(Color("c42b47"), progress)

func _draw() -> void:
    if weapon == null or not weapon.is_aiming():
        return
    var crosshair := get_viewport_rect().size * 0.5
    for entry in targets:
        var center: Vector2 = entry["screen"]
        var radius: float = entry["radius"]
        var selected := center.distance_to(crosshair) <= radius
        if selected and lock_times.has(entry["id"]):
            PIXEL_ARCS.draw_lock_outline(self, lock_center(entry), lock_radius(entry), lock_color(), lock_rotation(entry))


