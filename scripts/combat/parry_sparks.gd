extends Node3D

const LIFETIME: float = 0.5
const GRAVITY := Vector3(0, -18, 0)
var age: float = 0.0
var particles: Array[Dictionary] = []
var excluded: Array[RID] = []
const VIEWMODEL_LAYER: int = 1 << 19
var glint: Node3D

func setup(at: Vector3, outward: Vector3, player: CollisionObject3D) -> void:
    name = "ParrySparks"
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    global_position = at
    excluded.append(player.get_rid())
    var material := ShaderMaterial.new()
    material.shader = preload("res://scripts/combat/metal_spark.gdshader")
    var mesh := QuadMesh.new()
    mesh.size = Vector2.ONE
    mesh.material = material
    for i in range(22):
        var spark := MeshInstance3D.new()
        spark.mesh = mesh
        spark.layers = VIEWMODEL_LAYER
        spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(spark)
        var direction := (outward + Vector3(randf_range(-1.2, 1.2), randf_range(-0.3, 1.8), randf_range(-1.2, 1.2))).normalized()
        var velocity := direction * randf_range(10.0, 22.0)
        var particle := {"node": spark, "velocity": velocity, "lifetime": randf_range(0.28, 0.48), "width": randf_range(0.020, 0.038), "stretch": randf_range(0.025, 0.045)}
        particles.append(particle)
        _shape_spark(particle)
    glint = Node3D.new()
    glint.name = "MetalImpactGlint"
    add_child(glint)
    var gradient := Gradient.new()
    gradient.set_color(0, Color.WHITE)
    gradient.set_color(1, Color(1, 1, 1, 0))
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(1.0, 0.5)
    var shine := StandardMaterial3D.new()
    shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    shine.albedo_texture = texture
    shine.emission_enabled = true
    shine.emission = Color.WHITE
    shine.emission_energy_multiplier = 10.0
    for size in [Vector2(0.65, 0.045), Vector2(0.045, 0.65), Vector2(0.2, 0.2)]:
        var flash := MeshInstance3D.new()
        var quad := QuadMesh.new()
        quad.size = size
        flash.mesh = quad
        flash.material_override = shine
        flash.layers = VIEWMODEL_LAYER
        flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        glint.add_child(flash)

func _physics_process(delta: float) -> void:
    age += delta
    if age >= LIFETIME:
        queue_free()
        return
    glint.scale = Vector3.ONE * maxf(0.001, 1.0 - smoothstep(0.0, 0.14, age))
    glint.visible = age < 0.14
    var space := get_world_3d().direct_space_state
    for particle in particles:
        var spark: MeshInstance3D = particle["node"]
        if age >= particle["lifetime"]:
            spark.visible = false
            continue
        var gravity_weight := smoothstep(0.12, 0.3, age)
        var velocity: Vector3 = particle["velocity"] * exp(-0.6 * delta) + GRAVITY * delta * gravity_weight
        var start := spark.global_position
        var finish := start + velocity * delta
        var query := PhysicsRayQueryParameters3D.create(start, finish, 1, excluded)
        var hit := space.intersect_ray(query)
        if not hit.is_empty():
            var normal: Vector3 = hit["normal"]
            finish = hit["position"] + normal * 0.015
            velocity = velocity.bounce(normal) * 0.4
        spark.global_position = finish
        particle["velocity"] = velocity
        _shape_spark(particle)

func _shape_spark(particle: Dictionary) -> void:
    var spark: MeshInstance3D = particle["node"]
    var velocity: Vector3 = particle["velocity"]
    var camera := get_viewport().get_camera_3d()
    var toward := (camera.global_position - spark.global_position).normalized() if camera != null else Vector3.BACK
    var up := velocity.normalized() if velocity.length_squared() > 0.0001 else Vector3.UP
    var right := up.cross(toward).normalized()
    if right.length_squared() < 0.001:
        right = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
    spark.global_basis = Basis(right, up, right.cross(up))
    var fade := 1.0 - smoothstep(0.10, float(particle["lifetime"]), age)
    spark.scale = Vector3(float(particle["width"]) * lerpf(0.5, 1.0, fade), clampf(velocity.length() * float(particle["stretch"]), 0.08, 0.85), 1.0)
    spark.set_instance_shader_parameter("brightness", fade)
