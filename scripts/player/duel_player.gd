extends "res://scripts/player/first_person_player.gd"
## Persistent local actor. Control changes presentation and input, never identity.
signal eliminated(side: int)
const AVATAR := preload("res://scripts/player/animation/world_character.gd")
const P1_WEAPON_LAYER := 1 << 11
const P2_WEAPON_LAYER := 1 << 10
var side: int = 1
var controlled: bool = false
var preview_viewport: Viewport
var presentation_layers: Array[CanvasLayer] = []
var external_input_enabled: bool = false
var external_move := Vector2.ZERO
var external_jump: bool = false
var external_slide: bool = false
var external_dash: bool = false
var external_input_age: float = 0.0
var pending_external_actions: Dictionary = {}
const INPUT_TIMEOUT := 0.25
@export var capsule_padding: float = 0.02
@export_range(0.5, 3.0) var character_size_multiplier: float = 1.25
@export_range(0.0, 0.5) var camera_eye_level_drop: float = 0.10
var hit_feedback: Node3D
var hitbox_overlay: Node3D
var fitted_body_bounds: AABB
@onready var combat: Node = $CombatReceiver
var health: float:
    get:
        return combat.health if is_instance_valid(combat) else 150.0

func _ready() -> void:
    $Camera3D.position.y *= character_size_multiplier
    slide_height *= character_size_multiplier
    slide_camera_height *= character_size_multiplier
    super._ready()
    add_to_group("aim_targets")
    combat.damaged.connect(_on_damaged)
    death_state.died.connect(_on_death_started)
    avatar = Node3D.new()
    avatar.name = "WorldCharacter"
    avatar.set_script(AVATAR)
    avatar.eye_height = standing_camera_height
    standing_camera_height -= camera_eye_level_drop
    slide_camera_height -= camera_eye_level_drop
    camera_eye_height = standing_camera_height
    camera.position.y = standing_camera_height
    avatar.character_height *= character_size_multiplier
    add_child(avatar)
    var own_layer: int = AVATAR.LOCAL_BODY_LAYER if side == 1 else AVATAR.REMOTE_BODY_LAYER
    avatar.set_body_layer(own_layer)
    # Full bodies are only visible to the opposing POV; owner viewmodels keep color.
    avatar.set_team_monochrome(true)
    hit_feedback = Node3D.new()
    hit_feedback.name = "HitFeedback"
    hit_feedback.set_script(preload("res://scripts/combat/damage_fill.gd"))
    add_child(hit_feedback)
    hit_feedback.setup(avatar.model)
    _fit_capsule()
    hitbox_overlay = Node3D.new()
    hitbox_overlay.name = "HitboxOverlay"
    hitbox_overlay.set_script(preload("res://scripts/player/capsule_debug.gd"))
    hitbox_overlay.body_layer = own_layer
    hitbox_overlay.debug_color = Color("46e9ff") if side == 1 else Color("ffbd59")
    collision.add_child(hitbox_overlay)
    camera.cull_mask &= ~(own_layer | P1_WEAPON_LAYER | P2_WEAPON_LAYER)
    presentation_layers = death_state.layers
    set_controlled(false)

func _has_movement_control() -> bool:
    return combat_enabled and health > 0.0 and (external_input_enabled or (controlled and super._has_movement_control()))

func _unhandled_input(event: InputEvent) -> void:
    if controlled and not external_input_enabled and combat_enabled and health > 0.0:
        super._unhandled_input(event)

func set_controlled(enabled: bool) -> void:
    controlled = enabled
    set_process_unhandled_input(enabled)
    _update_weapon_input()
    _refresh_presentation()
    if enabled:
        camera.make_current()

func set_preview_viewport(target: Viewport) -> void:
    if preview_viewport == target: return
    preview_viewport = target
    _refresh_presentation()

func _refresh_presentation() -> void:
    var target: Viewport = preview_viewport if not controlled else null
    death_state.set_presentation(target,controlled or is_instance_valid(target))

func _update_weapon_input() -> void:
    var enabled := controlled and not external_input_enabled and combat_enabled and health > 0.0
    $Camera3D/BladeHolder.set_process_unhandled_input(enabled)
    $Camera3D/WeaponHolder.set_process_unhandled_input(enabled)

