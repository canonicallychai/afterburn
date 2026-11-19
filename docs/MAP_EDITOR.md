# Building duel maps

## In-game button editor

Run the project and choose **DEV MAP EDITOR** from the training menu. Add pieces from the two-column visual palette; each tile has an isometric thumbnail, a name, and a size tooltip. Click a tile to place that piece at the view center; click pieces in the 3D view or select them in the list (yellow highlights the selection). Drag the selected piece to move it on a horizontal plane at its current height. Use **Move / Rotate / Scale** in the viewport toolbar: drag the red X, green Y, or blue Z handles to move; red, green, and blue rings rotate around world X, Y, and Z respectively; square handles resize dimensions along the piece's local axes. Spawn markers have a fixed player-size preview, so scale geometry rather than spawns. The **Snap** slider selects **0 (Off), 0.5, 1, or 2 units** for placement, movement, and sizing. Rotation uses 15-degree increments while snapping is enabled. Each drag is one undo step; Esc cancels a drag. Numeric field arrows remain available for position, dimensions, pitch, yaw, and roll. Duplicate/Delete and Undo/Redo are available. Hold **right mouse** and drag to orbit, **middle mouse** to pan, and scroll the **wheel** to zoom. Focus Selected centers the camera on a piece; view and zoom buttons also remain available. A ground grid provides a scale reference. To build farther away, move a piece with X/Y/Z and focus it: new pieces are added at the view center. Each player can have only one spawn: its palette tile selects and focuses the existing spawn, and Duplicate/Ctrl+D cannot copy it. If deleted, its tile adds a replacement. Loading files with duplicate player spawns is rejected. Cyan/orange blocks mark the two spawns; translucent red shows lethal volumes. Player modules are fixed-size capsule references for sizing the world; their dimensions are read-only and do not scale gameplay players.

Name the map and click **Save map**. Select a saved filename and click **Load selected map** to reopen it. Maps are versioned JSON in `Afterburn Maps/` (`res://Afterburn Maps`), separate from source scenes. Existing saves require overwrite confirmation. New/load/menu actions confirm before discarding the current view. Validation checks required pieces; playtest clearance and collisions yourself.

**PLAYTEST DUEL** runs the current edits immediately; press Esc to release the mouse, then click **STOP PLAYTEST / Return to map editor** to continue editing. Playtesting retains your edits but does not save them automatically. Both mouse tools and buttons are available for editing; actual duel movement still uses normal gameplay controls.

The entry is available when running from Godot or an export with the custom `dev_maps` feature. Normal exports hide the entry and block direct editor entry. JSON maps use a fixed list of piece types and bounded numeric fields. They are not automatically published or converted to scene files. Saved maps in `Afterburn Maps/` (`res://Afterburn Maps`) appear in the 1v1 map selector.

## Godot scene workflow


The dev toolkit runs inside Godot. No editor UI is added to the game.

1. Open `scenes/maps/duel_template.tscn` and use **Scene > Save Scene As** to save a new map in `scenes/maps/`. Keep the template for future maps.
2. Place geometry under `Geometry`. Drag scenes from `scenes/maps/pieces/` into the 3D view or instance them under that container. Floors, walls, platforms, cover, and ramps have collision enabled.
3. Enable **Use Snap** in the 3D toolbar. Start with 1-unit translation snapping and 15-degree rotation snapping. Godot units are meters. Use the Inspector's CSG **Size** fields for box dimensions; a ramp's polygon controls its side profile and Depth its width. Ramp slopes rise along local +X and extrude along local Z. Duplicate with Ctrl+D; Godot provides normal undo/redo.
4. Move `Spawns/Player1` and `Spawns/Player2` just above walkable surfaces. Their local -Z direction is forward. Keep the map root and player markers at unit scale. Player marker size is a fixed gameplay reference. The two markers are reused on every round reset.
5. Keep `KillZone` below all playable surfaces. Resize its CollisionShape3D to cover the entire arena if you expand it. Falling into it eliminates a player through the normal duel round flow. Duplicate zones for other lethal spaces.
6. Use **Project > Tools > Afterburn: Validate map**, then **Afterburn: Playtest map**. Playtest saves and runs the open scene; F6 also runs it directly. Local duel controls: Tab swaps players, V toggles opponent POV, R resets, Esc opens navigation.

The plugin is enabled in project.godot. If the Tools entries are absent, enable **Afterburn Maps** in Project Settings > Plugins (or reopen the project).

Validation checks scene structure, required spawn markers, spawn scale/separation, a nonempty geometry container, and a named kill zone. It does not prove that geometry has valid collision or that spawns and routes are clear. Playtest both sides, dash/slide routes, cover, falls, and round resets. The starter floor is 20 by 20 units; expand as needed for fast movement. CSG is intended for blockouts; detailed art and optimized static meshes can replace it later.

