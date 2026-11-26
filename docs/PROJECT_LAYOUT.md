# Project organization

- `assets/characters/player/`: the character GLB and extracted textures; `poses/` holds the permanent left-arm pose. Keep each asset's `.import` settings beside it.
- `assets/weapons/`: weapon models/animation GLBs, materials, textures, and effect artwork.
- `assets/audio/`: optional `music/` and `sfx/` files. The folder can be empty; missing files use generated placeholders. Names are listed in [AUDIO.md](AUDIO.md).
- `scenes/player/`, `scenes/combat/`, `scenes/weapons/`, `scenes/ui/`: reusable scenes by feature.
- `scenes/testing/`: movement/combat sandboxes, local duel, and animation gallery.
- `scripts/player/`: gameplay controllers and capsule debug overlay. `animation/` holds full-body presentation and pose resource code.
- `scripts/testing/`: arena, gallery layout/camera, and gallery animation-loop drivers.
- `scripts/combat/`, `scripts/weapons/`, `scripts/ui/`, `scripts/settings/`: gameplay systems by feature.
- `scripts/campaign/`: the campaign level scene, its level list and saved progress, and encounters. `scripts/enemies/`: enemy AI and the 3D enemy body. See [CAMPAIGN.md](CAMPAIGN.md).
- `scripts/audio/`: the `AudioManager` autoload (buses, volume settings, effect library, music), the per-player `PlayerAudio` node, and generated placeholder sounds.
- `tests/{animation,audio,campaign,combat,enemies,integration,movement,rendering,settings,ui,weapons}/`: regression suites by responsibility.
- `tools/run_tests.ps1`: bounded headless suite runner with per-test logs and runtime-error detection.
- `tools/previews/`: reusable rendered previews. Run with a graphics device; captures go under `artifacts/captures/`.
- `docs/`: current subsystem guides and development records. Start with the links in the root README.
- `artifacts/{logs,captures,diagnostics,cache}/`: local output and old experiments, ignored by Git and Godot. These are not runtime dependencies.
- `.godot/`: engine-managed import cache, ignored by Git.

Move script/shader `.uid` files with their source to preserve Godot resource identity. Update `res://` paths and documentation when moving source files. Regenerate engine imports after asset moves; preserve authored resources and import settings.
