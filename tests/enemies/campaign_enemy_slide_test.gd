extends SceneTree
## Regression: a sliding player (collider half as tall) must still be seen,
## chased and hit by campaign enemies. Sight and shots used to aim at fixed
## standing heights and passed over the slide.

class ControlledPlayer:
	extends "res://scripts/player/first_person_player.gd"
	func _has_movement_control() -> bool: return true

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame


func run() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1000, 1, 1000)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -0.5
	root.add_child(floor_body)

	var player = load("res://scenes/player/first_person_player.tscn").instantiate()
	player.set_script(ControlledPlayer)
	root.add_child(player)

	var melee = load("res://scenes/enemies/campaign_melee_enemy.tscn").instantiate()
	var gunner = load("res://scenes/enemies/campaign_gunner.tscn").instantiate()
	root.add_child(melee)
	root.add_child(gunner)
	# Driven by hand so each state is checked in isolation.
	melee.set_physics_process(false)
	gunner.set_physics_process(false)

	await frames(5)
	var combat = player.get_node("CombatReceiver")

	for state in ["standing", "stationary slide", "moving slide"]:
		Input.action_release("slide")
		Input.action_release("move_forward")
		player.velocity = Vector3.ZERO
		player.global_position = Vector3.ZERO
		await frames(8)

		if state == "stationary slide":
			Input.action_press("slide")
			await frames(4)
		elif state == "moving slide":
			Input.action_press("move_forward")
			await frames(20)
			Input.action_press("slide")
			await frames(3)

		var sliding: bool = state != "standing"
		check(not sliding or (player.is_sliding and player.collision.shape.height < player.standing_height), "Player is in a low %s" % state)

		# Enemies on opposite sides of the player (so neither blocks the
		# other's view), facing it, at melee and gun range.
		melee.global_position = player.global_position + Vector3(2.0, 0, 0)
		gunner.global_position = player.global_position + Vector3(-10.0, 0, 0)
		for enemy in [melee, gunner]:
			enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z), Vector3.UP)
			enemy._lose_target()
		await frames(2)

		melee._update_targeting(0.016)
		check(melee.current_target == player, "Pursuer finds a %s player" % state)
		check(melee._has_line_of_sight(player), "Pursuer sees a %s player" % state)

		combat.health = combat.MAX_HEALTH
		melee._try_hit(player)
		check(combat.health < combat.MAX_HEALTH, "Pursuer's attack hits a %s player" % state)

		gunner._update_targeting(0.016)
		check(gunner.current_target == player, "Gunner finds a %s player" % state)
		check(gunner._has_line_of_sight(player), "Gunner has a clear shot at a %s player" % state)

		combat.health = combat.MAX_HEALTH
		gunner._aim_gun_at_player()
		gunner.fire_at(player)
		check(is_instance_valid(gunner.active_orb), "Orb launches toward a %s player" % state)
		check(combat.health == combat.MAX_HEALTH, "Orb causes no instant hitscan damage")
		gunner.active_orb.cancel()

		combat.health = combat.MAX_HEALTH

	Input.action_release("slide")
	Input.action_release("move_forward")
	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
