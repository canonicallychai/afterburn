extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
var deaths := 0
var finishes := 0
var zone_entries := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame

func run() -> void:
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	await process_frame
	editor.pieces = DOC.starter()
	var playtest_button: Button
	for button: Button in editor.ui.find_children("*", "Button", true, false):
		if button.text == "PLAYTEST DUEL":
			playtest_button = button
			break
	if playtest_button == null:
		push_error("Missing Playtest Duel button")
		quit(1)
		return
	playtest_button.pressed.emit()
	var duel = editor.live
	var player = duel.players[0]
	var opponent = duel.players[1]
	var zone: Area3D = duel.get_node("KillZone")
	player.death_state_seconds = 0.2
	player.death_state.died.connect(func(): deaths += 1)
	player.death_state.duration_finished.connect(func(): finishes += 1)
	zone.body_entered.connect(func(body):
		if body == player: zone_entries += 1
	)
	await frames(5)
	for fall in range(1, 3):
		player.global_position.x = 15.0
		for tick in range(180):
			await frames(1)
			if duel.phase == duel.MatchPhase.ROUND_OVER:
				break
		check(zone_entries == fall, "Fall enters the authored kill zone once")
		check(deaths == fall and duel.kills == [0, fall], "Fall emits one death and awards one round")
		check(duel.phase == duel.MatchPhase.ROUND_OVER and duel.round_remaining > 0.0, "Fall starts a single timed round transition")
		var respawns := 0
		var was_active := false
		for tick in range(30):
			await frames(1)
			var active: bool = duel.phase == duel.MatchPhase.ACTIVE
			if active and not was_active:
				respawns += 1
			was_active = active
		check(respawns == 1 and player.global_position.distance_to(player.spawn_transform.origin) < 0.2, "Fall starts one new round at the authored spawn")
		check(player.health == 150.0 and not player.death_state.active and not player.collision.disabled and duel.round_remaining == 0.0, "Respawn restores health and collision with no active countdown")
		check(deaths == fall and finishes == fall and duel.kills == [0, fall], "Respawn causes no second death or round")
	player.receive_attack(opponent.global_position, 150.0, opponent)
	check(deaths == 3 and duel.kills == [0, 3], "Lethal combat still awards one round")
	await frames(30)
	check(finishes == 3 and duel.phase == duel.MatchPhase.ACTIVE and player.health == 150.0, "Lethal combat still respawns")
	editor.stop_playtest()
	await process_frame
	check(editor.ui.visible, "Stop Playtest returns to the editor")
	editor.queue_free()
	await process_frame
	print("Playtest Duel kill zone failures: ", failures)
	quit(1 if failures else 0)
