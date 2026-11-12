extends Control

const PIXEL_ARCS := preload("res://scripts/ui/pixel_arcs.gd")

var weapon: Node3D
const LOCK_SECONDS: float = 0.12
const RED_FADE_SECONDS: float = 0.15
var lock_times: Dictionary = {}
var targets: Array[Dictionary] = []

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
    targets.clear()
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
            active[id] = true
            # First frame starts at the main ring; subsequent frames shrink smoothly.
            lock_times[id] = minf(float(lock_times[id]) + delta, LOCK_SECONDS) if lock_times.has(id) else 0.0
    for id in lock_times.keys():
        if not active.has(id):
            lock_times.erase(id)
    queue_redraw()

func lock_radius(entry: Dictionary) -> float:
    var progress := clampf(float(lock_times.get(entry["id"], 0.0)) / LOCK_SECONDS, 0.0, 1.0)
    var eased := 1.0 - pow(1.0 - progress, 3.0)
    return lerpf(entry["radius"], entry["target_radius"], eased)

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
        var color := Color(1, 1, 1, 0.4 if selected else 0.25)
        PIXEL_ARCS.draw_circle_outline(self, center, radius, color, 0.75)
        if selected and lock_times.has(entry["id"]):
            PIXEL_ARCS.draw_circle_outline(self, center, lock_radius(entry), lock_color(), 1.25)
