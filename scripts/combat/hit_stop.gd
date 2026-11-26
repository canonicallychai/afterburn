extends RefCounted
## Brief global slow-down that sells a kill. Engine.time_scale returns to 1.0
## on a real-time timer, so pausing or a scene change cannot leave the game
## stuck slow, and overlapping requests extend the stop instead of stacking.
## Kills end duel rounds with both players disabled, so the pause never
## changes an online simulation; each PC slows only its own presentation.

const KILL_SECONDS := 0.07
const KILL_TIME_SCALE := 0.05

static var release_at_msec: int = 0
## Only the newest request's timer restores time, and it always does: it is
## made long enough to cover every earlier request, and the release never
## checks the clock. A timer's first countdown step is its whole starting
## frame, so it can fire a frame before release_at_msec; a clock check there
## used to skip the release and leave the game at 5% speed.
static var request_count: int = 0
static var active := false

static func trigger(tree: SceneTree, seconds: float = KILL_SECONDS, time_scale: float = KILL_TIME_SCALE) -> void:
	if tree == null or seconds <= 0.0:
		return
	var now := Time.get_ticks_msec()
	release_at_msec = maxi(release_at_msec, now + int(seconds * 1000.0))
	active = true
	Engine.time_scale = minf(Engine.time_scale, clampf(time_scale, 0.0, 1.0))
	request_count += 1
	var request := request_count
	tree.create_timer((release_at_msec - now) / 1000.0, true, false, true).timeout.connect(func(): _release(request))

static func _release(request: int) -> void:
	if request == request_count:
		active = false
		Engine.time_scale = 1.0

static func is_active() -> bool:
	return active
