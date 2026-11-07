# Afterburn

Afterburn is a fast-paced 3D first-person shooter built with Godot, inspired by **ULTRAKILL** and the indie game **CICADAMATA (2026)**. It focuses on fluid movement, challenging combat, and speedrunning, rewarding players who master movement abilities and weapons while navigating stages at high speed.

## Planned gameplay

The features below describe the project proposal. The movement prototype is implemented as described below; combat, campaign, and multiplayer features remain planned.

### Movement

- First-person movement and jumping.
- Directional dashes and jump dashing for aerial mobility.
- Ground sliding and wall running.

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

The movement controller currently provides basic WASD movement and Space jumping. Hold Space to jump repeatedly, including while stationary. The movement lab retains its practice geometry for walking, jumping, falls and respawning. Combat training contains the gun, blade and parry dummies. Advanced movement abilities are removed while the controller is rebuilt.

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
4. Press **F5** to open the training selector and choose **Movement** or **Combat**. Movement contains the existing practice courses; Combat is a flat 100 x 100 meter freeplay arena enclosed by 40-meter boundary walls, with a single damageable box dummy for hitscan practice and no other obstacles or enemies. Press **Esc** in either area to pause, resume, or choose another training. Alternatively, open `scenes/testing/movement_test.tscn` and press **F6** to run it directly. Use **WASD** to move, the **mouse** to look, and **Space** to jump. Hold **Space** to jump repeatedly, even while stationary. Press **Esc** for the training pause menu; Resume captures the mouse again.

If you already cloned the repository, import the existing folder instead of cloning it again.

## Development workflow

### Movement prototype

Walking targets 15.625 u/s with a 0.15-second buildup and shared 52.083 u/s-per-second braking. Mouse turning builds momentum toward a 31.25 u/s walking cap, with faster continuous curves accelerating more strongly. Reversing mouse or movement direction drains boost gradually while ground steering stays responsive. Holding Space repeatedly jumps, including at rest; jumps carry horizontal momentum. Current jump takeoff is 19.5 u/s under 96 u/s squared gravity.

Hold Ctrl to slide with a lowered camera/collider. Moving entry launches at 36.09375 u/s (the 92.4/40 conversion applied to current walk speed); stationary entry stays stationary. W/WA/WD enable mouse-only slide steering and walking-style turn boosting; S brakes. A strong movement-key-gated pendulum camera spring follows mouse turns. Head-on wall collisions rebound according to momentum or stop low-speed slides; angled hits glide without speed loss. The horizontal speed readout remains at bottom left.

See [the movement reference](docs/MOVEMENT.md) for current values, collision rules, camera behavior and headless checks.

### Graphics settings

Open **Graphics settings** from the training selector or **Esc** pause menu. Toggle **VSync** off, choose an **FPS limit** (or Unlimited), then press **Apply**. The same screen controls windowed/borderless/exclusive fullscreen, window resolution, 3D render scale, MSAA anti-aliasing, and a live FPS counter. Lower render scale improves performance at the cost of sharpness; MSAA smooths polygon edges. Fullscreen uses the display resolution; the window-resolution selector applies to windowed mode.

Settings apply at runtime and are saved in `user://graphics.cfg`, then restored on startup across both training areas. Defaults resets the form; Apply saves it. Back or Esc discards unapplied edits and returns to the previous menu. Gameplay stays paused while changing settings from training. VSync can still limit rendering to the display refresh rate even when the FPS limit is Unlimited.

```sh
godot --headless --path . --script res://tests/graphics_settings_test.gd
```

Graphics scripts compile and the settings/UI integration checks pass in headless mode, without opening a window. The status area reads back the active FPS cap, render scale, MSAA, and VSync mode. If the host window rejects VSync or display mode, it reports that instead of silently claiming success. Native-window VSync/fullscreen behavior and visual presentation still need local playtesting.

### Placeholder blade

A rectangular steel-colored blade with a simple dark grip and guard is mounted on the right side of the first-person camera. It rests low across the body, angled inward toward the left like a held katana. Its pose is editable on `Camera3D/BladeHolder`, and its geometry is in `scenes/weapons/blade_viewmodel.tscn`. Left click swings the blade for 0.5 seconds. Clicks alternate between a top-left-to-bottom-right cut and a top-right-to-bottom-left cut, with eased wind-up, a broad overhead arc rotating around the right-hand grip, forward extension through the cut, and smooth shortest-path recovery. One additional click can be buffered during a swing for a fluid combo. At 0.11 seconds into each swing, a frontal melee check deals 50 damage once per target within 6 meters; walls block hits, and targets behind the player are excluded. The dummy uses the same damage numbers and health-bar feedback for melee hits. The Q-triggered revolver remains in the left hand. Drawing it immediately hides the blade and cancels active swings, buffered clicks, and pending melee hits. Swinging stays locked throughout the gun sequence and a subsequent eased 0.5-second blade return to rest; clicks during this lock are ignored. Drawing the gun again also interrupts the blade return.

