extends StaticBody3D
signal destroyed
const MAX_HEALTH := 150.0
var health: float = MAX_HEALTH
var respawn_remaining: float = 0.0
var avatar: Node3D
var collision: CollisionShape3D
var label: Label3D
var side: int = 2

func _ready() -> void:
    add_to_group("aim_targets")
    collision = CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.35
    capsule.height = 1.8
    collision.shape = capsule
    collision.position.y = 0.9
    add_child(collision)
    avatar = Node3D.new()
    avatar.name = "WorldCharacter"
    avatar.set_script(preload("res://scripts/player/animation/world_character.gd"))
    add_child(avatar)
    label = Label3D.new()
    label.position.y = 2.2
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.font_size = 36
    label.pixel_size = 0.003
    add_child(label)
    reset()

func get_aim_point() -> Vector3:
    return global_position + Vector3.UP * 1.1

func get_aim_visual_radius() -> float:
    return 0.7

func is_aim_target_active() -> bool:
    return health > 0.0

func apply_damage(amount: float, _point: Vector3, _normal: Vector3) -> void:
    if health <= 0.0 or amount <= 0.0:
        return
    health = maxf(0.0, health - amount)
    _update_label()
    if health <= 0.0:
        avatar.hide()
        collision.set_deferred("disabled", true)
        respawn_remaining = 2.0
        destroyed.emit()

func _physics_process(delta: float) -> void:
    if health <= 0.0:
        respawn_remaining -= delta
        label.text = "Respawning..."
        if respawn_remaining <= 0.0:
            reset()

func reset() -> void:
    health = MAX_HEALTH
    respawn_remaining = 0.0
    avatar.show()
    collision.set_deferred("disabled", false)
    _update_label()

func _update_label() -> void:
    label.text = "PLAYER %d / DUMMY\n%d / %d" % [side, int(health), int(MAX_HEALTH)]