func _physics_process(delta: float) -> void:
    if death_state.active: return
    if not combat_enabled:
        return
    if external_input_enabled:
        external_input_age += delta
        if external_input_age > INPUT_TIMEOUT:
            _clear_external_input()
        if pending_external_actions.get("parry", false):
            $Camera3D/BladeHolder.request_parry()
        if pending_external_actions.get("swing", false):
            $Camera3D/BladeHolder.request_swing()
        if pending_external_actions.get("fire", false):
            $Camera3D/WeaponHolder.start_sequence()
        pending_external_actions.clear()
    super._physics_process(delta)
    external_dash = false

func get_aim_point() -> Vector3:
    return avatar.to_global(avatar.fitted_bounds.get_center())

func get_aim_visual_radius() -> float:
    return 0.7 * character_size_multiplier

func get_aim_screen_radius(view_camera: Camera3D) -> float:
    # Enclose the full model around the same aim point used by the lock circle.
    var center := view_camera.unproject_position(get_aim_point())
    var radius := 0.0
    for corner in range(8):
        var world_point: Vector3 = avatar.global_transform * avatar.fitted_bounds.get_endpoint(corner)
        var camera_point := view_camera.global_transform.affine_inverse() * world_point
        camera_point.z = minf(camera_point.z, -maxf(view_camera.near, 0.001))
        var screen := view_camera.unproject_position(view_camera.global_transform * camera_point)
        radius = maxf(radius, center.distance_to(screen))
    return radius

func get_capsule_screen_circle(view_camera: Camera3D) -> Dictionary:
    var shape: CapsuleShape3D = collision.shape
    # Diameter is the capsule's horizontal thickness, independent of its height.
    var center_world := get_aim_point()
    var center := view_camera.unproject_position(center_world)
    var world_radius := shape.radius * collision.global_basis.x.length()
    var left := view_camera.unproject_position(center_world - view_camera.global_basis.x * world_radius)
    var right := view_camera.unproject_position(center_world + view_camera.global_basis.x * world_radius)
    return {"center": center, "radius": left.distance_to(right) * 0.5}

func is_aim_target_active() -> bool:
    return health > 0.0 and combat_enabled

func apply_damage(amount: float, hit_position: Vector3, hit_normal: Vector3) -> void:
    if not combat_enabled or health <= 0.0 or amount <= 0.0:
        return
    combat.receive_shot(hit_position + hit_normal * 2.0, amount)

func receive_attack(source: Vector3, amount: float, attacker: Node3D = null) -> bool:
    # Return whether blocked so weapons suppress damage rewards and hit effects.
    if not combat_enabled or health <= 0.0 or amount <= 0.0:
        return true
    return combat.receive_shot(source, amount, attacker)

func _on_damaged(_amount: float) -> void:
    hit_feedback.flash(health / combat.MAX_HEALTH)

func _on_death_started() -> void:
    eliminated.emit(side)

func _revive() -> void:
    super._revive()
    hit_feedback.clear()
    _update_weapon_input()
    _refresh_presentation()

func _fit_capsule() -> void:
    fitted_body_bounds = avatar.get_main_body_bounds()
    var edge := fitted_body_bounds.end
    var lateral_extent := maxf(maxf(absf(fitted_body_bounds.position.x), absf(edge.x)), maxf(absf(fitted_body_bounds.position.z), absf(edge.z)))
    collision.shape.radius = lateral_extent + capsule_padding * character_size_multiplier
    collision.shape.height = maxf(edge.y + capsule_padding * character_size_multiplier, collision.shape.radius * 2.0)
    collision.position.y = collision.shape.height * 0.5
    standing_height = collision.shape.height
    standing_shape = collision.shape.duplicate()

func set_hitbox_debug(enabled: bool) -> void:
    hitbox_overlay.enabled = enabled
    hitbox_overlay.sync_shape()

func get_hit_feedback_meshes() -> Array[MeshInstance3D]:
    return hit_feedback.source_meshes

