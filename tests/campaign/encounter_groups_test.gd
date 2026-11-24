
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
		push_error("Campaign level scene could not load")
		quit(1)
		return

	# Do not add the level to the scene tree.
	# We only want to inspect its spawn configuration.
	var level = scene.instantiate()

	var groups: Array[Dictionary] = level._get_encounter_groups()

	check(groups.size() == 3, "Three encounter groups exist")

	var observed_pursuers: Array = []
	var observed_gunners: Array = []

	for group in groups:
		observed_pursuers.append_array(group["pursuers"])
		observed_gunners.append_array(group["gunners"])

	var original_pursuers: Array[Vector3] = [
		level.pursuer_spawn_position
	]
	original_pursuers.append_array(
		level.extra_pursuer_spawns
	)

	var original_gunners: Array[Vector3] = [
		level.gunner_spawn_position
	]
	original_gunners.append_array(
		level.extra_gunner_spawns
	)

	check(
		observed_pursuers.size() == original_pursuers.size(),
		"All Pursuers are preserved"
	)
	check(
		observed_gunners.size() == original_gunners.size(),
		"All Gunners are preserved"
	)

	# Check that no spawn position was lost or duplicated.
	var positions_preserved := true

	for position in original_pursuers:
		if observed_pursuers.count(position) != original_pursuers.count(position):
			positions_preserved = false

	for position in original_gunners:
		if observed_gunners.count(position) != original_gunners.count(position):
			positions_preserved = false

	check(
		positions_preserved,
		"All spawn positions appear exactly as configured"
	)

	# Expected distribution from the current level layout.
	var expected_pursuers := [2, 5, 4]
	var expected_gunners := [2, 1, 2]

	if groups.size() == 3:
		for i in range(3):
			var group: Dictionary = groups[i]
			var pursuer_count: int = group["pursuers"].size()
			var gunner_count: int = group["gunners"].size()

			check(
				pursuer_count == expected_pursuers[i],
				str(group["name"]) + " Pursuer count"
			)
			check(
				gunner_count == expected_gunners[i],
				str(group["name"]) + " Gunner count"
			)

			print(
				group["name"],
				": ",
				pursuer_count,
				" Pursuers, ",
				gunner_count,
				" Gunners"
			)

	level.free()

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
