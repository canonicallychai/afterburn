# Campaign

## Enemies

Campaign enemies (`scripts/enemies/`) use the same 3D character as players. `enemy_body.gd` gives each pursuer and gunner a `Body` node holding the player character model and its code-driven animation layers (`world_character.gd`), tinted per enemy type. Collision, AI and damage are unchanged. The old capsule `Visual` stays in the scene but hidden, for tools and older tests.

| Enemy | Colour | What the body shows |
|---|---|---|
| Pursuer (`campaign_melee_enemy`) | Red | Runs while chasing. Its windup, cut and recovery drive the sword swing: coil from 0 to 0.18 s, cut from 0.18 to 0.34 s (the hit lands in this window), then follow-through to 0.5 s. |
| Gunner (`campaign_gunner`) | Amber | Raises its revolver while it has a clear shot. The first shot after spotting you draws and aims over one shot interval. Later shots recoil for 0.2 s and settle back to aim. The pose's muzzle flash fires on the real shot. |

Both kinds also turn in place, tilt their aim toward the player, and play air and landing poses from their movement.

- **Hits** flash the body's red health fill (`damage_fill.gd`), as on training dummies and duel players.
- **Defeat** turns the body into the player ragdoll, pushed away from the player, and drops its weapons. The body is removed after `corpse_seconds` (8 s).
- **Kill flashes** outline the character's meshes instead of the capsule.
- **Ledges**: before stepping, an enemy probes for floor 0.9 units ahead and won't take a drop deeper than `max_step_down` (1.5 units). Pursuers wait at a gap instead of walking off it.
- **Falling out of the map** below `fall_out_height` (−20) counts as a defeat. Kill zones only damage players, so without this a fallen enemy could leave its encounter impossible to clear.

Creating a body takes about 5 ms when its encounter starts, and animating one takes about 0.4 ms per frame, measured headless on a recent Mac. `EnemyBody.warm_up()` builds the tinted materials ahead of time without adding anything to the scene.

Checks: `tests/enemies/enemy_body_test.gd` covers the bodies and their tints, running, the swing timing, the gunner's draw and shot timing, the hit flash, ragdoll and corpse removal, ledge stops, falling out of the map, and warm-up. The older enemy suites in `tests/enemies/` still cover AI, damage and attacks.
