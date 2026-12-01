extends StaticBody3D

var caster: Node3D

func is_aim_target_active() -> bool:
    return is_instance_valid(caster) and not caster.is_dead and is_instance_valid(caster.prepared_orb)

func apply_damage(amount: float, _point: Vector3, _normal: Vector3) -> void:
    if amount > 0.0 and is_aim_target_active():
        caster.apply_damage(amount, _point, _normal)

func receive_gunshot(_source: Vector3, amount: float, attacker: Node3D = null) -> bool:
    if amount > 0.0 and is_aim_target_active():
        caster.detonate_prepared_orb(attacker)
    return false
