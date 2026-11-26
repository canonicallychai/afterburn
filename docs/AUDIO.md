# Audio

`AudioManager` (`scripts/audio/audio_manager.gd`) is an autoload that owns the audio buses, the saved volume settings, the sound effect library and the background music. Each player plays its own movement and weapon sounds through a `PlayerAudio` node. Audio files are optional: anything missing from `assets/audio/` is replaced by a generated placeholder, so the game is never silent while real assets are being made.

## Buses and volume settings

| Bus | Carries | Default volume |
|---|---|---:|
| Master | Everything | 100% |
| SFX | Sound effects | 100% |
| Music | Background music | 70% |

SFX and Music send to Master. The manager creates them at startup if the project's bus layout lacks them.

Open **Settings** from the main menu or the pause menu. The Audio section has one slider per bus:

- Moving a slider is heard immediately.
- **Apply** saves all settings; volumes go to `user://audio.cfg`, next to `graphics.cfg`.
- **Back** restores the last saved volumes.
- **Defaults** resets the sliders; Apply keeps them.

Saved values are linear from 0 to 1, and 0 mutes the bus. Entries that are missing or not numbers fall back to the defaults; out-of-range numbers are clamped.

## Music

There are two loops, `menu` and `match`. Every frame the manager checks the current scene:

- A scene containing a player (any node in the `combat_player` group) gets the match loop. That covers local and online 1v1, the training scenes, the campaign, and map-editor playtests.
- Every other scene gets the menu loop: the training selector, map select, Steam setup, the map editor and the animation gallery.
- A scene can choose explicitly by defining `get_music_track()`, returning `&"menu"`, `&"match"`, or `&""` for silence.

Changing tracks crossfades over `music_fade_seconds` (1.5 s) using two players and an equal-power curve. Switching back mid-fade reverses the fade rather than restarting the track. Music keeps playing while the game is paused. `music_duck_db` lowers all music temporarily.

## Sound effects

`first_person_player.gd` gives every player a `PlayerAudio` node (`scripts/audio/player_audio.gd`). That covers training, the duel, online play and the campaign.

| Sound | Plays when |
|---|---|
| `revolver_draw` | A revolver sequence starts, one second before the shot |
| `revolver_shot` | The revolver fires. Ranged dummies and campaign gunners also play it at their muzzle |
| `sword_swing` | A swing starts; the second swing of a combo is pitched slightly higher |
| `parry` | The blade guard goes up |
| `parry_success` | A sword strike or bullet is deflected |
| `dash` | A dash charge is spent |
| `slide` | A slide starts on the ground |
| `slide_loop` | Continuously while sliding on the ground; volume follows slide speed |
| `jump` | Leaving the ground at jump speed. Dash launches don't count |
| `land` | Touching down after falling faster than 4 units/s. Harder falls are louder and lower, maxing out at 45 units/s |
| `footstep` | Walking on the ground: about 3.4 steps/s at walking speed, up to 4.4/s, and louder as speed rises |
| `hit_confirm` | Your sword or bullet damages anything. Only the player on screen hears it |
| `kill_confirm` | Your hit kills, replacing `hit_confirm`. Only the player on screen hears it |
| `hurt` | You take damage, louder for bigger hits. Only the player on screen hears it |
| `level_complete` | You clear a campaign level's last encounter. Unpanned, and it keeps playing into the next level |

The last three are covered in [hit feedback](HIT_FEEDBACK.md).

The player whose camera is current hears their own sounds unpanned. Every other player is positioned in 3D on their body: movement sounds at the feet, weapon sounds at the chest. Pressing Tab in the local 1v1 swaps which player is heard unpanned, including a running slide loop. Player sounds pause with the game.

Triggers come from each player's state (grounded, vertical speed, dash charges, slide and weapon flags), sampled once per physics tick after movement and network code have run. The revolver shot is the exception and uses `shot_fired`, which online play already sends once per shot. As a result:

- Local players, the host's simulation of the guest, and the guest's view of the host all behave the same.
- The guest's prediction replays can't repeat a sound, because only the end-of-tick state is sampled.
- A bunny hop that lands and jumps between two 30 Hz snapshots still plays both sounds.
- Respawns, round resets and large network snaps reset tracking instead of sounding like a landing.

