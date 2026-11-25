# Audio

`AudioManager` (`scripts/audio/audio_manager.gd`) is an autoload that owns the audio buses, the saved volume settings and the background music. Audio files are optional: anything missing from `assets/audio/` is replaced by a generated placeholder, so the game is never silent while real assets are being made.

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

## Supplying audio files

Put files in these folders with these exact names. Godot imports them the next time the editor scans the project, and they replace the placeholders with no code changes.

Supported formats are `.ogg` (recommended), `.wav`, `.mp3`, or a saved AudioStream resource (`.tres`/`.res`). Music always loops: the loop flag is set on OGG and MP3 files when they load, and a WAV without loop points loops over the whole file.

| File | Folder | Plays |
|---|---|---|
| `menu_music.ogg` | `assets/audio/music/` | Menus: training selector, map select, Steam setup, map editor |
| `match_music.ogg` | `assets/audio/music/` | Any scene with a player in it |

## Placeholders

`scripts/audio/placeholder_sounds.gd` builds deterministic 22.05 kHz mono loops in memory; nothing is written to disk.

- Menu: a calm A-minor pad with a sparse plucked arpeggio, 12.6 s.
- Match: a 118 BPM E-minor loop with kick, hats, bass and arpeggio, 8.1 s.

Each loop takes about 0.2 s to generate on a recent CPU, so both are built on WorkerThreadPool tasks at startup. The main thread never waits, and a track starts as soon as its loop is ready.

When the game quits while music is playing, the manager stops the music and waits up to 250 ms for the mixer to release it. Without that, Godot reports the playing loop as leaked at exit.

## Checks

`tests/audio/audio_manager_test.gd` covers:

- Bus creation, validation, save round-trips, and muting at zero.
- Placeholder loops, and supplied files replacing them.
- Crossfade timing and reversal, scene-based track selection, and the menu-to-1v1 transition.
- The Settings sliders: live preview, Back, Apply and Defaults.
