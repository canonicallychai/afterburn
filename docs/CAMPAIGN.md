# Campaign

## Levels

Choose **CAMPAIGN / SINGLE PLAYER** from the main menu to open the level select. Finishing a level unlocks the next one. Progress is saved in `user://campaign.cfg`, and the first level is always available.

| Level | Map | Fights |
|---|---|---|
| Level 1 · The Climb | `Afterburn Maps/s_lvl.json` | 3 encounters, 10 enemies |
| Level 2 · The Long Run | `Afterburn Maps/s_lvlattempt2.json` | 2 encounters, 4 enemies |

The order lives in `LEVELS` in `scripts/campaign/campaign_levels.gd`. To add a level, save a campaign map in the DEV MAP EDITOR and append an entry with its title, name, map path and one-line summary.

How a level plays:

- The level's name and summary show for 2.5 s at the start.
- Encounters unlock in order. Walking into an armed trigger box releases its enemies, and clearing them arms the next trigger. Trigger boxes cover whole areas, so you can't slip past one.
- Clearing the last encounter completes the level. That saves progress, plays a short jingle, and shows "LEVEL 1 COMPLETE" with a countdown. After 4 s the next level loads.
- After the last level, "CAMPAIGN COMPLETE" counts down and returns you to the level select.
- Dying restarts the same level, not Level 1.

Opening `campaign_level.tscn` directly (from the editor, tests, or a map-editor playtest) still plays the scene's own `map_path`. Completing it there only shows "LEVEL COMPLETE"; it doesn't save progress or change levels.

### Level 1 encounters

Level 1 is the `s_lvl` climbing course with three new fights placed along its route:

| Fight | Where | Enemies |
|---|---|---|
| E1 corridor ambush | The corridor after the start, before the hurdle at z −30 | 2 pursuers rush you; a gunner waits past the hurdle |
| E2 the hall | Both rooms of the hall (z −58 to −70) | A pursuer and a gunner in each room |
| E3 the last gap | The raised end platforms past the final gap | 2 gunners cover the jump; a pursuer waits on the landing |

Two waist-high cover blocks were added: one in the corridor after the hurdle, and one in the west room of the hall. A fall in the last gap still resets you to the start, because the map's kill zone only covers its first half.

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

Creating a body takes about 5 ms when its encounter starts, and animating one takes about 0.4 ms per frame, measured headless on a recent Mac. Each campaign level calls `EnemyBody.warm_up()` when it loads, which builds the tinted materials ahead of time without adding anything to the scene, so the first fight doesn't stall.

## Checks

`tests/campaign/campaign_levels_test.gd` covers:

- The level list and its maps.
- Saved progress, including unreadable files.
- The level select's locked and unlocked levels.
- A real playthrough of Level 1: walking into each trigger, the right number of enemies spawning, and clearing each encounter.
- Saving progress, the jingle, moving to Level 2, a death restart staying on Level 2, finishing the campaign, and direct launches.

`tests/enemies/enemy_body_test.gd` covers the bodies and their tints, running, the swing timing, the gunner's draw and shot timing, the hit flash, ragdoll and corpse removal, ledge stops, falling out of the map, and warm-up. The older enemy suites in `tests/enemies/` still cover AI, damage and attacks.
