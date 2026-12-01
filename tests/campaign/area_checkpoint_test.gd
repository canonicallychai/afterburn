extends SceneTree

const LEVEL := "res://scenes/campaign/campaign_level.tscn"
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func frames(count: int) -> void:
    for i in range(count):
        await physics_frame
        await process_frame

func start_fight(level: Node, index: int) -> void:
    level.campaign_triggers[index]._on_body_entered(level.get_node("CampaignPlayer"))
    for enemy in level.campaign_encounters[index].active_enemies:
        enemy.set_physics_process(false)

func clear_fight(level: Node, index: int) -> void:
    for enemy in level.campaign_encounters[index].active_enemies.duplicate():
        enemy.apply_damage(9999.0, enemy.global_position, Vector3.UP)

func die(level: Node) -> void:
    level.get_node("CampaignPlayer/PlayerDeathState").duration_finished.emit()
    await scene_changed
    await process_frame

func run() -> void:
    change_scene_to_file(LEVEL)
    await scene_changed
    var level = current_scene
    check(level.respawn_checkpoint.is_empty(), "Entering a level begins without a checkpoint")
    await die(level)
    level = current_scene
    check(level.next_encounter_index == 0 and level.respawn_checkpoint.is_empty(), "Death before an area clear starts the level over")
    var player = level.get_node("CampaignPlayer")
    player.global_position = Vector3(-5, 0.1, 3)
    await frames(12)
    start_fight(level, 0)
    clear_fight(level, 0)
    var checkpoint: Dictionary = level.respawn_checkpoint.duplicate(true)
    check(checkpoint.cleared == 1 and checkpoint.transform.origin.distance_to(player.global_position) < 0.2, "Clearing an area records progress and a nearby safe respawn position")
    start_fight(level, 1)
    player.get_node("CombatReceiver").health = 1
    player.global_position = Vector3(500, -40, 500)
    await die(level)
    level = current_scene
    player = level.get_node("CampaignPlayer")
    check(player.global_position.distance_to(checkpoint.transform.origin) < 0.2 and player.get_node("CombatReceiver").health == 150, "Death respawns at the last cleared area with full health")
    check(level.next_encounter_index == 1 and level.campaign_encounters[0].is_cleared and level.campaign_encounters[0].active_enemies.is_empty(), "Completed areas stay cleared without respawning their enemies")
    check(not level.campaign_triggers[0].is_armed and level.campaign_triggers[1].is_armed and not level.campaign_encounters[1].has_started, "The unfinished fight resets and its trigger is armed")
    player.global_position = Vector3(-3, 0.1, 4)
    await frames(12)
    start_fight(level, 1)
    var last_safe: Transform3D = level.last_grounded_transform
    player.global_position = Vector3(500, 30, 500)
    await frames(2)
    clear_fight(level, 1)
    check(level.respawn_checkpoint.cleared == 2 and level.respawn_checkpoint.transform == last_safe, "An airborne area clear uses the last safe grounded position")
    await die(level)
    level = current_scene
    check(level.next_encounter_index == 2, "A later area clear advances the checkpoint")
    var menu = level.get_node("TrainingNavigation")
    await menu.open_pause()
    menu.retry_button.pressed.emit()
    await root.get_node("LevelTransition").finished
    level = current_scene
    check(level.next_encounter_index == 0 and level.respawn_checkpoint.is_empty(), "RETRY discards checkpoints and restarts from the beginning")
    root.set_meta(level.CHECKPOINT_META, checkpoint)
    change_scene_to_file("res://scenes/campaign/campaign_level_2.tscn")
    await scene_changed
    check(current_scene.next_encounter_index == 0 and current_scene.respawn_checkpoint.is_empty(), "Checkpoints cannot leak into a different level")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
