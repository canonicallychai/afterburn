# Afterburn

Afterburn is a fast-paced 3D first-person shooter built with Godot, inspired by **ULTRAKILL** and the indie game **CICADAMATA (2026)**. It focuses on fluid movement, challenging combat, and speedrunning, rewarding players who master movement abilities and weapons while navigating stages at high speed.

## Planned gameplay

The features below describe the project proposal. Basic first-person movement and jumping are implemented; the remaining features are planned.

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

The project includes a 3D movement test scene, configured as the main scene. It contains a 120 × 160 meter recovery floor, the original ramp and practice wall, and five labeled movement courses: a bunny-hop lane with 3–7 meter gaps, an elevated parkour ascent with narrow beams and transfer jumps, a 6-meter-high slide slope, a slide-gate runway, and dash-transfer islands. Colored surfaces distinguish the routes, and missed jumps land on the recovery floor for quick retries. The south edge remains open for fall/respawn testing. All geometry has collision. A basic first-person player supports mouse look, WASD movement, and jumping, with automatic respawning after falling off the platform. Advanced movement and combat have not been added yet.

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
4. Press **F5** to run the movement test scene, or open `scenes/testing/movement_test.tscn` and press **F6** to run it directly. Use **WASD** to move, the **mouse** to look, and **Space** to jump. Hold **Ctrl** to slide and tap **Shift** to dash. Press **Esc** to release the mouse; left-click to capture it again.

If you already cloned the repository, import the existing folder instead of cloning it again.

## Development workflow

### Movement prototype

The first-person controller is an ULTRAKILL-inspired starting point with tunable values, rather than a reproduction of its exact physics. It currently includes:

- A 12 m/s ground speed with fast acceleration and braking.
- Bunny hopping: press **Space** for each hop, timing presses with the 0.12-second jump buffer before landing. Holding Space does not repeat jumps. Immediate landing jumps preserve horizontal momentum before ground braking. Strafe with **A/D** while turning the mouse in the same direction to build speed in the air up to 26 m/s. Faster dash momentum is preserved without further speed gain; landing without jumping returns to normal ground movement. Airborne movement with no input preserves momentum.
- Stronger gravity and a jump reaching roughly 2 meters on flat ground.
- A 0.1-second grace period for jumping after leaving an edge and a 0.12-second jump input buffer before landing.
- Consistent movement speed on ramps and normalized diagonal input.
- Hold **Ctrl** to slide at 18 m/s, independent of entry speed. Sliding downhill on a ramp holds a fixed 22 m/s; uphill ramp slides slow to 16 m/s, and sideways ramp slides stay at 18 m/s. After leaving the ramp, speed eases back to 18 m/s over 0.8 seconds with a smooth curve while you keep sliding, including in the air. Ending the slide clears the boost. Direction comes from your movement, with no WASD or camera steering. Collision response naturally blocks or redirects motion; if a wall stops you, you remain stationary in the slide pose while Ctrl is held. Starting or resuming a slide requires movement; holding Ctrl at rest does not launch you. There is no separate crouch movement. Release Ctrl to return to normal movement when there is standing clearance. Jumping exits the slide in the air; holding Ctrl resumes sliding on landing using your landing velocity direction.

Tap **Shift** to dash on the ground or in the air. Dashing interrupts an active slide. After any interruption, holding Ctrl automatically resumes sliding whenever the player is grounded, moving, and no longer dashing. WASD selects the dash direction; with no movement input it dashes forward horizontally. Each dash travels at 32 m/s for 0.18 seconds and consumes one of three stored charges. While below capacity, one charge returns every two seconds; spending additional charges does not reset recharge progress. Refilling an empty pool takes six seconds. A small white center dot is surrounded by three cyan radial dash-charge bars with a clear gap around the dot. Empty slots dim, and the next recharging slot fills progressively. Respawning restores all three charges.

Select the Player instance in the test scene to tune its exported movement settings in the Inspector. Wall movement and ground pound remain planned.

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
```

Godot generates a local `.godot/` directory for imported assets and editor data. Keep it out of version control; commit source assets, scenes, scripts, and their associated Godot metadata.