No network messages were added.

## Supplying audio files

Put files in these folders with these exact names. Godot imports them the next time the editor scans the project, and they replace the placeholders with no code changes.

Supported formats are `.ogg` (recommended), `.wav`, `.mp3`, or a saved AudioStream resource (`.tres`/`.res`). Music always loops: the loop flag is set on OGG and MP3 files when they load, and a WAV without loop points loops over the whole file.

| File | Folder | Plays |
|---|---|---|
| `menu_music.ogg` | `assets/audio/music/` | Menus: training selector, map select, Steam setup, map editor |
| `match_music.ogg` | `assets/audio/music/` | Any scene with a player in it |
| `revolver_draw.ogg` | `assets/audio/sfx/` | Revolver sequence start (hammer cock) |
| `revolver_shot.ogg` | `assets/audio/sfx/` | Revolver fire, for players and gun enemies |
| `sword_swing.ogg` | `assets/audio/sfx/` | Sword swing whoosh |
| `parry.ogg` | `assets/audio/sfx/` | Raising the parry guard |
| `parry_success.ogg` | `assets/audio/sfx/` | Metal deflection clang |
| `dash.ogg` | `assets/audio/sfx/` | Dash burst |
| `slide.ogg` | `assets/audio/sfx/` | Slide entry scrape |
| `slide_loop.ogg` | `assets/audio/sfx/` | Sliding friction, looped |
| `jump.ogg` | `assets/audio/sfx/` | Jump takeoff |
| `land.ogg` | `assets/audio/sfx/` | Landing thud |
| `footstep_1.ogg` … `footstep_4.ogg` | `assets/audio/sfx/` | Footsteps, played in random order |
| `hit_confirm.ogg` | `assets/audio/sfx/` | Your hit landed (short tick) |
| `kill_confirm.ogg` | `assets/audio/sfx/` | Your hit killed (rising chime) |
| `hurt.ogg` | `assets/audio/sfx/` | You took damage (dull thump) |
| `level_complete.ogg` | `assets/audio/sfx/` | A campaign level is finished (short rising jingle) |

Any effect can be one file (`dash.ogg`) or up to eight numbered variants (`dash_1.ogg`, `dash_2.ogg`, ...), which play in random order without immediate repeats. The single-file name wins if both exist. Every effect also gets a slight random pitch, and `slide_loop` always loops. Mix levels and pitch ranges live in `SOUNDS` in `audio_manager.gd`.

## Placeholders

`scripts/audio/placeholder_sounds.gd` builds deterministic 22.05 kHz mono loops in memory; nothing is written to disk.

- Menu: a calm A-minor pad with a sparse plucked arpeggio, 12.6 s.
- Match: a 118 BPM E-minor loop with kick, hats, bass and arpeggio, 8.1 s.

Each loop takes about 0.2 s to generate on a recent CPU, so both are built on WorkerThreadPool tasks at startup. The main thread never waits, and a track starts as soon as its loop is ready.

Effect placeholders are short synthesized one-shots: noise bursts, swishes, thuds and a five-partial clang, with four footstep variants and a seamless slide loop. All of them take about 20 ms in total, so they are built at startup to avoid a hitch the first time each one plays.

When the game quits while music is playing, the manager stops the music and waits up to 250 ms for the mixer to release it. Without that, Godot reports the playing loop as leaked at exit.

## Checks

`tests/audio/audio_manager_test.gd` covers:

- Bus creation, validation, save round-trips, and muting at zero.
- Placeholder loops, and supplied files replacing them.
- Crossfade timing and reversal, scene-based track selection, and the menu-to-1v1 transition.
- The Settings sliders: live preview, Back, Apply and Defaults.

`tests/audio/player_audio_test.gd` covers:

- Each action's sound in a real local 1v1, landing and footstep scaling, and the slide loop starting and stopping.
- Unpanned sound for the viewed player and 3D for the opponent, including after Tab.
- Snapshot-style sequences: a bunny hop between snapshots, a dash spanning several snapshots, combo swings, teleports and death.
- The guest's prediction replay of a dash not repeating its sound.
- The ranged dummy's muzzle shot.
