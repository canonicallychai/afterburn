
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


func run() -> void:
	var scene := load(
		"res://scenes/campaign/campaign_level.tscn"
	) as PackedScene

	if scene == null:
		push_error("Could not load campaign level scene")
		quit(1)
		return

	var level := scene.instantiate()
	root.add_child(level)

	await process_frame

	# Test 1: Campaign JSON loads successfully.
	var map_data: Dictionary = level._load_map_data()

	check(
		not map_data.is_empty(),
		"Campaign JSON loads successfully"
	)
	check(
		map_data.has("pieces"),
		"Campaign map contains pieces"
	)

	# Test 2: Exactly one player is spawned.
	var player := level.get_node_or_null(
		"CampaignPlayer"
	) as CharacterBody3D

	check(player != null, "Campaign player exists")

	var player_count: int = 0

	for child in level.get_children():
		if child is CharacterBody3D:
			player_count += 1

	check(
		player_count == 1,
		"Campaign spawns exactly one player"
	)

	# Test 3: Find the built map and its spawn.
	var spawn: Marker3D = null
	var built_map: Node3D = null

	for child in level.get_children():
		var candidate := child.get_node_or_null(
			"Spawns/Player1"
		) as Marker3D

		if candidate != null:
			spawn = candidate
			built_map = child as Node3D
			break

	check(spawn != null, "Map contains Player1 spawn")
	check(built_map != null, "Campaign geometry is built")

	if player != null and spawn != null:
		check(
			player.global_position.distance_to(
				spawn.global_position
			) < 0.1,
			"Player spawns at the map's starting position"
		)

	# Test 4: Campaign does not run duel logic.
	if built_map != null:
		var map_script: Script = built_map.get_script()
		var uses_duel: bool = (
			map_script != null
			and map_script.resource_path ==
			"res://scripts/testing/duel_test.gd"
		)

		check(
			not uses_duel,
			"Campaign map does not use duel controller"
		)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