Scene maps run directly from the Godot editor. Runtime JSON maps saved in `Afterburn Maps/` (`res://Afterburn Maps`) are available through the game's 1v1 map selector. This uses the existing local duel runtime; online synchronization remains separate work.

## Save/load and keyboard shortcuts

Save, Save As, Open, Undo, and Redo are always available above the viewport. **Open** browses saved JSON maps; **Save As** lets you choose a new filename. Ctrl+S updates the current named map without another overwrite prompt; replacing a different existing map still asks. Save As uses the file dialog's overwrite confirmation. Files default to `Afterburn Maps/` (`res://Afterburn Maps`).

| Shortcut | Action |
|---|---|
| Ctrl+S | Save |
| Ctrl+Shift+S | Save As |
| Ctrl+O | Open map browser |
| Ctrl+Z | Undo |
| Ctrl+Shift+Z or Ctrl+Y | Redo |
| Ctrl+D | Duplicate selection |
| Delete | Delete selection |
| F | Focus selection |
| W / E / R | Move / Rotate / Scale |

Command can replace Ctrl on macOS. Text and numeric inputs keep their own editing shortcuts; map undo, delete, and tool keys do not run while typing. Save/Open remain available while typing. Editor shortcuts are disabled during playtests, modal dialogs, and mouse gestures; Esc cancels a drag first.

## Using a saved map in 1v1

Save your map, return to the training menu, and choose **1v1 TEST**. Select your saved map and press **START 1v1**. The list includes the original **Default arena**; **Refresh maps** rescans `Afterburn Maps/` (`res://Afterburn Maps`). Valid custom maps use their own geometry, two player spawns, and kill zone, with the existing first-to-5 scoring and round resets. Invalid maps show an error and cannot start. Saved files are checked again at launch. This launches the local duel mode; it does not add online multiplayer.

## Object colors

Select any piece, then use **OBJECT COLOR** in the sidebar. Presets include Black, Light gray, Orange, Blue, Red, Purple, Pink, Green, Yellow, Cyan, Teal, Gray, Navy, Brown, Cream, and Mint. Or enter `#RRGGBB` / `#RGB` (with or without `#`) and press Enter or **Apply**. Colors use opaque RGB; invalid hex leaves the object unchanged.

Color changes support Undo/Redo, duplicate with the piece, and save/load with the map. Solid geometry keeps its color in duel playtests and the 1v1 map selector. Spawn marker colors and the translucent kill-zone color are editor aids; those volumes remain invisible during matches and do not recolor the actual player characters. Older maps without color fields still load; solid pieces default to light gray.

All solid map pieces use white border stripes on their physical edges, including ramp slopes. The material follows piece dimensions when resized, without drawing triangle diagonals. Edges appear in the editor, playtests, and 1v1. Spawn markers and translucent kill-zone previews also have white edges; those helpers remain invisible during matches. The former White preset is now **Light gray** (`#B8BFC9`); custom pure white remains available through hex entry.

New cubes, walls, cover, and platforms are placed with their base on the view-center height, rather than burying their lower half below it. Cubes start at 2 ? 2 ? 2 units. Their palette thumbnail uses equal-scale isometric axes. Existing saved piece positions remain as authored; raise older half-buried cubes by half their height if needed.

## World-aligned surface grid

All map-piece materials now show thin grid divisions every **0.5 world units**, matching the snap increment, with brighter white outlines at physical edges. The ground overlay also shows 0.5-unit subdivisions with stronger 1-unit lines. Material lines use a shared world origin, so adjoining pieces line up and resizing never stretches their texture. Moving a piece shifts its surface through the fixed world grid; object rotation does not rotate the grid with the object. Sloped faces project the world grid along their dominant normal axis, so their on-slope distances can differ from horizontal distances. Fine lines fade when smaller than a pixel to reduce shimmer. This updates existing saved maps automatically and carries into duel matches. Snapping still rounds movement increments and preserves any starting offset.

### Default size snapping

Width, height, and depth snap to **0.5-unit multiples** by default, through both numeric fields and scale handles. Minimum snapped size is 0.5 units. Resizing an off-grid dimension rounds its final size onto the grid rather than retaining the old offset. Set **Snap** to 0 for finer dimensions (minimum 0.1 units). Switching Snap on does not silently change existing objects; the next size edit snaps that dimension. Size edits keep object position unchanged and support Undo/Redo.

### Snap slider

The viewport toolbar has four snap positions: **0 (Off), 0.5, 1, 2**. It defaults to 0.5. Numeric position/size edits, mouse movement/size handles, and new-piece placement use the selected spacing. Changing the slider preserves existing objects and history. Rotation keeps 15-degree snapping whenever spacing is nonzero. Surface textures and the ground grid retain the base 0.5-unit divisions, so 1-unit and 2-unit settings cover two and four grid cells respectively.

