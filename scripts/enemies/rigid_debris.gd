extends RefCounted
## Turns rigid enemy parts into tumbling debris that shrinks away. Debris sits
## on no collision layer, so it never blocks shots or movement, and only
## collides with the world (layer 1).

static func scatter(parts: Array[MeshInstance3D], holder: Node, center: Vector3, seconds: float, group: StringName) -> Array[RigidBody3D]:
	var pieces: Array[RigidBody3D] = []

	for part in parts:
		if not is_instance_valid(part):
			continue

		var debris := RigidBody3D.new()
		debris.name = "EnemyDebris"
		debris.add_to_group(group)
		debris.collision_layer = 0
		debris.collision_mask = 1
		debris.mass = 2.0
		holder.add_child(debris)
		debris.global_transform = part.global_transform

		var box := part.get_aabb()
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = box.size.max(Vector3.ONE * 0.05)
		shape.shape = box_shape
		shape.position = box.get_center()
		debris.add_child(shape)

		part.reparent(debris, true)

		var outward := part.global_transform * box.get_center() - center
		outward.y = 0.0
		outward = outward.normalized() if outward.length_squared() > 0.0001 else Vector3.UP
		debris.apply_central_impulse((outward * randf_range(2.0, 3.5) + Vector3.UP * randf_range(2.5, 4.0)) * debris.mass)
		debris.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.5)

		var cleanup := debris.create_tween()
		cleanup.tween_interval(seconds)
		cleanup.tween_property(part, "scale", Vector3.ZERO, 0.5)
		cleanup.tween_callback(debris.queue_free)

		pieces.append(debris)

	return pieces
