# Movement reference

Controller: `scripts/player/first_person_player.gd`. Values below are current defaults; scene overrides and future tuning may change them.

## Controls and behavior

- WASD moves on the ground and accelerates in the air. Diagonal input is normalized.
- Hold Space to jump on each landing. Takeoff preserves horizontal momentum.
- Continuous mouse turning builds capped ground momentum. Ground direction reversals drain excess speed gradually.
- Air strafing matched with mouse turning accelerates more strongly. Backward input brakes airborne movement.
- Shift consumes one of three dash charges. Forward dashes follow camera pitch; side/backward dashes stay horizontal. Dashing is blocked during slides.
- Hold Ctrl to slide. Entry preserves faster incoming momentum. W/A/D with mouse movement steer; S is ignored while sliding.
- Sharp slide flicks scrub speed. Head-on wall impacts stop slides; angled impacts redirect along the wall.
- Releasing Ctrl ends the slide, with stronger grounded braking. A blocked ceiling prevents standing up.
- Falling below the world resets position, velocity, charges, and camera effects.

## Defaults

| Setting | Value |
|---|---:|
| Walking speed | 15.625 units/s |
| Ground turn-momentum cap | 31.25 units/s |
| Acceleration / baseline stopping time | 0.15 / 0.30 s |
| Ground steering time | 0.06 s |
| Jump velocity | 18 units/s |
| Gravity | 56 units/s squared |
| Approximate jump height / airtime at equal elevation | 2.89 units / 0.64 s |
| Air acceleration | 15.625 units/s squared |
| Matched air-strafe multiplier | 3 |
| Terminal fall speed | 71.615 units/s |
| Dash speed / duration | 45 units/s / 0.25 s |
| Dash recharge | 1 charge per 1.25 seconds, up to 3 |
| Air-dash exit speed cap | 1.2 times walking speed |
| Slide speed multiplier | 1.617 |
| Moving slide entry minimum | Approximately 25.27 units/s |
| Slide turn-momentum cap | Approximately 50.53 units/s |
| Standing / sliding collider height | 1.8 / 0.9 units |
| Standing / sliding camera height | 1.65 / 0.85 units |

## Camera and hands

FOV increases smoothly by 0.65 degrees per unit/s of actual travel, capped at +30 degrees. Sliding subtracts 8 degrees from the baseline. Walking bob, recoil, and spring-based dash/slide tilt layer on the camera without overwriting stored mouse aim.

Grounded slide friction creates independent hand and camera vibration. Frequency and intensity build gradually with speed and are capped. **Settings › Screen shake** turns off the camera part; the hands keep vibrating. The katana also transitions to a slide pose over 0.25 seconds, including during its idle return.

## Tests

Relevant suites: `basic_movement_test.gd`, `air_bhop_test.gd`, `simple_dash_test.gd`, `slide_test.gd`, and `camera_follow_test.gd` in `tests/movement/`.
