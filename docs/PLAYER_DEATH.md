# Player-owned death state

Every `first_person_player.tscn` instance owns a `PlayerDeathState` node using `scripts/player/player_death_state.gd`. It is shared by ordinary training players and the duel subclass. Death does not belong to a camera, local-control slot, or match manager.

The component owns active/dead status, a per-instance five-second countdown, the physics ragdoll, head-tracked camera, input lock, 50%-opacity red overlay, and presentation routing. Lethal health damage enters it automatically. Other game systems can call `player.death_state.enter()`; entering sets health to zero and ignores repeated requests. Healing cannot revive a dead player.

`death_state_seconds` and `automatic_respawn` are properties on the player instance. Ordinary players respawn automatically by default. A round-based mode can set `automatic_respawn = false`, observe `death_state.died` and `duration_finished`, and reset/respawn the actor at the appropriate time. The duel scores its elimination signal from `died` and reads the dead player's countdown; it has no separate death timer or ragdoll implementation.

The shared player `_revive()` resets the component, health/resources, movement, camera, and input. Mode-specific reset code calls `death_state.reset()` before restoring round state. Reset safely removes physics bodies and cancels pending deferred creation. Normal body animation is driven by the shared player controller when an avatar is present. Ordinary training players create a compatible death avatar on demand.

The overlay follows the player's presentation target: root viewport when controlled, inset when previewed. It renders below the pause menu. Input ownership stays independent of preview visibility.

Checks: `tests/integration/universal_player_death_test.gd` proves independent state/timers and delayed respawn on two ordinary player instances. `player_ragdoll_test.gd` covers physics, head camera, five-second timing, tint, inset routing, and cleanup. Duel/HUD integration checks cover mode-specific coordination.
