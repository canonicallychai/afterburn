# Afterburn

Afterburn is a fast-paced 3D first-person shooter built with Godot, inspired by **ULTRAKILL** and the indie game **CICADAMATA (2026)**. It focuses on fluid movement, challenging combat, and speedrunning, rewarding players who master movement abilities and weapons while navigating stages at high speed.

## Planned gameplay

The features below describe the project proposal. The movement prototype is implemented as described below; combat, campaign, and multiplayer features remain planned.

### Movement

- First-person movement and jumping.
- Directional dashes and jump dashing for aerial mobility.
- Ground sliding and wall running.
- An airborne ground pound.

### Weapons and enemies

- Multiple weapons with distinct firing mechanics and individual animations.
- Weapon switching, damage, and hit detection.
- Enemies that detect, attack, and damage the player, with different behaviors and attack patterns.
- Enemy health and defeat through weapon combat.

### Single-player campaign

- At least three playable levels with unique layouts and enemy encounters.
- Level completion timers to encourage speedrunning.
- A complete gameplay loop with a beginning and an end.

### Multiplayer 1v1

- Two players competing in a small arena.
- Best-of-three matches with player-versus-player damage and hit detection.
- Player positions and health reset between rounds.
- Network synchronization of player movement and combat using Godot's multiplayer features.

### Optional features

If time permits, the project may include a final boss, alternate weapon firing modes, weapon upgrades, and additional weapon variety.

## Development approach

Gameplay will be programmed in **GDScript**. Initial development will focus on core movement and weapons, followed by enemy AI, campaign levels, and multiplayer. Individual mechanics will be tested before being combined into the full game.

The planned scope limits enemy AI to a manageable set of behaviors and multiplayer to two players in one arena. Optional features follow completion of the core mechanics. GitHub supports version control and collaboration, and UML diagrams will help plan the game's structure.

## Project status

The movement lab has a 180 x 200 meter recovery floor with a 10-meter grid and six color-coded stations built around the current controller:

- **Jump height and air control:** 5-meter rises for single jumps, with a final 5-meter rise for another ground jump.
- **Air dash transfers:** elevated decks with 10-12 meter gaps for jumping and dashing between landings.
- **Dash to slide:** a flat runway with 1.15-meter clearance gates and 5-meter distance ticks. Practice momentum-based slides, dash entries, turn losses, slide hopping, and stamina recharge during slides.
- **Slope comparison:** an 8-meter summit, access steps, and a broad ramp for uphill, downhill, and cross-slope slides.
- **Wall contact:** a head-on stopper for the 0.3-second slide cancellation and a separate long wall for angled glancing slides.
- **Ground pound and cancels:** a climb to a 19-meter drop deck and a marked landing target for air-dash-to-pound and pound-to-dash practice.

An additional east-edge wall is 170 meters long and 40 meters tall. Seven 5-meter access steps lead to a 35-meter-high launch ledge for wall-friction falls and wall-jump practice.

A west-edge transfer course has two 32-meter-tall walls along a 64-meter route, a 4-meter clear corridor, accessible launch and finish decks, and three transfer markers. Start at the south launch deck, face north, jump beside a wall, then press Space during each run to cross to the opposite wall. Missing a transfer drops you onto the recovery floor; landing resets the counters.

The center avenues stay open for returning to each station. Missed jumps land on the recovery floor; the south edge remains open to test falling and respawning. Course geometry has matching collision, and signs describe the current controls.

## Requirements

- Godot **4.7**, as specified in `project.godot`.
- Git for version control.
- VS Code is optional for editing scripts and working with Codex.

The project uses the **Forward+** renderer and **Jolt Physics** for 3D physics.

## Getting started

1. Clone the repository:

   ```sh
   git clone https://github.com/canonicallychai/afterburn.git
   cd afterburn
   ```

2. Open Godot's Project Manager, choose **Import**, and select `project.godot`.
3. Open the project in the Godot editor.
4. Press **F5** to open the training selector and choose **Movement** or **Combat**. Movement contains the existing practice courses; Combat is a flat 100 x 100 meter freeplay arena enclosed by 40-meter boundary walls, with a single damageable box dummy for hitscan practice and no other obstacles or enemies. Press **Esc** in either area to pause, resume, or choose another training. Alternatively, open `scenes/testing/movement_test.tscn` and press **F6** to run it directly. Use **WASD** to move, the **mouse** to look, and **Space** to jump. Hold **Ctrl** to slide and tap **Shift** to dash. Press **Esc** for the training pause menu; Resume captures the mouse again.

If you already cloned the repository, import the existing folder instead of cloning it again.

## Development workflow

### Movement prototype

The current controller supports momentum-based air steering, directional dashes and grounded dash jumps, momentum-based slides with turn friction, slide hops, stationary crouching, and ramp/ledge boosts, automatic forward wall runs, opposite-wall transfers, wall jumps, wall friction, and ground pound.

