extends SceneTree

const BASE_SCENE := "res://scenes/enemies/campaign_enemy.tscn"
const PURSUER_SCENE := "res://scenes/enemies/campaign_melee_enemy.tscn"
const GUNNER_SCENE := "res://scenes/enemies/campaign_gunner.tscn"
const SAPPER_AVATAR := preload("res://scripts/enemies/sapper_avatar.gd")
const ALIEN_AVATAR := preload("res://scripts/enemies/alien_avatar.gd")
const STEP := 1.0 / 60.0

# MeleePhase values from campaign_melee_enemy.gd.
const READY := 0
const WINDUP := 1

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func spawn(path: String, use_model: bool = true):
	var enemy = load(path).instantiate()
	enemy.use_enemy_model = use_model
	root.add_child(enemy)
	return enemy


# Runs one animation frame the way the enemy does, with chosen motion.
func drive(enemy, local_velocity: Vector3, frames: int = 1) -> void:
	var avatar = enemy.avatar
	for i in range(frames):
		avatar.update_turn_in_place(enemy.global_rotation.y, local_velocity.length(), true, false, true, STEP)
		avatar.update_locomotion(local_velocity, true, false, STEP, true, false, Vector3.ZERO)
		enemy._update_avatar_actions(STEP)
		avatar.update_aim(enemy._avatar_aim_pitch(), enemy.global_basis.x, STEP)


func model_bounds(avatar) -> AABB:
	var result := AABB()
	var first := true
	for part in avatar.parts:
		var box: AABB = avatar.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func test_base_enemy() -> void:
	var enemy = spawn(BASE_SCENE)
	check(enemy.avatar == null, "Plain enemy keeps the capsule")
	check(enemy.visual.mesh is CapsuleMesh, "Plain enemy capsule still draws")
	var feedback: Array = enemy.get_hit_feedback_meshes()
	check(feedback.size() == 1 and feedback[0] == enemy.visual, "Plain enemy hit feedback uses the capsule")
	enemy.free()


func test_opt_out() -> void:
	var enemy = spawn(PURSUER_SCENE, false)
	check(enemy.avatar == null, "Turning the model off keeps the capsule")
	check(enemy.visual.mesh is CapsuleMesh, "Opted-out Pursuer still draws its capsule")
	enemy.free()


func test_pursuer() -> void:
	var enemy = spawn(PURSUER_SCENE)
	var avatar = enemy.avatar

	check(avatar != null and avatar.get_script() == SAPPER_AVATAR, "Pursuer is the crawling Sapper Bot")
	check(enemy.visual.mesh == null, "Pursuer capsule stops drawing")
	check(avatar.parts.size() == 6 and avatar.legs.size() == 4, "Sapper has a head, base and four legs")

	# Spawn: starts crouched, rises to full height.
	var crouched: float = avatar.body.position.y
	drive(enemy, Vector3.ZERO, 60)
	var standing: float = avatar.body.position.y
	check(standing > crouched + 0.2, "Sapper rises out of a crouch when it spawns")

	var bounds := model_bounds(avatar)
	check(bounds.position.y > -0.05, "Sapper stands on the floor")
	check(bounds.end.y > 0.9 and bounds.end.y < 1.2, "Sapper is about hip-to-belly height (%.2f m)" % bounds.end.y)

	# Hitbox, health bar and attack shrink to the robot.
	var capsule := enemy.collision.shape as CapsuleShape3D
	var height: float = avatar.get_model_height()
	check(absf(capsule.height - (height + 0.1)) < 0.01, "Hitbox is sized to the Sapper (%.2f m)" % capsule.height)
	check(is_equal_approx(enemy.collision.position.y, capsule.height * 0.5), "Hitbox sits on the floor")
	# The bar places itself each frame, so check where it ends up.
	enemy.health_bar._process(0.0)
	check(enemy.health_bar.global_position.y - enemy.global_position.y < 1.6, "Health bar floats just above the Sapper")
	check(enemy.attack_height < 1.0, "Slam comes from the Sapper's height")

	var gunner = spawn(GUNNER_SCENE)
	check(gunner.collision.shape != enemy.collision.shape, "Resizing the Sapper leaves other enemies' hitboxes alone")
	check(is_equal_approx((gunner.collision.shape as CapsuleShape3D).height, 2.1), "Gunner keeps its 2.1 m hitbox")
	gunner.free()

	# Crawl: chasing drops the body low and moves the legs in a trot.
	var rest_legs: Array[Basis] = []
	for leg in avatar.legs:
		rest_legs.append(leg.transform.basis)
	drive(enemy, Vector3(0, 0, -6), 40)
	check(avatar.gait_weight > 0.8, "Chasing switches to the crawl gait")
	check(avatar.body.position.y < standing - 0.05, "Sapper scuttles low while chasing")
	var legs_moved := false
	for i in range(avatar.legs.size()):
		legs_moved = legs_moved or not avatar.legs[i].transform.basis.is_equal_approx(rest_legs[i])
	check(legs_moved, "Legs step while crawling")

	drive(enemy, Vector3.ZERO, 90)
	check(avatar.gait_weight < 0.1, "Stopping settles the legs")
	var idle_height: float = avatar.body.position.y

	# Windup rears up and heats the lights; the slam comes down.
	var idle_glow: float = avatar.material.emission_energy_multiplier
	enemy.melee_phase = WINDUP
	enemy.phase_timer = enemy.windup_seconds * 0.1
	drive(enemy, Vector3.ZERO, 12)
	check(avatar.swing_active, "Windup drives the attack animation")
	check(avatar.body.position.y > idle_height + 0.03, "Sapper rears up during the windup")
	check(avatar.tell > 0.8, "Late windup sets the attack tell")
	check(avatar.material.emission_energy_multiplier > idle_glow * 3.0, "Lights flare during the windup")

	enemy.melee_phase = READY
	enemy.phase_timer = 0.0
	drive(enemy, Vector3.ZERO, 30)
	check(is_zero_approx(avatar.tell) and not avatar.swing_active, "Lights and pose settle after the attack")

	# Each robot has its own material so tells do not leak between them.
	var other = spawn(PURSUER_SCENE)
	check(other.avatar.material != avatar.material, "Each Sapper flares its own lights")
	other.free()

	# Hit reaction.
	enemy.apply_damage(10.0, enemy.global_position + Vector3(0, 1, -1), Vector3.UP)
	check(avatar.flinch_amount > 0.9, "Getting hit makes the Sapper flinch")

	var feedback: Array = enemy.get_hit_feedback_meshes()
	check(feedback.size() == 6, "Hit feedback uses all six Sapper parts")

	# Death: the robot breaks into tumbling parts.
	var debris_before := get_nodes_in_group("sapper_debris").size()
	enemy.die()
	var debris := get_nodes_in_group("sapper_debris")
	check(debris.size() - debris_before == 6, "Death breaks the Sapper into six pieces")
	check(not avatar.visible, "Dead Sapper body is hidden")
	var debris_ok := true
	for piece in debris:
		debris_ok = debris_ok and piece.collision_layer == 0
	check(debris_ok, "Debris never blocks shots or movement")
	enemy.free()


