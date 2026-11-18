extends SceneTree
const FILL := preload("res://scripts/combat/damage_fill.gd")
var failures := 0
func _initialize() -> void:
    run.call_deferred()
func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var model := Node3D.new()
    root.add_child(model)
    var originals: Array[MeshInstance3D] = []
    var source_material := StandardMaterial3D.new()
    source_material.albedo_color = Color.BLUE
    for x in [-1.0, 1.0]:
        var mesh := MeshInstance3D.new()
        mesh.mesh = BoxMesh.new()
        mesh.position.x = x
        mesh.material_override = source_material
        mesh.layers = 1 << 12
        model.add_child(mesh)
        originals.append(mesh)
    var fill := FILL.new()
    root.add_child(fill)
    fill.setup(model)
    check(fill.source_meshes.size() == 2 and fill.overlays.size() == 2, "Component supports arbitrary multi-mesh visuals")
    check(fill.mask_bounds.is_equal_approx(AABB(Vector3(-1.5, -0.5, -0.5), Vector3(3, 1, 1))), "Meshes share one aggregate fill rectangle")
    fill.show_damage(75, 150)
    check(fill.visible and is_equal_approx(fill.health_fraction, 0.5), "Health values drive fill without enemy-specific code")
    check(fill.overlays[0].material_override == fill.overlays[1].material_override and fill.mask_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "All masks are opaque before the single transparency pass")
    check(fill.mask_host.world_3d != model.get_world_3d(), "Mask geometry is isolated from the gameplay world")
    check(originals[0].material_override == source_material and source_material.albedo_color == Color.BLUE, "Source materials stay unchanged")
    originals[0].rotation.z = 0.4
    originals[0].layers = 1 << 13
    fill._process(0.1)
    check(fill.overlays[0].global_transform.is_equal_approx(originals[0].get_global_transform_interpolated()) and fill.overlays[0].layers == originals[0].layers, "Masks follow source transforms and render layers")
    var other := FILL.new()
    root.add_child(other)
    other.setup(originals[1])
    other.show_damage(25, 100)
    check(fill.material != other.material and fill.health_fraction == 0.5 and other.health_fraction == 0.25, "Instances keep independent health and materials")
    other.queue_free()
    await process_frame
    fill.setup(model)
    await process_frame
    check(fill.source_meshes.size() == 2 and originals[0].get_child_count() == 0 and originals[1].get_child_count() == 0, "Rebinding leaves source meshes free of overlay children")
    fill.show_damage(-10, 100)
    check(not fill.visible and fill.health_fraction == 0, "Lethal or negative health hides fill")
    fill.clear()
    check(not fill.visible and fill.health_fraction == 1, "Clear restores hidden full-health state")
    fill.free()
    await process_frame
    check(originals[0].get_child_count() == 0 and originals[1].get_child_count() == 0, "Removing component cleans up its masks")
    model.queue_free()
    await process_frame
    quit(1 if failures else 0)
