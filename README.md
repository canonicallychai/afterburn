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

- **Jump height and air control:** 5-meter rises for single jumps, with a final 5-meter rise for another ground jump.
- **Air dash transfers:** elevated decks with 10-12 meter gaps for jumping and dashing between landings.
- **Dash to slide:** a flat runway with 1.15-meter clearance gates and 5-meter distance ticks. Compare 19.8 m/s slides with 27.72 m/s dash slides and paused recharge.
- **Slope comparison:** an 8-meter summit, access steps, and a broad ramp for uphill, downhill, and cross-slope slides.
- **Wall contact:** a head-on stopper for the 0.3-second slide cancellation and a separate long wall for angled glancing slides.
- **Ground pound and cancels:** a climb to a 19-meter drop deck and a marked landing target for air-dash-to-pound and pound-to-dash practice.

An additional east-edge wall is 170 meters long and 40 meters tall. Seven 5-meter access steps lead to a 35-meter-high launch ledge for wall-friction falls and wall-jump practice.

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

- A 15 m/s ground speed with instant direction changes and stopping. Dash speed does not carry into normal ground movement.
- Jumping starts at normal movement speed. Grounded WASD movement changes direction and stops instantly at 15 m/s. Landing clears horizontal air momentum immediately (active dashes and slides retain their own movement). Airborne movement retains horizontal velocity when input is released; WASD gradually steers toward a 15 m/s target at 90 m/s squared, without strafe speed gains. Active dashes and slides use their own movement rules. Landing jumps do not carry extra slide or dash speed into the next jump.
- A 22.5 m/s jump reaches roughly 7.9 meters on flat ground. There is no double jump. Airborne jumps require wall contact. Press Space while grounded during a ground dash to interrupt it, or within 0.2 seconds after it ends, to launch at 50 m/s horizontally in the dash direction (roughly 3.3 times running speed). This requires and consumes one additional dash bar and preserves momentum in the air; normal steering can redirect or slow it. Leaving the ground, jumping, starting another dash, or cancelling into a slide or ground pound clears the window. Holding Space does not repeat jumps.
- A 0.1-second grace period for jumping after leaving an edge and a 0.12-second jump input buffer before landing.
- Wall friction: while airborne, hold movement toward a contacted wall to brake your fall toward 6 m/s. Airborne slides touching a wall receive the same friction without requiring directional input. Outside a slide, releasing input or moving away restores normal falling. Rising jumps, wall-jump push-off, dashes, and ground pounds are unaffected.
- Wall jump: press Space while airborne and touching a wall to launch upward at normal jump strength and outward at 20 m/s. The outward push lasts 0.18 seconds before normal air steering resumes. Wall jumps can cancel dashes and ground pounds, and cost no dash bar. Each requires a fresh press and wall contact. A maximum of three wall jumps is allowed before landing resets the count; dashes do not reset it.
- Consistent movement speed on ramps and normalized diagonal input.
- Hold **Ctrl** to slide at 19.8 m/s, independent of entry speed. Sliding downhill on a ramp holds a fixed 21.78 m/s; uphill ramp slides slow to 15.4 m/s, and sideways ramp slides start at 19.8 m/s. Sliding off a ledge earns the same 10% boost as descending a ramp; the two do not stack. Once earned, the boost persists on flat ground, across slopes, and in the air for the rest of the slide. Uphill sliding still uses 15.4 m/s while on the slope. Ending the slide or a collision that stops horizontal momentum clears the boosts; glancing wall slides retain them. Direction starts from your movement. A/D smoothly steers up to 15 degrees left/right at 120 degrees per second; releasing the keys returns the steering offset to center. Steering does not accumulate into full turns, and camera rotation does not steer. Wall collisions can redirect the slide naturally. Collision response naturally blocks or redirects motion; if a head-on wall impact (within roughly 26 degrees of straight into the wall) stops you for 0.3 continuous seconds, the slide and its boost end and you stand when there is clearance. Release and press Ctrl again to start another slide. Angled impacts and sliding along a wall do not trigger this timeout. Pressing Ctrl at rest starts a forward slide in the direction you are facing. When already moving, the slide uses your movement direction. There is no separate crouch movement. Release Ctrl to return to normal movement when there is standing clearance. Jumping exits the slide in the air; holding Ctrl resumes sliding on landing using your landing velocity direction.

Tap **Shift** to dash on the ground or in the air. A fresh Shift press can interrupt an active dash, spending another bar and restarting the full dash in the newly selected direction. Dashing from an active slide keeps the low collider and camera while dash movement takes priority. Holding Ctrl continues the slide afterward, following the dash direction; releasing Ctrl ends the slide posture when there is standing clearance. Pressing Ctrl during a grounded dash immediately cancels it into a slide along the dash direction at 40% above normal slide speed (27.72 m/s on flat ground), without refunding the spent dash bar. The multiplier also applies on ramps and lasts until the slide ends; releasing Ctrl, jumping, dashing again, or ground pounding clears it. Pressing Ctrl while airborne interrupts an active dash and immediately starts a ground pound, without refunding the spent dash bar. After a ground pound lands, holding Ctrl does not start a slide; release and press Ctrl again to slide. Other slide interruptions resume sliding while Ctrl is held whenever the player is grounded and no longer dashing. WASD selects the dash direction; with no movement input it dashes forward horizontally. Each dash lasts 0.15 seconds, bursting at 135 m/s and easing toward 75 m/s with a gentle finish (averaging 90 m/s for roughly 13.5 meters) and consumes one of three stored charges. An airborne dash ends with 6 m/s horizontal momentum in its direction, which persists without input and can be steered with WASD. Ground movement, ground pounding, and new dashes take over horizontal movement. Vertical velocity is zero throughout the dash, suspending rising, falling, and gravity until it ends. While below capacity, one charge returns every 1.5 seconds; spending additional charges does not reset recharge progress. Sliding pauses dash recharge, including boosted dash slides; recharge resumes from the saved progress when the slide ends. Refilling an empty pool takes 4.5 seconds. A small white center dot is surrounded by three cyan radial dash-charge bars with a clear gap around the dot. Empty slots dim, and the next recharging slot fills progressively. Respawning restores all three charges.

Select the Player instance in the test scene to tune its exported movement settings in the Inspector. Wall jumps and ground pound are implemented; wall running remains planned.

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
