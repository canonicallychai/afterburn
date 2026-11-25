
extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func finish() -> void:
	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)


func run() -> void:
	var scene := load(
		"res://scenes/ui/map_editor.tscn"
	) as PackedScene

	if scene == null:
		check(false, "Map editor scene loads")
		finish()
		return

	var editor = scene.instantiate()
	root.add_child(editor)
	current_scene = editor

	await process_frame

	var palette := editor.find_child(
		"PiecePalette", true, false
	) as GridContainer

	check(palette != null, "Editor palette exists")

	if palette == null:
		finish()
		return

	check(
		palette.get_child_count() == DOC.TYPES.size(),
		"Palette includes all registered object types"
	)

	# Test 1: Campaign palette buttons and previews.
	for kind in DOC.CAMPAIGN_TYPES:
		var button := palette.get_node_or_null(
			"Piece_" + kind
		) as Button

		check(button != null, kind + " palette button exists")

		if button == null:
			continue

		var old_count: int = editor.pieces.size()

		button.pressed.emit()

		check(
			editor.pieces.size() == old_count + 1,
			kind + " can be placed"
		)

		if editor.pieces.size() != old_count + 1:
			continue

		var index: int = editor.selected
		var item: Dictionary = editor.pieces[index]

		check(
			item.type == kind,
			"Placed object has correct type"
		)

		check(
			item.encounter_id == 1,
			"Placed object defaults to Encounter 1"
		)

		var marker: Node3D = editor.find_preview_piece(
			editor.preview, index
		)

		check(
			marker is Marker3D,
			kind + " uses a non-physical preview marker"
		)

		if marker == null:
			continue

		var mesh := marker.get_node_or_null(
			"PreviewMesh"
		) as MeshInstance3D

		check(
			mesh != null,
			kind + " has a visible preview mesh"
		)

		check(
			marker.position.is_equal_approx(
				DOC.vector(item.position)
			),
			kind + " preview matches saved position"
		)

		if mesh == null:
			continue

		if kind == "encounter_trigger":
			check(
				mesh.mesh is BoxMesh,
				"Trigger uses box preview"
			)

			check(
				mesh.material_override is ShaderMaterial,
				"Trigger uses ghost material"
			)
		else:
			check(
				mesh.mesh is CapsuleMesh,
				"Enemy uses capsule preview"
			)

			check(
				is_equal_approx(
					mesh.position.y,
					float(item.size[1]) / 2.0
				),
				"Enemy preview origin is at its feet"
			)

	# Test 2: Move and resize the encounter trigger.
	editor.add_piece("encounter_trigger")
	var trigger_index: int = editor.selected

	editor.edit_selected(40.0, 0)

	check(
		is_equal_approx(
			editor.pieces[trigger_index].position[0],
			40.0
		),
		"Trigger position can be edited"
	)

	editor.edit_selected(12.0, 3)

	check(
		is_equal_approx(
			editor.pieces[trigger_index].size[0],
			12.0
		),
		"Trigger width can be edited"
	)

	editor.edit_selected(90.0, 7)

	check(
		is_equal_approx(
			editor.pieces[trigger_index].yaw,
			90.0
		),
		"Trigger rotation can be edited"
	)

	var trigger_preview: Node3D = editor.find_preview_piece(
		editor.preview, trigger_index
	)

	check(
		trigger_preview != null,
		"Trigger preview rebuilt after editing"
	)

	if trigger_preview != null:
		var mesh := trigger_preview.get_node_or_null(
			"PreviewMesh"
		) as MeshInstance3D

		if mesh != null and mesh.mesh is BoxMesh:
			var box := mesh.mesh as BoxMesh

			check(
				is_equal_approx(box.size.x, 12.0),
				"Trigger preview reflects resized width"
			)
		else:
			check(false, "Resized trigger has box preview")

	# Test 3: Enemy duplication and history.
	editor.add_piece("pursuer_spawn")

	var count_before: int = editor.pieces.size()

	editor.duplicate_selected()

	check(
		editor.pieces.size() == count_before + 1,
		"Enemy marker can be duplicated"
	)

	check(
		editor.pieces[editor.selected].type == "pursuer_spawn",
		"Duplicate preserves enemy type"
	)

	check(
		editor.pieces[editor.selected].encounter_id == 1,
		"Duplicate preserves encounter ID"
	)

	editor.undo()

	check(
		editor.pieces.size() == count_before,
		"Undo removes duplicated enemy"
	)

	editor.redo()

	check(
		editor.pieces.size() == count_before + 1,
		"Redo restores duplicated enemy"
	)

	editor.select_object(editor.pieces.size() - 1)
	editor.delete_selected()

	check(
		editor.pieces.size() == count_before,
		"Enemy marker can be deleted"
	)
	
		# Test encounter ID configuration.
	test_encounter_configuration(editor)
	# Test 4: Campaign objects reject surface editing.
	for kind in DOC.CAMPAIGN_TYPES:
		var item: Dictionary = DOC.piece(kind)

		DOC.TILES.paint(item, [], "ff0000")

		check(
			not item.has("tiles"),
			kind + " rejects surface painting"
		)

		check(
			not DOC.TILES.extrude(item, [], 1.0),
			kind + " rejects extrusion"
		)

		check(
			DOC.valid([item]),
			kind + " remains schema-valid"
		)

	# Test 5: Save and reload through JSON.
	var original: Array = editor.pieces.duplicate(true)

	check(
		DOC.valid(original),
		"Editor map passes schema validation"
	)

	var decoded: Variant = JSON.parse_string(
		JSON.stringify({
			"version": 1,
			"pieces": original
		})
	)

	check(
		decoded is Dictionary,
		"Editor map serializes successfully"
	)

	if not decoded is Dictionary:
		finish()
		return

	check(
		DOC.valid(decoded.pieces),
		"Saved campaign objects remain valid"
	)

	check(
		decoded.pieces.size() == original.size(),
		"JSON preserves all map objects"
	)

	# Exercise the editor's real save/load methods.
	var path := "user://campaign_editor_test_%d.json" % (
		Time.get_ticks_usec()
	)

	editor.write_map(path)

	check(
		FileAccess.file_exists(path),
		"Editor saves campaign objects to disk"
	)

	if FileAccess.file_exists(path):
		editor.pieces = DOC.starter()
		editor.refresh()
		editor.load_path(path)

		check(
			editor.pieces.size() == original.size(),
			"Editor reload restores all objects"
		)

		check(
			DOC.valid(editor.pieces),
			"Reloaded map remains schema-valid"
		)

		if editor.pieces.size() == original.size():
			for i in range(original.size()):
				var expected: Dictionary = original[i]
				var actual: Dictionary = editor.pieces[i]

				if not expected.type in DOC.CAMPAIGN_TYPES:
					continue

				check(
					actual.type == expected.type,
					"Reload preserves campaign object type"
				)

				check(
					actual.encounter_id == expected.encounter_id,
					"Reload preserves encounter ID"
				)

				check(
					DOC.vector(actual.position).is_equal_approx(
						DOC.vector(expected.position)
					),
					"Reload preserves object position"
				)

				check(
					DOC.vector(actual.size).is_equal_approx(
						DOC.vector(expected.size)
					),
					"Reload preserves object dimensions"
				)

				check(
					is_equal_approx(actual.yaw, expected.yaw),
					"Reload preserves object rotation"
				)

		DirAccess.remove_absolute(
			ProjectSettings.globalize_path(path)
		)

	await process_frame

	finish()


