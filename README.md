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

The movement lab has a 180 x 200 meter recovery floor with a 10-meter grid and six color-coded stations built around the current controller:

- **Jump height and air control:** 5-meter rises for single jumps, then a 10-meter rise for double jumps.
- **Air dash and timed jump:** elevated decks with 10-12 meter gaps, plus reminders for the 0.2-second dash-jump window, bar cost, and two-use limit.
- **Dash to slide:** a flat runway with 1.15-meter clearance gates and 5-meter distance ticks. Compare 18 m/s slides with 25.2 m/s dash slides and paused recharge.
- **Slope comparison:** an 8-meter summit, access steps, and a broad ramp for uphill, downhill, and cross-slope slides.
- **Wall contact:** a head-on stopper for the 0.3-second slide cancellation and a separate long wall for angled glancing slides.
- **Ground pound and cancels:** a climb to a 19-meter drop deck and a marked landing target for air-dash-to-pound and pound-to-dash practice.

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

The first-person controller is an ULTRAKILL-inspired starting point with tunable values, rather than a reproduction of its exact physics. It currently includes:

- A 15 m/s ground speed with instant direction changes and stopping, matching air control. Dash speed does not carry into normal ground movement.
- Jumping starts at normal movement speed. Grounded and airborne WASD movement immediately follows the pressed direction at the normal 15 m/s movement speed and stops horizontally on release, with no acceleration or retained momentum. Active dashes and slides use their own movement rules. Landing jumps do not carry extra slide or dash speed into the next jump.
- Stronger gravity and an 22.5 m/s jump reaching roughly 6.3 meters on flat ground. Press Space again in the air for a double jump. Landing restores the extra jump. For 0.2 seconds after an airborne dash ends, jumping uses one additional dash bar instead of the normal double jump. At most two dash jumps are allowed before landing resets the limit. Each dash jump requires a remaining bar and does not refresh the normal double jump; outside the window, only the normal double jump is available if unused. Holding Space does not repeat jumps.
- A 0.1-second grace period for jumping after leaving an edge and a 0.12-second jump input buffer before landing.
- Consistent movement speed on ramps and normalized diagonal input.
- Hold **Ctrl** to slide at 18 m/s, independent of entry speed. Sliding downhill on a ramp holds a fixed 19.8 m/s; uphill ramp slides slow to 14 m/s, and sideways ramp slides stay at 18 m/s. After leaving the ramp, speed eases back to 18 m/s over 0.8 seconds with a smooth curve while you keep sliding, including in the air. Ending the slide clears the boost. Direction comes from your movement, with no WASD or camera steering. Collision response naturally blocks or redirects motion; if a head-on wall impact (within roughly 26 degrees of straight into the wall) stops you for 0.3 continuous seconds, the slide and its boost end and you stand when there is clearance. Release and press Ctrl again to start another slide. Angled impacts and sliding along a wall do not trigger this timeout. Pressing Ctrl at rest starts a forward slide in the direction you are facing. When already moving, the slide uses your movement direction. There is no separate crouch movement. Release Ctrl to return to normal movement when there is standing clearance. Jumping exits the slide in the air; holding Ctrl resumes sliding on landing using your landing velocity direction.

Tap **Shift** to dash on the ground or in the air. Dashing from an active slide keeps the low collider and camera while dash movement takes priority. Holding Ctrl continues the slide afterward, following the dash direction; releasing Ctrl ends the slide posture when there is standing clearance. Pressing Ctrl during a grounded dash immediately cancels it into a slide along the dash direction at 40% above normal slide speed (25.2 m/s on flat ground), without refunding the spent dash bar. The multiplier also applies on ramps and lasts until the slide ends; releasing Ctrl, jumping, dashing again, or ground pounding clears it. Pressing Ctrl while airborne interrupts an active dash and immediately starts a ground pound, clearing the post-dash jump window without refunding the spent dash bar. After any interruption, holding Ctrl automatically resumes sliding whenever the player is grounded and no longer dashing. WASD selects the dash direction; with no movement input it dashes forward horizontally. Each dash lasts 0.15 seconds, bursting at 135 m/s and easing toward 75 m/s with a gentle finish (averaging 90 m/s for roughly 13.5 meters) and consumes one of three stored charges. An airborne dash ends with a small 6 m/s horizontal push in its direction that fades over 0.15 seconds, added to instant WASD movement. Landing, jumping, ground pounding, or starting another dash clears this push. Vertical velocity is zero throughout the dash, suspending rising, falling, and gravity until it ends. While below capacity, one charge returns every 1.5 seconds; spending additional charges does not reset recharge progress. Sliding pauses dash recharge, including boosted dash slides; recharge resumes from the saved progress when the slide ends. Refilling an empty pool takes 4.5 seconds. A small white center dot is surrounded by three cyan radial dash-charge bars with a clear gap around the dot. Empty slots dim, and the next recharging slot fills progressively. Respawning restores all three charges.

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
