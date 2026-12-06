extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,message: String) -> void:
    if ok: print("PASS: ",message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var gallery = load("res://scenes/testing/animation_gallery.tscn").instantiate()
    root.add_child(gallery)
    current_scene = gallery
    await process_frame
    check(gallery.exhibits.size() == 20,"Gallery includes every current animation family and directional variants")
    var ids: Dictionary = {}
    var labels_ok := true
    for actor in gallery.exhibits:
        ids[actor.avatar.skeleton.get_instance_id()] = true
        labels_ok = labels_ok and actor.title.text == actor.mode.to_upper()
        actor.set_process(false)
        for i in range(240): actor._process(1.0/60.0)
    check(ids.size() == 20,"Every display has an independent skeleton")
    check(labels_ok,"Every display labels its animation")
    check(gallery.camera.current,"Gallery has an active inspection camera")
    check(gallery.exhibits[0].elapsed != gallery.exhibits[1].elapsed,"Display loop clocks are independent")
    var enemy_modes: Array[String] = []
    for enemy in gallery.enemy_exhibits: enemy_modes.append(enemy.mode)
    check(gallery.enemy_exhibits.size() == 13,"Gallery shows 7 Pursuer and 6 Gunner animations")
    check("Pursuer crawl" in enemy_modes and "Pursuer attack" in enemy_modes and "Gunner fire" in enemy_modes and "Gunner death" in enemy_modes,"Enemy rows include crawl, attack, fire and death")
    # Eight seconds covers every loop, including death loops rebuilding the body.
    var enemies_ok := true
    for enemy in gallery.enemy_exhibits:
        enemy.set_process(false)
        for i in range(480): enemy._process(1.0/60.0)
        enemies_ok = enemies_ok and is_instance_valid(enemy.avatar) and not enemy.avatar.is_queued_for_deletion() and enemy.title.text == enemy.mode.to_upper()
    check(enemies_ok,"Every enemy display keeps a labelled body through its loop")
    gallery.queue_free()
    await process_frame
    var menu = load("res://scenes/ui/training_select.tscn").instantiate()
    root.add_child(menu)
    check(menu.get_node("Center/Content/GalleryButton").pressed.get_connections().size() == 1,"Menu opens gallery")
    menu.free()
    quit(failures)

