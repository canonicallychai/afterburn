# Local 1v1 combat

Open **1v1 TEST / Local players**. Both sides are persistent players with independent movement, aim, health, ammo, sword combos, parries, stability, and cooldowns. Tab changes local keyboard/mouse ownership and the viewed camera. V toggles the other camera; H toggles actual capsule overlays. Opponent bodies are monochrome in either POV. The shared [damage-fill component](DAMAGE_FILL.md) provides a flat screen-aligned red health fill, with the skinned character geometry only masking its silhouette, like the training dummy; the same fill is shared across all body parts and projected independently in each POV. The outer gun aim-assist circle fits the opponent model without padding; the thick pixel-stepped lock reticle stays at 2.5 times the collision capsule's horizontal width, ignoring height. Its outward ticks start at 4 rotations per second and ease their angular speed to zero over 0.8 seconds, with a long slow tail. Starting RPS and duration are configurable on the target overlay. Rotation is integrated from that speed curve and stops at its natural final angle without snapping. Every targeting circle shares the model midpoint throughout the animation. Player health uses a smooth masked inner arc concentric with the outer speedometer, sharing its 240-degree sweep with clearance for the speedometer ticks and a 4-unit pixel grid only at the moving fill edge, retaining damage trails, healing lead, and glow. Two vertical ammo bars sit side by side beside the bottom endpoint of the circular meters. Damage direction is shown separately as a circular HUD bar: each hit grows 25 degrees in both directions from its unseen damage-angle point, using the stability bar's randomized pixel edges, holds at full opacity, then closes inward from both ends over the final 0.3 seconds of its two-second lifetime without fading. Opening remains 0.12 seconds. The unfilled ring is transparent; pixelated ends angle outward, extending farther along the inner edge and narrowing toward the outer edge. A second touching outer ring has a much smaller triangular fill at each damage direction, tapering to an outward point. Each gun remembers previously acquired targets: only the first acquisition spins; returning to the same target immediately shows the finished lock state, within the same Q sequence. A new successful Q activation resets this memory, so the target spins again. Each gun instance keeps its own sequence history.

The default match is first to 5 round wins, configurable via `rounds_to_win` on the arena. A knockout ends the round immediately and cancels outstanding attacks for both players. After 5 seconds, both players return to their spawns with 150 health, zero ammo charge, 3 dashes, zero stability, and no active weapon actions. The winning score stops the match until R starts a rematch. R during an active match restarts the current round without changing the score.

## Independent input providers

A future network controller can enable `actor.set_external_input_enabled(true)` and supply `actor.submit_input(command)`. Both actors can use separate providers concurrently. `set_controlled` determines the local camera/HUD and local keyboard input; it does not change an external provider or exchange player transforms.

Command fields:

| Field | Value |
|---|---|
| `move` | Vector2, x strafe and y forward/back (forward = -1), limited to length 1 |
| `look` | Vector2 of yaw/pitch deltas in radians |
| `jump`, `slide` | Held booleans |
| `dash`, `swing`, `parry`, `fire` | One-time action booleans, sent only on press |

Submit a complete held-state command every physics tick, and omit action booleans on subsequent ticks. Look deltas are consumed at submission; actions are consumed on the next physics tick. If no new commands arrive for 0.25 seconds, held inputs and unconsumed actions clear. Actors resolve movement, hit queries, damage, parry timing, and ammo locally; commands do not specify hit results or damage amounts.

This is a local simulation interface, not a network protocol. Online work still needs peer assignment, server authority, ordered/timestamped input, replicated snapshots and combat events, interpolation/prediction, and latency testing. Full-body animation is presentation driven by the local combat state; the arena HUD also identifies the opponent's attack/parry state for testing.

## Audio

Each actor plays its own movement and weapon sounds through a `PlayerAudio` node. The player on screen hears their own sounds unpanned and the opponent positioned in 3D, so Tab also swaps whose sounds are unpanned. The match music plays for the whole duel. See [audio](AUDIO.md).

## Checks

Run `tests/integration/duel_match_test.gd` for simultaneous independent input, real sword/gun parries, knockout handling, round resets, and rematches. `tests/integration/duel_parry_test.gd` covers both players' timing/direction rules; `tests/integration/duel_test.gd` covers presentation, hitboxes, ownership, and hit feedback.

## Character presentation

See [character animation](CHARACTER_ANIMATION.md) for the current animation layers, permanent pose resource, tuning, and checks, and [animation gallery](ANIMATION_GALLERY.md) for inspection controls.


## Gun-sequence direction warning

A separate transparent HUD ring shows short white arcs toward active gun threats from players and shooting dummies through the [universal gun-threat interface](GUN_THREATS.md). It appears immediately, tracks movement and camera yaw, and closes inward over 0.18 seconds on completion/cancellation. It ignores the observer's own gun and supports multiple simultaneous threats. The 9-unit-wide arcs start at 12% fill and ease to 10 degrees on each side over the sequence, with large randomized pixel edges, with a 9-unit gap beyond the outer damage bar. Geometry follows the damage indicator radius on resize, and both render below the pause menu. Implementation: scripts/ui/gun_sequence_indicator.gd; checks: tests/ui/gun_sequence_indicator_test.gd.



## Full opponent POV

V now shows the opponent's actual HUD, first-person weapon, targeting, damage/gun-warning rings, world-label overlay, postprocessing, and kill effects inside the inset. Player-owned CanvasLayers are routed to that viewport; the active player's layers stay on the main viewport. The inset renders the full HUD layout before downscaling with aspect preserved. Tab reroutes presentation between the same actors without granting preview input or resetting state. Hiding the inset disables its extra HUD/weapon/world-UI rendering. Camera-specific damage-fill composites keep their own viewport routing. Checks: tests/integration/dual_pov_hud_test.gd; rendered preview: tools/previews/preview_dual_pov.gd.

## Hit feedback

Landing a hit plays a hit confirmation for the attacker, and taking one flashes the screen edges red and plays a hurt cue. Revolver hits also shake the victim's camera, and a knockout plays a kill confirmation with a 70 ms hit-stop. See [hit feedback](HIT_FEEDBACK.md).

## Death state

A lethal hit leaves a physics-driven ragdoll visible to the opponent. Fifteen collision bodies with limited cone/twist joints drive the existing rig, including Rigify helper branches. The dead player's camera follows the physical head position and orientation. Their gameplay HUD and first-person weapons are hidden under a red overlay at exactly 50% opacity, routed to the main view or inset as appropriate; the pause menu remains above it. The default death/round delay is five seconds. Round reset restores the live skeleton and camera and removes the temporary bodies/joints. Match-end rematch behavior remains unchanged. Checks: tests/integration/player_ragdoll_test.gd; preview: tools/previews/preview_player_ragdoll.gd.


Death is owned by the shared [PlayerDeathState](PLAYER_DEATH.md) on each player instance, including training players. The arena observes its death signal for scoring and reads its timer for round progression; it does not implement death or maintain a separate death countdown.