func set_combat_enabled(enabled: bool) -> void:
    combat_enabled = enabled
    _update_weapon_input()
    if not enabled:
        _clear_external_input()
        velocity = Vector3.ZERO
        $Camera3D/WeaponHolder.cancel_actions()
        $Camera3D/BladeHolder.cancel_actions()

func reset_for_round() -> void:
    var restoration_pending := get_tree().physics_frame.is_connected(_restore_round_collision)
    var wait_for_physics: bool = death_state.active or restoration_pending
    death_state.reset(not wait_for_physics)
    _clear_external_input()
    $Camera3D/WeaponHolder.reset_combat_state()
    $Camera3D/BladeHolder.reset_combat_state()
    combat.health = combat.MAX_HEALTH
    combat.blocked_shots = 0
    combat.hit_remaining = 0.0
    combat.hit_tint.color.a = 0.0
    combat.damage_indicator.hits.clear()
    combat.damage_indicator.queue_redraw()
    combat.health_meter.reset_health(combat.health)
    hit_feedback.clear()
    respawn_remaining = 0.0
    avatar.show()
    _respawn()
    avatar.reset_turn_in_place(global_rotation.y)
    reset_physics_interpolation()
    set_combat_enabled(true)
    # Re-enabling collision in the teleport tick can emit a stale kill-zone entry.
    if wait_for_physics and not restoration_pending:
        get_tree().physics_frame.connect(_restore_round_collision, CONNECT_ONE_SHOT)
    $Camera3D/ViewmodelRenderer.shot_flash_remaining = 0.0
    $Camera3D/ViewmodelRenderer.set_impact_active(false)
    _refresh_presentation()

func _restore_round_collision() -> void:
    if not death_state.active:
        collision.set_deferred("disabled", false)

func set_external_input_enabled(enabled: bool) -> void:
    external_input_enabled = enabled
    _clear_external_input()
    _update_weapon_input()

func submit_input(command: Dictionary) -> void:
    # A transport/controller supplies commands; the actor still resolves movement
    # and combat itself. This method does not accept client damage or hit claims.
    if not external_input_enabled or not combat_enabled or health <= 0.0:
        return
    external_input_age = 0.0
    var move: Variant = command.get("move", Vector2.ZERO)
    external_move = move.limit_length() if move is Vector2 and move.is_finite() else Vector2.ZERO
    external_jump = bool(command.get("jump", false))
    external_slide = bool(command.get("slide", false))
    external_dash = external_dash or bool(command.get("dash", false))
    var look: Variant = command.get("look", Vector2.ZERO)
    if look is Vector2 and look.is_finite():
        # Radians: x is yaw delta, y is pitch delta.
        rotate_y(look.x)
        pending_mouse_turns.append(look.x)
        camera_pitch = clampf(camera_pitch + look.y, deg_to_rad(-89), deg_to_rad(89))
        _sync_camera_orientation()
    for action in ["swing", "parry", "fire"]:
        if bool(command.get(action, false)):
            pending_external_actions[action] = true

func _clear_external_input() -> void:
    external_move = Vector2.ZERO
    external_jump = false
    external_slide = false
    external_dash = false
    pending_external_actions.clear()

func _movement_input() -> Vector2:
    return external_move if external_input_enabled else super._movement_input()

func _action_strength(action: StringName) -> float:
    if not external_input_enabled:
        return super._action_strength(action)
    match action:
        "move_left": return maxf(-external_move.x, 0.0)
        "move_right": return maxf(external_move.x, 0.0)
        "move_forward": return maxf(-external_move.y, 0.0)
        "move_backward": return maxf(external_move.y, 0.0)
        "jump": return 1.0 if external_jump else 0.0
        "slide": return 1.0 if external_slide else 0.0
    return 0.0

func _action_pressed(action: StringName) -> bool:
    return _action_strength(action) > 0.0 if external_input_enabled else super._action_pressed(action)

func _action_just_pressed(action: StringName) -> bool:
    return (action == "dash" and external_dash) if external_input_enabled else super._action_just_pressed(action)

func _input_axis(negative: StringName, positive: StringName) -> float:
    return _action_strength(positive) - _action_strength(negative) if external_input_enabled else super._input_axis(negative, positive)









