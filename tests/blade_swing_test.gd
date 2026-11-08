extends SceneTree

var failures: int = 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func settle() -> void:
    await physics_frame
    await process_frame

func hit_slash_count() -> int:
    var count := 0
    for child in root.get_children():
        if child.get_script() == preload("res://scripts/weapons/blade_hit_slash.gd"):
            count += 1
    return count


func run() -> void:
    var player = load("res://scenes/player/first_person_player.tscn").instantiate()
    root.add_child(player)
    player.set_physics_process(false)
    player.set_process(false)
    var blade = player.get_node("Camera3D/BladeHolder")
    blade.set_process(false)
    blade.set_physics_process(false)
    var dummy = load("res://scenes/combat/training_dummy.tscn").instantiate()
    dummy.position = Vector3(0, 1.25, -2)
    root.add_child(dummy)
    dummy.set_process(false)
    await settle()
    check(InputMap.action_get_events("blade_swing")[0].button_index == MOUSE_BUTTON_LEFT, "Left click is mapped to blade swings")
    blade.request_swing()
    check(blade.swing_index == 0 and blade.swing_active, "First click selects swing one")
    var model = blade.get_node("Blade")
    check(model.blade_mesh != null and model.animation.current_animation == "swing/cut", "Attack plays the imported swing clip on the katana rig")
    var skeleton := model.rig.get_node("rig/Skeleton3D") as Skeleton3D
    var hand := skeleton.find_bone("DEF-hand.R")
    check(hand >= 0, "Swing rig retains its right-hand bone")
    model.sample_swing(0.1)
    skeleton.force_update_all_bone_transforms()
    var first_hand: Vector3 = model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(hand).origin))
    model.sample_swing(0.3)
    skeleton.force_update_all_bone_transforms()
    var later_hand: Vector3 = model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(hand).origin))
    check(first_hand.distance_to(later_hand) > 0.01, "Authored swing animates the hand through space")
    check(blade.transform.is_equal_approx(Transform3D.IDENTITY), "Legacy swing animation no longer moves the viewmodel holder")
    blade._process(0.219)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 150.0), "Wind-up does not deal premature damage")
    check(hit_slash_count() == 0, "Starting a swing does not spawn a slash effect")
    blade._process(0.002)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 125.0) and dummy.hit_count == 1, "Forward cut deals 25 damage")
    check(hit_slash_count() == 1, "Confirmed melee hit spawns one straight slash on the enemy")
    blade._physics_process(1.0 / 60.0)
    check(dummy.hit_count == 1, "A swing cannot repeatedly damage the same target")
    blade._process(0.279)
    check(not blade.swing_active and model.animation.current_animation == "return/recover", "Swing completion plays the return animation")
    model.animation.advance(model.return_clip.length + 0.001)
    check(model.animation.current_animation == model.idle_clip, "Return completes into idle")
    check(is_zero_approx(model.animation.current_animation_position), "Idle starts immediately on its first frame")
    blade.request_swing()
    check(blade.swing_index == 1, "Second click alternates to swing two")
    model.sample_swing(0.1)
    skeleton.force_update_all_bone_transforms()
    var mirrored_hand: Vector3 = model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(hand).origin))
    var mirrored_expected: Vector3 = model.rest_transform.origin + (first_hand - model.rest_transform.origin) * Vector3(-1, 1, 1)
    check(mirrored_hand.is_equal_approx(mirrored_expected), "Second swing mirrors the authored hand motion around the unchanged model origin")
    check(model.rig.position.is_equal_approx(model.rest_transform.origin), "Mirrored swing preserves the same model origin as idle")
    check(blade.transform.is_equal_approx(Transform3D.IDENTITY), "Second attack also leaves authored idle framing untouched")
    blade._process(0.5)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 100.0), "Second diagonal swing also deals 25 damage")
    check(not model.swinging and model.rig.transform.is_equal_approx(model.rest_transform), "Completed swing restores unmirrored idle framing")

    dummy._reset_dummy()
    dummy.position.z = -6
    await settle()
    blade.request_swing()
    blade._process(0.5)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 125.0), "Extended reach hits a target beyond the previous 4 m range")
    dummy._reset_dummy()
    dummy.position.z = -8
    await settle()
    var before_miss := hit_slash_count()
    blade.request_swing()
    blade._process(0.5)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 150.0), "Melee cannot hit beyond its short range")
    check(hit_slash_count() == before_miss, "Missed swing spawns no slash effect")
    dummy.position.z = 2
    await settle()
    blade.request_swing()
    blade._process(0.5)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 150.0), "Melee cannot hit targets behind the player")
    dummy.position.z = -2
    var wall := StaticBody3D.new()
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(3, 3, 0.2)
    collision.shape = shape
    wall.add_child(collision)
    wall.position = Vector3(0, 1.5, -0.9)
    root.add_child(wall)
    await settle()
    blade.request_swing()
    blade._process(0.5)
    blade._physics_process(1.0 / 60.0)
    check(is_equal_approx(dummy.health, 150.0), "Walls block melee damage")
    blade.request_swing()
    var first_index: int = blade.swing_index
    blade.request_swing()
    blade.request_swing()
    blade._process(0.5)
    check(blade.swing_active and blade.swing_index == 1 - first_index, "Buffered click chains into the opposite swing")
    blade._process(0.5)
    check(not blade.swing_active and not blade.queued_swing, "Buffer holds at most one follow-up swing")
    var gun = player.get_node("Camera3D/WeaponHolder")
    gun.set_process(false)
    gun.set_physics_process(false)
    blade.request_swing()
    blade._process(0.22)
    blade.request_swing()
    gun.start_sequence()
    check(not gun.sequence_active and blade.swing_active and blade.visible and blade.queued_swing, "Gun input is rejected during a swing without disrupting the combo")
    blade._process(0.5)
    blade._process(0.5)
    gun.start_sequence()
    check(gun.sequence_active and not blade.visible, "Gun can interrupt the return once the swing has finished")
    blade.request_swing()
    check(not blade.swing_active and not blade.queued_swing, "Gun blocks blade swings without buffering clicks")
    gun._process(gun.total_seconds)
    check(blade.visible and model.return_active, "Gun completion plays katana return")
    blade.request_swing()
    check(blade.swing_active, "Swinging is immediately available after gun ends")
    gun.start_sequence()
    check(not gun.sequence_active and blade.visible, "Gun stays blocked during another active swing")
    blade._process(0.5)
    gun.start_sequence()
    check(not gun.sequence_active, "Finishing a swing cannot bypass the gun cooldown")
    gun._process(model.return_clip.length)
    gun.start_sequence()
    check(not blade.visible and blade.gun_active, "Gun becomes available once the full fixed cooldown has elapsed")
    gun._process(gun.total_seconds)
    check(blade.visible and model.return_active, "Repeated gun use plays return")
    for i in range(30):
        model._advance_vertical_sway(18.0, false, 1.0 / 60.0)
    check(model.position.y < -0.04, "Viewmodel dips with damping during ascent")
    for i in range(45):
        model._advance_vertical_sway(-18.0, false, 1.0 / 60.0)
    check(model.position.y > 0.03, "Viewmodel lifts with damping during descent")
    for i in range(90):
        model._advance_vertical_sway(0.0, true, 1.0 / 60.0)
    check(absf(model.position.y) < 0.001, "Vertical sway settles smoothly after landing")
    model.play_idle()
    var idle_bones := {}
    for bone_rig: Skeleton3D in model.rig.find_children("*", "Skeleton3D", true, false):
        var poses: Array[Transform3D] = []
        for bone in bone_rig.get_bone_count():
            poses.append(bone_rig.get_bone_pose(bone))
        idle_bones[bone_rig] = poses
    for index in range(2):
        model.play_swing(index)
        model.sample_swing(0.5)
        model.play_return()
        model.animation.advance(model.return_clip.length + 0.001)
        var restored := true
        for bone_rig: Skeleton3D in idle_bones:
            for bone in bone_rig.get_bone_count():
                restored = restored and bone_rig.get_bone_pose(bone).is_equal_approx(idle_bones[bone_rig][bone])
        check(restored, "All bones match fresh idle after swing " + str(index) + ", including channels omitted by the clip")
    print("Blade swing failures: ", failures)
    quit(0 if failures == 0 else 1)
