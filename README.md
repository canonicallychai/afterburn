# Afterburn

A fast first-person action prototype built with Godot 4.7, Forward+, and Jolt Physics.

## Run the game

Import `project.godot` in Godot and press F5. Choose Movement or Combat training.

| Input | Action |
|---|---|
| WASD / mouse | Move / look |
| Hold Space | Jump repeatedly on landing |
| Shift | Dash; three rechargeable charges |
| Hold Ctrl | Slide |
| Left mouse button | Sword swing; one follow-up can be buffered |
| F | Parry |
| Q | Revolver sequence |
| Esc | Pause, resume, graphics settings, or training selection |

## Implemented gameplay

- Momentum-based ground movement, jumping, air strafing, dashing, and sliding.
- Directional slide steering, collision handling, low posture, and overhead clearance checks.
- Animated katana with alternating swings, close-range side coverage, parrying, and idle returns.
- Animated revolver with hitscan damage, aim-assist rings, ammo rewards, and cooldowns.
- Player health, kill healing, damage feedback, and freeplay health resets.
- Damageable practice targets, a ranged parry dummy, and a melee claw dummy.
- Speed-based FOV, camera bob, recoil, slide shake, and weapon sway.
- Dash-charge crosshair, ammo and health meters, soft outer glows, and speed display.
- Separate viewmodel rendering, muzzle flashes, tracers, metallic parry sparks, and hit effects.
- Movement/combat training scenes, pause navigation, and saved graphics settings.

Campaign progression, multiplayer, wall-running, ground-pounding, and audio are not implemented. Some movement-lab geometry retains names from earlier experiments.

## Project layout

| Folder | Contents |
|---|---|
| `assets/weapons/models/` | Imported katana/revolver models and animation GLBs |
| `assets/weapons/effects/` | Effect artwork |
| `scenes/` | Player, training, enemy, weapon, and UI scenes |
| `scripts/` | Gameplay, rendering, HUD, and settings code |
| `tests/` | Headless regression suites |
| `docs/` | Movement reference and retrospective development records |

The older `revolver.fbx` and `revolver_viewmodel.tscn` are still used by the ranged dummy. Keep source assets, `.import` settings, and script/shader `.uid` files together. Godot manages the ignored `.godot/` cache; it is not source content.

## Graphics settings

Open Graphics settings from the selector or pause menu. Controls include VSync, FPS cap, window mode, window resolution, render scale, MSAA, and a live FPS counter. Apply saves to `user://graphics.cfg`; Back discards unapplied changes. Native display behavior and visual effects need interactive playtesting.

## Verification

Run a suite with a Godot executable on your PATH:

```powershell
godot --headless --path . --script tests/blade_swing_test.gd
```

The `tests/` folder contains movement, dash, slide, camera, weapon, parry, enemy, HUD, settings, and training-flow checks. Passing headless tests does not establish visual quality.

## References

- [Movement tuning](docs/MOVEMENT.md)
- [Development board](https://github.com/users/canonicallychai/projects/1)
- [Retrospective issue records](https://github.com/canonicallychai/afterburn/issues?q=label%3Aretrospective)
- `docs/github-retrospective.json`: reviewed implementation inventory.
- `docs/github-retrospective-published.json`: published issue links and identifiers.

The retrospective records describe the implementation when recorded; they are not historical sprint dates or a substitute for the current source code.
