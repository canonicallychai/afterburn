extends Control
## A scenery-only world. Menu navigation never recreates or pauses its camera.
const DOCUMENT = preload("res://scripts/maps/map_document.gd")
const MAP_ROOT := "res://Afterburn Maps/"
const FADE_SECONDS := 0.65
const PREVIEW_FADE_SECONDS := 0.18
const LEVEL_MAPS := ["s_lvlattempt2.json", "s_lvl2.json", "s_lvl3.json"]
const SHOTS := [
    # Central arena / left
    {"map": "protoduel.json", "from": Vector3(-2.5, 8.0, -6.0), "to": Vector3(2.5, 8.0, -6.0), "look": Vector3(0.0, 7.2, 18.0)},
    # Central arena / right
    {"map": "protoduel.json", "from": Vector3(2.5, 8.0, -3.0), "to": Vector3(-2.5, 8.0, -3.0), "look": Vector3(0.0, 7.2, 21.0)},
    # North arena / forward
    {"map": "protoduel.json", "from": Vector3(-0.0, 9.0, -32.5), "to": Vector3(0.0, 9.0, -27.5), "look": Vector3(0.0, 8.2, -6.0)},
    # North arena / backward
    {"map": "protoduel.json", "from": Vector3(0.0, 9.0, -24.5), "to": Vector3(-0.0, 9.0, -29.5), "look": Vector3(0.0, 8.2, -3.0)},
    # South arena / forward left
    {"map": "protoduel.json", "from": Vector3(1.768, 7.0, 19.768), "to": Vector3(-1.768, 7.0, 16.232), "look": Vector3(-0.0, 6.2, -6.0)},
    # South arena / backward right
    {"map": "protoduel.json", "from": Vector3(-1.768, 7.0, 19.232), "to": Vector3(1.768, 7.0, 22.768), "look": Vector3(-0.0, 6.2, -3.0)},
    # Entry hall / left
    {"map": "s_lvlattempt2.json", "from": Vector3(-6.0, 3.0, 2.5), "to": Vector3(-6.0, 3.0, -2.5), "look": Vector3(18.0, 2.2, 0.0)},
    # Entry hall / right
    {"map": "s_lvlattempt2.json", "from": Vector3(-4.75, 3.0, -5.165), "to": Vector3(-7.25, 3.0, -0.835), "look": Vector3(14.785, 2.2, 9.0)},
    # First arena / forward
    {"map": "s_lvlattempt2.json", "from": Vector3(57.5, 3.0, -4.5), "to": Vector3(62.5, 3.0, -4.5), "look": Vector3(84.0, 2.2, -4.5)},
    # First arena / backward
    {"map": "s_lvlattempt2.json", "from": Vector3(62.165, 3.0, -9.25), "to": Vector3(57.835, 3.0, -11.75), "look": Vector3(80.785, 2.2, 1.5)},
    # Lower junction / forward left
    {"map": "s_lvlattempt2.json", "from": Vector3(108.585, 3.0, -22.353), "to": Vector3(113.415, 3.0, -23.647), "look": Vector3(131.785, 2.2, -11.0)},
    # Lower junction / backward right
    {"map": "s_lvlattempt2.json", "from": Vector3(112.768, 3.0, -21.768), "to": Vector3(109.232, 3.0, -18.232), "look": Vector3(135.0, 2.2, -20.0)},
    # Lower arena / forward right
    {"map": "s_lvlattempt2.json", "from": Vector3(200.585, 3.0, -40.353), "to": Vector3(205.415, 3.0, -41.647), "look": Vector3(215.0, 2.2, -61.785)},
    # Lower arena / backward left
    {"map": "s_lvlattempt2.json", "from": Vector3(193.353, 3.0, -43.415), "to": Vector3(194.647, 3.0, -38.585), "look": Vector3(173.215, 2.2, -53.0)},
    # Upper arena / right
    {"map": "s_lvlattempt2.json", "from": Vector3(187.0, 11.0, 6.5), "to": Vector3(187.0, 11.0, 1.5), "look": Vector3(163.0, 10.2, 4.0)},
    # Upper arena / left
    {"map": "s_lvlattempt2.json", "from": Vector3(185.75, 11.0, -1.165), "to": Vector3(188.25, 11.0, 3.165), "look": Vector3(166.215, 10.2, 13.0)},
    # Entry hall / left
    {"map": "s_lvl2.json", "from": Vector3(-6.0, 3.0, 2.5), "to": Vector3(-6.0, 3.0, -2.5), "look": Vector3(18.0, 2.2, 0.0)},
    # Entry hall / right
    {"map": "s_lvl2.json", "from": Vector3(-6.0, 3.0, -5.5), "to": Vector3(-6.0, 3.0, -0.5), "look": Vector3(18.0, 2.2, -3.0)},
    # First arena / forward
    {"map": "s_lvl2.json", "from": Vector3(40.835, 3.0, 1.25), "to": Vector3(45.165, 3.0, -1.25), "look": Vector3(63.785, 2.2, -12.0)},
    # First arena / backward
    {"map": "s_lvl2.json", "from": Vector3(35.25, 3.0, -5.165), "to": Vector3(32.75, 3.0, -0.835), "look": Vector3(46.0, 2.2, -23.785)},
    # Raised corridor / forward left
    {"map": "s_lvl2.json", "from": Vector3(58.232, 10, -16.232), "to": Vector3(61.768, 10, -19.768), "look": Vector3(84, 9.2, -18)},
    # Raised corridor / backward right
    {"map": "s_lvl2.json", "from": Vector3(64.768, 10, -19.768), "to": Vector3(61.232, 10, -16.232), "look": Vector3(87, 9.2, -18)},
    # Tower base / forward right
    {"map": "s_lvl2.json", "from": Vector3(199.647, 11.0, -12.085), "to": Vector3(198.353, 11.0, -16.915), "look": Vector3(178.215, 10.2, -26.5)},
    # Tower base / backward left
    {"map": "s_lvl2.json", "from": Vector3(187.647, 11.0, -3.085), "to": Vector3(186.353, 11.0, -7.915), "look": Vector3(207.785, 10.2, 6.5)},
    # Upper tower / right
    {"map": "s_lvl2.json", "from": Vector3(192, 29, -14.5), "to": Vector3(192, 29, -9.5), "look": Vector3(216, 27, -12)},
    # Upper tower / left
    {"map": "s_lvl2.json", "from": Vector3(196, 29, -9.5), "to": Vector3(196, 29, -14.5), "look": Vector3(220, 27, -12)},
    # Entry hall / left
    {"map": "s_lvl3.json", "from": Vector3(-7.25, 3.0, -3.835), "to": Vector3(-4.75, 3.0, -8.165), "look": Vector3(14.785, 2.2, 6.0)},
    # Entry hall / right
    {"map": "s_lvl3.json", "from": Vector3(-4.75, 3.0, -5.165), "to": Vector3(-7.25, 3.0, -0.835), "look": Vector3(14.785, 2.2, 9.0)},
    # First arena / forward
    {"map": "s_lvl3.json", "from": Vector3(44.25, 3.0, -8.165), "to": Vector3(41.75, 3.0, -3.835), "look": Vector3(31.0, 2.2, 14.785)},
    # First arena / backward
    {"map": "s_lvl3.json", "from": Vector3(56.25, 3.0, 3.835), "to": Vector3(53.75, 3.0, 8.165), "look": Vector3(67.0, 2.2, -14.785)},
    # Split arena / forward left
    {"map": "s_lvl3.json", "from": Vector3(123.585, 3.0, 12.147), "to": Vector3(128.415, 3.0, 10.853), "look": Vector3(146.785, 2.2, 23.5)},
    # Split arena / backward right
    {"map": "s_lvl3.json", "from": Vector3(127.768, 3.0, 12.732), "to": Vector3(124.232, 3.0, 16.268), "look": Vector3(150.0, 2.2, 14.5)},
    # Long hall / forward right
    {"map": "s_lvl3.json", "from": Vector3(238.415, 3.0, -18.353), "to": Vector3(233.585, 3.0, -19.647), "look": Vector3(215.215, 2.2, -7.0)},
    # Long hall / backward left
    {"map": "s_lvl3.json", "from": Vector3(242.585, 3.0, -19.647), "to": Vector3(247.415, 3.0, -18.353), "look": Vector3(224.215, 2.2, -7.0)},
    # Final arena / right
    {"map": "s_lvl3.json", "from": Vector3(307.75, 4.0, 8.665), "to": Vector3(310.25, 4.0, 4.335), "look": Vector3(288.215, 3.2, -5.5)},
    # Final arena / left
    {"map": "s_lvl3.json", "from": Vector3(307.75, 4.0, -7.665), "to": Vector3(310.25, 4.0, -3.335), "look": Vector3(288.215, 3.2, 6.5)},
]
var _graphics: Node
var viewport: SubViewport
var camera: Camera3D
var scenery: Node3D
var shade: ColorRect
var current_shot := -1
var current_map := ""
var elapsed := 0.0
var shot_duration := 14.0
var changing := false
var _bag: Array[int] = []
var level_select := false
var preview_map := ""
var _initial_fade: Tween

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var container := SubViewportContainer.new()
    container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    container.stretch = true
    container.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(container)
    viewport = SubViewport.new()
    viewport.own_world_3d = true
    viewport.handle_input_locally = false
    viewport.gui_disable_input = true
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    _graphics = get_node("/root/GraphicsSettings")
    _sync_graphics()
    container.add_child(viewport)
    camera = Camera3D.new()
    camera.fov = 70.0
    camera.far = 600.0
    viewport.add_child(camera)
    camera.current = true
    shade = ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color.BLACK
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(shade)
    _choose_shot()
    _initial_fade = create_tween()
    _initial_fade.tween_property(shade, "color:a", 0.0, FADE_SECONDS)