See [the movement reference](docs/MOVEMENT.md) for controls, all speed/timing values, interruption rules, transfer limits, momentum behavior, and testing instructions. The controller's exported settings remain tunable in the Player Inspector.

### Graphics settings

Open **Graphics settings** from the training selector or **Esc** pause menu. Toggle **VSync** off, choose an **FPS limit** (or Unlimited), then press **Apply**. The same screen controls windowed/borderless/exclusive fullscreen, window resolution, 3D render scale, MSAA anti-aliasing, and a live FPS counter. Lower render scale improves performance at the cost of sharpness; MSAA smooths polygon edges. Fullscreen uses the display resolution; the window-resolution selector applies to windowed mode.

Settings apply at runtime and are saved in `user://graphics.cfg`, then restored on startup across both training areas. Defaults resets the form; Apply saves it. Back or Esc discards unapplied edits and returns to the previous menu. Gameplay stays paused while changing settings from training. VSync can still limit rendering to the display refresh rate even when the FPS limit is Unlimited.

```sh
godot --headless --path . --script res://tests/graphics_settings_test.gd
```

Graphics scripts compile and the settings/UI integration checks pass in headless mode, without opening a window. The status area reads back the active FPS cap, render scale, MSAA, and VSync mode. If the host window rejects VSync or display mode, it reports that instead of silently claiming success. Native-window VSync/fullscreen behavior and visual presentation still need local playtesting.

### Placeholder blade

A rectangular steel-colored blade with a simple dark grip and guard is mounted on the right side of the first-person camera. It rests low across the body, angled inward toward the left like a held katana. Its pose is editable on `Camera3D/BladeHolder`, and its geometry is in `scenes/weapons/blade_viewmodel.tscn`. Left click swings the blade for 0.5 seconds. Clicks alternate between a top-left-to-bottom-right cut and a top-right-to-bottom-left cut, with eased wind-up, a broad overhead arc rotating around the right-hand grip, forward extension through the cut, and smooth shortest-path recovery. One additional click can be buffered during a swing for a fluid combo. At 0.22 seconds into each swing, a frontal melee check deals 50 damage once per target within 6 meters; walls block hits, and targets behind the player are excluded. The dummy uses the same damage numbers and health-bar feedback for melee hits. The Q-triggered revolver remains in the left hand. Drawing it immediately hides the blade and cancels active swings, buffered clicks, and pending melee hits. Swinging stays locked throughout the gun sequence and a subsequent eased 0.5-second blade return to rest; clicks during this lock are ignored. Drawing the gun again also interrupts the blade return.

### Revolver prototype

Press **Q** while the mouse is captured to play the left-handed revolver sequence. It stays hidden otherwise. The 1.5-second sequence draws with an eased swing for 0.5 seconds, holds a steady angled aiming pose for 0.5 seconds without changing FOV, fires exactly at the end of the first 1.0 second, then recoils and holsters over the final 0.5 seconds. The shot also kicks the camera upward by 6 degrees with a subtle 1-degree roll and backward movement, recovering over 0.24 seconds without changing the stored mouse aim or zoom. During the first 1.0 second only, white camera-facing target rings overlay living enemies, including through scenery. Main rings project a 3.2-meter radius around each target and appear only while the crosshair is inside a separate invisible 4.5-meter detection radius. Aim assist still requires the crosshair inside the visible main ring at firing time. At the firing instant, a crosshair inside a ring redirects the hitscan to that target; overlapping rings select the closest screen-space center. Outside rings, the shot follows the crosshair. Targets behind the camera, destroyed targets, and targets beyond weapon range are excluded. Walls still block the shot. Hitscan aim is sampled before recoil. Additional Q presses during playback are ignored. The shot is a 200-meter crosshair hitscan dealing 50 damage; it uses the camera aim at firing time, ignores the player collider, and stops at the first wall or target. Physics resolves the sampled ray on the next physics tick. Each shot produces a large white 65 ms cartoon starburst muzzle flash anchored to the barrel through recoil, independent of the world-space tracer and a white 50 ms tracer from the barrel to the actual hitscan impact (or maximum range on a miss). The tracer is cosmetic; damage remains immediate hitscan. Audio is not implemented.

In Combat training, the orange box dummy starts 20 meters in front of spawn. It has 150 HP, displayed as a camera-facing health bar above it instead of numeric health. Hits flash the dummy and spawn a floating damage number at the impact point. Damage numbers render through foreground geometry so they remain readable when objects block the hit location. Three revolver hits destroy it; it respawns after two seconds for repeated practice.

The FBX is in `assets/weapons/models/`; `scenes/weapons/revolver_viewmodel.tscn` supplies the temporary material and import orientation. The animation is controlled by `scripts/weapons/revolver_sequence.gd` on the player's camera-mounted `WeaponHolder`.

```sh
godot --headless --path . --script res://tests/revolver_sequence_test.gd
```

### Working on the project

