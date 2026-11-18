extends SceneTree
class ThreatWeapon extends Node3D:
    var sequence_active := true
    func warning_active() -> bool: return sequence_active
    func warning_timing() -> Dictionary: return {"elapsed":1.5,"duration":1.5}
func _initialize() -> void: run.call_deferred()
func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://artifacts/captures")
    root.size = Vector2i(700,700)
    var background := ColorRect.new()
    background.color = Color("172232")
    root.add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var observer := Node3D.new()
    root.add_child(observer)
    var camera := Camera3D.new()
    observer.add_child(camera)
    var source := Node3D.new()
    root.add_child(source)
    source.position = Vector3(10,0,-10)
    source.add_to_group("combat_player")
    var other_camera := Camera3D.new()
    other_camera.name = "Camera3D"
    source.add_child(other_camera)
    var gun := ThreatWeapon.new()
    gun.name = "WeaponHolder"
    other_camera.add_child(gun)
    source.add_child(load("res://scripts/combat/gun_threat_source.gd").new(source,Callable(gun,"warning_active"),Callable(gun,"warning_timing")))
    var damage = load("res://scripts/ui/damage_direction_indicator.gd").new()
    damage.camera = camera
    root.add_child(damage)
    damage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    damage.add_hit(source.position)
    damage.hits[0]["age"] = 1.0
    damage.set_process(false)
    var indicator = load("res://scripts/ui/gun_sequence_indicator.gd").new()
    indicator.camera = camera
    indicator.observer = observer
    indicator.damage_indicator = damage
    root.add_child(indicator)
    indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var label := Label.new()
    label.text = "GUN SEQUENCE / WHITE\nDAMAGE / RED"
    label.position = Vector2(24,24)
    root.add_child(label)
    var crosshair := Label.new()
    crosshair.text = "+"
    root.add_child(crosshair)
    crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    crosshair.offset_left = -5
    crosshair.offset_top = -13
    for i in range(6): await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://artifacts/captures/gun-sequence-indicator.png")
    quit()




