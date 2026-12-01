extends Node3D

signal hostile_finished

@export var speed := 48.0
@export var damage := 35.0
@export var reflected_damage := 80.0
@export var blast_radius := 1.5
@export var lifetime := 8.0
var direction := Vector3.FORWARD
var shooter: Node3D
var reflector: Node3D
var reflected := false
var held := false
var charge_locked := false
var unstable := false
var age := 0.0
var _finished := false
var _hostile_finished := false
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _sweep: ShapeCast3D
var _trail: CPUParticles3D

func _ready() -> void:
    add_to_group("enemy_orbs")
    _mesh = MeshInstance3D.new()
    _mesh.mesh = make_mesh()
    _material = StandardMaterial3D.new()
    _material.albedo_color = Color(1.0, 0.015, 0.025)
    _material.emission_enabled = true
    _material.emission = Color(0.3, 0.0, 0.005)
    _material.emission_energy_multiplier = 0.5
    _material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _material.vertex_color_use_as_albedo = true
    _mesh.material_override = _material
    add_child(_mesh)
    _sweep = ShapeCast3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 0.18
    _sweep.shape = sphere
    _sweep.collision_mask = 1
    _sweep.max_results = 8
    if is_instance_valid(shooter) and shooter is CollisionObject3D:
        _sweep.add_exception(shooter)
    add_child(_sweep)
    _trail = CPUParticles3D.new()
    _trail.name = "Trail"
    _trail.emitting = false
    _trail.local_coords = false
    _trail.amount = 24
    _trail.lifetime = 0.06
    _trail.gravity = Vector3.ZERO
    _trail.initial_velocity_min = 0.0
    _trail.initial_velocity_max = 0.0
    _trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var trail_mesh := SphereMesh.new()
    trail_mesh.radius = 0.09
    trail_mesh.height = 0.18
    trail_mesh.radial_segments = 6
    trail_mesh.rings = 2
    var trail_material := StandardMaterial3D.new()
    trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    trail_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    trail_material.vertex_color_use_as_albedo = true
    trail_mesh.material = trail_material
    _trail.mesh = trail_mesh
    var fade := Gradient.new()
    fade.set_color(0, Color(1.0, 0.02, 0.04, 0.65))
    fade.set_color(1, Color(0.7, 0.0, 0.01, 0.0))
    _trail.color_ramp = fade
    var taper := Curve.new()
    taper.add_point(Vector2(0.0, 1.0))
    taper.add_point(Vector2(1.0, 0.1))
    _trail.scale_amount_curve = taper
    add_child(_trail)

static func make_mesh() -> ArrayMesh:
    # Eight sides and seven latitude bands give 96 flat triangular faces.
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sides := 8
    var bands := 7
    var face_index := 0
    for band in range(bands):
        for side in range(sides):
            var a := _sphere_point(band, side, bands, sides)
            var b := _sphere_point(band + 1, side, bands, sides)
            var c := _sphere_point(band + 1, side + 1, bands, sides)
            var d := _sphere_point(band, side + 1, bands, sides)
            var triangles: Array[PackedVector3Array] = []
            if band > 0:
                triangles.append(PackedVector3Array([a, b, d]))
            if band < bands - 1:
                triangles.append(PackedVector3Array([d, b, c]))
            for triangle in triangles:
                var shade: float = [1.0, 0.7, 0.9, 0.8][face_index % 4]
                surface.set_color(Color(shade, shade, shade))
                for vertex in triangle:
                    surface.add_vertex(vertex * 0.22)
                face_index += 1
    surface.generate_normals()
    return surface.commit()

static func _sphere_point(band: int, side: int, bands: int, sides: int) -> Vector3:
    var latitude := PI * float(band) / bands
    var longitude := TAU * float(side) / sides
    return Vector3(sin(latitude) * cos(longitude), cos(latitude), sin(latitude) * sin(longitude))
func _process(delta: float) -> void:
    if _finished:
        return
    _trail.emitting = not held
    var pulse := 0.5 + 0.5 * sin(age * 11.0)
    _mesh.scale = Vector3.ONE * lerpf(0.85, 1.2, pulse)
    _mesh.rotate_y(delta * 1.6)
    _mesh.rotate_z(delta * 0.8)
    _material.emission_energy_multiplier = lerpf(0.2, 0.8, pulse)
    if held and charge_locked:
        _material.emission_energy_multiplier = 1.2