func test_gunner() -> void:
	var enemy = spawn(GUNNER_SCENE)
	var avatar = enemy.avatar

	check(avatar != null and avatar.get_script() == ALIEN_AVATAR, "Gunner is the rigged alien")
	check(avatar.skeleton != null and avatar.player != null, "Alien has a skeleton and animations")
	var clips_ok := true
	for clip in ["idle", "run", "fire", "hit", "death", "aim"]:
		clips_ok = clips_ok and avatar.player.has_animation(clip)
	check(clips_ok, "Alien has idle, run, fire, hit, death and aim clips")

	# Game-sized: the Mixamo body was ~46k triangles and the rifle ~317k.
	var triangles := 0
	for mesh in [avatar.body_mesh, avatar.rifle]:
		triangles += mesh.mesh.get_faces().size() / 3
	check(triangles < 25000, "Alien and rifle are simplified for the game (%d triangles)" % triangles)

	# Skinned mesh bounds are stored in skeleton units, so measure the bones.
	var skeleton: Skeleton3D = avatar.skeleton
	var head_top: Vector3 = avatar.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_HeadTop_End")).origin)
	var toe: Vector3 = avatar.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_LeftToe_End")).origin)
	check(absf(toe.y) < 0.15, "Alien stands on the floor")
	check(head_top.y > 1.7 and head_top.y < 2.1, "Alien fits inside the 2.1 m capsule (%.2f m)" % head_top.y)
	check(not enemy.gun.visible, "Old floating gun is hidden")

	# The rifle is held in both hands: grip at the right wrist, barrel running
	# through the left. Checked in the idle and the aiming stance.
	var bone_at := func(bone_name: String) -> Vector3:
		return avatar.skeleton.global_transform * avatar.skeleton.get_bone_global_pose(avatar.skeleton.find_bone(bone_name)).origin
	var off_barrel := func(point: Vector3) -> float:
		var rifle_xform: Transform3D = avatar.skeleton.global_transform * avatar.rifle.transform
		var along: Vector3 = (rifle_xform.basis * Vector3.FORWARD).normalized()
		var offset: Vector3 = point - rifle_xform.origin
		return (offset - along * offset.dot(along)).length()

	for stance in ["idle", "aim"]:
		avatar.set_aiming(stance == "aim")
		for i in range(40):
			avatar.update_aim(0.0, enemy.global_basis.x, STEP)
		var rifle_centre: Vector3 = avatar.skeleton.global_transform * avatar.rifle.transform.origin
		check(rifle_centre.distance_to(bone_at.call("mixamorig_RightHand")) < 0.35, "Rifle sits at the right hand (%s)" % stance)
		check(off_barrel.call(bone_at.call("mixamorig_LeftHand")) < 0.12, "Left hand holds the rifle (%s)" % stance)

	# In the aiming stance the barrel points where the alien faces (-Z).
	var rifle_basis: Basis = (avatar.skeleton.global_transform * avatar.rifle.transform).basis
	var barrel: Vector3 = (avatar.global_basis.inverse() * (rifle_basis * Vector3.FORWARD)).normalized()
	check(barrel.dot(Vector3.FORWARD) > 0.97, "Aimed rifle points straight where the alien faces (%s)" % barrel)
	avatar.set_aiming(false)

	# Animation states.
	drive(enemy, Vector3.ZERO, 5)
	check(avatar.state == "idle", "Alien idles without a target")
	avatar.set_aiming(true)
	avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	check(avatar.state == "aim", "Alien raises its rifle when it has a target")
	# Measure the barrel tip: it sits furthest from the spine, so it moves
	# most when the upper body tilts.
	var tip_height := func() -> float:
		return (avatar.skeleton.global_transform * avatar.rifle.transform * avatar.muzzle.position).y
	for i in range(20):
		avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	var level_tip: float = tip_height.call()
	for i in range(40):
		avatar.update_aim(deg_to_rad(30.0), enemy.global_basis.x, STEP)
	var raised_tip: float = tip_height.call()
	check(raised_tip > level_tip + 0.1, "Aiming up tilts the rifle up (tip %.2f -> %.2f m)" % [level_tip, raised_tip])
	for i in range(40):
		avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	avatar.update_locomotion(Vector3(0, 0, -6), true, false, STEP)
	avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	check(avatar.state == "run" and avatar.player.speed_scale > 1.0, "Moving plays the run clip at a matching speed")
	avatar.update_locomotion(Vector3.ZERO, true, false, STEP)
	avatar.update_aim(0.0, enemy.global_basis.x, STEP)

	# Shots leave the alien's rifle, which points forward (-Z).
	enemy._sync_gun_to_avatar()
	var muzzle: Node3D = enemy.gun.get_node("Muzzle")
	check(
		muzzle.global_position.distance_to(avatar.get_muzzle_global_position()) < 0.001,
		"Shot origin follows the alien's rifle"
	)
	check(avatar.to_local(avatar.get_muzzle_global_position()).z < -0.3, "Rifle muzzle points forward")

	# Tell: the rifle's red parts and muzzle light glow just before a shot.
	var idle_glow: float = avatar.glow_material.emission_energy_multiplier
	enemy.has_clear_shot = true
	enemy.shot_elapsed = enemy.shot_interval - 0.01
	enemy._update_avatar_actions(STEP)
	avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	check(avatar.tell > 0.8, "Alien glows right before firing")
	check(avatar.glow_material.emission_energy_multiplier > idle_glow * 3.0, "Rifle lights flare before the shot")
	check(avatar.muzzle_light.light_energy > 1.0, "Muzzle light warns of the shot")

	# The shot itself: the firing clip, recoil and a muzzle flash.
	avatar.set_aiming(true)
	avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	enemy.since_shot = 0.0
	enemy._update_avatar_actions(STEP)
	check(avatar.shots == 1, "Firing triggers the rifle's shot effects once")
	check(avatar.state == "fire", "Firing plays the firing clip")
	avatar.update_aim(0.0, enemy.global_basis.x, STEP)
	check(avatar.recoil > 0.5, "Rifle kicks back when it fires")

	enemy.has_clear_shot = false
	enemy.shot_elapsed = 0.0
	enemy.since_shot = 99.0
	enemy._update_avatar_actions(STEP)
	check(is_zero_approx(avatar.tell), "Alien without a shot stays calm")

	enemy.apply_damage(10.0, enemy.global_position + Vector3(1, 1, 0), Vector3.UP)
	check(avatar.state == "hit" and avatar.flinch_amount > 0.9, "Getting hit plays the hit reaction")

	var feedback: Array = enemy.get_hit_feedback_meshes()
	check(feedback.size() == 2, "Hit feedback uses the alien and its rifle")

	# Death plays out, then the body sinks away.
	enemy.die()
	check(avatar.dead and avatar.state == "death", "Death plays the death clip")
	check(avatar.visible, "Body stays visible while it falls")
	var death_length: float = avatar.player.get_animation("death").length
	var elapsed := 0.0
	while elapsed < death_length + avatar.corpse_seconds + 1.2:
		avatar._process(0.1)
		elapsed += 0.1
	check(not avatar.visible, "Body sinks away after the death clip")
	enemy.free()


func run() -> void:
	test_base_enemy()
	test_opt_out()
	test_pursuer()
	test_gunner()

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
