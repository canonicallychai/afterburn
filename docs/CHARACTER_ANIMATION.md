# Character animation

The shared full-body presentation is `scripts/player/animation/world_character.gd`. Duel actors drive it through `scripts/player/duel_player.gd`; the gallery uses `scripts/testing/animation_gallery_actor.gd`. Animation changes the visible skeleton without changing the gameplay capsule, hit timing, or first-person camera.

## Character assets

`assets/characters/player/` contains the original character GLB, its extracted textures, and their import settings. `poses/left_arm_idle.tres` permanently stores the authored left-arm pose; it does not require the deleted temporary posed GLB. `scripts/player/animation/arm_pose_reference.gd` defines that resource.

The pose uses local transforms throughout the arm and hand chains, including intermediate `.L.001` bones. The glove is weighted to Rigify control bones as well as deform bones, so the stored pose includes the left-hand controls and drivers. Arm transforms reset before each frame's layers to prevent accumulated stretching.

## Current animation layers

| Layer | Behavior |
|---|---|
| Death | Physics ragdoll with limited joints, head-tracked death camera, and five-second red death view |
| Idle | Breathing and weight shift over planted feet; authored left-arm hold and katana grip |
| Running / strafing | Velocity-driven alternating steps, level boots, and stronger free-arm sway |
| Jump / fall / land | Asymmetric knee tuck, released falling pose, and fall-speed-dependent landing compression |
| Slide | Seated hips, one straight leg, one raised bent knee, and default ankle angles; backward slides keep legs forward |
| Dash | Directional spine lean, lowered hips, and staggered trailing legs; 38-degree forward/back lean and 34-degree side lean |
| Turn in place | Torso follows aim while feet wait; 28-degree gap starts alternating 0.23-second steps |
| Large turns | A 90-degree gap adds a smoothed whole-pose turn without resetting the active step; catch-up retargets toward the latest facing |
| Katana swing | Curled elbow, shoulder windup, torso rotation, extended follow-through, and a controlled return; both combo slots repeat the same cut |
| Revolver sequence | Draw, aim hold, authored firing recoil, muzzle flash, and blend back to sword; driven by the combat sequence clock |
| Parry / deflection | Raised blade guard, shoulder/torso brace, distinct success reaction, and return to the weapon hold |

Mouse pitch remains layered over movement. The holding arm has restrained sway. Attack/parry layers blend out the idle corrections. Forward/back dash pitch follows the dash direction, including the head.

## Inspection and checks

Open **ANIMATION GALLERY** for independently looping displays, or press V in the duel to inspect from the opponent's POV. See [gallery controls](ANIMATION_GALLERY.md).

`tests/animation/` covers movement poses, turn thresholds, step continuity, weapon poses, local pose transfer, skinned finger geometry, and long-running arm stability. Gameplay and integration checks live in their own test groups.

The revolver world pose is handled by scripts/player/animation/world_gun_pose.gd. It retains the character limb lengths, applies hand-control and finger chains from the gun reference, aligns the steady muzzle with aim while preserving recoil, and shares the owner body render layer. Draw/hold/fire timing follows WeaponHolder; it does not change ammo, damage, or cooldowns.


