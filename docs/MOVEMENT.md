# Movement reference

The controller is `scripts/player/first_person_player.gd`. The bottom-left meter displays horizontal speed in u/s. Combat, weapon recoil, first-person overlays and menus remain independent of movement.

## Controls

| Input | Behavior |
|---|---|
| WASD | Ground movement; gradual directional acceleration in air |
| Hold Space | Jump on each landing, including while standing still |
| Mouse yaw while moving | Build momentum; tighter continuous curves build speed faster |
| Hold Ctrl | Slide in the current movement direction; lower camera and collider |
| Ctrl at rest | Stationary slide posture; movement keys do not launch it |
| W / WA / WD + mouse during slide | Steer slide toward camera yaw and apply turn boosting |
| A / D + mouse yaw during slide | Apply camera-relative sideways steering force |
| S during slide | No effect |
| Release Ctrl | End slide and stand when overhead clearance permits |

## Current defaults

| Setting | Value |
|---|---:|
| Walk target | 15.625 u/s |
| Walk boost cap | 31.25 u/s |
| Start / baseline stop time | 0.15 / 0.3 seconds |
| Ground 180-degree steering time | 0.06 seconds |
| Shared intentional speed-loss rate | 52.083 u/s per second |
| Jump takeoff / gravity | 18 u/s / 28 u/s squared |
| Jump height / airtime | Approximately 5.79 units / 1.29 seconds |
| Air acceleration | 15.625 u/s squared |
| Terminal fall speed | 71.615 u/s |
| Slide entry multiplier | 92.4 / 40 = 2.31 |
| Moving slide launch minimum | 36.09375 u/s; faster incoming speed is preserved |
| Slide turn-boost cap | 72.1875 u/s (walking cap multiplied by 2.31) |
| Standing / slide collider | 1.8 / 0.9 units |
| Standing / slide eye height | 1.65 / 0.85 units, eased |
| Slide pendulum | 8-degree target roll, spring stiffness 100 / damping 12 |
| Head-on wall classification | Within approximately 26 degrees of directly into the wall |
| Minimum rebound speed | 7.8125 u/s |

## Walking, jumping and mouse momentum

Walking reaches its baseline speed over 0.15 seconds. Ground heading responds independently from acceleration, including while boost decays. All intentional speed drains use the shared fixed countdown rate; higher speed takes proportionally longer to stop. Ground release drains to zero. Stopping mouse turning while moving drains boost toward walking speed.

Mouse momentum is measured as horizontal camera degrees per second with a 35 ms exponential filter. The reference rate is 720 degrees/second, turn gain is 18.75, and the gain curve exponent is 0.7. Faster aligned turns strengthen acceleration further; 720 is not a braking threshold. Input opposing momentum brakes at the shared rate. Standing mouse motion cannot launch movement, and pitch/recoil do not count.

Reversing mouse yaw or changing WASD direction starts a gradual boost countdown toward baseline before a new boost can build. Ground steering remains responsive during that countdown. There is no instant reset.

Jumps preserve takeoff velocity in any horizontal direction. Releasing WASD or mouse movement in the air does not drain this carried velocity. Air input adds gradual projected acceleration. S brakes at the shared rate. Alternating A/D and mouse yaw while airborne bypasses standing reversal braking. Holding Space repeats jumps, but cannot double jump.

## Sliding

A grounded Ctrl press enters slide posture. Moving entry boosts to at least 36.09375 u/s; stationary entry remains at zero speed, even if W is held afterward. A slide coasts in its existing world-space direction while Ctrl remains held, including through a jump. There is no passive countdown below normal slide speed. Releasing Ctrl ends the slide; movement remains stationary under an obstruction until standing clearance is available.

