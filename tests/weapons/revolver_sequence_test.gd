extends SceneTree

var shots: int = 0
var failures: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_physics_process(false)
    player.set_process(false)
    var weapon = player.get_node("Camera3D/WeaponHolder")
    weapon.add_ammo_charge(200.0) # Provision ammo for this weapon scenario.
    weapon.set_process(false)
    weapon.shot_fired.connect(func(): shots += 1)
    var camera = player.get_node("Camera3D")
    var model = weapon.get_node("Revolver")
    check(model.gun.get_parent() is BoneAttachment3D and model.attachment.bone_name == &"hand_tweak.R", "Included GLB gun retains its exported bone attachment")
    check(not model.has_node("Gun") and model.rig.find_children("*", "MeshInstance3D", true, false).size() == 3, "Only imported gun, arms and gloves are present without a duplicate revolver")
    check(model.muzzle.get_parent() == model.gun and is_equal_approx(model.muzzle.position.z, model.gun.get_aabb().end.z), "Muzzle effects are anchored to imported barrel tip")
    model.sample(1.0)
    var skeleton_in_camera: Transform3D = camera.global_transform.affine_inverse() * model.skeleton.global_transform
    var left_rest: Vector3 = model.skeleton.get_bone_global_rest(model.skeleton.find_bone("DEF-upper_arm.L")).origin
    var right_rest: Vector3 = model.skeleton.get_bone_global_rest(model.skeleton.find_bone("DEF-upper_arm.R")).origin
    var arm_center: Vector3 = skeleton_in_camera * ((left_rest + right_rest) * 0.5)
    check(arm_center.is_equal_approx(model.arm_center_position), "Camera framing is centered between both arm roots")
    check((skeleton_in_camera * right_rest).x > (skeleton_in_camera * left_rest).x, "Rig's right arm stays on right side of view")
    var gun_in_camera: Transform3D = camera.global_transform.affine_inverse() * model.gun.global_transform
    check(gun_in_camera.basis.z.normalized().dot(Vector3.FORWARD) > 0.8, "Gun continues facing away from camera with natural wrist angle")
    model.sample(0.0)
    var grip_offset: Transform3D = model.gun.transform
    var renderer = camera.get_node("ViewmodelRenderer")
    check(renderer.view.transparent_bg and renderer.view.world_3d == camera.get_world_3d(), "Viewmodel has a transparent overlay viewport sharing world lighting")
    check((camera.cull_mask & renderer.VIEWMODEL_LAYER) == 0 and renderer.view_camera.cull_mask == (renderer.VIEWMODEL_LAYER | renderer.COMBAT_PARTICLE_LAYER), "World and viewmodel cameras render separate geometry layers")
    check(model.gun.layers == renderer.VIEWMODEL_LAYER and (weapon.muzzle_flash.layers & renderer.VIEWMODEL_LAYER) != 0, "Gun and muzzle flash render above world geometry")
    check(player.get_node("Camera3D/BladeHolder/Blade").blade_mesh.layers == renderer.VIEWMODEL_LAYER, "Blade also uses the first-person overlay")
    renderer._process(0.0)
    check(renderer.view_camera.global_transform.is_equal_approx(camera.global_transform) and is_equal_approx(renderer.view_camera.fov, camera.fov), "Overlay camera matches gameplay camera pose and FOV")
    var starting_fov: float = camera.fov
    check(not weapon.visible and not weapon.sequence_active, "Weapon starts hidden")
    check(InputMap.action_get_events("use_revolver")[0].physical_keycode == KEY_Q, "Q is bound to revolver")
    weapon.start_sequence()
    weapon._process(0.25)
    var elapsed: float = weapon.sequence_elapsed
    weapon.start_sequence()
    check(is_equal_approx(weapon.sequence_elapsed, elapsed), "Repeated presses cannot restart an active sequence")
    weapon._process(0.25)
    check(weapon.visible and is_equal_approx(model.clip_time, 0.5), "First half-second uses the authored draw animation")
    var aim_transform: Transform3D = weapon.transform
    weapon._process(0.49)
    check(weapon.transform.is_equal_approx(aim_transform) and shots == 0 and is_equal_approx(model.clip_time, 0.99), "Authored arm animation continues during aiming without procedural root movement")
    weapon._process(0.04)
    check(shots == 1 and model.clip_time > 1.0, "Shot cue fires once as authored recoil begins")
    weapon._process(0.3)
    check(model.clip_time > 1.3 and model.gun.transform.is_equal_approx(grip_offset), "Authored recovery keeps gun rigidly attached to hand")
    var muzzle_before: Vector3 = weapon.muzzle.global_position
    model.sample(0.1)
    check(not weapon.muzzle.global_position.is_equal_approx(muzzle_before), "Muzzle follows skeletal animation through the grip attachment")
    weapon._process(0.17)
    check(weapon.sequence_active and not player.get_node("Camera3D/BladeHolder").visible, "Gun and blade lock stay active through 1.5 seconds")
    weapon._process(weapon.total_seconds - weapon.sequence_elapsed)
    weapon._process(weapon.get_node("../BladeHolder/Blade").return_clip.length)
    check(is_equal_approx(model.clip_time, model.get_duration()) and player.get_node("Camera3D/BladeHolder").visible, "Full gun clip finishes before blade idle pops in")
    check(not weapon.visible and not weapon.sequence_active, "Gun is hidden at the end of full imported clip")
    check(is_equal_approx(camera.fov, starting_fov), "Weapon sequence never zooms the camera")
    weapon._process(player.get_node("Camera3D/BladeHolder/Blade").return_clip.length)
    weapon.start_sequence()
    weapon._process(weapon.total_seconds)
    check(shots == 2 and not weapon.visible, "Sequence can replay and handles a large frame step")
    print("Revolver sequence failures: ", failures)
    quit(0 if failures == 0 else 1)
