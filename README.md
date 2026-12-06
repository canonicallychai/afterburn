# Afterburn

A fast first-person action prototype built with Godot 4.7, Forward+, and Jolt Physics.

## Run the game

Import `project.godot` in Godot and press F5. On the title screen, choose SINGLEPLAYER for campaign level select, MULTIPLAYER for the DUEL menu and automatic Steam connection, or TESTING to open the existing selector for Movement, Combat, 1v1 Test, or Animation Gallery. OPTIONS opens the shared settings screen; EXIT closes the game.

SINGLEPLAYER switches the same menu to three right-aligned level buttons after an animated triangle transition. Locked levels appear dimmed until the preceding level is cleared. BACK or Esc reverses the transition to the main menu. MULTIPLAYER expands a centered panel with Steam avatar slots and centered HOST/JOIN options. HOST creates a Steam lobby with a four-digit code; JOIN looks up that code and completes host-owned code verification before admission. The code button copies it and briefly displays COPIED. READY/UNREADY syncs player readiness and changes the avatar frames to green. When both players are ready, the host sees START and the client sees passive WAITING. START verifies protoduel and loads the existing Steam 1v1 on both PCs. Readiness is locked during setup; BACK cancels it. Reaching the winning score automatically returns both players to this lobby with both players unready. The in-round Leave 1v1 action exits the lobby: if the client leaves, the host returns to its existing hosted lobby; if the host leaves, the client returns to HOST/JOIN. Steam disconnects use the same routes. The left + retries Steam when disconnected; the existing functional Steam lobby setup remains available through TESTING.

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
- Player health, kill healing, damage feedback, and shared five-second ragdoll death/respawn states.
- Damageable practice targets, a ranged parry dummy, and a melee claw dummy.
- Campaign enemies attack independently using their own attack timers, and each has an animated body. The Pursuer is a crawling Sapper Bot: its lights heat up through the windup before each claw slam, it flinches when hit, and it breaks apart on death. Its hitbox, health bar, and attack height fit the shorter body.
- The Gunner is a rifle-carrying alien that fires every 1.5 seconds for 50 damage, keeping 8 to 14 units away. Its rifle glows for the last 0.45 seconds before a shot, and a red aim laser shows where it will hit for the last 0.7 seconds. The aim freezes 0.25 seconds before the shot, so stepping off the laser dodges it; the shot can also be parried. The alien flinches when hit and plays a death animation before sinking away. `gunner_spawn` map entries spawn Gunners.
- Speed-based FOV, camera bob, recoil, slide shake, and weapon sway.
- Dash-charge crosshair, ammo and health meters, soft outer glows, and speed display.
- Separate viewmodel rendering, muzzle flashes, tracers, metallic parry sparks, and hit effects.
- Movement/combat training scenes, pause navigation, and saved graphics settings.

The **1v1 TEST** menu entry opens a map selector offering the default arena and saved maps from `maps/` (`res://maps`), then starts a local first-to-5 duel with two persistent players. Tab transfers local control; V shows the other POV; H toggles capsule overlays; R restarts the round or starts a rematch after match end. Both players can move, dash, slide, shoot, swing, and parry, with independent health and resources. Knockouts stop the round and reset both players after five seconds; the winning score ends the match. Opponents are monochrome in both POVs. Characters are scaled up 25%, and sword forward reach is 4 units. See [local 1v1 combat and independent input](docs/DUEL.md) for rules, checks, and the input interface intended for future online control.

Campaign progression, multiplayer, wall-running, ground-pounding, and audio are not implemented. Some movement-lab geometry retains names from earlier experiments.

## Project layout

| Folder | Contents |
|---|---|
| `assets/characters/player/` | Character model, textures, and permanent authored pose |
| `assets/weapons/models/` | Imported katana/revolver models and animation GLBs |
| `assets/weapons/effects/` | Effect artwork |
| `scenes/` | Player, training, enemy, weapon, and UI scenes |
| `scripts/player/animation/` | Full-body animation and pose resource code |
| `scripts/testing/` | Duel arena and animation gallery drivers |
| `scripts/` | Player controllers, combat, weapons, UI, and settings |
| `tests/` | Suites grouped by animation, combat, integration, movement, rendering, settings, UI, and weapons |
| `tools/` | Test runner and reusable visual preview scripts |
| `artifacts/` | Ignored logs, captures, diagnostics, and temporary cache |
| `docs/` | Movement reference and retrospective development records |

