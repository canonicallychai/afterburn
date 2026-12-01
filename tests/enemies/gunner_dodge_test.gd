extends SceneTree
## The Gunner warns with an aim laser, then locks its aim just before the
## shot: standing still gets hit, stepping off the laser dodges.

var failures: int = 0


class FakeCombatReceiver:
	extends Node

	var hits_received: int = 0

	func receive_shot(_origin: Vector3, _amount: float, _attacker: Node) -> bool:
		hits_received += 1
		return false


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func make_player() -> StaticBody3D:
	var player := StaticBody3D.new()
	player.name = "FakePlayer"
	player.collision_layer = 1

	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 2.0
	collision.shape = capsule
	collision.position = Vector3.UP
	player.add_child(collision)

	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.position = Vector3(0, 1.6, 0)
	player.add_child(camera)

	var receiver := FakeCombatReceiver.new()
	receiver.name = "CombatReceiver"
	player.add_child(receiver)
	return player


func run() -> void:
	var enemy = load("res://scenes/enemies/campaign_gunner.tscn").instantiate()
	root.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.shot_interval = 1.5

	var player := make_player()
	root.add_child(player)
	player.global_position = enemy.global_position + Vector3(0, 0, -10)
	var receiver = player.get_node("CombatReceiver")

	enemy.current_target = player
	enemy._aim_gun_at_player()
	await physics_frame
	await physics_frame

	# --- Laser warning ---
	enemy._update_shooting(0.3)
	check(not enemy.laser.visible, "No laser early in the shot cycle")

	enemy._update_shooting(0.6)
	check(enemy.laser.visible, "Aim laser appears before the shot")
	check(not enemy.aim_locked, "Aim still tracks the player while the laser first shows")

	# The beam runs from the muzzle to the aim point: its long axis matches.
	var muzzle_point: Vector3 = enemy.gun.get_node("Muzzle").global_position
	var beam: Vector3 = enemy.target_point(player) - muzzle_point
	var long_axis: Vector3 = enemy.laser.global_basis.z
	check(absf(long_axis.length() - beam.length()) < 0.05, "Laser is as long as the shot path")
	check(absf(long_axis.normalized().dot(beam.normalized())) > 0.999, "Laser lies along the shot path")
	check(enemy.laser.global_basis.x.length() < 0.05, "Laser is thin")
	var tracking_width: float = enemy.laser.global_basis.x.length()

	enemy._update_shooting(0.4)
	check(enemy.aim_locked, "Aim locks just before the shot")
	check(enemy.laser.global_basis.x.length() > tracking_width, "Locked laser is thicker")
	var locked: Vector3 = enemy.locked_aim

	# --- Dodge: step sideways after the lock ---
	player.global_position += Vector3(2.0, 0, 0)
	await physics_frame
	await physics_frame
	enemy._update_shooting(0.05)
	check(enemy.locked_aim.is_equal_approx(locked), "Locked aim does not follow the player")
	var laser_end: Vector3 = enemy.laser.global_position * 2.0 - enemy.gun.get_node("Muzzle").global_position
	check(laser_end.distance_to(locked) < 0.05, "Laser stays on the locked point")

	enemy._update_shooting(0.2)
	check(enemy.shots_fired == 1, "Gunner fires after the lock")
	check(receiver.hits_received == 0, "Stepping off the laser dodges the shot")
	check(not enemy.aim_locked, "Lock clears after the shot")

	# --- Standing still: the next shot hits ---
	enemy._aim_gun_at_player()
	for i in range(16):
		enemy._update_shooting(0.1)
	check(enemy.shots_fired == 2, "Gunner fires again")
	check(receiver.hits_received == 1, "Standing still on the laser gets hit")

	# --- Sliding: the collider drops to half height, the aim follows it ---
	var collision := player.get_node("CollisionShape3D") as CollisionShape3D
	(collision.shape as CapsuleShape3D).height = 1.0
	collision.position = Vector3.UP * 0.5
	await physics_frame
	await physics_frame
	enemy._aim_gun_at_player()
	for i in range(20):
		enemy._update_shooting(0.1)
		if enemy.shots_fired == 3:
			break
	check(enemy.shots_fired == 3, "Gunner fires at the sliding player")
	check(receiver.hits_received == 2, "A sliding player is not shot over")

	# --- Losing sight clears the warning ---
	enemy._update_shooting(0.9)
	check(enemy.laser.visible, "Laser shows again on the next cycle")
	enemy.die()
	check(not enemy.laser.visible, "Dead Gunner shows no laser")

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
