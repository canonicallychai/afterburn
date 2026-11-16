extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,message: String) -> void:
    if ok: print("PASS: ",message)
    else:
        failures += 1
        push_error(message)
func frames(count: int) -> void:
    for i in range(count):
        await physics_frame
        await process_frame
func run() -> void:
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    await frames(5)
    scene.toggle_pov()
    var player = scene.players[0]
    var other = scene.players[1]
    for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
        var punch: Vector3 = player.death_state.knockback_velocity_from(player.global_position+direction*5.0+Vector3.UP*2.0)
        check(punch.dot(-direction)>6.0 and punch.y>0.0,"Killing hit punches away from source %s" % direction)
    var camera_start: Vector3 = player.camera.global_position
    player.receive_attack(other.camera.global_position,150.0,other)
    check(player.health==0.0 and player.ragdoll.active and player.avatar.visible,"Lethal hit leaves visible ragdoll character")
    check(is_equal_approx(player.respawn_remaining,5.0) and is_equal_approx(scene.round_remaining,5.0),"Death and round wait last five seconds")
    check(player.death_overlay.visible and player.death_overlay.custom_viewport==root and is_equal_approx(player.death_tint.color.a,0.5),"Dead player's view receives fifty-percent red overlay")
    check(not other.death_overlay.visible,"Surviving player's view stays untinted")
    check(not player.get_node("Camera3D/ViewmodelRenderer").presentation_enabled,"First-person weapon is hidden during death")
    await frames(120)
    check(player.ragdoll.bodies.size()==15,"Ragdoll simulates linked torso, head, arms, hands, legs, and feet")
    player._process(0.0)
    var camera_pose: Transform3D = player.ragdoll.death_camera_transform()
    check(player.camera.global_transform.is_equal_approx(camera_pose),"Death camera follows physical head position and rotation")
    print("head camera height ",player.camera.global_position.y," start ",camera_start.y)
    check(player.camera.global_position.y<camera_start.y-0.5,"Ragdoll and attached camera fall toward floor")
    check(scene.phase==scene.MatchPhase.ROUND_OVER and player.health==0.0,"Death state does not reset after old two-second delay")
    scene.switch_sides()
    check(player.death_overlay.custom_viewport==scene.pov_view and player.death_overlay.visible,"Dead player's red overlay follows inset routing")
    var finite := true
    for body in player.ragdoll.bodies.values(): finite = finite and body.global_position.is_finite() and body.global_position.length()<30.0
    check(finite,"Ragdoll remains finite and inside the arena")
    await frames(195)
    check(scene.phase==scene.MatchPhase.ACTIVE and player.health==150.0,"Five-second death state advances to next round")
    check(not player.ragdoll.active and player.ragdoll.bodies.is_empty(),"Respawn removes ragdoll physics")
    check(not player.death_overlay.visible and player.avatar.visible,"Respawn clears tint and restores live model")
    player.receive_attack(other.camera.global_position,150.0,other)
    scene.reset_round()
    await frames(2)
    check(not player.ragdoll.active and scene.find_children("DeathRagdoll","Node3D",false,false).is_empty(),"Immediate round reset cancels deferred ragdoll creation")
    scene.free()
    quit(failures)