### Revolver prototype

Press **Q** while the mouse is captured to play the imported revolver sequence. It stays hidden otherwise. The complete Q sequence uses the imported `shoot` clip from `shoot animation.glb`, including its arms, gloves, and revolver. The gun retains its exported `hand_tweak.R` BoneAttachment3D and grip transform; the player no longer instantiates the separate FBX revolver. A muzzle marker is placed on the imported barrel tip and carries the white starburst flash, while tracers sample that animated marker. The original procedural draw/recoil/holster motion is replaced. The complete clip plays at its authored speed for its actual imported duration (approximately 1.52 seconds). The shot fires exactly at 1.0 second. Completion signals, hiding the gun and beginning the 0.5-second blade return wait until the full clip finishes, so swings unlock at approximately 2.02 seconds. This does not change FOV. The complete rig is aligned from the two arm roots in its rest pose, with the camera centered between the shoulders and the gun naturally in the right hand. Framing follows the character rather than centering or leveling the weapon. Viewmodel scale and arm-center framing are adjustable in `scripts/weapons/animated_revolver.gd`; gun placement is authored in the GLB. The shot also kicks the camera upward by 10 degrees in 25 ms, with 1.8 degrees of roll and an 8.5 cm backward kick, easing back with a tiny settling overshoot over 0.32 seconds without changing the stored mouse aim or zoom. During the first 1.0 second only, white camera-facing target rings overlay living enemies, including through scenery. Main rings project a 3.2-meter radius around each target and appear only while the crosshair is inside a separate invisible 4.5-meter detection radius. Aim assist still requires the crosshair inside the visible main ring at firing time. At the firing instant, a crosshair inside a ring redirects the hitscan to that target; overlapping rings select the closest screen-space center. Outside rings, the shot follows the crosshair. Targets behind the camera, destroyed targets, and targets beyond weapon range are excluded. Walls still block the shot. Hitscan aim is sampled before recoil. Additional Q presses during playback are ignored. The shot is a 200-meter crosshair hitscan dealing 50 damage; it uses the camera aim at firing time, ignores the player collider, and stops at the first wall or target. Physics resolves the sampled ray on the next physics tick. Each shot produces a larger glowing white 100 ms four-point star muzzle flash anchored to the barrel through recoil, independent of the world-space tracer and a thick white 100 ms tapered tracer with a pointed head, soft outer glow and animated narrowing from the barrel to the actual hitscan impact (or maximum range on a miss). The tracer is cosmetic; damage remains immediate hitscan. Audio is not implemented.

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
godot --headless --path . --script res://tests/basic_movement_test.gd
```

The suite checks basic WASD movement, normalized diagonal speed, repeated stationary jumping, removed special-movement controls and HUD, and respawning.

### Training selection checks

```sh
godot --headless --path . --script res://tests/training_flow_test.gd
```

Checks cover both training destinations, arena boundary collision, the equipped player, and pause/resume/return navigation.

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

The blue **Parry Dummy** in combat training carries the same revolver model. A blade strike toggles its firing on or off without damaging it. While active it tracks the player and fires a 50-damage hitscan every 1.5 seconds, with the same white muzzle star and brief tracer; walls block its shots. Gun damage still affects this dummy normally. Successful parries prevent damage without a screen flash. The enemy tracer terminates on the blade edge at the parry contact point, emitting 22 world-space sparks with outward velocity, gravity, collision bounces, and a 0.5-second lifetime. The combat HUD shows 150 player health and a parry counter; missed parries flash red, and health resets to 150 when depleted for uninterrupted practice.

`tests/parry_test.gd` covers timing, direction, damage prevention, melee activation/deactivation, actual dummy hitscan, gun interruption, and recovery locks. Visual pose and shader appearance need interactive playtesting.
Successful parries immediately replace the defensive animation with a 0.5-second left-to-right deflection, then blend through the existing 0.6-second parry recovery. Both deflections and normal cuts move the hand along a spatial arc while rotating the rigid blade around the grip. The success animation closes the defensive window. Swings can cancel it after 0.25 seconds; normal parry recovery can be cancelled after 0.25 seconds of recovery (0.65 seconds after pressing F). Cancelled swings blend from the current blade pose. New parries remain locked until recovery; drawing the gun still cancels it.

First-person rendering: arms, revolver, blade and player muzzle flash use an isolated geometry layer rendered into a transparent SubViewport, composited above the world and below HUD/impact effects. The viewmodel retains its own depth buffer for correct overlap between its meshes, while walls cannot cover it. Its camera follows gameplay camera pose, dynamic FOV, aspect and viewport size; world tracers and enemies remain in the main scene.

Player gunshots trigger a softer 0.14-second black screen flash, with a 45 ms eased fade-in, 75 ms eased fade-out, and 65% maximum black opacity. A separate transparent effects pass shows the white tracers above the screen darkening. Muzzle flares remain depth-tested with their gun models rather than being drawn in that overlay, so the gun correctly occludes the flash. Enemy shots and parries do not trigger this effect. Normal enemy tracers remain brief (50 ms).

Continuous mouse curves redirect existing momentum to follow the requested heading without bleeding speed from normal steering. Tighter circles build speed faster, tapering toward the current 25 u/s cap. Reversing against current movement still brakes momentum.

Stopping mouse turning while moving drains extra speed above walking speed at a fixed 41.667 u/s per second. Faster speeds take proportionally longer to count down; losses are not percentage-based.

Reversing mouse yaw direction (right-to-left or left-to-right) drains turn-earned boost toward the 12.5 u/s walking baseline at the same fixed 41.667 u/s per second used when mouse turning stops. New turn boost is suspended until this countdown finishes; continued turning in the new direction then builds speed again. There is no instant reset.

Jumps now use 7.5 u/s upward speed under 108 u/s squared gravity (roughly 0.17 units high and 0.11 seconds airborne). Takeoff retains the current horizontal velocity in any direction. Releasing WASD or stopping mouse yaw while airborne preserves that velocity; ground stopping/boost decay resumes after landing. Air input adds gradual directional acceleration at 25 u/s squared instead of replacing launch direction; opposite input can brake it. Explicit mouse-turn reversal still drains earned boost.

Changing WASD direction triggers the same gradual boost countdown as reversing mouse yaw. Every intentional horizontal speed drain goes through one shared 41.667 u/s-per-second function: released movement, mouse stopping, key/mouse direction changes, and opposing input on ground or in air. Turn angle and mouse speed do not multiply braking. Boost-only drains stop at walking speed; complete stopping drains continue to zero. Airborne coasting without input retains momentum.

Movement defaults are scaled down by 50%: walking 12.5 u/s, turn-boost cap 25 u/s, jump velocity 7.5 u/s, gravity 108 u/s squared, air acceleration 25 u/s squared, and shared braking 41.667 u/s squared. Acceleration, stopping, steering, jump airtime, and turn-speed thresholds retain their timing; jump height is approximately 0.17 units. Combat, camera recoil, world geometry and mouse sensitivity are unchanged.

Gravity is restored to 108 u/s squared. With the halved 7.5 u/s jump velocity, jumps reach approximately 0.17 units and last 0.11 seconds at equal elevation.

The camera has subtle grounded walk bob based on actual speed and movement direction, with smooth settling at rest/in air. It layers with gun recoil and keeps mouse aim unchanged.

Movement speeds are halved again: walking 12.5 u/s, boost cap 25 u/s, jump velocity 7.5 u/s, air acceleration 25 u/s squared, terminal fall speed 57.292 u/s, turn acceleration 12, and shared braking 41.667 u/s squared. Gravity remains 108. Starting, stopping and ground steering timings remain 0.15, 0.3 and 0.06 seconds.

Latest tuning: movement speeds/accelerations increased 25%; walk 12.5 u/s, turn boost cap 25 u/s, jump takeoff 7.5 u/s, shared braking 41.667 u/s squared. Gravity remains 108. Walk-bob frequency is 3.5 Hz, with its existing amplitude unchanged.

Current movement tuning: walk 15.625 u/s, boost cap 31.25 u/s, air acceleration 31.25 u/s squared, turn gain 18.75, shared braking 52.083 u/s squared, terminal fall speed 71.615 u/s. Jump takeoff is raised separately to 18 u/s under unchanged gravity 108, giving approximately 1.5 units height and 0.33 seconds airborne. Camera bob remains at its current strength and 3.1 Hz base frequency.
