extends RefCounted
## Brief global slow-down that sells a kill. Engine.time_scale returns to 1.0
## on a real-time timer, so pausing or a scene change cannot leave the game
## stuck slow, and overlapping requests extend the stop instead of stacking.
## Kills end duel rounds with both players disabled, so the pause never
## changes an online simulation; each PC slows only its own presentation.

const KILL_SECONDS := 0.07
const KILL_TIME_SCALE := 0.05

static var release_at_msec: int = 0

static func trigger(tree: SceneTree, seconds: float = KILL_SECONDS, time_scale: float = KILL_TIME_SCALE) -> void:
	if tree == null or seconds <= 0.0:
		return
	release_at_msec = maxi(release_at_msec, Time.get_ticks_msec() + int(seconds * 1000.0))
	Engine.time_scale = minf(Engine.time_scale, clampf(time_scale, 0.0, 1.0))
	tree.create_timer(seconds, true, false, true).timeout.connect(func(): _release())

static func _release() -> void:
	if Time.get_ticks_msec() + 2 >= release_at_msec:
		Engine.time_scale = 1.0

static func is_active() -> bool:
	return Engine.time_scale < 1.0 and Time.get_ticks_msec() < release_at_msec
