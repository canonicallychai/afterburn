# Project organization

- `assets/characters/player/`: the character GLB and extracted textures; `poses/` holds the permanent left-arm pose. Keep each asset's `.import` settings beside it.
- `assets/music/` and `assets/sound_effects/`: music tracks, original sound uploads, processed sounds, and their import settings.
- `maps/`: shared campaign and duel JSON maps.
- `export_presets.cfg`: Windows x86_64 and macOS universal export presets.
- `tools/build.ps1`: build either or both platforms; see [building](BUILDING.md).
- `builds/windows/` and `builds/macos/`: generated export output, ignored by Git and Godot.
- `assets/weapons/`: weapon models/animation GLBs, materials, textures, and effect artwork.
- `scenes/player/`, `scenes/combat/`, `scenes/weapons/`, `scenes/ui/`: reusable scenes by feature.
- `scenes/testing/`: movement/combat sandboxes, local duel, and animation gallery.
- `scripts/player/`: gameplay controllers and capsule debug overlay. `animation/` holds full-body presentation and pose resource code.
- `scripts/testing/`: arena, gallery layout/camera, and gallery animation-loop drivers.
- `scripts/combat/`, `scripts/weapons/`, `scripts/ui/`, `scripts/settings/`: gameplay systems by feature.
- `tests/{animation,audio,campaign,combat,enemies,integration,movement,rendering,settings,ui,weapons}/`: regression suites by responsibility.
- `tools/run_tests.ps1`: bounded headless suite runner with per-test logs and runtime-error detection.
- `tools/previews/`: reusable rendered previews. Run with a graphics device; captures go under `artifacts/captures/`.
- `docs/`: current subsystem guides and development records. Start with the links in the root README.
- `artifacts/{logs,captures,diagnostics,cache}/`: local output and old experiments, ignored by Git and Godot. These are not runtime dependencies.
- `.godot/`: engine-managed import cache, ignored by Git.

Move script/shader `.uid` files with their source to preserve Godot resource identity. Update `res://` paths and documentation when moving source files. Regenerate engine imports after asset moves; preserve authored resources and import settings.
