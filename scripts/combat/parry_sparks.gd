extends Node3D

const LIFETIME: float = 0.5
const GRAVITY := Vector3(0, -18, 0)
var age: float = 0.0
var particles: Array[Dictionary] = []
var excluded: Array[RID] = []

func setup(at: Vector3, outward: Vector3, player: CollisionObject3D) -> void:
    name = "ParrySparks"
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    global_position = at
    excluded.append(player.get_rid())
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color(1, 0.85, 0.35)
    material.emission_enabled = true
    material.emission = Color(1, 0.7, 0.15)
    material.emission_energy_multiplier = 3.0
    var mesh := SphereMesh.new()
    mesh.radius = 0.012
    mesh.height = 0.024
    mesh.radial_segments = 4
    mesh.rings = 2
    mesh.material = material
    for i in range(22):
        var spark := MeshInstance3D.new()
        spark.mesh = mesh
        spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(spark)
        var direction := (outward + Vector3(randf_range(-1.2, 1.2), randf_range(-0.3, 1.8), randf_range(-1.2, 1.2))).normalized()
        particles.append({"node": spark, "velocity": direction * randf_range(2.5, 7.0)})

func _physics_process(delta: float) -> void:
    age += delta
    if age >= LIFETIME:
        queue_free()
        return
    var space := get_world_3d().direct_space_state
    for particle in particles:
        var spark: MeshInstance3D = particle["node"]
        var velocity: Vector3 = particle["velocity"] + GRAVITY * delta
        var start := spark.global_position
        var finish := start + velocity * delta
        var query := PhysicsRayQueryParameters3D.create(start, finish, 1, excluded)
        var hit := space.intersect_ray(query)
        if not hit.is_empty():
            var normal: Vector3 = hit["normal"]
            finish = hit["position"] + normal * 0.015
            velocity = velocity.bounce(normal) * 0.4
        spark.global_position = finish
        spark.scale = Vector3.ONE * (1.0 - age / LIFETIME)
        particle["velocity"] = velocity
