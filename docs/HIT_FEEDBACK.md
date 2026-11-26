# Hit feedback

Hit sounds, a red edge flash, camera shake and hit-stop make hits and kills readable without looking at the HUD. All of it is presentation: none of it changes damage, timing or network messages.

## Sounds

| Sound | Who hears it | When |
|---|---|---|
| `hit_confirm` | The attacker | A sword or bullet damages a player, training dummy or campaign enemy |
| `kill_confirm` | The attacker | The hit kills; it replaces `hit_confirm` for that hit |
| `hurt` | The victim | Taking damage. Louder for bigger hits: −3 dB at 25 damage, +1.5 dB at 50 |

These are personal cues, so only the player on screen hears them, unpanned. In the local 1v1, hitting the opponent while you control Player 1 plays your hit confirmation but not their hurt cue. They come from `PlayerAudio` (`scripts/audio/player_audio.gd`). File names are in [audio](AUDIO.md#supplying-audio-files).

## Edge flash

`player_combat.gd` keeps its `hit_tint` ColorRect (HUD layer 50), now shaped by `scripts/combat/hit_edge_flash.gdshader`. The flash is red at the screen edges and clear in the middle.

- Each hit sets the strength to damage / 50, with a floor of 35%.
- Peak edge opacity is 75%, fading out over 0.22 s.
- It follows the player's HUD routing, so it appears in the 1v1 opponent inset as well.

## Camera shake

Hits of at least `big_hit_damage` (40) shake the victim's camera, so revolver hits (50) shake and sword hits (25) don't.

- Trauma is damage / 100, clamped to 35–70%.
- Shake strength is trauma squared, and trauma falls at 2.6 per second, so a revolver hit settles in about 0.2 s.
- At full trauma the camera moves up to 6 cm sideways and 4.5 cm vertically, and turns up to 2.4° pitch, 1.6° yaw and 3.0° roll.

The shake is layered on the camera like recoil and never changes mouse aim. Tuning is in the **Impact shake** exports on `first_person_player.gd`.

## Hit-stop

Every confirmed kill (players, dummies, campaign enemies) slows time to 5% for 70 ms of real time, using `scripts/combat/hit_stop.gd`.

- A real-time timer restores `Engine.time_scale` to 1.0, so pausing or changing scenes can't leave the game slow.
- Overlapping kills extend the stop instead of stacking. Only the newest kill's timer restores time, and it never checks the clock first. A timer can fire a frame early, and an earlier clock check there skipped the release and left the whole game at 5% speed.

In a duel, the kill already ends the round with both players disabled, so the slowdown never affects the online simulation. Each PC applies its own.

Kills are signalled by the revolver's presentation-only `kill_confirmed`. The host and local play emit it together with `enemy_killed`. The online guest emits it from the replicated kill event instead of re-emitting `enemy_killed`, because `enemy_killed` heals.

## Screen shake setting

**Settings › Effects › Screen shake** is saved in `user://graphics.cfg` as `screen_shake` and defaults to On. Turning it off removes the impact shake and the slide camera vibration. The hands' slide vibration, HUD sway, the edge flash and hit-stop stay on.

## Checks

`tests/combat/hit_feedback_test.gd` covers:

- Hit and kill confirmations, including that a kill replaces the hit sound, on players and dummies.
- The hurt cue only for the viewed player, and louder for bigger hits.
- The edge flash: its shader, strength scaling, and fade.
- The shake threshold and settling, that aim never changes, and the setting turning off impact and slide camera shake.
- Hit-stop timing and extension, and that a stop whose timer fires a frame early still restores normal speed.
- The online guest getting all of these from a replicated hit, kill and damage.
