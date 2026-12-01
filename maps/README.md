# Afterburn Maps

The in-game map editor saves JSON maps here when running this project in Godot.
Maps in this folder appear in the editor and 1v1 map selector and can be committed
and pushed with the rest of the repository. Saving a map does not commit or push it.

`protoduel.json` is the existing map moved from Godot's local user-data folder.
Its contents were preserved byte for byte.

For packaged games, include `maps/*.json` in the export preset's
non-resource file filters. Packaged builds save new maps to `user://maps`, outside the installed game
and macOS application bundle. Custom maps take priority over bundled maps
with the same filename. Legacy Windows-side `Afterburn Maps` folders remain
readable as a fallback.
