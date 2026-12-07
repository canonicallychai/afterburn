extends SceneTree
## Renders the campaign enemies (Sapper Bot Pursuer, alien Gunner) inside
## campaign level 2's real lighting. Run with a window (not --headless):
##   godot --path . --script tools/previews/preview_enemies.gd
## Writes artifacts/captures/enemy-*.png.

const LEVEL := "res://scenes/campaign/campaign_level_2.tscn"
const PURSUER := preload("res://scenes/enemies/campaign_melee_enemy.tscn")
const GUNNER := preload("res://scenes/enemies/campaign_gunner.tscn")
const STEP := 1.0 / 60.0

# MeleePhase values from campaign_melee_enemy.gd.
const READY := 0
const WINDUP := 1
const CUT := 2

var camera: Camera3D
var pursuer
var gunner
var pursuer_velocity := Vector3.ZERO


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
	root.size = Vector2i(1280, 720)

	change_scene_to_file(LEVEL)
	await _frames(6)

	var level := current_scene
	var player := level.get_node_or_null("CampaignPlayer")
	if player != null:
		player.free()

	camera = Camera3D.new()
	level.add_child(camera)
	camera.make_current()

	pursuer = PURSUER.instantiate()
	gunner = GUNNER.instantiate()
	level.add_child(pursuer)
	level.add_child(gunner)

	# Floating health bars follow the player camera, which this preview removes.
	pursuer.health_bar.hide()
	gunner.health_bar.hide()

	_place(pursuer, Vector3(-3.2, 0.0, -1.0), Vector3(-7.0, 0.0, -0.4))
	_place(gunner, Vector3(-3.2, 0.0, 1.0), Vector3(-7.0, 0.0, 0.4))
	await _settle()

	# Idle.
	_aim(Vector3(-6.6, 1.5, 0.0), Vector3(-3.2, 0.95, 0.0), 55.0)
	await _hold(idle_state, 60)
	await _capture("enemy-idle.png")

	# Attack tells: Sapper rearing in its windup, Gunner about to fire.
	await _hold(tell_state, 14)
	await _capture("enemy-tell.png")

	# Sapper slam at the hit moment.
	await _hold(slam_state, 6)
	await _capture("enemy-slam.png")

	# Sapper crawling, seen from the side.
	await _hold(idle_state, 30)
	pursuer_velocity = Vector3(0, 0, -6)
	_aim(Vector3(-3.2, 0.8, -3.6), Vector3(-3.2, 0.45, -1.0), 50.0)
	await _hold(idle_state, 40)
	await _capture("enemy-crawl.png")
	pursuer_velocity = Vector3.ZERO

	# Back three-quarter view of the Gunner's cape.
	_aim(Vector3(-1.6, 1.7, 2.8), Vector3(-3.2, 1.1, 1.0), 50.0)
	await _hold(idle_state, 40)
	await _capture("enemy-back.png")

	# Distance check, about 13 m away down the room.
	pursuer.set_physics_process(true)
	gunner.set_physics_process(true)
	_place(pursuer, Vector3(6.5, 0.0, -0.9), Vector3(-6.4, 0.0, -0.3))
	_place(gunner, Vector3(6.5, 0.0, 0.9), Vector3(-6.4, 0.0, 0.3))
	await _settle()
	_aim(Vector3(-6.4, 1.6, 0.0), Vector3(6.5, 1.0, 0.0), 70.0)
	await _hold(idle_state, 20)
	await _capture("enemy-far.png")

	quit()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _place(enemy: Node3D, position: Vector3, facing: Vector3) -> void:
	enemy.global_position = position
	var toward := facing - position
	toward.y = 0.0
	enemy.look_at(position + toward, Vector3.UP)


# Let gravity put both enemies on the floor (and the Sapper finish rising),
# then take over their animation.
func _settle() -> void:
	for i in range(60):
		await physics_frame
	pursuer.set_physics_process(false)
	gunner.set_physics_process(false)


func _aim(from: Vector3, at: Vector3, fov: float) -> void:
	camera.global_position = from
	camera.look_at(at, Vector3.UP)
	camera.fov = fov


func idle_state() -> void:
	pursuer.melee_phase = READY
	pursuer.phase_timer = 0.0
	gunner.has_clear_shot = false
	gunner.shot_elapsed = 0.0


func tell_state() -> void:
	pursuer.melee_phase = WINDUP
	pursuer.phase_timer = pursuer.windup_seconds * 0.15
	gunner.has_clear_shot = true
	gunner.shot_elapsed = gunner.shot_interval - 0.04


func slam_state() -> void:
	pursuer.melee_phase = CUT
	pursuer.phase_timer = pursuer.cut_seconds * 0.35
	gunner.has_clear_shot = false
	gunner.shot_elapsed = 0.0


func _hold(state: Callable, frames: int) -> void:
	for i in range(frames):
		state.call()
		for enemy in [pursuer, gunner]:
			var velocity: Vector3 = pursuer_velocity if enemy == pursuer else Vector3.ZERO
			var avatar = enemy.avatar
			avatar.update_turn_in_place(enemy.global_rotation.y, velocity.length(), true, false, true, STEP)
			avatar.update_locomotion(velocity, true, false, STEP, true, false, Vector3.ZERO)
			enemy._update_avatar_actions(STEP)
			avatar.update_aim(enemy._avatar_aim_pitch(), enemy.global_basis.x, STEP)
		await process_frame


func _capture(file_name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/captures/" + file_name)
	print("Saved ", file_name)
