
extends SceneTree

const DOC = preload(
	"res://scripts/maps/map_document.gd"
)

const CAMPAIGN_SCENE = preload(
	"res://scenes/campaign/campaign_level.tscn"
)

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


func write_test_map(path: String) -> bool:
	var pieces: Array = DOC.starter()

	if not DOC.valid(pieces):
		return false

	if not DOC.issues(pieces, false).is_empty():
		return false

	var file := FileAccess.open(
		path,
		FileAccess.WRITE
	)

	if file == null:
		return false

	file.store_string(JSON.stringify({
		"version": 1,
		"pieces": pieces
	}))

	file.close()

	return true


func test_player_configuration(level) -> void:
	var player := get_first_node_in_group(
		"combat_player"
	)

	check(
		player != null,
		"Campaign player spawned"
	)

	if player == null:
		return

	var death_state := player.get_node_or_null(
		"PlayerDeathState"
	)

	check(
		death_state != null,
		"Player has a death state"
	)

	check(
		player.get("automatic_respawn") == false,
		"Automatic player respawn is disabled"
	)

	if death_state == null:
		return

	check(
		death_state.has_signal("duration_finished"),
		"Death state provides duration_finished signal"
	)

	if death_state.has_signal("duration_finished"):
		check(
			death_state.is_connected(
				"duration_finished",
				Callable(
					level,
					"_on_campaign_death_finished"
				)
			),
			"Death timer is connected to campaign restart"
		)


func test_campaign_configuration(level) -> void:
	check(
		level.next_encounter_index == 0,
		"Campaign progression index initializes to zero"
	)

	check(
		level.campaign_encounters.is_empty(),
		"Geometry-only campaign creates no encounters"
	)

	check(
		level.campaign_triggers.is_empty(),
		"Geometry-only campaign creates no encounter triggers"
	)


func run() -> void:
	var path := "user://campaign_death_test_%d.json" % (
		Time.get_ticks_usec()
	)

	var saved := write_test_map(path)

	check(
		saved,
		"Temporary geometry-only campaign map created"
	)

	if not saved:
		finish()
		return

	var level = CAMPAIGN_SCENE.instantiate()

	level.map_path = path
	level.enable_enemies = true

	root.add_child(level)
	current_scene = level

	await process_frame

	test_player_configuration(level)
	test_campaign_configuration(level)

	current_scene = null
	level.queue_free()

	await process_frame
	await process_frame

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(path)
	)

	finish()
