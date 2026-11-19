extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
func settle() -> void:
	await physics_frame
	await process_frame
func run() -> void:
	var arena: Node = load("res://scenes/testing/duel_test.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await settle()
	check(arena.scoreboard.remaining == [5,5], "Both players should start with five circles")
	for side in [1,2]:
		for deaths in range(1,6):
			var victim: Node = arena.players[side-1]
			victim.receive_attack(arena.players[2-side].camera.global_position,150)
			check(arena.scoreboard.remaining[side-1] == 5-deaths, "Each death must remove one circle from the victim")
			check(arena.scoreboard.remaining[2-side] == 5, "Death must not remove the winner's circles")
			if deaths < 5:
				check(arena.phase == arena.MatchPhase.ROUND_OVER, "Lives remaining should lead to another round")
				arena.reset_round()
				await settle()
		check(arena.phase == arena.MatchPhase.MATCH_OVER and arena.last_winner == 3-side, "The fifth death must lose the whole match")
		arena.restart_match()
		await settle()
		check(arena.scoreboard.remaining == [5,5], "Rematch must restore all circles")
	var session := root.get_node("SteamSession")
	var ids: Array[int] = [101,202]
	var names: Array[String] = ["Host","Guest"]
	arena.scoreboard.set_profiles(session,ids,names)
	var image := Image.create(2,2,false,Image.FORMAT_RGBA8)
	image.fill(Color.BLUE)
	session.avatars[202] = ImageTexture.create_from_image(image)
	session.avatar_changed.emit(202)
	check(arena.scoreboard.portraits[1] != null and arena.scoreboard.portraits[0] == null, "Async avatar must update the correct portrait")
	arena.switch_sides()
	check(arena.scoreboard.profile_ids == [101,202], "Changing local POV must preserve player identity ordering")
	print("Duel scoreboard: %d failures" % failures)
	quit(1 if failures else 0)
