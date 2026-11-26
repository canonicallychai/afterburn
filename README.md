# Afterburn

A fast first-person action prototype built with Godot 4.7, Forward+, and Jolt Physics.

## Run the game

Import `project.godot` in Godot and press F5. Choose Movement, Combat, Campaign, 1v1 Test, or Animation Gallery.

| Input | Action |
|---|---|
| WASD / mouse | Move / look |
| Hold Space | Jump repeatedly on landing |
| Shift | Dash; three rechargeable charges |
| Hold Ctrl | Slide |
| Left mouse button | Sword swing; one follow-up can be buffered |
| F | Parry |
| Q | Revolver sequence |
| Esc | Pause, resume, settings, or training selection |

## Implemented gameplay

- Momentum-based ground movement, jumping, air strafing, dashing, and sliding.
- Directional slide steering, collision handling, low posture, and overhead clearance checks.
- Animated katana with alternating swings, close-range side coverage, parrying, and idle returns.
- Animated revolver with hitscan damage, aim-assist rings, ammo rewards, and cooldowns.
- Player health, kill healing, damage feedback, and shared five-second ragdoll death/respawn states.
- Damageable practice targets, a ranged parry dummy, and a melee claw dummy.
- Speed-based FOV, camera bob, recoil, slide shake, and weapon sway.
- Dash-charge crosshair, ammo and health meters, soft outer glows, and speed display.
- Separate viewmodel rendering, muzzle flashes, tracers, metallic parry sparks, and hit effects.
- Movement/combat training scenes, pause navigation, and saved graphics and audio settings.
- Master, SFX, and Music buses with volume sliders, plus menu and match music that crossfades when you enter or leave gameplay. Missing audio files use generated placeholders.
- Sounds for revolver draws and shots, sword swings, parries and deflections, dashes, slides, jumps, landings, and speed-based footsteps. The viewed player hears their own sounds unpanned and other players in 3D.
- Hit feedback: hit, kill, and hurt sounds; a red edge flash scaled by damage; camera shake on big hits; and a 70 ms hit-stop on kills. Screen shake can be turned off in Settings.
- Campaign enemies use the 3D character: red pursuers swing swords and amber gunners draw and fire revolvers. They ragdoll when defeated and stop at ledges.
- A two-level campaign with a level select and saved progress. Level 1 (The Climb) has three enemy fights, and finishing a level unlocks the next. See [campaign](docs/CAMPAIGN.md).

The **1v1 TEST** menu entry opens a map selector offering the default arena and saved maps from `Afterburn Maps/` (`res://Afterburn Maps`), then starts a local first-to-5 duel with two persistent players. Tab transfers local control; V shows the other POV; H toggles capsule overlays; R restarts the round or starts a rematch after match end. Both players can move, dash, slide, shoot, swing, and parry, with independent health and resources. Knockouts stop the round and reset both players after five seconds; the winning score ends the match. Opponents are monochrome in both POVs. Characters are scaled up 25%, and sword forward reach is 4 units. See [local 1v1 combat and independent input](docs/DUEL.md) for rules, checks, and the input interface intended for future online control.

Wall-running and ground-pounding are not implemented. Some movement-lab geometry retains names from earlier experiments.

## Project layout

| Folder | Contents |
|---|---|
| `assets/characters/player/` | Character model, textures, and permanent authored pose |
| `assets/weapons/models/` | Imported katana/revolver models and animation GLBs |
| `assets/weapons/effects/` | Effect artwork |
| `assets/audio/` | Optional `music/` and `sfx/` files; anything missing uses a generated placeholder ([file list](docs/AUDIO.md#supplying-audio-files)) |
| `scenes/` | Player, training, enemy, weapon, and UI scenes |
| `scripts/player/animation/` | Full-body animation and pose resource code |
| `scripts/testing/` | Duel arena and animation gallery drivers |
| `scripts/` | Player controllers, combat, weapons, UI, and settings |
| `tests/` | Suites grouped by animation, audio, combat, integration, movement, rendering, settings, UI, and weapons |
| `tools/` | Test runner and reusable visual preview scripts |
| `artifacts/` | Ignored logs, captures, diagnostics, and temporary cache |
| `docs/` | Movement reference and retrospective development records |

The older `revolver.fbx` and `revolver_viewmodel.tscn` are still used by the ranged dummy. Keep source assets, `.import` settings, and script/shader `.uid` files together. Godot manages the ignored `.godot/` cache; it is not source content.

## Settings

Open Settings from the selector or pause menu. Graphics controls include VSync, FPS cap, window mode, window resolution, render scale, MSAA, and a live FPS counter. Effects has a Screen shake toggle covering hit shake and the slide camera vibration. Audio has Master, Sound effects, and Music sliders; volume changes are heard immediately. Apply saves graphics to `user://graphics.cfg` and volumes to `user://audio.cfg`; Back discards unapplied changes. Native display behavior and visual effects need interactive playtesting. See [audio](docs/AUDIO.md) for buses, music selection, and the audio file list.

## Verification

Run a suite with a Godot executable on your PATH:

```powershell
godot --headless --path . --script tests/weapons/blade_swing_test.gd
```

The `tests/` folder contains movement, dash, slide, camera, weapon, parry, enemy, HUD, settings, and training-flow checks. Passing headless tests does not establish visual quality.

Run all headless suites with `./tools/run_tests.ps1 -Godot godot`, or add `-Group animation` to run a category. Logs are written to `artifacts/logs/tests/`. Rendering checks require a graphics-capable run to inspect pixels.

Reusable previews live in `tools/previews/`; for example, `godot --path . --script tools/previews/preview_gallery.gd` writes a gallery capture under `artifacts/captures/`.

## References

- [Project organization](docs/PROJECT_LAYOUT.md)
- [Character animation](docs/CHARACTER_ANIMATION.md)
- [Player-owned death state](docs/PLAYER_DEATH.md)
- [Animation gallery](docs/ANIMATION_GALLERY.md)
- [Movement tuning](docs/MOVEMENT.md)
- [Audio buses, music, and sound files](docs/AUDIO.md)
- [Hit sounds, edge flash, camera shake, and hit-stop](docs/HIT_FEEDBACK.md)
- [Campaign levels and enemies](docs/CAMPAIGN.md)
- [Development board](https://github.com/users/canonicallychai/projects/1)
- [Retrospective issue records](https://github.com/canonicallychai/afterburn/issues?q=label%3Aretrospective)
- `docs/github-retrospective.json`: reviewed implementation inventory.
- `docs/github-retrospective-published.json`: published issue links and identifiers.

The retrospective records describe the implementation when recorded; they are not historical sprint dates or a substitute for the current source code.



## Dev map toolkit

Choose **DEV MAP EDITOR** in game to build, save, load, and playtest maps using buttons. Available from Godot or exports with the `dev_maps` feature. For scene-based editing, duplicate `scenes/maps/duel_template.tscn`. See [map editing](docs/MAP_EDITOR.md).
