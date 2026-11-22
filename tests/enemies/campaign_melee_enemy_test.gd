
extends SceneTree

const READY: int = 0
const WINDUP: int = 1
const CUT: int = 2
const RECOVERY: int = 3

var failures: int = 0


class FakeCombatReceiver:
	extends Node

	var hits_received: int = 0
	var last_damage: float = 0.0

	func receive_shot(
		_origin: Vector3,
		amount: float,
		_attacker: Node
	) -> bool:
		hits_received += 1
		last_damage = amount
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
		"res://scenes/enemies/campaign_melee_enemy.tscn"
	) as PackedScene

	if scene == null:
		push_error("Could not load melee enemy scene")
		quit(1)
		return

	var enemy = scene.instantiate()
	root.add_child(enemy)

	# Control the AI manually during this test.
	enemy.set_physics_process(false)

	# Create a simulated player with a physics body.
	var player := StaticBody3D.new()
	player.name = "FakeCombatPlayer"
	player.collision_layer = 1

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 2.0
	collision.shape = capsule
	collision.position = Vector3.UP
	player.add_child(collision)

	var receiver := FakeCombatReceiver.new()
	receiver.name = "CombatReceiver"
	player.add_child(receiver)

	root.add_child(player)
	player.global_position = enemy.global_position + Vector3(0, 0, -2)

	enemy.current_target = player

	# Let physics register the simulated player's collider.
	await physics_frame
	await physics_frame

	# Test 1: Initial state and visibility
	check(enemy.melee_phase == READY, "Starts in READY")
	check(enemy._has_line_of_sight(player), "Can see test player")

	# Test 2: Enter windup
	enemy._start_windup()
	check(enemy.melee_phase == WINDUP, "Enters WINDUP")
	check(enemy.visual.rotation.z != 0.0, "Shows attack telegraph")

	# Test 3: Windup transitions to cut
	enemy._update_melee(enemy.windup_seconds + 0.01)
	check(enemy.melee_phase == CUT, "Enters CUT")
	check(is_instance_valid(enemy.claw_effect), "Creates claw effect")

	# Test 4: Attack applies damage once
	enemy._update_melee(enemy.cut_seconds * 0.5 + 0.01)

	check(receiver.hits_received == 1, "Attack delivers one hit")
	check(
		is_equal_approx(receiver.last_damage, enemy.attack_damage),
		"Attack uses configured damage"
	)

	enemy._update_melee(0.01)
	check(receiver.hits_received == 1, "Cannot hit twice per swing")

	# Test 5: Recovery
	enemy._update_melee(enemy.cut_seconds)
	check(enemy.melee_phase == RECOVERY, "Enters RECOVERY")

	enemy._update_melee(enemy.recovery_seconds + 0.01)
	check(enemy.melee_phase == READY, "Returns to READY")

	# Test 6: Escaping during windup prevents damage
	enemy._start_windup()
	player.global_position = enemy.global_position + Vector3(0, 0, -12)

	enemy._update_melee(enemy.windup_seconds + 0.01)
	enemy._update_melee(enemy.cut_seconds * 0.5 + 0.01)

	check(receiver.hits_received == 1, "Escaping avoids damage")

	# Test 7: Death cancels an attack
	enemy._reset_attack()
	enemy._start_windup()
	enemy.die()

	check(enemy.is_dead, "Enemy dies")
	check(enemy.melee_phase == READY, "Death resets attack phase")
	check(enemy.phase_timer == 0.0, "Death clears attack timer")

	enemy._physics_process(1.0)
	check(receiver.hits_received == 1, "Dead enemy cannot attack")

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