- Open the same project folder in Godot and VS Code.
- Use Godot to edit scenes, manage resources, and playtest.
- Use VS Code and Codex to edit scripts, investigate bugs, and review Git changes.
- Save a scene in Godot before asking Codex to modify its file, then reload it when Godot detects the external change.
- Work on focused features and playtest each change before committing.

When asking Codex for help, describe the intended behavior, steps to reproduce any bug, and relevant Godot errors. Include screenshots when appearance or layout matters.

## Repository layout

```text
project.godot   Godot project settings
icon.svg        Project icon
README.md       Setup and development guide
scenes/testing/ Movement test scene with collision and lighting
scenes/player/  Reusable first-person player scene
scripts/player/ First-person movement and mouse look
docs/           Movement mechanics reference
tests/          Headless movement regression checks
```

Godot generates a local `.godot/` directory for imported assets and editor data. Keep it out of version control; commit source assets, scenes, scripts, and their associated Godot metadata.

### Movement regression checks

Run the wall-running integration checks with Godot:

```sh
godot --headless --path . --script res://tests/wall_run_test.gd
```

The suite runs 62 assertions for wall-run activation and limits, slide exclusion, wall jumps and opposite-wall transfers, vertical-momentum cancellation, landing resets, air steering/braking, and the transfer course. See [the movement reference](docs/MOVEMENT.md#testing) for details.

### Training selection checks

```sh
godot --headless --path . --script res://tests/training_flow_test.gd
```

Checks cover both training destinations, arena boundary collision, the equipped player, and pause/resume/return navigation.

### Dynamic slide checks

```sh
godot --headless --path . --script res://tests/slide_momentum_test.gd
```

The latest dynamic slide changes have not been run in Godot; playtest and run the checks locally. See the movement reference for the eight-second grounded friction rule and hopping behavior.

### Hitscan and dummy checks

```sh
godot --headless --path . --script res://tests/revolver_hitscan_test.gd
```

Covers the one-second firing instant, shot-time aim, single-hit damage, misses, wall obstruction, range, and dummy destruction/respawn. These new checks have not been run in Godot.

### Revolver feedback checks

```sh
godot --headless --path . --script res://tests/revolver_effects_test.gd
godot --headless --path . --script res://tests/revolver_camera_recoil_test.gd
```

The feedback checks cover the one-shot muzzle flash, tracer collision endpoints and misses, fading/cleanup, and camera recoil recovery. They pass headlessly; visual tuning remains for interactive playtesting. The flash uses a sharp SVG starburst on an emissive particle quad, with local coordinates and zero particle velocity so it follows the actual gun tip. It does not add a persistent light to the arena.

### Dummy feedback checks

```sh
godot --headless --path . --script res://tests/dummy_feedback_test.gd
```

Checks verify the 150 HP health bar, 50-damage floating numbers, three-hit destruction, popup fading/cleanup, respawn, and camera-facing bar orientation.

### Blade swing checks

```sh
godot --headless --path . --script res://tests/blade_swing_test.gd
```

Checks cover alternating diagonal cuts, half-second duration, one buffered follow-up, 50-damage frontal hits, one hit per target per swing, range, and wall obstruction.

Blade parry and firing practice: press **F** to raise the blade across the view for a 1-second parry animation. Its defensive window starts immediately and lasts 0.4 seconds; the remaining 0.6 seconds is recovery. It blocks incoming shots within a 120-degree front cone based on the camera direction at impact. Parrying cancels swings and buffered melee hits, and prevents new swings during recovery. The gun cancels parries and blocks starting one during its sequence or the blade return.

The blue **Parry Dummy** in combat training carries the same revolver model. A blade strike toggles its firing on or off without damaging it. While active it tracks the player and fires a 50-damage hitscan every 1.5 seconds, with the same white muzzle star and brief tracer; walls block its shots. Gun damage still affects this dummy normally. Successful parries prevent damage and show a 0.15-second full-screen high-contrast black-and-white effect. The enemy tracer terminates on the blade edge at the parry contact point, emitting 22 world-space sparks with outward velocity, gravity, collision bounces, and a 0.5-second lifetime. The combat HUD shows 150 player health and a parry counter; missed parries flash red, and health resets to 150 when depleted for uninterrupted practice.

`tests/parry_test.gd` covers timing, direction, damage prevention, melee activation/deactivation, actual dummy hitscan, gun interruption, and recovery locks. Visual pose and shader appearance need interactive playtesting.
Successful parries immediately replace the defensive animation with a 0.5-second left-to-right deflection, then blend through the existing 0.6-second parry recovery. Both deflections and normal cuts move the hand along a spatial arc while rotating the rigid blade around the grip. The success animation closes the defensive window. Swings can cancel it after 0.25 seconds; normal parry recovery can be cancelled after 0.25 seconds of recovery (0.65 seconds after pressing F). Cancelled swings blend from the current blade pose. New parries remain locked until recovery; drawing the gun still cancels it.
