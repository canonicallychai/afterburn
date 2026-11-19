# Afterburn Maps

The in-game map editor saves JSON maps here when running this project in Godot.
Maps in this folder appear in the editor and 1v1 map selector and can be committed
and pushed with the rest of the repository. Saving a map does not commit or push it.

`protoduel.json` is the existing map moved from Godot's local user-data folder.
Its contents were preserved byte for byte.

For packaged games, include `Afterburn Maps/*.json` in the export preset's
non-resource file filters. Packaged dev builds save new maps to an `Afterburn Maps`
folder next to the executable, since bundled project resources are read-only.
Legacy local saves remain readable as a fallback, but repository maps take priority
when filenames match.
