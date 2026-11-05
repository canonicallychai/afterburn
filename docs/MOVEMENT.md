# Movement reference

The controller is [first_person_player.gd](../scripts/player/first_person_player.gd). Values below describe the default exported settings; individual player instances can override them in Godot.

## Controls

| Input | Behavior |
|---|---|
| WASD | Move on ground; steer momentum in air |
| Space | Ground jump; immediate wall jump when airborne against a wall |
| Shift | Dash; a new press interrupts an existing dash and spends another bar |
| Ctrl on ground | Crouch at rest; slide from at least 6 m/s; cancels an active dash into a boosted slide |
| Ctrl in air | Ground pound; interrupts dashes and wall runs |
| A / D during slide | Steer up to 15 degrees each way; sharper turns shed momentum |
| W during slide | Ease the slide heading toward camera yaw |
| Space while sliding with Ctrl held | Hop with retained slide velocity and friction progress |
| Space during ground dash, or within 0.2 s afterward | Boosted ground dash jump; costs an extra bar |
| Esc / left click | Release / capture mouse |

## Speed and timing values

| Setting | Default |
|---|---:|
| Ground movement | 15 m/s |
| Jump takeoff | 10 m/s upward |
| Gravity / terminal fall | 48 m/s squared / 68.75 m/s |
| Air steering / opposing-input braking | 90 m/s squared each |
| Ground dash jump | 25 m/s horizontally |
| Dash duration / average speed | 0.15 s / 90 m/s |
| Dash start / finish speed | 135 / 75 m/s |
| Dash recharge | 1 bar per 1 s; 3 stored bars |
| Post-air-dash momentum | 6 m/s |
| Minimum slide entry | 6 m/s |
| Normal slide entry speed | Fixed 23.76 m/s, independent of entry momentum |
| Crouch movement | None; stationary until standing |
| Grounded slide friction | Stops after 8 cumulative grounded seconds; hops pause the clock |
| Turn friction | Speed multiplied by exp(-0.05 x radians turned), in addition to ground friction |
| Ramp / ledge boost | One 1.1 multiplier per slide; does not reset friction |
| Uphill slide drag | Up to 18 m/s squared, scaled by uphill alignment |
| Dash-slide entry | 1.4 times normal slide speed: fixed 33.264 m/s |
| Head-on slide cancellation | 0.3 s blocked within about 26 degrees of head-on |
| Wall-run entry / minimum speed | 8 / 16 m/s |
| Wall-run maximum duration | 1.5 s per run |
| Wall-run gravity / maximum fall | 5 m/s squared / 3 m/s |
| Wall-run camera lean | 12 degrees |
| Wall friction fall target | 6 m/s; braking strength 90 m/s squared |
| Wall-jump outward push | 20 m/s for 0.18 s |
| Wall-jump limit | 3 before landing |
| Ground-pound descent | 81.25 m/s |

## Rules and interactions

The first-person controller is an ULTRAKILL-inspired starting point with tunable values, rather than a reproduction of its exact physics. It currently includes:

