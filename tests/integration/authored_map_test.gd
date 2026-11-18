extends SceneTree
var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var map = load("res://scenes/maps/duel_template.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	check(map.players.size() == 2, "Authored map creates two duel players")
	check(map.player.position.is_equal_approx(map.get_node("Spawns/Player1").position), "Player one uses authored spawn")
	check(map.opponent.position.is_equal_approx(map.get_node("Spawns/Player2").position), "Player two uses authored spawn")
	check(map.get_node_or_null("Ceiling") == null, "Authored map skips generated arena")
	map.get_node("Spawns/Player1").position = Vector3(3, 0.05, 4)
	map.reset_round()
	check(map.player.position.is_equal_approx(Vector3(3, 0.05, 4)), "Round reset uses map markers")
	map.get_node("KillZone")._on_body_entered(map.player)
	await process_frame
	await process_frame
	check(map.player.health <= 0.0, "Kill zone eliminates players")
	map.queue_free()
	await process_frame
	print("Authored map failures: ", failures)
	quit(1 if failures else 0)