Only W, WA or WD plus actual mouse yaw can steer a moving slide. A/D alone do not change direction. With actual mouse yaw, A/D applies camera-relative left/right acceleration (4 times walk speed per second), bending the existing slide momentum rather than snapping to camera forward. Mouse orientation rotates this sideways force. Steering preserves speed separately from the turn-speed boost. Sliding uses the same turn-speed gain curve as walking, with the launch multiplier applied to boost cap and gain to retain the same relative response. Mouse reversal drains excess speed toward slide launch speed at the common countdown rate. Stopping eligible mouse steering also drains excess boost toward slide speed. S has no slide braking or steering effect.

Slide camera height eases down. Mouse yaw drives a strong damped pendulum roll and small lateral offset only when a movement key is held. Stopping mouse input lets the spring settle; releasing Ctrl also eases it back to neutral. Walking bob is suppressed during the slide. Effects combine with weapon recoil without changing stored aim.

Wall responses use pre-collision momentum. A head-on hit above the rebound threshold reflects velocity, retaining 20�75% depending on speed. Low-momentum head-on contact stops instead. Angled contact redirects along the wall while retaining the incoming speed, with no bounce or glancing-contact speed penalty. Physical collision response is separate from intentional braking.

The camera follows interpolated body position with immediate mouse look. Walk bob is speed/direction dependent, with a 3.1 Hz base cadence and 2.4 cm lateral / 3.6 cm vertical amplitudes. Teleports should call `_reset_camera_follow()`; falling below Y=-20 respawns.

## Checks

```sh
godot --headless --path . --script res://tests/basic_movement_test.gd
godot --headless --path . --script res://tests/slide_test.gd
godot --headless --path . --script res://tests/camera_follow_test.gd
godot --headless --path . --script res://tests/revolver_camera_recoil_test.gd
```

Checks cover basic momentum, stationary repeated jumps, airborne carry, shared braking, slide entry/steering, camera lowering and pendulum settling, and actual high-speed/low-speed/glancing wall collisions. Visual tuning remains for in-game testing.

Standing ground friction: whenever standing ground movement is actively turn-boosting, additional ground drag removes excess speed at move_speed * standing_friction (15.625 * 0.25 = 3.90625 u/s squared). Walking traction preserves the normal baseline, and strong turn boosts can still overcome drag. When mouse turning stops or movement is released, the existing stronger 52.083 u/s-per-second braking already settles speed toward baseline or rest and is not stacked with this extra drag. Sliding and airborne carry are exempt from standing friction. Releasing Ctrl while grounded therefore starts standing speed settling immediately.

Releasing Ctrl engages dedicated standing traction at five times the normal drain (260.417 u/s squared). A normal 36.094 u/s slide settles to rest in about 0.14 seconds, or to 15.625 u/s walking speed in about 0.08 seconds with movement held. Faster slides take proportionally longer. Steering stays responsive during the transition, and turn boost cannot restart until it settles. Airborne release preserves carry until grounding.

Bunny hopping: takeoff carries horizontal velocity without ground friction. Hold Space to jump on subsequent landings. Airborne movement input changes momentum by projected acceleration rather than replacing it; no-input coasting preserves speed. A plus left mouse yaw and D plus right mouse yaw use a 3x air-acceleration multiplier, so coordinated alternating strafes can build speed naturally. Switching mouse/key direction in air does not trigger the standing boost-drain state. S remains an explicit fixed-rate brake. The airborne turn behavior uses projected acceleration instead of the separate walking mouse-speed bonus. Covered by tests/air_bhop_test.gd, including an actual multi-hop alternating strafe sequence.



Air movement restored to the version before the latest Source-style rewrite: base air acceleration 31.25 u/s squared, up to walking speed in the requested component, with 3x acceleration for matching A/D and mouse yaw. Jump momentum, S braking and held-Space hopping are preserved.

Latest tuning halves all airborne directional acceleration to 15.625 u/s squared (46.875 for matched strafes) and reduces gravity from 40 to 28, with jump takeoff still 18 u/s. Approximate jump height is 5.79 units and airtime 1.29 seconds.

Slide side steering now requires both A or D and actual mouse yaw. A/D alone has no steering effect. W-only mouse-follow remains available; when A/D is present, the side-force steering takes priority, including WA/WD. S has no effect during slides; head-on/glancing collision rules are unchanged.