func _choose_shot() -> void:
    if _bag.is_empty():
        for i in range(SHOTS.size()):
            if preview_map.is_empty() or SHOTS[i].map == preview_map:
                _bag.append(i)
        _bag.shuffle()
        if _bag.back() == current_shot:
            var first := _bag[0]
            _bag[0] = _bag[-1]
            _bag[-1] = first
    current_shot = _bag.pop_back()
    var shot: Dictionary = SHOTS[current_shot]
    if current_map != shot.map:
        var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_ROOT + shot.map))
        if not data is Dictionary or not DOCUMENT.valid(data.get("pieces")):
            push_warning("Menu scenery could not load: " + str(shot.map))
            return
        var pieces: Array = []
        for piece in data.pieces:
            if piece.type in DOCUMENT.CAMPAIGN_TYPES or piece.type in ["spawn1", "spawn2", "kill_zone"]:
                continue
            pieces.append(piece)
        if is_instance_valid(scenery):
            viewport.remove_child(scenery)
            scenery.queue_free()
        scenery = DOCUMENT.build(pieces, false, false)
        _disable_collisions(scenery)
        scenery.process_mode = Node.PROCESS_MODE_DISABLED
        viewport.add_child(scenery)
        current_map = shot.map
    elapsed = 0.0
    shot_duration = randf_range(12.0, 16.0)
    _position_camera()

