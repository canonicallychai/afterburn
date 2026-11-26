extends SceneTree
## Campaign enemies wear the 3D character: tinted per type, animated from their
## movement and attacks, flashing on hits, ragdolling on death, refusing to
## walk off ledges, and counting a fall out of the map as a defeat.

const ENEMY_BODY := preload("res://scripts/enemies/enemy_body.gd")
const PURSUER := preload("res://scenes/enemies/campaign_melee_enemy.tscn")
const GUNNER := preload("res://scenes/enemies/campaign_gunner.tscn")
var failures := 0


class FakeReceiver extends Node:
	var hits := 0
	var last_parry_point := Vector3.ZERO
	func receive_shot(_origin: Vector3, _amount: float, _attacker: Node = null) -> bool:
		hits += 1
		return false


func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func block(parent: Node, size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	parent.add_child(body)
	body.global_position = center

func fake_player(parent: Node, position: Vector3) -> StaticBody3D:
	var player := StaticBody3D.new()
	player.name = "FakePlayer"
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3.UP
	player.add_child(shape)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.position = Vector3.UP * 1.6
	player.add_child(camera)
	var receiver := FakeReceiver.new()
	receiver.name = "CombatReceiver"
	player.add_child(receiver)
	player.add_to_group("combat_player")
	parent.add_child(player)
	player.global_position = position
	return player

func spawn(scene: PackedScene, parent: Node, position: Vector3) -> Node:
	var enemy := scene.instantiate()
	parent.add_child(enemy)
	enemy.global_position = position
	return enemy

func tint_of(enemy: Node) -> Color:
	for mesh in enemy.body.avatar.model.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.get_surface_override_material(0) as BaseMaterial3D
		if material != null:
			return material.albedo_color
	return Color.WHITE

func run() -> void:
	root.get_node("AudioManager").automatic_music = false
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	block(arena, Vector3(60, 1, 60), Vector3(0, -0.5, 0))

	var pursuer: Node = spawn(PURSUER, arena, Vector3(-6, 0, 0))
	var gunner: Node = spawn(GUNNER, arena, Vector3(6, 0, 0))
	await frames(2)
	for enemy in [pursuer, gunner]:
		var avatar: Node3D = enemy.body.avatar
		check(is_instance_valid(avatar) and avatar.visible and not enemy.visual.visible, "%s shows the 3D character instead of the capsule" % enemy.name)
		check(avatar.model.find_children("*", "MeshInstance3D", true, false).all(func(mesh): return mesh.layers == 1), "%s's body renders on the world layer the player camera sees" % enemy.name)
	check(pursuer.body.avatar.team_tint == ENEMY_BODY.PURSUER_TINT and gunner.body.avatar.team_tint == ENEMY_BODY.GUNNER_TINT, "Pursuers and gunners wear their own colours")
	var red := tint_of(pursuer)
	var amber := tint_of(gunner)
	check(red.r > red.b and amber.g > red.g, "Tinted materials are red for pursuers and amber for gunners")
	check(not gunner.gun.visible and gunner.gun.get_node_or_null("Muzzle") != null, "The gunner's old revolver model is hidden but still provides the muzzle")
	check(pursuer.get_hit_feedback_meshes().size() > 1 and pursuer.get_hit_feedback_meshes()[0] != pursuer.visual, "Kill flashes outline the character's meshes, not the capsule")
	pursuer.queue_free()
	gunner.queue_free()
	await frames(2)

	var target := fake_player(arena, Vector3(0, 0, -12))
	var runner: Node = spawn(PURSUER, arena, Vector3(0, 0, 2))
	await frames(30)
	check(runner.ai_state == runner.AIState.PURSUING and runner.body.avatar.locomotion_weight > 0.3, "A pursuing enemy's body runs")
	var windup_seen := false
	var cut_time := -1.0
	for i in 240:
		await physics_frame
		await process_frame
		if runner.melee_phase == runner.MeleePhase.WINDUP and runner.body.swing_active:
			windup_seen = true
		if runner.melee_phase == runner.MeleePhase.CUT:
			await process_frame # The body updates in _process, after this physics step.
			cut_time = runner.body.swing_elapsed
			break
	check(windup_seen and cut_time >= 0.18 and cut_time <= 0.34, "The melee windup and cut drive the sword swing, landing in its cut window (%.2f s)" % cut_time)
	check(runner.body.avatar.sword_swing_active, "The body is mid-swing during the cut")
	runner.apply_damage(30.0, runner.global_position, Vector3.UP)
	check(is_equal_approx(runner.body.hit_feedback.health_fraction, 0.7), "A hit flashes the body's red health fill")
	runner.body.corpse_seconds = 0.3
	runner.apply_damage(100.0, runner.global_position, Vector3.UP)
	await frames(2)
	check(runner.is_dead and runner.body.ragdoll.active and runner.body.ragdoll.bodies.size() > 0, "A defeated enemy collapses into a ragdoll")
	check(not runner.body.avatar.katana_attachment.visible, "The dead body drops its sword")
	await create_timer(0.5).timeout
	check(not runner.body.avatar.visible and not runner.body.ragdoll.active, "The corpse is removed after its time is up")
	runner.queue_free()

	var shooter: Node = spawn(GUNNER, arena, Vector3(0, 0, 0))
	await frames(10)
	check(shooter.has_clear_shot and shooter.body.gun_active, "A gunner with a clear shot raises its revolver")
	var drawn := false
	for i in 150:
		await physics_frame
		await process_frame
		drawn = drawn or (shooter.body.avatar.gun_pose.attachment.visible and not shooter.body.avatar.katana_attachment.visible)
		if shooter.shots_fired > 0:
			break
	await frames(2)
	check(drawn and shooter.shots_fired == 1 and shooter.body.avatar.gun_pose.shot_count == 1, "The body draws, aims and fires in time with the real shot")
	check(target.get_node("CombatReceiver").hits >= 1, "The gunner's shot still lands from the muzzle")
	shooter.queue_free()
	target.queue_free()
	await frames(2)

	block(arena, Vector3(4, 1, 4), Vector3(40, 9.5, 0))
	block(arena, Vector3(4, 1, 4), Vector3(40, 9.5, -14))
	fake_player(arena, Vector3(40, 10, -14))
	var cautious: Node = spawn(PURSUER, arena, Vector3(40, 10, 0))
	await frames(90)
	check(cautious.ai_state == cautious.AIState.PURSUING and cautious.global_position.z > -2.0 and cautious.global_position.y > 9.0, "A pursuer stops at the ledge instead of walking off")
	var faller: Node = spawn(GUNNER, arena, Vector3(80, -25, 80))
	var fell := [false]
	faller.defeated.connect(func(_enemy): fell[0] = true)
	await frames(2)
	check(faller.is_dead and fell[0], "An enemy that falls out of the map counts as defeated")

	ENEMY_BODY.warm_up()
	var warmed := 0
	for key in ENEMY_BODY.AVATAR.tinted_materials:
		if key.ends_with(ENEMY_BODY.PURSUER_TINT.to_html()) or key.ends_with(ENEMY_BODY.GUNNER_TINT.to_html()):
			warmed += 1
	check(warmed > 0, "Level load can pre-build the tinted materials")
	arena.queue_free()
	await frames(2)
	root.get_node("AudioManager").automatic_music = true
	print("Enemy body failures: ", failures)
	quit(1 if failures else 0)
