extends Node
## Player-owned death lifecycle shared by training, duel, and future controllers.
signal died
signal duration_finished
@export var killing_hit_speed: float = 14.0
@export var killing_hit_lift: float = 4.0
var player: CharacterBody3D
var active: bool = false
var remaining: float = 0.0
var finished: bool = false
var ragdoll: Node
var overlay: CanvasLayer
var tint: ColorRect
var skull: Control
var layers: Array[CanvasLayer] = []
var presentation_enabled: bool = true
var target_viewport: Viewport
var weapon_input: Dictionary = {}
func setup(owner_player: CharacterBody3D) -> void:
    player = owner_player
    ragdoll = preload("res://scripts/player/animation/player_ragdoll.gd").new()
    add_child(ragdoll)
    overlay = CanvasLayer.new()
    overlay.name = "DeathOverlay"
    overlay.layer = 1500
    add_child(overlay)
    tint = ColorRect.new()
    tint.color = Color(1,0,0,0.5)
    tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(tint)
    tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    skull = preload("res://scripts/ui/death_skull.gd").new()
    skull.name = "DeathSkull"
    overlay.add_child(skull)
    skull.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for layer: CanvasLayer in player.find_children("*","CanvasLayer",true,false):
        if layer.name != "DamageFillComposite": layers.append(layer)
    player.get_node("CombatReceiver").damaged.connect(_on_damaged)
    set_presentation(null,true)
func _on_damaged(_amount: float) -> void:
    if player.get_node("CombatReceiver").health <= 0.0: enter()
func enter() -> void:
    if active: return
    var combat := player.get_node("CombatReceiver")
    combat.health = 0.0
    combat.health_meter.set_health(0.0)
    var motion := player.velocity
    var push: Vector3 = -player.global_basis.z*killing_hit_speed+Vector3.UP*killing_hit_lift
    if not combat.damage_indicator.hits.is_empty():
        var source: Vector3 = combat.damage_indicator.hits.back()["position"]
        push = knockback_velocity_from(source)
    active = true
    finished = false
    remaining = player.death_state_seconds
    skull.set_remaining_fraction(1.0)
    player._ensure_death_avatar()
    ragdoll.start(player.avatar,player.camera,motion,push)
    player.avatar.katana_attachment.hide()
    player.avatar.gun_pose.attachment.hide()
    player.collision.set_deferred("disabled",true)
    player.velocity = Vector3.ZERO
    weapon_input.clear()
    for path in ["Camera3D/WeaponHolder","Camera3D/BladeHolder"]:
        var weapon := player.get_node(path)
        weapon_input[path] = weapon.is_processing_unhandled_input()
        weapon.cancel_actions()
        weapon.set_process_unhandled_input(false)
    set_presentation(target_viewport,presentation_enabled)
    died.emit()
func knockback_velocity_from(source: Vector3) -> Vector3:
    var away := player.global_position-source
    away.y = 0.0
    if away.length_squared() < 0.0001: away = -player.global_basis.z
    return away.normalized()*killing_hit_speed+Vector3.UP*killing_hit_lift

func _physics_process(delta: float) -> void:
    if not active or finished: return
    remaining = maxf(remaining-delta,0.0)
    skull.set_remaining_fraction(remaining / maxf(player.death_state_seconds, 0.001), player.death_state_seconds - remaining)
    if remaining <= 0.0:
        finished = true
        overlay.hide()
        duration_finished.emit()
        if active and player.automatic_respawn: player._revive()
func update_view() -> void:
    if not active: return
    ragdoll.update_pose()
    player.camera.global_transform = ragdoll.death_camera_transform()
    overlay.visible = presentation_enabled and remaining > 0.0
func set_presentation(target: Viewport, enabled: bool) -> void:
    target_viewport = target
    presentation_enabled = enabled
    for layer in layers:
        layer.custom_viewport = target if is_instance_valid(target) else player.get_viewport()
        layer.visible = enabled
        if active and layer != overlay:
            layer.visible = enabled and layer.name in ["GameplayLook","WorldUIOverlay"]
    overlay.visible = enabled and active and remaining > 0.0
    player.get_node("Camera3D/ViewmodelRenderer").set_presentation_enabled(enabled and not active)
    var world_ui := player.get_node("Camera3D/WorldUIRenderer")
    world_ui.set_process(enabled)
    world_ui.set_physics_process(enabled)
    world_ui.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
func reset(restore_collision: bool = true) -> void:
    active = false
    remaining = 0.0
    finished = false
    ragdoll.stop()
    for path in weapon_input:
        var weapon := player.get_node_or_null(path)
        if weapon != null: weapon.set_process_unhandled_input(weapon_input[path])
    weapon_input.clear()
    if restore_collision:
        player.collision.set_deferred("disabled",false)
    set_presentation(target_viewport,presentation_enabled)



