# Building for Windows and macOS

One Godot project supports both platforms. Open `project.godot` in the same Godot version used to install your export templates. Install matching templates through **Editor > Manage Export Templates**.

## Export presets

- **Windows Desktop**: x86_64, outputs `builds/windows/Afterburn.exe` and its accompanying files.
- **macOS**: Universal 2 (Intel and Apple Silicon), outputs `builds/macos/Afterburn.zip` containing an application bundle.

Texture imports enable both S3TC/BPTC for desktop GPUs and ETC2/ASTC for Apple Silicon. Keep both enabled when exporting the universal Mac preset.

Both presets include `maps/*.json` and the platform's GodotSteam native libraries. Tests, tools, documentation, captures, and build output are excluded from the game data. Music and sound effects are imported from `assets/music/` and `assets/sound_effects/`.

Open **Project > Export**, select either preset, and choose **Export Project**. Choose a release export when distributing the game. Keep the entire Windows output folder together, including the PCK and Steam DLLs.

The macOS preset deliberately exports a ZIP, which preserves executable permissions when exported from Windows. It uses built-in ad-hoc signing and no notarization. Downloaded Mac builds may need to be explicitly allowed in macOS security settings; broad public distribution requires configuring Apple signing and notarization. Test the build on an actual Mac before distributing it.

## Build script

PowerShell is built into Windows. On macOS or Linux, use PowerShell 7 (`pwsh`) or export through Godot's editor.

```powershell
# Inspect presets and bundled native dependencies without exporting.
./tools/build.ps1 -Godot 'C:/path/to/Godot_console.exe' -Check

# Build both release packages.
./tools/build.ps1 -Godot 'C:/path/to/Godot_console.exe'

# Build one platform, optionally with debugging enabled.
./tools/build.ps1 -Godot 'C:/path/to/Godot_console.exe' -Platform Windows
./tools/build.ps1 -Godot 'C:/path/to/Godot_console.exe' -Platform macOS -Configuration Debug
```

If `godot` is on your PATH, omit `-Godot`. Build output lives under ignored `builds/windows/` and `builds/macos/`; it is not committed. The script copies GodotSteam's license alongside the output.

## Maps and Steam

Bundled maps live in `maps/` (`res://maps`). Editor saves go there; exported games save custom maps to `user://maps`, a writable location outside the installed application and macOS bundle. Existing Windows `Afterburn Maps` folders remain available as a legacy read-only discovery path. Both players need the same custom map for online matches.

The Windows x86_64 and macOS universal GodotSteam libraries are already present under `addons/godotsteam/` and referenced by its GDExtension configuration. Steam must be running and logged in for online 1v1; campaign and local modes work without it.

References: [Godot export documentation](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html), [macOS export documentation](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html).