func test_encounter_configuration(editor) -> void:
	# Test configuration for all campaign object types.
	for kind in DOC.CAMPAIGN_TYPES:
		editor.add_piece(kind)

		var index: int = editor.selected

		check(
			editor.campaign_panel.visible,
			kind + " displays Campaign Settings"
		)

		check(
			editor.encounter_id_field.value == 1,
			kind + " displays default encounter ID"
		)

		# Change the ID through the actual UI control.
		editor.encounter_id_field.value = 3

		check(
			editor.pieces[index].encounter_id == 3,
			kind + " supports encounter assignment"
		)

		check(
			editor.encounter_id_field.value == 3,
			"Encounter field displays updated ID"
		)

		check(
			editor.list.get_item_text(index).contains("[E3]"),
			"Object list displays updated encounter ID"
		)

	# Test valid encounter ID boundaries.
	editor.add_piece("pursuer_spawn")
	var enemy_index: int = editor.selected

	editor.edit_encounter_id(500.0)

	check(
		editor.pieces[enemy_index].encounter_id == 500,
		"Accepts maximum encounter ID"
	)

	# Test invalid encounter IDs.
	for value in [0.0, -1.0, 1.5, 501.0]:
		editor.edit_encounter_id(value)

		check(
			editor.pieces[enemy_index].encounter_id == 500,
			"Rejects invalid encounter ID " + str(value)
		)

	editor.edit_encounter_id(1.0)

	check(
		editor.pieces[enemy_index].encounter_id == 1,
		"Accepts minimum encounter ID"
	)

	# Test encounter ID undo and redo.
	editor.edit_encounter_id(7.0)

	check(
		editor.pieces[enemy_index].encounter_id == 7,
		"Encounter ID changes to 7"
	)

	editor.undo()
	editor.select_object(enemy_index)

	check(
		editor.pieces[enemy_index].encounter_id == 1,
		"Undo restores previous encounter ID"
	)

	check(
		editor.encounter_id_field.value == 1,
		"Undo updates encounter ID field"
	)

	editor.redo()
	editor.select_object(enemy_index)

	check(
		editor.pieces[enemy_index].encounter_id == 7,
		"Redo restores modified encounter ID"
	)

	check(
		editor.encounter_id_field.value == 7,
		"Redo updates encounter ID field"
	)

	# Test duplication with a non-default encounter ID.
	var count_before: int = editor.pieces.size()

	editor.duplicate_selected()

	check(
		editor.pieces.size() == count_before + 1,
		"Configured enemy can be duplicated"
	)

	var duplicate_index: int = editor.selected

	check(
		editor.pieces[duplicate_index].encounter_id == 7,
		"Duplicate preserves non-default encounter ID"
	)

	# Changing a duplicate should not change its original.
	editor.edit_encounter_id(8.0)

	check(
		editor.pieces[duplicate_index].encounter_id == 8,
		"Duplicate can receive a different encounter ID"
	)

	check(
		editor.pieces[enemy_index].encounter_id == 7,
		"Original enemy retains its encounter ID"
	)

	# Selecting another enemy updates the UI.
	editor.select_object(enemy_index)

	check(
		editor.encounter_id_field.value == 7,
		"Selecting original enemy displays Encounter 7"
	)

	editor.select_object(duplicate_index)

	check(
		editor.encounter_id_field.value == 8,
		"Selecting duplicate displays Encounter 8"
	)

	# Ordinary geometry must not expose campaign settings.
	editor.add_piece("wall")

	var wall_index: int = editor.selected

	check(
		not editor.campaign_panel.visible,
		"Ordinary geometry hides Campaign Settings"
	)

	editor.edit_encounter_id(4.0)

	check(
		not editor.pieces[wall_index].has("encounter_id"),
		"Ordinary geometry cannot receive encounter ID"
	)

	# Ensure all edited objects remain valid.
	check(
		DOC.valid(editor.pieces),
		"Encounter configuration preserves map validity"
	)
