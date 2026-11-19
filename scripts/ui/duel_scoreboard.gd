extends Control
## Fixed P1/P2 ordering: each player's lives equal the opponent's missing wins.
var remaining: Array[int] = [5, 5]
var goal := 5
var portraits: Array[Texture2D] = [null, null]
var profile_ids: Array[int] = [0, 0]
var profile_names: Array[String] = ["Player 1", "Player 2"]
var session: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = 88
	resized.connect(queue_redraw)

func set_score(wins: Array[int], lives: int) -> void:
	var next: Array[int] = [maxi(0, lives-wins[1]), maxi(0, lives-wins[0])]
	if remaining == next and goal == lives: return
	goal = lives
	remaining = next
	queue_redraw()

func set_profiles(source: Node, ids: Array[int], names: Array[String]) -> void:
	if is_instance_valid(session) and session.avatar_changed.is_connected(_avatar_changed):
		session.avatar_changed.disconnect(_avatar_changed)
	session = source
	profile_ids = ids.duplicate()
	profile_names = names.duplicate()
	if is_instance_valid(session):
		session.avatar_changed.connect(_avatar_changed)
	for i in 2:
		portraits[i] = session.request_avatar(profile_ids[i]) if is_instance_valid(session) and profile_ids[i] > 0 else null
	queue_redraw()

func _avatar_changed(id: int) -> void:
	for i in 2:
		if profile_ids[i] == id:
			portraits[i] = session.avatars.get(id)
	queue_redraw()

func _draw() -> void:
	var spacing := 20.0
	var half_width := 108.0 + maxf(goal-1,0)*spacing
	var factor := minf(1.0, size.x / (half_width*2.0+24.0))
	draw_set_transform(Vector2(size.x*0.5, 0), 0, Vector2.ONE*factor)
	for side in 2:
		var rect := Rect2(-76 if side == 0 else 24, 16, 52, 52)
		draw_rect(rect.grow(2), Color(0,0,0,0.5))
		draw_rect(rect, Color("263242"))
		if portraits[side] != null:
			draw_texture_rect(portraits[side], rect, false)
		else:
			var text := "P%d" % (side+1)
			var font := ThemeDB.fallback_font
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(font, Vector2(rect.get_center().x-width/2,49), text, HORIZONTAL_ALIGNMENT_LEFT, -1,18,Color.WHITE)
		draw_rect(rect, Color.WHITE, false, 2.0)
		for i in remaining[side]:
			var center := Vector2((-1 if side == 0 else 1)*(92+i*spacing),42)
			draw_circle(center, 7.5, Color(0,0,0,0.5), true,-1,true)
			draw_circle(center, 6.0, Color.WHITE, true,-1,true)
	draw_line(Vector2(-6,36), Vector2(6,48), Color.WHITE, 2.0,true)
	draw_line(Vector2(-6,48), Vector2(6,36), Color.WHITE, 2.0,true)