The older `revolver.fbx` and `revolver_viewmodel.tscn` are still used by the ranged dummy. Keep source assets, `.import` settings, and script/shader `.uid` files together. Godot manages the ignored `.godot/` cache; it is not source content.

Pause menus use a centered PAUSED title with RESUME, OPTIONS, and LEAVE, matching the title menu's panel, fonts, pixel edges, and typing animations. Campaign pause also includes RETRY, which restarts the current level from its beginning behind the white transition. Local games pause; online 1v1 keeps running. OPTIONS switches the same panel to inline graphics controls. Fullscreen, VSync, and FPS COUNT toggle ON/OFF; FPS limit, VOLUME, MUSIC, SOUND EFFECTS, and resolution cycle through arrow-only click areas. VOLUME, MUSIC, and SOUND EFFECTS range from 0 to 10; VOLUME controls all audio, while MUSIC and SOUND EFFECTS control their own buses. Only the value retypes when changed. APPLY appears for pending changes and saves/applies them; BACK discards unapplied edits without a warning. Resolution changes stretch the fixed canvas rather than clipping it. LEAVE returns campaigns to level select, editor playtests to the editor, training to the selector, and online players out of the 1v1 lobby.

## Graphics settings

Open Graphics settings from the selector or pause menu. Controls include VSync, FPS cap, window mode, window resolution, volume, music volume, sound effects volume, and a live FPS counter. Music files go in `assets/music/`; tracks are assigned to specific screens separately. Apply saves to `user://graphics.cfg`; Back discards unapplied changes. Native display behavior and visual effects need interactive playtesting.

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
- [Development board](https://github.com/users/canonicallychai/projects/1)
- [Retrospective issue records](https://github.com/canonicallychai/afterburn/issues?q=label%3Aretrospective)
- `docs/github-retrospective.json`: reviewed implementation inventory.
- `docs/github-retrospective-published.json`: published issue links and identifiers.

The retrospective records describe the implementation when recorded; they are not historical sprint dates or a substitute for the current source code.



## Dev map toolkit

Choose **DEV MAP EDITOR** in game to build, save, load, and playtest maps using buttons. Available from Godot or exports with the `dev_maps` feature. For scene-based editing, duplicate `scenes/maps/duel_template.tscn`. See [map editing](docs/MAP_EDITOR.md).

1v1 gameplay uses `assets/music/telemist - envy.mp3` through the Music bus, with a two-second equal-power crossfade at every loop. Playback continues between rounds and while paused, and stops when leaving the arena.

Campaign checkpoints are recorded after each cleared area. Death restores the last safe grounded position at that clear, full health, and completed encounters; the unfinished encounter resets. RETRY starts the whole level over. Checkpoints are scoped to the current level and map, including editor campaign playtests.

## Windows and macOS builds

Shared presets export Windows x86_64 and macOS universal builds from this project. Install matching Godot export templates, then use **Project > Export** or `tools/build.ps1`. Output goes to ignored `builds/windows/` and `builds/macos/`. See [build instructions](docs/BUILDING.md).

## Music credits

| Used in | Track | Artist / producer |
| --- | --- | --- |
| Main menu and submenus | [It won't come back.](https://mab502.bandcamp.com/track/it-wont-come-back) | MAB-502 |
| 1v1 | [envy](https://telemist.bandcamp.com/track/envy) | telemist |
| Campaign level 1 | [3 minute](https://audiomack.com/rfm-beats/song/3-minute) | RFM Beats |
| Campaign level 2 | ambient breakcore + dnb + tokyopill type beat | acegleem |
| Campaign level 3 | hellsing (breakcore X dnb) | [richmnkey](https://www.beatstars.com/MR4501978) |

## Enemy model credits

| Used for | Model | Source |
| --- | --- | --- |
| Pursuer body | SAP-1 Sapper Bot | Quandtum, BlendSwap |
| Gunner body and animations | Alien (Ch44), with idle, run, fire, hit, and death animations | Mixamo |
| Gunner rifle | "Aliens with Guns" | hawksnipe6, Sketchfab (CC-BY-4.0) |

The Blender scripts in `tools/blender/` turn the downloaded originals into the game files in `assets/characters/enemies/`.

Lobby code admission is host-validated; direct lobby IDs and Steam invites do not bypass it. See [lobby admission](docs/LOBBY_ADMISSION.md) for the handshake, attempt limits, and the security limits of four-digit codes. Both players need the updated build.