func _physics_process(delta: float) -> void:
    if _finished:
        return
    age += delta
    if held:
        return
    if age >= lifetime:
        cancel()
        return
    var motion := direction.normalized() * speed * delta
    _sweep.target_position = global_basis.inverse() * motion
    _sweep.force_shapecast_update()
    if not _sweep.is_colliding():
        global_position += motion
        return
    var source := global_position
    var body = _sweep.get_collider(0)
    var impact := _sweep.get_collision_point(0)
    if not reflected and body is Node3D:
        var receiver: Node = body.get_node_or_null("CombatReceiver")
        var camera := body.get_node_or_null("Camera3D") as Camera3D
        # Judge facing from the incoming trajectory, not a contact point below the camera.
        var parry_source := camera.global_position - direction.normalized() * 2.0 if camera != null else source
        if receiver != null and receiver.has_method("try_parry") and receiver.try_parry(parry_source):
            reflect_from(body, impact)
            return
    global_position = impact
    explode(body)

func reflect_from(player: Node3D, impact: Vector3) -> void:
    var camera := player.get_node_or_null("Camera3D") as Camera3D
    if camera == null or reflected:
        return
    reflected = true
    reflector = player
    direction = -camera.global_basis.z.normalized()
    global_position = impact + direction * 0.3
    _sweep.clear_exceptions()
    if player is CollisionObject3D:
        _sweep.add_exception(player)
    age = 0.0
    _release_pressure()

func _release_pressure() -> void:
    if not _hostile_finished:
        _hostile_finished = true
        hostile_finished.emit()

func cancel() -> void:
    _finished = true
    _release_pressure()
    queue_free()

func explode(direct_body: Object = null) -> void:
    if _finished:
        return
    _finished = true
    _release_pressure()
    var query := PhysicsShapeQueryParameters3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = blast_radius
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, global_position)
    query.collision_mask = 1
    var bodies: Array[Object] = []
    for hit in get_world_3d().direct_space_state.intersect_shape(query, 64):
        if not bodies.has(hit.collider):
            bodies.append(hit.collider)
    if is_instance_valid(direct_body) and not bodies.has(direct_body):
        bodies.append(direct_body)
    var blast_exclusions: Array[RID] = []
    for body in bodies:
        if body is CollisionObject3D and (body.is_in_group("aim_targets") or body.get_node_or_null("CombatReceiver") != null):
            blast_exclusions.append(body.get_rid())
    for body in bodies:
        if not body is Node3D:
            continue
        var center: Vector3 = body.global_position
        var collision := body.get_node_or_null("Collision") as CollisionShape3D
        if collision == null:
            collision = body.get_node_or_null("CollisionShape3D") as CollisionShape3D
        if collision != null:
            center = collision.global_position
        var sight := PhysicsRayQueryParameters3D.create(global_position, center, 1, blast_exclusions)
        var obstruction := get_world_3d().direct_space_state.intersect_ray(sight)
        if not obstruction.is_empty() and obstruction.collider != body:
            continue
        if reflected or unstable:
            if body.is_in_group("aim_targets") and body.has_method("apply_damage"):
                var was_dead: bool = body.get("is_dead") == true
                body.apply_damage(damage if unstable else reflected_damage, global_position, (center - global_position).normalized())
                if not was_dead and body.get("is_dead") == true and is_instance_valid(reflector):
                    var weapon := reflector.get_node_or_null("Camera3D/WeaponHolder")
                    if weapon != null and weapon.has_signal("enemy_killed"):
                        weapon.emit_signal("enemy_killed")
        if not reflected:
            var receiver: Node = body.get_node_or_null("CombatReceiver")
            if receiver != null and receiver.has_method("receive_shot"):
                receiver.receive_shot(global_position, damage, shooter if is_instance_valid(shooter) else null)
    _show_blast()
    queue_free()

func _show_blast() -> void:
    var flash := MeshInstance3D.new()
    flash.mesh = make_mesh()
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(1, 0.05, 0.12, 0.5)
    flash.material_override = material
    get_parent().add_child(flash)
    flash.global_position = global_position
    var tween := flash.create_tween().set_parallel(true)
    tween.tween_property(flash, "scale", Vector3.ONE * blast_radius / 0.22, 0.18)
    tween.tween_property(material, "albedo_color:a", 0.0, 0.2)
    tween.chain().tween_callback(flash.queue_free)

func _exit_tree() -> void:
    # Moving a held orb from its caster to the encounter is a launch, not a resolution.
    if not held:
        _release_pressure()