func _disable_collisions(node: Node) -> void:
    if node is CSGShape3D:
        node.use_collision = false
    if node is CollisionObject3D:
        node.collision_layer = 0
        node.collision_mask = 0
    for child in node.get_children():
        _disable_collisions(child)

func _position_camera() -> void:
    var shot: Dictionary = SHOTS[current_shot]
    var fraction := clampf(elapsed / shot_duration, 0.0, 1.0)
    camera.position = (shot.from as Vector3).lerp(shot.to, smoothstep(0.0, 1.0, fraction))
    camera.look_at(shot.look)

func _sync_graphics() -> void:
    var scale: float = float(_graphics.values.render_scale)
    var antialiasing: int = int(_graphics.values.msaa)
    if not is_equal_approx(viewport.scaling_3d_scale, scale):
        viewport.scaling_3d_scale = scale
    if viewport.msaa_3d != antialiasing:
        viewport.msaa_3d = antialiasing

func _process(delta: float) -> void:
    _sync_graphics()
    if current_shot < 0:
        return
    elapsed += delta * (3.0 if level_select else 1.0)
    _position_camera()
    if elapsed >= shot_duration and not changing:
        _next_shot()

func _next_shot() -> void:
    changing = true
    if is_instance_valid(_initial_fade):
        _initial_fade.kill()
    var duration := PREVIEW_FADE_SECONDS if level_select else FADE_SECONDS
    var outgoing := create_tween()
    outgoing.tween_property(shade, "color:a", 1.0, duration)
    await outgoing.finished
    _choose_shot()
    # Allow CSG and lighting to settle while the scenery is hidden.
    await get_tree().process_frame
    var incoming := create_tween()
    incoming.tween_property(shade, "color:a", 0.0, duration)
    await incoming.finished
    changing = false
    # Hovering another level during a fade always settles on the latest request.
    if not preview_map.is_empty() and current_map != preview_map:
        _next_shot()

func set_level_select(active: bool) -> void:
    level_select = active
    if not active:
        preview_map = ""
        _bag.clear()

func preview_level(index: int) -> void:
    if not level_select or index < 0 or index >= LEVEL_MAPS.size():
        return
    var requested: String = LEVEL_MAPS[index]
    if preview_map == requested:
        return
    preview_map = requested
    _bag.clear()
    if not changing and current_map != preview_map:
        _next_shot()
