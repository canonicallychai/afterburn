extends SceneTree

const STEP := 1.0 / 60.0
const PLAYER := preload("res://scenes/player/first_person_player.tscn")
const MELEE := preload("res://scenes/enemies/campaign_melee_enemy.tscn")
const GUNNER := preload("res://scenes/enemies/campaign_gunner.tscn")
const MELEE_SCRIPT := preload("res://scripts/enemies/campaign_melee_enemy.gd")

class ControlledPlayer:
	extends "res://scripts/player/first_person_player.gd"

	var hold_slide := false

	func _has_movement_control() -> bool:
		return true

	func _action_pressed(action: StringName) -> bool:
		return action == &"slide" and hold_slide

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func run() -> void:
	var floor_body := StaticBody3D.new()
	var floor_collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	floor_collision.shape = box
	floor_body.add_child(floor_collision)
	floor_body.position.y = -0.5
	root.add_child(floor_body)

	var player := PLAYER.instantiate() as CharacterBody3D
	player.set_script(ControlledPlayer)
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	await physics_frame
	await physics_frame
	player._physics_process(STEP)
	check(player.is_on_floor(), "Player starts grounded")

	await check_attacks(player, "Standing")

	player.velocity = Vector3.RIGHT * player.move_speed
	player.hold_slide = true
	player._physics_process(STEP)
	check(player.is_sliding and player.velocity.x > 0.1, "Moving player enters an active slide")
	check(is_equal_approx(player.collision.shape.height, player.slide_height), "Active slide lowers the collision capsule")
	check(player.camera.global_position.y - 0.35 > player.collision.global_position.y + player.slide_height * 0.5,
		"Camera still aims above the shortened capsule at slide entry")
	await check_attacks(player, "Active slide")

	player.hold_slide = false
	player._physics_process(STEP)
	player.velocity = Vector3.ZERO
	player.hold_slide = true
	player._physics_process(STEP)
	player._process(1.0)
	check(player.is_sliding and Vector2(player.velocity.x, player.velocity.z).is_zero_approx(),
		"Player can hold a stationary slide")
	check(is_equal_approx(player.collision.shape.height, player.slide_height), "Stationary slide retains the shortened capsule")
	await check_attacks(player, "Stationary slide")
	await check_attack_limits(player)

	player.hold_slide = false
	player._physics_process(STEP)
	check(not player.is_sliding and is_equal_approx(player.collision.shape.height, player.standing_height),
		"Releasing slide restores the standing capsule")
	check(player.camera_eye_height < player.standing_camera_height, "Camera is still low immediately after slide exit")
	await check_attacks(player, "Recently exited slide")

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)

func check_attacks(player: CharacterBody3D, posture: String) -> void:
	var receiver := player.get_node("CombatReceiver")
	var initial_health: float = receiver.health
	var melee = MELEE.instantiate()
	melee.position = player.global_position + Vector3(0, 0, 2)
	root.add_child(melee)
	melee.set_physics_process(false)
	await physics_frame
	await physics_frame
	melee._physics_process(STEP)
	check(melee.current_target == player, posture + ": melee acquires the player")
	check(melee.melee_phase == MELEE_SCRIPT.MeleePhase.WINDUP, posture + ": melee starts a swing")
	melee._update_melee(melee.windup_seconds + STEP)
	melee._update_melee(melee.cut_seconds * 0.5 + STEP)
	check(is_equal_approx(receiver.health, initial_health - melee.attack_damage), posture + ": melee damages the player")
	melee.queue_free()
	receiver.heal(initial_health)

	var gunner = GUNNER.instantiate()
	gunner.position = player.global_position + Vector3(0, 0, 10)
	root.add_child(gunner)
	gunner.set_physics_process(false)
	await physics_frame
	await physics_frame
	gunner._physics_process(STEP)
	check(gunner.current_target == player, posture + ": gunner acquires the player")
	check(gunner.has_clear_shot, posture + ": gunner has a clear shot")
	gunner._update_shooting(gunner.shot_interval)
	check(gunner.shots_fired == 1, posture + ": gunner fires")
	check(is_equal_approx(receiver.health, initial_health - gunner.shot_damage), posture + ": gunner damages the player")
	if posture == "Active slide":
		receiver.heal(initial_health)
		# Isolate the muzzle ray from the visibility check at slide entry.
		gunner.fire_at(player)
		check(is_equal_approx(receiver.health, initial_health - gunner.shot_damage), posture + ": muzzle ray damages the player")
	gunner.queue_free()
	receiver.heal(initial_health)

func check_attack_limits(player: CharacterBody3D) -> void:
	var receiver := player.get_node("CombatReceiver")
	var initial_health: float = receiver.health
	var melee = MELEE.instantiate()
	melee.position = player.global_position + Vector3(0, 0, 2)
	root.add_child(melee)
	melee.set_physics_process(false)
	var gunner = GUNNER.instantiate()
	gunner.position = player.global_position + Vector3(0, 0, 10)
	root.add_child(gunner)
	gunner.set_physics_process(false)
	await physics_frame
	await physics_frame

	var melee_range: float = melee.melee_range
	var shot_range: float = gunner.shot_range
	melee.melee_range = 1.0
	gunner.shot_range = 1.0
	melee._try_hit(player)
	gunner.fire_at(player)
	check(is_equal_approx(receiver.health, initial_health), "Slide: melee and shots respect attack range")
	melee.melee_range = melee_range
	gunner.shot_range = shot_range

	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 3, 0.3)
	wall_collision.shape = box
	wall.add_child(wall_collision)
	wall.position = player.global_position + Vector3(0, 1, 1)
	root.add_child(wall)
	await physics_frame
	await physics_frame

	check(not melee._has_line_of_sight(player) and not gunner._has_line_of_sight(player),
		"Slide: solid cover blocks both enemies' line of sight")
	melee._try_hit(player)
	gunner.fire_at(player)
	check(is_equal_approx(receiver.health, initial_health), "Slide: melee and shots cannot damage through cover")
	wall.queue_free()
	melee.queue_free()
	gunner.queue_free()
	await process_frame