Slide steering is unified as a camera-relative force selected by W/A/D (S ignored): W pushes forward, A left, D right, with diagonal combinations combining forces. It applies only alongside actual mouse yaw and bends existing momentum gradually. With no movement keys, looking around cannot change the slide direction. W no longer directly rotates slide velocity to follow camera heading. Steering preserves magnitude before the separate turn-speed boost is applied.

Slide wall bouncing is removed. Head-on wall contact stops horizontal slide motion; glancing contact still redirects along the wall while preserving speed.

Mouse yaw now immediately rotates existing slide momentum by its raw signed angle while a steering key is held. Direction response is independent of the smoothed mouse-speed bonus. W/A/D still supply their camera-relative steering force, but the mouse component no longer waits for that force to gradually bend momentum. Without movement keys, camera yaw does not redirect the slide.

Simple dash: Shift uses one of three charges and replaces all momentum with a fixed 45 u/s burst for 0.15 seconds. W takes priority and uses camera yaw and pitch; A/D/S select horizontal directions (combined diagonals supported), and no input dashes horizontally forward. Gravity and steering do not modify the active burst. Dashing is blocked while sliding, consumes no charge when blocked, and can replace an ongoing dash. Charges regenerate sequentially, one per second, including while sliding. Three bars appear below the speed meter. FOV eases toward +22 degrees during the burst and returns afterward. Existing movement resumes with the dash's remaining velocity.

Landing friction: airborne momentum coasts without passive friction. Landing while standing engages the same strong settling friction as exiting a slide: no input settles quickly to rest, while movement input settles excess speed toward walking speed. Slides and active dash bursts retain their separate handling. Jumping again preserves takeoff momentum.

Revolver ammo: starts at 200% charge (two bullets). Q requires at least 100%; 100% is spent at the actual one-second firing cue. Confirmed blade hits add 25% and damageable gun hits add 50%, with overflow carried between bullet segments and a 200% cap. Misses grant nothing and there is no passive ammo recharge. A two-segment white radial meter (29px radius, 5px thick) sits 2px above the thinner dash arc, using 30%-opaque white empty backgrounds. Active swings still block Q; the return remains interruptible.

Ammo kill reward: a lethal blade or gun hit grants 100% charge instead of the normal hit reward (not stacked). The 200% capacity cap still applies; a gun kill therefore refunds the bullet spent on that shot.

Gun reuse cooldown is fixed at the full gun clip plus katana return clip duration (currently 1.5167 + 0.75 = 2.2667 seconds), counted from Q activation. It continues independently of sword actions, including cancelling the return with a swing. Reaching idle early does not bypass it; swings cannot shorten or reset it. Active swings and insufficient ammo still independently block Q.

Player HP: 150 maximum, shown as an FF3131 red radial arc below and longer than the dash meter (54px radius, 6px thick, 85 degrees). Its white background is 30% opaque. Damage snaps the solid red HP bar down immediately and flashes red; the 30%-opaque red trail holds for 0.3 seconds, then eases down more slowly. Healing snaps a green bar to the new HP with green glow; the main red bar waits 0.3 seconds before easing upward to it. Every player blade or gun kill heals 75 HP, capped at 150. HP feedback lives on the player in both training modes. The existing immediate freeplay health reset at zero HP remains.

Melee practice dummy: purple 150 HP target on the left side of the combat arena, using three parallel white curved claw slashes, without a katana or arm rig. Entering its unobstructed 4-unit range triggers a 0.3-second windup, 0.2-second cut, and 0.35-second recovery, with 0.4 seconds between swings. Each cut can deal 25 damage once, checks range and facing at impact, and respects walls. Move away during windup to dodge; front-facing F parries block the claw strike and retain the 50% ammo reward. The body leans to telegraph the windup; the three diagonal claw arcs appear at the cut and fade over 0.24 seconds. Killing it stops attacks and clears the effect until its standard respawn.
