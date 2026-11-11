extends Control

@export_range(0.01, 1.0) var aim_transition_seconds: float = 0.15
@export var dash_center_gap: float = 48.0
@export var gun_center_gap: float = 10.0
@export_range(1.0, 8.0, 1.0) var chevron_pixel_size: float = 5.0
@export_range(0.0, 8.0, 1.0) var chevron_shadow_offset: float = 2.0
var charges: int = 3
var gun_active: bool = false
var aim_progress: float = 0.0
var displayed_dash_fill: float = 1.0
var chevrons: Array[ColorRect] = []
var chevron_shadows: Array[ColorRect] = []
@onready var player: Node = get_parent().get_parent()
@onready var weapon: Node = player.get_node("Camera3D/WeaponHolder")

func _ready() -> void:
    modulate.a = 0.9
    resized.connect(queue_redraw)
    for side in [-1.0, 1.0]:
        var chevron := ColorRect.new()
        chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var shader := ShaderMaterial.new()
        shader.shader = preload("res://scripts/ui/dash_chevron.gdshader")
        shader.set_shader_parameter("side", side)
        chevron.material = shader
        add_child(chevron)
        chevrons.append(chevron)
        for offset_side in [-1, 1]:
            var shadow := ColorRect.new()
            shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
            shadow.z_index = -1
            var shadow_material: ShaderMaterial = shader.duplicate()
            shadow_material.set_shader_parameter("shadow_only", true)
            shadow.material = shadow_material
            add_child(shadow)
            chevron_shadows.append(shadow)
    _update_chevrons()

func _process(delta: float) -> void:
    charges = clampi(player.dash_charges, 0, 3)
    gun_active = weapon.is_aiming()
    aim_progress = move_toward(aim_progress, 1.0 if gun_active else 0.0, delta / maxf(aim_transition_seconds, 0.001))
    var recharge: float = clampf(player.dash_recharge_elapsed / maxf(player.dash_recharge_seconds, 0.001), 0.0, 1.0) if charges < 3 else 0.0
    var fill := (float(charges) + recharge) / 3.0
    displayed_dash_fill = lerpf(displayed_dash_fill, fill, 1.0 - exp(-18.0 * delta))
    if fill <= 0.0 and displayed_dash_fill < 0.001:
        displayed_dash_fill = 0.0
    _update_chevrons()
    queue_redraw()

func _update_chevrons() -> void:
    var extent := Vector2(2, 4) * chevron_pixel_size
    var slide := smoothstep(0.0, 1.0, aim_progress)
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
        chevron.material.set_shader_parameter("fill", displayed_dash_fill)
        for shadow_index in range(2):
            var shadow := chevron_shadows[index * 2 + shadow_index]
            var offset_side := -1.0 if shadow_index == 0 else 1.0
            shadow.position = chevron.position + Vector2(offset_side * chevron_shadow_offset, 0.0)
            shadow.size = extent
            shadow.pivot_offset = extent * 0.5
            shadow.scale = chevron.scale
            shadow.visible = chevron.visible

func _draw() -> void:
    var dot_alpha := smoothstep(0.0, 0.6, aim_progress)
    if dot_alpha <= 0.0:
        return
    var dot_size := Vector2(2, 2) * chevron_pixel_size
    var dot := Rect2((size * 0.5 - dot_size * 0.5).round(), dot_size)
    for offset_side in [-1.0, 1.0]:
        draw_rect(Rect2(dot.position + Vector2(offset_side * chevron_shadow_offset, 0.0), dot.size), Color(0, 0, 0, dot_alpha))
    draw_rect(dot, Color(1, 1, 1, dot_alpha))
