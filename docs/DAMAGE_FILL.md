# Reusable damage fill

`res://scripts/combat/damage_fill.gd` and `damage_fill.gdshader` implement the effect for training dummies, ranged/melee dummy variants, and duel player bodies. There is no enemy-specific shader or player-only implementation.

Add a component to an enemy, then pass its visual subtree or single MeshInstance3D after it enters the scene tree:

```gdscript
const DAMAGE_FILL := preload("res://scripts/combat/damage_fill.gd")
var damage_fill: Node3D

func _ready() -> void:
    damage_fill = DAMAGE_FILL.new()
    add_child(damage_fill)
    damage_fill.setup($VisualModel)

func on_damaged() -> void:
    damage_fill.show_damage(health, max_health)

func on_respawn() -> void:
    damage_fill.clear()
```

Supply only visuals, excluding UI, collision debug meshes, and unrelated attachments. The component discovers meshes and renders opaque white copies into an isolated mask world. Skinned copies mirror the source skeleton poses and blend shapes; source geometry and materials stay untouched. Each relevant camera renders the combined silhouette to one mask texture, and a single canvas pass applies the health fill and transparency. Overlapping hair, clothing, and limbs therefore cannot stack the 50% background opacity. The same process runs independently for the main view and inset, with a horizontal fill boundary in each.

Only cameras that can see the source render layers receive the composite, preserving first-person body hiding. Mask viewports and composites stop rendering when the effect is hidden; deleting or rebinding the component releases them. The effect retains its previous through-wall silhouette behavior during the brief hit flash.

`hit_color`, `lifetime`, and `background_opacity` are configurable. The full silhouette has a red backdrop at 50% opacity that stays full-height regardless of health; the opaque red foreground displays remaining health. Both fade together with the hit effect. `show_damage(current, maximum)` flashes remaining health; zero health hides the fill. `set_health(fraction)` updates health without restarting the timer, `flash()` restarts it, and `clear()` restores hidden full health. `setup(new_visual_root)` releases previous masks and rebinds. Removing the component cleans up its mask nodes.

Bounds are gathered at setup time, while the silhouette follows skeleton deformation continuously. Rebind if replacing or rescaling mesh geometry within the visual subtree. Moving, rotating, or scaling the visual root needs no rebind.

Checks: `damage_fill_test.gd`, `damage_fill_render_test.gd`, `dummy_feedback_test.gd`, and `duel_test.gd` cover generic reuse, static and skinned targets, fading, death/respawn, render layers, and cleanup.

The render test samples single-mesh and overlap pixels in both POVs, checks uniform 50% background opacity and opaque foreground, and verifies the fade. Run it with a rendering-capable Godot process to execute the pixel checks.
