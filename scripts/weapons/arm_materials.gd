extends RefCounted

const ARMS := preload("res://assets/weapons/materials/arms.tres")
const GLOVES := preload("res://assets/weapons/materials/gloves.tres")

static func apply_to(mesh: MeshInstance3D) -> void:
    if "Gloves" in mesh.name:
        mesh.material_override = GLOVES
    elif "Arms" in mesh.name:
        mesh.material_override = ARMS
