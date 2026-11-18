extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,message: String) -> void:
    if ok: print("PASS: ",message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var scene = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    for i in range(5): await process_frame
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    check(not p2.get_node("HUD").visible,"Hidden inset does not draw inactive HUD")
    scene.toggle_pov()
    check(p2.get_node("HUD").visible and p2.get_node("HUD").custom_viewport==scene.pov_view,"Inset receives second player's actual HUD")
    var routed := true
    for layer in p2.presentation_layers: routed = routed and layer.custom_viewport==scene.pov_view
    check(routed,"Weapon, target, damage, warning, postprocess, and impact layers route to inset")
    check(p2.get_node("Camera3D/ViewmodelRenderer").presentation_enabled,"Inset renders its owner's first-person weapon")
    check(not p2.controlled and not p2.get_node("Camera3D/WeaponHolder").is_processing_unhandled_input(),"Inset presentation does not grant input control")
    check(p1.get_node("HUD").custom_viewport==root,"Main HUD remains on main viewport")
    check(scene.pov_view.size==Vector2i(root.get_visible_rect().size),"Inset renders full HUD layout before downscaling")
    p2.get_node("Camera3D/ViewmodelRenderer").flash_kill()
    check(p2.get_node("Camera3D/ViewmodelRenderer").shot_blackout.custom_viewport==scene.pov_view,"Opponent kill flash stays inside inset")
    scene.switch_sides()
    check(p2.get_node("HUD").custom_viewport==root and p1.get_node("HUD").custom_viewport==scene.pov_view,"Swap routes both original HUDs to the correct views")
    check(p2.controlled and not p1.controlled,"Swap alone transfers input")
    scene.toggle_pov()
    check(not p1.get_node("HUD").visible and not p1.get_node("Camera3D/ViewmodelRenderer").presentation_enabled,"Hiding inset disables its HUD and weapon rendering")
    scene.free()
    quit(failures)
