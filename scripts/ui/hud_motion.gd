extends Node
## Shared HUD inertia; aiming graphics keep their fixed screen-space positions.
@export var enabled: bool = true
@export var maximum_look_offset: float = 12.0
@export var vertical_velocity_gain: float = 0.6
@export var maximum_vertical_offset: float = 10.0
@export var movement_response: float = 6.0
@export var look_return_response: float = 14.0
@export var sway_response: float = 10.0
var player: CharacterBody3D
var instrument_display: Sprite2D
var look_offset := Vector2.ZERO
var motion_offset := Vector2.ZERO
var movement_offset := Vector2.ZERO
var shake_power: float = 0.0
var last_grounded: bool = false
var ground_initialized: bool = false
var last_vertical_speed: float = 0.0
var was_dashing: bool = false
var rng := RandomNumberGenerator.new()

func add_look(delta: Vector2) -> void:
    if enabled:
        look_offset = (look_offset + delta).limit_length(maximum_look_offset)

func add_impact(strength: float) -> void:
    if enabled:
        shake_power = minf(shake_power + maxf(strength, 0.0), 3.0)

func _on_damage(amount: float) -> void:
    if amount > 0.0:
        add_impact(clampf(amount * 0.025, 0.5, 2.5))

func _physics_process(_delta: float) -> void:
    if not is_instance_valid(player):
        return
    var grounded := player.is_on_floor()
    if ground_initialized and grounded and not last_grounded and last_vertical_speed < -2.0:
        add_impact(clampf(absf(last_vertical_speed) * 0.08, 0.4, 2.0))
    var dashing: bool = player.dash_remaining > 0.0
    if dashing and not was_dashing:
        add_impact(0.7)
    was_dashing = dashing
    last_grounded = grounded
    last_vertical_speed = player.velocity.y
    ground_initialized = true

func _process(delta: float) -> void:
    if not is_instance_valid(player):
        return
    var dead: bool = is_instance_valid(player.death_state) and player.death_state.active
    var active := enabled and not dead
    var target := Vector2.ZERO
    if active:
        var local_velocity := player.global_basis.inverse() * player.velocity
        target = Vector2(clampf(-local_velocity.x * 0.12, -4.0, 4.0), clampf(local_velocity.z * 0.08, -3.0, 3.0))
        target.y += clampf(player.velocity.y * vertical_velocity_gain, -maximum_vertical_offset, maximum_vertical_offset)
    else:
        look_offset = Vector2.ZERO
        shake_power = 0.0
    movement_offset = movement_offset.lerp(target, 1.0 - exp(-movement_response * delta))
    look_offset *= exp(-look_return_response * delta)
    shake_power *= exp(-14.0 * delta)
    var shake := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * shake_power
    var combined_target := look_offset + movement_offset + shake
    motion_offset = motion_offset.lerp(combined_target, 1.0 - exp(-sway_response * delta))
    if motion_offset.length_squared() < 0.0001:
        motion_offset = Vector2.ZERO
    if is_instance_valid(instrument_display):
        instrument_display.position = Vector2(instrument_display.get_meta("rest_position", instrument_display.position)) + motion_offset
    for path in ["HUD/StabilityMeter"]:
        var bar := player.get_node_or_null(path)
        if is_instance_valid(bar):
            bar.motion_offset = motion_offset * 0.4
