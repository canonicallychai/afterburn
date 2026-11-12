extends Control

@export_range(0.01, 1.0) var aim_transition_seconds: float = 0.15
@export var dash_center_gap: float = 40.0
@export var gun_center_gap: float = 8.0
@export_range(1.0, 8.0, 1.0) var chevron_pixel_size: float = 4.0
@export_range(1.0, 24.0, 1.0) var sword_hit_gap_pixels: float = 5.0
@export_range(1.0, 24.0, 1.0) var gun_hit_gap_pixels: float = 13.0
var gun_active: bool = false
var aim_progress: float = 0.0
var chevrons: Array[ColorRect] = []
const HIT_FLASH_SECONDS: float = 0.3
var hit_flash_remaining: float = 0.0
var hit_flash_is_gun: bool = false
@onready var player: Node = get_parent().get_parent()
@onready var weapon: Node = player.get_node("Camera3D/WeaponHolder")

func _ready() -> void:
    modulate.a = 1.0
    weapon.successful_hit.connect(_on_successful_hit)
    resized.connect(queue_redraw)
    for side in [-1.0, 1.0]:
        var chevron := ColorRect.new()
        chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
        chevron.modulate.a = 0.7
        var shader := ShaderMaterial.new()
        shader.shader = preload("res://scripts/ui/dash_chevron.gdshader")
        shader.set_shader_parameter("side", side)
        chevron.material = shader
        add_child(chevron)
        chevrons.append(chevron)
    _update_chevrons()

func _process(delta: float) -> void:
    hit_flash_remaining = maxf(0.0, hit_flash_remaining - delta)
    gun_active = weapon.is_aiming()
    aim_progress = move_toward(aim_progress, 1.0 if gun_active else 0.0, delta / maxf(aim_transition_seconds, 0.001))
    _update_chevrons()
    queue_redraw()

func _update_chevrons() -> void:
    var extent := Vector2(2, 4) * chevron_pixel_size
    var slide := 1.0 - pow(1.0 - aim_progress, 3.0) if gun_active else smoothstep(0.0, 1.0, aim_progress)
    for index in chevrons.size():
        var chevron := chevrons[index]
        var side := -1.0 if index == 0 else 1.0
        var sword_offset := side * (dash_center_gap + extent.x * 0.5)
        var gun_offset := -side * (gun_center_gap + extent.x * 0.5)
        var center_offset := lerpf(sword_offset, gun_offset, slide)
        chevron.position = (size * 0.5 + Vector2(center_offset, 0.0) - extent * 0.5).round()
        chevron.size = extent
        chevron.pivot_offset = extent * 0.5
        chevron.scale = Vector2.ONE
        chevron.visible = true

func _on_successful_hit(is_gun: bool) -> void:
    hit_flash_remaining = HIT_FLASH_SECONDS
    hit_flash_is_gun = is_gun
    queue_redraw()

func _draw() -> void:
    if hit_flash_remaining > 0.0:
        # Keep each arm two pixels long while spreading the arms around the center.
        var gap := gun_hit_gap_pixels if hit_flash_is_gun else sword_hit_gap_pixels
        var center := size * 0.5
        for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
            for step in range(2):
                var offset: Vector2 = direction * (gap * 0.5 + 0.5 + step) * chevron_pixel_size
                var pixel_position := (center + offset - Vector2.ONE * chevron_pixel_size * 0.5).round()
                draw_rect(Rect2(pixel_position, Vector2.ONE * chevron_pixel_size), Color("c42b47"))
        return
    var dot_alpha := smoothstep(0.0, 0.6, aim_progress)
    if dot_alpha <= 0.0:
        return
    var dot_size := Vector2.ONE * chevron_pixel_size
    var dot := Rect2((size * 0.5 - dot_size * 0.5).round(), dot_size)
    draw_rect(dot, Color(1, 1, 1, dot_alpha * 0.7))