## Rotation on all axes

Choose **Rotate** (E), then drag the **red X**, **green Y**, or **blue Z** ring. Rings rotate around world axes through the selected object's visual center, including off-center ramp geometry. Pitch (X), Yaw (Y), and Roll (Z) numeric fields are also available. Scale handles follow the object's rotated local axes. Rotation snaps to 15 degrees when the snap slider is nonzero; set it to 0 for free rotation. Undo/Redo restores the full rotation and pivot position.

Map files store pitch, yaw, and roll and preserve them in the editor, playtests, and 1v1. Older yaw-only maps load with pitch and roll set to zero. Rotated picking, highlighting, and camera focus use the same complete transform as the actual geometry. Player spawn transforms also accept rotation on every axis; keep spawns upright for ordinary ground movement.

## Object mode and Edit mode

Use the **OBJECT MODE / EDIT MODE** buttons above the viewport. Object mode retains normal selection, movement, rotation, scaling, and whole-object color changes.

In **Edit mode**, use the same **Snap** slider as Object mode: **0.5, 1, or 2 units** controls surface cells and extrusion. Surface grid lines update to that spacing. **0 (Off)** permits free extrusion and uses 0.1-unit cells for painting. There is no separate Edit grid selector. Click a visible surface cell to select it; **Shift-click** adds/removes cells on the same object, or hold the left mouse button and drag across cells to add them. Clicking another object starts a new selection. Selected cells are highlighted yellow. Use a preset swatch or enter hex and Apply to color only those selected surface patches. **Clear tile selection** removes the highlight. Camera orbit/pan/zoom work in both modes. Transform handles and object additions are disabled in Edit mode. Delete resets selected cells to the object's base color.

Painting is one Undo step per color application; Ctrl+Z/Redo, Save/Open, duplicated objects, playtests, and 1v1 retain per-cell colors. Repainting a small cell inside a larger painted cell replaces only that region, without stacked overlapping surfaces. The object itself and its collision geometry stay unchanged. Cells are clipped to the actual face, including angled/rotated ramps. The grid is world-aligned at selection time. Stored paint follows the object when moved/rotated and scales with its dimensions when resized; it is not automatically reprojected onto new world-grid cells after a transform. Spawn and kill-zone painting affects editor helpers only, since those surfaces are invisible during gameplay.

### Extending selected grid cells

In **Edit mode**, select cells on a solid object, then **drag the cyan arrow** pointing out from the selection. Geometry previews live while dragging; release the mouse to commit. Distance follows the shared Snap slider (0.5, 1, or 2 units); Off permits continuous dragging. Esc cancels and restores the original geometry and selection; dragging back to zero creates no extension. One completed drag is one Undo step. A head-on face shows an upward screen handle so it can still be dragged.

Selected cells on the same plane share an extrusion handle and extend outward along their face normal. Selections on different planes have separate handles. Neighboring unselected cells stay unchanged. Extensions are unioned into the same object with collision in playtests and 1v1. Sloped and rotated faces work too. New end cells remain selected for another drag. Source-cell paint follows those end cells; new side faces use the object's base color and can be selected and painted.

Object movement, rotation, resizing, duplication, Save/Open, and Undo/Redo include the extended geometry. Extensions follow object transforms and dimension changes. Spawn markers and kill zones cannot be extruded. An object supports up to 256 cell extensions; use multiple objects for larger constructions. There is no extrusion distance box or apply button; extrusion is controlled by the mouse drag.

Physical object outlines and inner grid divisions share the same shader line-width setting and antialiasing profile, including ramps, extensions, and editor helper volumes.

## Multiple objects and intrusion

In Object mode, **Shift-click** objects to add/remove them from the selection, or select multiple entries in the object list. **Ctrl+A** selects all. Clicking a selected object keeps the group available for dragging. Move/rotate/scale gizmos operate on the group, with rotation and scaling around the shared center. Property edits, preset/hex colors, Duplicate/Ctrl+D, and Delete apply to the selection. Duplicating a mixed selection skips player spawns to preserve their uniqueness. All group changes support Undo/Redo. Edit mode continues to work on one object's cells at a time.

In Edit mode, select cells and click **Intrude cell (I)** to remove one block of depth equal to the current shared snap spacing (0.1 units when Off). Alternatively, drag the cyan arrow **inward** for a live subtractive cut of any depth. Dragging outward still adds geometry. Release to commit, Esc to cancel; each drag or Intrude action is one Undo step.

Intrusion removes rendering and collision, preserves neighboring cells, supports through-holes, and saves with the object. Removed surfaces are no longer clickable; exposed cavity walls can be selected, painted, and extended. Paint on deleted surfaces is removed; source-cell paint follows the recessed end face when it remains solid. Through-holes leave no selected end cap. The existing 256 operations per object limit includes both extensions and intrusions.

