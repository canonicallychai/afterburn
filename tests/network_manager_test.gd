extends SceneTree

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		push_error("FAIL: " + message)
		failures += 1


func run() -> void:
	var net = root.get_node("NetworkManager")

	check(not net.session_active(), "Starts disconnected")

	check(
		net.join_game("   ") == ERR_INVALID_PARAMETER,
        "Rejects empty IP address"
	)

	var result: Error = net.host_game()

	check(result == OK, "Can start hosting")

	if result == OK:
		check(net.is_host, "Host role is assigned")
		check(net.player_count == 1, "Host counts as player one")

		check(
			net.host_game() == ERR_ALREADY_IN_USE,
            "Cannot host twice"
		)

	net.disconnect_game()

	check(not net.session_active(), "Disconnect closes session")
	check(net.player_count == 0, "Disconnect resets player count")

	print("Network test failures: ", failures)
	quit(0 if failures == 0 else 1)
