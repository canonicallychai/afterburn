
extends SceneTree

var failures: int = 0


class SignalRecorder:
	extends RefCounted

	var started_counts: Array[int] = [0, 0, 0]
	var cleared_counts: Array[int] = [0, 0, 0]

	func on_started(_enemy_count: int, index: int) -> void:
		started_counts[index] += 1

	func on_cleared(index: int) -> void:
		cleared_counts[index] += 1


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func defeat_all(encounter) -> void:
	var enemies: Array = encounter.active_enemies.duplicate()

	for enemy in enemies:
		enemy.apply_damage(
			9999.0,
			Vector3.ZERO,
			Vector3.UP
		)


func run() -> void:
	var scene := load(
		"res://scenes/campaign/campaign_level.tscn"
	) as PackedScene

	if scene == null:
		push_error("Could not load campaign level")
		quit(1)
		return

	var level = scene.instantiate()

	# Prevent automatic setup so this test controls
	# exactly when encounters are created.
	level.enable_enemies = false

	# Keep test triggers away from the real player.
	# We test activation logic directly, not physics entry.
	level.trigger_position = Vector3(1000, 1000, 1000)
	level.middle_trigger_position = Vector3(1020, 1000, 1000)
	level.final_trigger_position = Vector3(1040, 1000, 1000)

	root.add_child(level)

	level._create_campaign_encounters()

	check(
		level.campaign_encounters.size() == 3,
		"Three Encounter Managers created"
	)
	check(
		level.campaign_triggers.size() == 3,
		"Three encounter triggers created"
	)

	if level.campaign_encounters.size() != 3 \
	or level.campaign_triggers.size() != 3:
		quit(1)
		return

	var encounters: Array[Node3D] = level.campaign_encounters
	var triggers: Array[Area3D] = level.campaign_triggers

	var recorder := SignalRecorder.new()
	var expected_counts: Array[int] = [4, 6, 6]

	for i in range(3):
		var encounter = encounters[i]

		encounter.encounter_started.connect(
			recorder.on_started.bind(i)
		)
		encounter.encounter_cleared.connect(
			recorder.on_cleared.bind(i)
		)

		check(
			not encounter.has_started,
			"Encounter %d starts inactive" % (i + 1)
		)
		check(
			encounter.get_remaining_enemy_count() == 0,
			"Encounter %d has no spawned enemies" % (i + 1)
		)

	check(triggers[0].is_armed, "Opening trigger is armed")
	check(not triggers[1].is_armed, "Middle trigger is locked")
	check(not triggers[2].is_armed, "Final trigger is locked")

	var player = level.get_node_or_null("CampaignPlayer")

	if player == null:
		push_error("Campaign player is missing")
		quit(1)
		return

	# Attempt to activate locked encounters.
	triggers[1]._on_body_entered(player)
	triggers[2]._on_body_entered(player)

	check(
		not encounters[1].has_started,
		"Middle encounter cannot start early"
	)
	check(
		not encounters[2].has_started,
		"Final encounter cannot start early"
	)

	# Run all three encounters in order.
	for i in range(3):
		var encounter = encounters[i]
		var trigger = triggers[i]

		check(
			trigger.is_armed,
			"Encounter %d is unlocked" % (i + 1)
		)

		trigger._on_body_entered(player)

		check(
			encounter.has_started,
			"Encounter %d activates" % (i + 1)
		)
		check(
			encounter.get_remaining_enemy_count() == expected_counts[i],
			"Encounter %d spawns %d enemies" % [
				i + 1,
				expected_counts[i]
			]
		)

		# Enter the same trigger again.
		trigger._on_body_entered(player)

		check(
			recorder.started_counts[i] == 1,
			"Encounter %d starts only once" % (i + 1)
		)

		if i < 2:
			check(
				not encounters[i + 1].has_started,
				"Next encounter waits for current clear"
			)

		# Defeat every enemy in the current encounter.
		defeat_all(encounter)

		check(
			encounter.is_cleared,
			"Encounter %d clears" % (i + 1)
		)
		check(
			encounter.get_remaining_enemy_count() == 0,
			"Encounter %d has no remaining enemies" % (i + 1)
		)
		check(
			level.next_encounter_index == i + 1,
			"Campaign advances to correct stage"
		)

		if i < 2:
			check(
				triggers[i + 1].is_armed,
				"Next encounter unlocks"
			)

	check(
		recorder.started_counts == [1, 1, 1],
		"Every encounter started exactly once"
	)
	check(
		recorder.cleared_counts == [1, 1, 1],
		"Every encounter cleared exactly once"
	)
	check(
		level.next_encounter_index == 3,
		"All campaign encounters completed"
	)

	# Verify completed triggers cannot restart encounters.
	for trigger in triggers:
		trigger._on_body_entered(player)

	check(
		recorder.started_counts == [1, 1, 1],
		"No encounters restart after completion"
	)

	await process_frame

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
