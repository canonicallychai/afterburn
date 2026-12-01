
extends SceneTree

var failures: int = 0


class FakeCombatReceiver:
	extends Node

	var hits_received: int = 0
	var total_damage: float = 0.0

	func receive_shot(
		_origin: Vector3,
		amount: float,
		_attacker: Node
	) -> bool:
		hits_received += 1
		total_damage += amount
		return false


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func run() -> void:
	var scene := load(
		"res://scenes/enemies/campaign_gunner.tscn"
	) as PackedScene

	if scene == null:
		push_error("Could not load Gunner scene")
		quit(1)
		return

	var enemy = scene.instantiate()
	root.add_child(enemy)

	# Control the Gunner manually during testing.
	enemy.set_physics_process(false)
	enemy.shot_interval = 1.5
	enemy.shot_damage = 50.0

	# Test 1: Gun threat registration
	var threat = enemy.get_node_or_null("GunThreatSource")

	check(threat != null, "Gun threat source exists")

	if threat == null:
		quit(1)
		return

	check(
		threat.is_in_group("gun_threat_sources"),
		"Gun threat registers with HUD system"
	)

	# Create a fake player with collision and a camera.
	var player := StaticBody3D.new()
	player.name = "FakePlayer"
	player.collision_layer = 1

	var collision := CollisionShape3D.new()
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

	root.add_child(player)
	player.global_position = (
		enemy.global_position + Vector3(0, 0, -10)
	)

	enemy.current_target = player
	enemy._aim_gun_at_player()

	await physics_frame
	await physics_frame

	# Test 2: Targeting and warning activation
	check(
		enemy._has_line_of_sight(player),
		"Has clear line of sight to player"
	)

	check(
		not threat.is_active_for(player),
		"Warning starts inactive"
	)

	enemy._update_shooting(0.6)

	check(
		threat.is_active_for(player),
		"Warning activates while aiming"
	)

	var timing: Dictionary = threat.get_sequence_timing()

	check(
		is_equal_approx(float(timing["elapsed"]), 0.6),
		"Warning reports shot progress"
	)

	# Test 3: Shooting cooldown
	enemy._update_shooting(0.8)

	check(
		enemy.shots_fired == 0,
		"Does not fire before cooldown finishes"
	)

	enemy._update_shooting(0.11)

	check(
		enemy.shots_fired == 1,
		"Fires after cooldown completes"
	)
	check(receiver.hits_received == 0, "Orb launch does not deal hitscan damage")
	for frame in range(100):
		await physics_frame
		await process_frame

	check(
		receiver.hits_received == 1,
		"Shot reaches player damage receiver"
	)

	check(
		is_equal_approx(receiver.total_damage, 50.0),
		"Shot deals configured damage"
	)

	timing = threat.get_sequence_timing()

	check(
		int(timing["cycle"]) == 1,
		"Warning tracks completed shot cycle"
	)

	# Test 4: Wall blocks shooting
	var wall := StaticBody3D.new()
	wall.collision_layer = 1

	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(4, 3, 0.5)

	wall_collision.shape = wall_shape
	wall_collision.position = Vector3.UP
	wall.add_child(wall_collision)

	root.add_child(wall)
	wall.global_position = (
		enemy.global_position + Vector3(0, 0, -5)
	)

	await physics_frame
	await physics_frame

	enemy._update_shooting(0.5)

	check(
		not enemy.has_clear_shot,
		"Wall blocks line of sight"
	)

	check(
		is_zero_approx(enemy.shot_elapsed),
		"Wall resets shooting cooldown"
	)

	check(
		not threat.is_active_for(player),
		"Wall disables gun warning"
	)

	check(
		enemy.shots_fired == 1,
		"No additional shots through wall"
	)

	# Test 5: Visibility returns
	wall.queue_free()

	await physics_frame
	await process_frame

	enemy._update_shooting(0.25)

	check(
		enemy.has_clear_shot,
		"Regains line of sight after cover disappears"
	)

	check(
		is_equal_approx(enemy.shot_elapsed, 0.25),
		"Cooldown restarts after visibility returns"
	)

	# Test 6: Losing target
	enemy.current_target = null
	enemy._update_shooting(0.1)

	check(
		not threat.is_active_for(player),
		"Warning disables when target is lost"
	)

	check(
		is_zero_approx(enemy.shot_elapsed),
		"Cooldown resets when target is lost"
	)

	# Test 7: Death cleanup
	enemy.current_target = player
	enemy._update_shooting(0.25)
	enemy.die()

	check(enemy.is_dead, "Enemy is defeated")
	check(not enemy.gun.visible, "Gun hides after death")

	check(
		not threat.is_active_for(player),
		"Warning disables after death"
	)

	var previous_shots: int = enemy.shots_fired
	enemy._physics_process(2.0)

	check(
		enemy.shots_fired == previous_shots,
		"Dead enemy cannot fire"
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
