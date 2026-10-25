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
- **Dash to slide:** a flat runway with 1.15-meter clearance gates and 5-meter distance ticks. Compare 19.8 m/s slides with 27.72 m/s dash slides and paused recharge.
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
4. Press **F5** to run the movement test scene, or open `scenes/testing/movement_test.tscn` and press **F6** to run it directly. Use **WASD** to move, the **mouse** to look, and **Space** to jump. Hold **Ctrl** to slide and tap **Shift** to dash. Press **Esc** to release the mouse; left-click to capture it again.

If you already cloned the repository, import the existing folder instead of cloning it again.

## Development workflow

### Movement prototype

The current controller supports momentum-based air steering, directional dashes and grounded dash jumps, steerable slides with persistent ramp/ledge boosts, automatic forward wall runs, opposite-wall transfers, wall jumps, wall friction, and ground pound.

See [the movement reference](docs/MOVEMENT.md) for controls, all speed/timing values, interruption rules, transfer limits, momentum behavior, and testing instructions. The controller's exported settings remain tunable in the Player Inspector.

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

The suite runs 42 assertions for wall-run activation and limits, slide exclusion, wall jumps and opposite-wall transfers, vertical-momentum cancellation, landing resets, air steering/braking, and the transfer course. See [the movement reference](docs/MOVEMENT.md#testing) for details.
