extends SceneTree
class ThreatWeapon extends Node3D:
    var sequence_active := true
    func warning_active() -> bool: return sequence_active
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
    for i in range(4): await process_frame
    paused = true
    var p1 = scene.players[0]
    var p2 = scene.players[1]
    var indicator = p1.combat.gun_sequence_indicator
    var weapon = p2.get_node("Camera3D/WeaponHolder")
    weapon.add_ammo_charge(200.0)
    p1.get_node("Camera3D/WeaponHolder").add_ammo_charge(200.0)
    p1.camera.global_rotation = Vector3.ZERO
    check(indicator.threat_spans().is_empty(),"No white arcs without active enemy gun sequence")
    weapon.start_sequence()
    var spans: Array = indicator.threat_spans()
    check(spans.size()==1 and spans[0]["opacity"]==1.0,"Enemy Q immediately shows a small opaque white warning")
    check(spans[0]["glow"]==1.0,"Initial fill immediately pulses white glow")
    indicator._update_glow(spans,indicator.ring_geometry())
    check(indicator.glow.visible,"Initial fill shows glow layer")
    indicator._process(indicator.initial_glow_seconds)
    check(indicator.threat_spans()[0]["glow"]==0.0,"Initial glow ends after a brief pulse")
    check(is_equal_approx(spans[0]["fill"],indicator.initial_fill),"Warning starts with a tiny immediate fill")
    check(absf(wrapf(spans[0]["angle"]+PI*0.5,-PI,PI))<0.01,"Front enemy appears at top of ring")
    p2.global_position = p1.global_position + Vector3.RIGHT*10
    check(absf(indicator.threat_spans()[0]["angle"])<0.01,"Warning tracks enemy movement to the right")
    p1.camera.global_rotation.y = -PI*0.5
    check(absf(wrapf(indicator.threat_spans()[0]["angle"]+PI*0.5,-PI,PI))<0.01,"Warning tracks observer camera rotation")
    p1.get_node("Camera3D/WeaponHolder").start_sequence()
    check(indicator.threat_spans().size()==1,"Observer's own gun never produces a warning")
    check(p2.combat.gun_sequence_indicator.threat_spans().size()==1,"Both players detect their respective opponent")
    var extra := Node3D.new()
    scene.add_child(extra)
    # A custom enemy does not need the player group or a particular node layout.
    var camera := Camera3D.new()
    camera.name = "Camera3D"
    extra.add_child(camera)
    var gun := ThreatWeapon.new()
    gun.name = "WeaponHolder"
    extra.add_child(gun)
    extra.add_child(load("res://scripts/combat/gun_threat_source.gd").new(extra,Callable(gun,"warning_active")))
    check(indicator.threat_spans().size()==2,"Multiple gun users share one white ring")
    extra.free()
    indicator._process(indicator.close_seconds+0.01)
    var dummy = load("res://scenes/combat/parry_dummy.tscn").instantiate()
    scene.add_child(dummy)
    check(indicator.threat_spans().size()==1,"Dormant shooting dummy does not warn")
    dummy.apply_melee_hit(0.0,Vector3.ZERO,Vector3.UP)
    check(indicator.threat_spans().size()==2,"Activated gunslinger dummy immediately warns")
    dummy.shot_elapsed = dummy.shot_interval*0.5
    var dummy_fill := 0.0
    for span in indicator.threat_spans():
        if span["source_id"] == dummy.get_instance_id(): dummy_fill = span["fill"]
    check(is_equal_approx(dummy_fill,indicator.sequence_fill(dummy.shot_elapsed/(dummy.shot_interval-indicator.full_fill_lead_seconds))),"Dummy warning uses its actual shot-cycle timer")
    dummy.shots_fired += 1
    dummy.shot_elapsed = 0.0
    indicator.threat_spans()
    check(not indicator.closing_cycles.is_empty(),"Repeated dummy shot closes the previous cycle while starting the next")
    indicator._process(indicator.close_seconds+0.01)
    dummy.apply_melee_hit(0.0,Vector3.ZERO,Vector3.UP)
    indicator._process(indicator.close_seconds+0.01)
    check(indicator.threat_spans().size()==1,"Deactivated dummy closes its warning quickly")
    dummy.firing = true
    indicator.threat_spans()
    dummy.health = 0.0
    indicator._process(indicator.close_seconds+0.01)
    check(indicator.threat_spans().size()==1,"Dead shooting dummy does not warn")
    dummy.free()
    var geometry: Dictionary = indicator.ring_geometry()
    check(is_equal_approx(geometry["radius"]-indicator.bar_width*0.5-geometry["damage_outer_edge"],indicator.ring_gap),"White ring is separated from damage bars by a fixed gap")
    check(indicator.bar_width<indicator.damage_indicator.bar_width and indicator.half_span_degrees<indicator.damage_indicator.half_span_degrees,"White arcs are thinner and shorter than damage arcs")
    weapon.sequence_elapsed = weapon.total_seconds*0.5
    var middle: float = indicator.threat_spans()[0]["fill"]
    check(middle>0.5 and middle<1.0,"Warning eases toward full size using actual sequence time")
    var shot_time: float = weapon.DRAW_SECONDS+weapon.HOLD_SECONDS
    weapon.sequence_elapsed = shot_time-indicator.full_fill_lead_seconds-1.0/60.0
    check(indicator.threat_spans()[0]["fill"]<1.0,"Warning still grows before the pre-shot deadline")
    weapon.sequence_elapsed = shot_time-indicator.full_fill_lead_seconds
    check(is_equal_approx(indicator.threat_spans()[0]["fill"],1.0),"Warning reaches maximum two frames before the shot")
    check(indicator.threat_spans()[0]["glow"]==0.0,"Full fill does not trigger another glow")
    indicator._update_glow(indicator.threat_spans(),geometry)
    check(not indicator.glow.visible,"Glow stays off after the initial pulse")
    weapon.sequence_elapsed = shot_time
    check(indicator.threat_spans().size()==1,"Gunshot starts closing warning immediately")
    indicator._process(indicator.close_seconds*0.5)
    var closing: Dictionary = indicator.threat_spans()[0]
    check(closing["fill"]<1.0 and closing["fill"]>0.0 and closing["opacity"]==1.0,"Closing contracts both ends without fading")
    check(closing["glow"]==0.0,"Closing arc does not glow")
    indicator._process(indicator.close_seconds)
    check(indicator.threat_spans().is_empty(),"Warning closes while gun recovery is still active")
    indicator._update_glow(indicator.threat_spans(),geometry)
    check(not indicator.glow.visible,"Glow hides when warning finishes closing")
    check(weapon.sequence_active,"Warning does not wait for the full gun animation to finish")
    weapon.cancel_actions()
    check(indicator.edge_cells==8.0 and indicator.bar_width==9.0,"White bar keeps thicker body with shorter pixelated edges")
    paused = false
    scene.free()
    quit(failures)