- A 15 m/s ground speed with instant direction changes and stopping. Dash speed does not carry into normal ground movement.
- Ordinary grounded jumps start at normal movement speed. Boosted dash jumps and slide hops are explicit exceptions. Grounded WASD movement changes direction and stops instantly at 15 m/s. Landing clears horizontal air momentum immediately (active dashes and slides retain their own movement). Airborne movement retains horizontal velocity when input is released; WASD steers at 90 m/s squared. Forward and sideways air steering preserve speed. Opposing input gradually brakes at 90 m/s squared, then accelerates in the requested direction after slowing through zero. Below boosted speed, air control targets 15 m/s. Active dashes and slides use their own movement rules. Holding Ctrl while hopping an active slide retains its momentum; ordinary landing jumps do not inherit dash speed.
- A 10 m/s jump under 48 m/s squared gravity reaches roughly 1 meter on flat ground, with about 0.42 seconds of airtime back to the same elevation. There is no double jump. Airborne wall jumps require contact; wall running activates automatically alongside a wall. Press Space while grounded during a ground dash to interrupt it, or within 0.2 seconds after it ends, to launch at 25 m/s horizontally in the dash direction (roughly 1.7 times running speed). This requires and consumes one additional dash bar and preserves momentum in the air; forward and sideways steering preserve its speed, while opposing input gradually slows it. Leaving the ground, jumping, starting another dash, or cancelling into a slide or ground pound clears the window. Holding Space does not repeat jumps.
- A 0.1-second grace period for jumping after leaving an edge and a 0.12-second jump input buffer before landing.
- Wall running: automatically activates while airborne alongside a wall at 8 m/s or more, only when traveling forward relative to where you face. Sideways or backward input blocks it, backward/sideways momentum cannot activate it, and turning away from the run direction ends it. Existing forward momentum works without input; no Space hold is required. Slides, dashes, ground pounds, head-on approaches, and wall-jump push-offs block activation. Entering a run cancels vertical momentum, including upward jump velocity. Each run lasts up to 1.5 seconds, moves along the wall at least 16 m/s while retaining faster entry momentum, reduces gravity to 5 m/s squared, and caps falling at 3 m/s. Camera lean indicates the run. Landing, losing wall proximity, dashing, ground pounding, or wall jumping ends it. Space release does not interrupt it. Normally only one wall run is allowed before landing. Exception: wall-jumping from an active run preserves forward momentum and permits a new run on a different wall facing the opposite direction (surface normals within about 46 degrees of opposite). The new run gets its full duration and can be jumped from for another opposite-wall transfer. Returning to the source wall without another run-to-jump transfer does not reset the allowance. Dashes, ground pounds, and ordinary wall jumps clear pending transfers. The three-wall-jump limit still applies, so at most three transfers are possible before landing.
- Wall friction: while airborne, hold movement toward a contacted wall to brake your fall toward 6 m/s. Airborne slides touching a wall receive the same friction without requiring directional input. Outside a slide, releasing input or moving away restores normal falling. Rising jumps, wall-jump push-off, dashes, and ground pounds are unaffected.
- Wall jump: press Space while airborne and touching a wall to launch upward at normal jump strength and outward at 20 m/s. The outward push lasts 0.18 seconds before normal air steering resumes. Wall jumps can cancel wall runs (including probe-only wall contact), dashes, and ground pounds, and cost no dash bar. Each requires a fresh press and wall contact. A maximum of three wall jumps is allowed before landing resets the count; dashes do not reset it.
- Consistent movement speed on ramps and normalized diagonal input.
- Grounded **Ctrl** crouches at rest, lowering the collider to 0.9 m and the eye height to 0.7 m. Crouching is stationary; WASD cannot move you until you stand. A fresh grounded Ctrl press starts a slide only with at least 6 m/s of existing horizontal velocity; walking normally qualifies. Holding Ctrl at rest never launches a slide, even with WASD pressed.
- Every normal slide starts at 23.76 m/s, independent of entry speed (the 6 m/s entry threshold still applies). Dash slides start at 33.264 m/s. Speed then decays with a gentle quadratic envelope, retaining about 94% after two grounded seconds and 75% after four, reaching zero after eight cumulative grounded seconds. Turning and collisions can reduce it further. The exhausted slide stays crouched; release Ctrl to stand when there is room. Continued movement input cannot move you afterward; release Ctrl to stand before walking. If overhead clearance prevents standing, you stay stationary and low. Fresh slides reset the friction clock; hops do not.
- Turning reduces current speed by `exp(-slide_turn_friction * radians_turned)`. A sharper turn loses more momentum, whether made with A/D or W camera-follow. With the default coefficient, a cumulative 90-degree turn retains about 92.4% of speed before other friction. No fixed speed is restored afterward; collisions can reduce momentum further.
- A/D smoothly steers up to 15 degrees each way at 120 degrees per second and adds a subtle 3-degree camera lean. Holding W smoothly follows camera yaw while retaining the A/D offset. Mouse-follow turning adds a subtle damped-spring roll up to about 4 degrees, with inertia and a quick pendulum-like settling sway (spring stiffness 240, damping 22). Wall-run lean takes priority. Spring stiffness and damping are exported for tuning. Looking up/down does not steer vertically. Camera-follow easing defaults to 5. Releasing W lets you look around without steering.
- Descending a ramp or sliding off a ledge earns one 10% multiplier per slide; they do not repeatedly stack or reset friction. Uphill travel applies additional deceleration proportional to alignment with the slope. Boosted momentum persists until friction, steering, collision, or an interruption removes it.
- Pressing Space while sliding and holding Ctrl hops without resetting horizontal velocity. The slide remains active in the air and continues on landing. Ground friction pauses in the air and resumes from its saved progress; steering can still cost speed. Jump presses are still discrete, with the existing coyote time and jump buffer. A hop does not grant another ledge boost, and sliding continues to block wall running, but dash stamina recharges normally.
- Releasing Ctrl ends the slide. Dash input is ignored during an active slide. Wall jumps and ground pounds interrupt it; only slide hops explicitly preserve the active slide. Ground pounds do not automatically slide on landing. A head-on wall stop still cancels the slide into standing after 0.3 seconds when there is clearance, while glancing contact preserves the remaining collision-resolved momentum.

