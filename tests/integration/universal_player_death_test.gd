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
    var scene = load("res://scenes/testing/combat_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    await frames(5)
    var first = scene.get_node("Player")
    var second = load("res://scenes/player/first_person_player.tscn").instantiate()
    second.position = Vector3(7,0.05,0)
    scene.add_child(second)
    await frames(4)
    var combat1 = first.get_node("CombatReceiver")
    var combat2 = second.get_node("CombatReceiver")
    check(first.death_state.get_parent()==first and second.death_state.get_parent()==second,"Every ordinary player instance owns its death state")
    check(first.death_state!=second.death_state,"Player instances have independent death state components")
    combat1.receive_shot(first.camera.global_position+Vector3.BACK*5,150.0)
    check(combat1.health==0.0 and first.death_state.active,"Training player enters death instead of instantly refilling health")
    check(not second.death_state.active and combat2.health==150.0,"One player's death does not kill or tint another instance")
    check(first.death_overlay.visible and not second.death_overlay.visible and is_equal_approx(first.death_tint.color.a,0.5),"Shared death state owns the red overlay")
    check(not first._has_movement_control() and not first.get_node("Camera3D/WeaponHolder").is_processing_unhandled_input(),"Shared state disables movement and weapon input")
    combat1.heal(150.0)
    check(combat1.health==0.0,"Healing cannot bypass universal death state")
    await frames(130)
    check(first.ragdoll.active and first.ragdoll.bodies.size()==15 and combat1.health==0.0,"Training player uses the same physical ragdoll and five-second timer")
    second.death_state.enter()
    check(combat2.health==0.0 and second.death_state.active,"Shared state can also be entered directly by other game systems")
    check(second.death_state.remaining>first.death_state.remaining+1.0,"Death timers belong to individual instances")
    await frames(180)
    check(combat1.health==150.0 and not first.death_state.active and not first.death_overlay.visible,"Ordinary player respawns automatically after its own five seconds")
    check(combat2.health==0.0 and second.death_state.active,"Other player's later death continues independently")
    await frames(130)
    check(combat2.health==150.0 and not second.death_state.active,"Second instance independently respawns through shared lifecycle")
    check(first._has_movement_control()==(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED) and first.get_node("Camera3D/WeaponHolder").is_processing_unhandled_input(),"Shared respawn restores ordinary player input")
    scene.free()
    quit(failures)



