extends Control
const SOFT_GLOW := preload("res://scripts/ui/soft_glow.gd")
const LOCK_RED := Color("ff3131")
const GLOW_SECONDS: float = 0.4
const SHAKE_SECONDS: float = 0.22
var glow_remaining: float = 0.0
var glow_color := Color.WHITE
var shake_remaining: float = 0.0
var shake_offset := Vector2.ZERO

@export var radius: float = 54.0
@export var bar_width: float = 6.0
@export var arc_degrees: float = 85.0
var weapon: Node3D
var displayed_fill: float = 0.0

func _ready() -> void:
    modulate.a = 0.0
    resized.connect(queue_redraw)
    weapon.stability_increased.connect(_on_stability_increased)
    weapon.parry_rejected.connect(_on_parry_rejected)

func _on_stability_increased(locked: bool) -> void:
    glow_remaining = GLOW_SECONDS
    glow_color = LOCK_RED if locked else Color.WHITE
    queue_redraw()

func _on_parry_rejected() -> void:
    shake_remaining = SHAKE_SECONDS

func bar_color() -> Color:
    return LOCK_RED if weapon.stability_locked else Color.WHITE

func _process(delta: float) -> void:
    glow_remaining = maxf(0.0, glow_remaining - delta)
    shake_remaining = maxf(0.0, shake_remaining - delta)
    var elapsed := SHAKE_SECONDS - shake_remaining
    var strength := pow(shake_remaining / SHAKE_SECONDS, 2.0)
    shake_offset = Vector2(sin(elapsed * 110.0) * 4.0, sin(elapsed * 83.0) * 1.5) * strength
    displayed_fill = lerpf(displayed_fill, weapon.stability, 1.0 - exp(-18.0 * delta))
    if weapon.stability == 0.0 and displayed_fill < 0.002:
        displayed_fill = 0.0
    var target := 0.9 if weapon.stability > 0.0 else 0.0
    modulate.a = move_toward(modulate.a, target, delta * (14.0 if target > 0.0 else 6.0))
    queue_redraw()

func _draw() -> void:
    SOFT_GLOW.begin(self)
    var span := deg_to_rad(arc_degrees)
    var center := size * 0.5 + shake_offset
    var background := bar_color()
    background.a = 0.3
    draw_arc(center, radius, PI * 0.5 - span * 0.5, PI * 0.5 + span * 0.5, 64, background, bar_width, true)
    if displayed_fill > 0.0:
        var half := span * clampf(displayed_fill, 0.0, 1.0) * 0.5
        if glow_remaining > 0.0:
            var glow := glow_color
            glow.a = glow_remaining / GLOW_SECONDS
            SOFT_GLOW.arc(self, center, radius, PI * 0.5 - half, PI * 0.5 + half, 64, glow, bar_width)
        draw_arc(center, radius, PI * 0.5 - half, PI * 0.5 + half, 64, bar_color(), bar_width, true)