Tap **Shift** to dash on the ground or in the air. A fresh Shift press can interrupt an active dash, spending another bar and restarting the full dash in the newly selected direction. Dashing is blocked during an active slide, including slide hops, and pressing Shift spends no bar. Release Ctrl to leave the slide before dashing. Cancelling an existing grounded dash into a slide remains allowed. Pressing Ctrl during a grounded dash immediately cancels it into a slide along the dash direction at a fixed 33.264 m/s (1.4 times normal slide entry speed), without refunding the spent dash bar. The multiplier also applies on ramps and lasts until the slide ends; releasing Ctrl, wall jumping, dashing again, or ground pounding clears it; slide hops retain it. Pressing Ctrl while airborne interrupts an active dash and immediately starts a ground pound, without refunding the spent dash bar. After a ground pound lands, holding Ctrl does not start a slide; release and press Ctrl again to slide. After interruptions other than a slide hop, release and press Ctrl again while grounded with sufficient entry speed to slide. WASD selects the dash direction; with no movement input it dashes forward horizontally. Each dash lasts 0.15 seconds, bursting at 135 m/s and easing toward 75 m/s with a gentle finish (averaging 90 m/s for roughly 13.5 meters) and consumes one of three stored charges. An airborne dash ends with 6 m/s horizontal momentum in its direction, which persists without input and can be steered with WASD. Ground movement, ground pounding, and new dashes take over horizontal movement. Vertical velocity is zero throughout the dash, suspending rising, falling, and gravity until it ends. While below capacity, one charge returns every 1 second; spending additional charges does not reset recharge progress. Dash stamina recharges normally while sliding, including boosted slides and airborne slide hops, at one bar per second. Refilling an empty pool takes 3 seconds. A small white aiming dot remains at screen center. Dash charges appear as three horizontal cyan bars in the bottom-left corner, labeled DASH. Empty slots dim, and the next recharging slot fills progressively. Respawning restores all three charges.

Select the Player instance in the test scene to tune its exported movement settings in the Inspector. Wall running, wall jumps, wall friction, and ground pound are implemented.


## Camera motion smoothing

Physics interpolation is enabled project-wide. The first-person camera is a top-level node with automatic interpolation disabled; each render frame follows the body's `get_global_transform_interpolated()` position. Mouse yaw/pitch remain immediate. Eye-height transitions and camera lean/spring effects run at render rate, while collisions and movement remain on physics ticks. Camera shake and FOV stay independent of the interpolation. Spawn and respawn reset interpolation history to prevent a trailing streak. Any external teleport code should call `_reset_camera_follow()` after repositioning the player.

This addresses likely camera stepping between physics ticks; visual verification is still needed on the user's display. The approach follows [Godot's manual camera interpolation guidance](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/advanced_physics_interpolation.html).

