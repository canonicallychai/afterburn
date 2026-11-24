
extends SceneTree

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
		"res://scenes/campaign/campaign_level.tscn"
	) as PackedScene

	if scene == null:
		push_error("Campaign level scene could not load")
		quit(1)
		return

	var level := scene.instantiate()
	level.enable_enemies = true

	root.add_child(level)
	current_scene = level

	await process_frame

	var player := level.get_node_or_null(
		"CampaignPlayer"
	) as CharacterBody3D

	check(player != null, "Campaign player spawned")

	if player == null:
		finish()
		return

	var death_state := player.get_node_or_null(
		"PlayerDeathState"
	)

	check(
		death_state != null,
		"Player has a death state"
	)

	check(
		not player.automatic_respawn,
		"Automatic player respawn is disabled"
	)

	if death_state == null:
		finish()
		return

	check(
		death_state.is_connected(
			"duration_finished",
			Callable(level, "_on_campaign_death_finished")
		),
		"Death timer is connected to campaign restart"
	)

	# Verify the initial encounter state.
	check(
		level.next_encounter_index == 0,
		"Campaign starts at Encounter 1"
	)

	check(
		level.campaign_encounters.size() == 3,
		"Campaign creates three encounters"
	)

	if level.campaign_encounters.size() != 3:
		finish()
		return

	var first_encounter = level.campaign_encounters[0]
	var first_trigger = level.campaign_triggers[0]

	# Activate Encounter 1.
	first_trigger._on_body_entered(player)

	check(
		first_encounter.has_started,
		"Opening encounter starts"
	)

	check(
		first_encounter.get_remaining_enemy_count() == 4,
		"Opening encounter spawns four enemies"
	)

	# Defeat all opening enemies to advance progress.
	var enemies: Array = first_encounter.active_enemies.duplicate()

	if enemies.size() != 4:
		check(false, "Expected four opening enemies")
		finish()
		return

	for enemy in enemies:
		enemy.apply_damage(
			9999.0,
			Vector3.ZERO,
			Vector3.UP
		)

	check(
		level.next_encounter_index == 1,
		"Campaign progresses to Encounter 2"
	)

	check(
		level.campaign_triggers[1].is_armed,
		"Encounter 2 is unlocked"
	)

	# Shorten the death sequence for this test.
	player.death_state_seconds = 0.15

	var original_scene_id: int = level.get_instance_id()

	# Start the real player death lifecycle.
	death_state.enter()

	check(
		death_state.active,
		"Player enters death state"
	)

	# Wait for the death timer and deferred scene reload.
	var reloaded: Node3D = null

	for i in range(120):
		await physics_frame
		await process_frame

		var active_scene := current_scene as Node3D

		if active_scene != null:
			if active_scene.get_instance_id() != original_scene_id:
				reloaded = active_scene
				break

	check(
		reloaded != null,
		"Campaign reloads after death"
	)

	if reloaded == null:
		finish()
		return

	await process_frame

	# Verify that the new campaign starts from scratch.
	check(
		reloaded.get_node_or_null("CampaignPlayer") != null,
		"New campaign player is spawned"
	)

	check(
		reloaded.get("next_encounter_index") == 0,
		"Campaign progress resets to Encounter 1"
	)

	var new_encounters: Array = reloaded.get(
		"campaign_encounters"
	)

	var new_triggers: Array = reloaded.get(
		"campaign_triggers"
	)

	check(
		new_encounters.size() == 3,
		"All three encounters are recreated"
	)

	check(
		new_triggers.size() == 3,
		"All three triggers are recreated"
	)

	if new_encounters.size() == 3 and new_triggers.size() == 3:
		for i in range(3):
			check(
				not new_encounters[i].has_started,
				"Encounter %d resets to inactive" % (i + 1)
			)

			check(
				new_encounters[i].get_remaining_enemy_count() == 0,
				"Encounter %d has no spawned enemies" % (i + 1)
			)

		check(
			new_triggers[0].is_armed,
			"Opening trigger is rearmed"
		)

		check(
			not new_triggers[1].is_armed,
			"Middle trigger is locked again"
		)

		check(
			not new_triggers[2].is_armed,
			"Final trigger is locked again"
		)

	finish()