## Player size reference

Player 1 and Player 2 modules are fixed-size capsule references matching the normal standing player collider: approximately **2.149 units tall** and **0.536 units wide/deep**. Use them to judge doorway clearance, cover height, ramps, and world scale. Position and rotation still define spawns. Size fields are read-only, and the reference cannot be stretched or scaled. When scaling a group containing world geometry and spawn markers, spawn positions move with the layout while the reference size stays fixed.

Gameplay players always use the normal size, camera, collision, movement, and combat settings. Old saved module sizes are ignored and normalized to the fixed reference on load; world geometry is preserved. Round resets keep players at normal size. In Godot-authored maps, marker scale is ignored for gameplay and the validator expects unit marker scale.

## Recalculate normals

Select one or more objects and click **Recalculate normals** beside the transform tools. The editor rebuilds those objects' generated geometry and normals from their shape polygons, including extension/cut geometry and painted patches. Unselected objects and saved map data stay intact; no undo entry is added for this derived-mesh refresh. Normals are also generated automatically when loading maps or starting gameplay. Polygon normal calculation handles redundant collinear vertices without relying on the first triangle alone.

## Placing lights and editing world lighting

The palette includes **Point light**, **Spot light**, and **World sun**. Add a light, then move/rotate it with the normal gizmos or numeric fields. Lights have visible editor markers and direction arrows; those helper meshes are hidden in gameplay. Point lights emit in all directions, spot lights aim along local -Z, and rotating the world sun changes the global light direction. Moving the sun marker changes only its editor position because directional sunlight has no point of origin.

Select a light to edit its **brightness**, **range** (point/spot), **cone angle** (spot), and **Cast shadows** setting. Preset swatches and hex entry change the emitted light color. Use range rather than object scaling for lights. Lights can be duplicated, deleted, selected as a group, and transformed with other objects; there is only one world sun.

The **WORLD LIGHTING** sidebar is always available: **Select / position world sun** exposes its move/rotation handles; **Sun brightness**, **Sun color**, **Ambient fill**, **Ambient color**, and **Background** control the scene environment. Set sun brightness to zero to turn sunlight off. Ambient fill starts at zero to preserve the previous direct-light appearance; raise it to illuminate faces away from the sun. Editing these controls creates an explicit world-light entry in the map. Deleting that entry restores default world settings; zero brightness disables the sun without removing the entry.

Light edits support Undo/Redo, Save/Open, duel playtests, and saved-map 1v1 launches. Older maps without explicit light entries retain a default world sun. Lights are editor objects, not solid geometry: they cannot be painted by cell or extruded/intruded.

## Default skybox

Map previews, saved-map gameplay, the default duel arena, and the authored duel template now use a procedural blue sky with a pale horizon and darker ground hemisphere. **World Lighting > Skybox background** switches between the sky and the existing solid Background color. The toggle supports Undo/Redo and saves with world lighting. Maps without a sky setting use the default sky automatically. Ambient fill remains a separate control.

## Sky presets

Under **World Lighting > Sky preset**, choose **Blue Day**, **Cotton Candy Dawn**, **Peach Sunrise**, **Golden Hour**, **Coral Sunset**, **Violet Twilight**, **Indigo Midnight**, or **Aurora Night**. Presets provide distinct stylized color gradients. Choosing a preset enables the skybox and supports Undo/Redo; it preserves your placed lights and current world lighting. Use **Match sun + ambient to sky** to apply the preset's matching sun direction, color, brightness, and ambient fill as a separate undoable action.

**Aurora Night** uses the supplied animated aurora sky shader with generated night-background and green/cyan/violet/pink gradient textures. Its sidebar exposes **Brightness**, **Motion speed**, **Curtain height**, and **Curtain scale**. It uses 30 integration samples, half-resolution background rendering, realtime sky processing, and a cheaper base-night radiance pass. Preset IDs and aurora controls save with the map and carry into 1v1. Existing maps without a preset retain Blue Day. See [shader attribution](SKY_CREDITS.md).

## Sharing maps through Git

When running from Godot, new maps save in the project's **Afterburn Maps/** folder. JSON files here can be reviewed, committed, and pushed with the game; saving does not automatically run Git. The editor and 1v1 selector use the same file discovery. Legacy `user://maps` saves remain available as a fallback, with project files preferred for duplicate filenames. The current `protoduel.json` save was moved into the project folder without changing its contents.

Open/Save As start in this folder. Exports load bundled project maps and use a writable **Afterburn Maps** folder next to the executable for new saves. Include `Afterburn Maps/*.json` in the export preset's non-resource file filter so maps ship with packaged games.