```sh
godot --headless --path . --script res://tests/camera_follow_test.gd
```

The new camera checks have not been run in Godot.

## Dynamic camera effects

Movement states use fixed FOV boosts above the base scene FOV (90 degrees by default), with smooth frame-rate-independent transitions. Speed does not scale the effect. Overlapping effects use the strongest active boost rather than adding together; slide combinations have explicit values.

| Movement | FOV boost | Default target |
|---|---:|---:|
| Dash | +18 degrees | 108 |
| Ground pound | +26 degrees | 116 |
| Ground dash jump | +18 degrees | 108 |
| Air-dash exit momentum | +6 degrees | 96 |
| Normal slide | +9 degrees | 99 |
| Ramp/ledge-boosted slide | +14 degrees | 104 |
| Dash slide | +18 degrees | 108 |
| Ramp/ledge-boosted dash slide | +22 degrees | 112 |
| Wall run | +14 degrees | 104 |
| Wall-jump push-off | +12 degrees | 102 |

Dash-jump and air-dash-exit effects persist until landing or another movement ability takes over. Wall-jump widening lasts through its push-off. Each boost has its own exported setting; `fov_transition_speed` controls smoothing. Normal movement returns to base FOV, and respawning restores it immediately. FOV combines with camera lean and ground-pound shake.


## Cancels and momentum resets

- Wall runs start automatically only during forward airborne travel. Sliding blocks activation. Entry immediately clears vertical velocity, so a jump cannot keep lifting the player during a run.
- Wall jumps interrupt wall runs, dashes, and ground pounds. A wall-run jump keeps along-wall momentum in addition to its outward push.
- A wall jump from an active run grants one opposite-wall transfer. The destination must be a different body with an opposing wall normal (dot product at most -0.7). Successful entry consumes the exception and begins a full new run. The three-wall-jump limit bounds the chain.
- Dashes, ground pounds, and ordinary wall jumps clear a pending opposite-wall transfer. Simply leaving a wall, changing walls, or waiting out the run does not reset the one-run allowance.
- Landing resets wall-jump and wall-run allowances and clears ordinary airborne horizontal momentum. Active dash and slide states keep their own movement rules.
- Ground-pound landings trigger a brief 0.22-second camera shake with 0.3-meter maximum vertical offset, fading smoothly to zero. Projection offsets keep the effect independent of mouse look, camera lean, and slide height. Ordinary landings do not shake. A ground pound stops horizontal movement and does not automatically turn into a slide on landing. Release and press Ctrl again to slide.
- Ramp and ledge slide boosts do not stack with each other; either can combine with the dash-slide multiplier. The boost survives leaving the ramp; friction and turning reduce it naturally, and ending the slide or stopping horizontal motion clears it.
- Forward/sideways air steering preserves speed without adding strafe speed. Opposing input brakes over time. Releasing WASD retains momentum. There is no normal double jump or airborne dash jump; slide hopping preserves existing momentum without adding speed.

## Testing

Run from the repository root:

```sh
godot --headless --path . --script res://tests/wall_run_test.gd
```

The suite contains 62 assertions covering automatic forward wall runs, slide exclusion, cancels, one-run limits, opposite-wall transfers, landing resets, vertical-momentum cancellation, air steering/braking, and the actual transfer-course geometry. It uses a test-only movement-control override because headless Godot cannot capture a mouse. A successful run prints `Wall run integration failures: 0`.

For interactive testing, open the main project and press F5. The east edge has the tall friction wall; Course 07 on the west edge has two parallel walls and three transfer markers. Restart an already running game after changing the controller. Automated checks validate physics/state transitions; movement feel and camera presentation still need hands-on playtesting.

### Dynamic slide checks

```sh
godot --headless --path . --script res://tests/slide_momentum_test.gd
```

The slide checks cover stationary crouch, minimum entry behavior, ground friction, retained hop momentum, the friction clock across landing, turn losses, exhaustion into crouch, and standing again. These tests were added for the dynamic slide update but have not been run in Godot; interactive and runtime verification are left to the user.
