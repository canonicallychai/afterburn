# Afterburn

A fast first-person action prototype built with Godot 4.7, Forward+, and Jolt Physics.

## Run the game

Import `project.godot` in Godot and press F5. Choose Movement, Combat, 1v1 Test, or Animation Gallery.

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
- Speed-based FOV, camera bob, recoil, slide shake, and weapon sway.
- Dash-charge crosshair, ammo and health meters, soft outer glows, and speed display.
- Separate viewmodel rendering, muzzle flashes, tracers, metallic parry sparks, and hit effects.
- Movement/combat training scenes, pause navigation, and saved graphics settings.

The **1v1 TEST** menu entry opens the local first-to-5 duel arena with two persistent players. Tab transfers local control; V shows the other POV; H toggles capsule overlays; R restarts the round or starts a rematch after match end. Both players can move, dash, slide, shoot, swing, and parry, with independent health and resources. Knockouts stop the round and reset both players after five seconds; the winning score ends the match. Opponents are monochrome in both POVs. Characters are scaled up 25%, and sword forward reach is 4 units. See [local 1v1 combat and independent input](docs/DUEL.md) for rules, checks, and the input interface intended for future online control.

## Multiplayer Networking (Prototype)

AFTERBURN includes an experimental multiplayer lobby using Godot's ENet networking system. Players can host or join a two player session over UDP port 7000.

### Testing multiplayer locally

1. Open project in Godot.
2. Navigate to Debug > Customize Run Instances and configue 2 instances.
3. Press F5 to launch both instances.
4. In first instance, select Multiplayer > Host Game (127.0.0.1 for testing purposes).
5. In second instance, select Multiplayer > Join Game with matching IP.
6. Verify that both instances display 2/2 players.
7. Disconnect second instance and verify that host updates to 1/2 players.
8. Reconnect to verify the session accepts another connection.

### Current Functionality

- Host a session with one remote client.
- Join a session using an IP address.
- Display connection status and player count.
- Handle client disconnections, connection failures, and host disconnections.
- Disconnect and reconnect without restarting the game.

### Current Limitations

This implementation establishes the networking and lobby foundation only. Networked player spawning, movement synchronization, combat synchronization, damage replication, and online match management have not yet been implemented.

The existing 1v1 TEST mode is a separate local duel prototype and does not currently use ENet multiplayer.

Campaign progression, online multiplayer gameplay, wall-running, ground-pounding, and audio are not implemented. Some movement-lab geometry retains names from earlier experiments.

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

## Graphics settings

Open Graphics settings from the selector or pause menu. Controls include VSync, FPS cap, window mode, window resolution, render scale, MSAA, and a live FPS counter. Apply saves to `user://graphics.cfg`; Back discards unapplied changes. Native display behavior and visual effects need interactive playtesting.

## Verification

Run a suite with a Godot executable on your PATH:

```powershell
godot --headless --path . --script tests/weapons/blade_swing_test.gd
```

### Multiplayer regression tests

Run the networking and training-flow tests:

```powershell
godot --headless --path . --script tests/network_manager_test.gd
godot --headless --path . --script tests/integration/training_flow_test.gd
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
