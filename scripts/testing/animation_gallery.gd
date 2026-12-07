extends Node3D
const DISPLAY := preload("res://scripts/testing/animation_gallery_actor.gd")
const ENEMY_DISPLAY := preload("res://scripts/testing/enemy_gallery_actor.gd")
const MODES := ["Idle", "Run forward", "Run backward", "Strafe left", "Strafe right", "Jump / land", "Slide forward", "Slide backward", "Dash forward", "Dash backward", "Dash left", "Dash right", "Sword swing", "Parry", "Parry deflect", "Turn left", "Turn right", "Gun draw / return", "Gun aim", "Gun fire / recoil"]
## Enemy rows sit behind the character rows: Pursuer first, then Gunner.
const ENEMY_ROW_Z := 29.0
var exhibits: Array[Node3D] = []
var enemy_exhibits: Array[Node3D] = []
var viewer: Node3D
var camera: Camera3D
func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    var environment := WorldEnvironment.new()
    environment.environment = Environment.new()
    environment.environment.background_mode = Environment.BG_COLOR
    environment.environment.background_color = Color("18232f")
    environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.environment.ambient_light_color = Color("c9e0ff")
    environment.environment.ambient_light_energy = 0.65
    add_child(environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55,-30,0)
    sun.light_energy = 1.5
    sun.shadow_enabled = true
    add_child(sun)
    _box(Vector3(46,0.2,51),Vector3(0,-0.1,15.5),Color("273747"))
    var enemy_rows := [ENEMY_DISPLAY.PURSUER_MODES, ENEMY_DISPLAY.GUNNER_MODES]
    for row in range(enemy_rows.size()):
        var row_modes: Array = enemy_rows[row]
        for column in range(row_modes.size()):
            var spot := Vector3((column - (row_modes.size() - 1) * 0.5) * 6.0,0,ENEMY_ROW_Z + row * 6.5)
            _box(Vector3(4.8,0.04,4.8),spot - Vector3.UP * 0.015,Color("4a3a35"))
            var enemy := Node3D.new()
            enemy.set_script(ENEMY_DISPLAY)
            enemy.mode = row_modes[column]
            enemy.elapsed = column * 0.17
            enemy.position = spot
            add_child(enemy)
            enemy_exhibits.append(enemy)
    for i in range(MODES.size()):
        var location := Vector3((i % 5 - 2) * 6.0,0,floori(i / 5.0) * 6.5)
        _box(Vector3(4.8,0.04,4.8),location - Vector3.UP * 0.015,Color("354c5e"))
        var actor := Node3D.new()
        actor.set_script(DISPLAY)
        actor.mode = MODES[i]
        actor.elapsed = i * 0.13
        actor.position = location
        add_child(actor)
        exhibits.append(actor)
    viewer = Node3D.new()
    add_child(viewer)
    camera = Camera3D.new()
    viewer.add_child(camera)
    camera.far = 180.0
    camera.fov = 75.0
    camera.make_current()
    _reset_view()
    var hud := CanvasLayer.new()
    add_child(hud)
    var label := Label.new()
    label.position = Vector2(22,18)
    label.text = "ANIMATION GALLERY\nWASD: fly  |  Mouse: look  |  Space / Ctrl: up / down\nShift: faster  |  R: reset view  |  Esc: menu"
    label.add_theme_font_size_override("font_size",18)
    hud.add_child(label)
    add_child(preload("res://scenes/ui/training_navigation.tscn").instantiate())
func _box(size: Vector3, location: Vector3, color: Color) -> void:
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    mesh.material_override = material
    mesh.position = location
    add_child(mesh)
func _reset_view() -> void:
    viewer.position = Vector3(0,7,-15)
    viewer.rotation.y = PI
    camera.rotation.x = -0.24
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        viewer.rotate_y(-event.relative.x * 0.0025)
        camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025,-1.5,1.5)
    if event is InputEventKey and event.pressed and event.keycode == KEY_R: _reset_view()
func _process(delta: float) -> void:
    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return
    var motion := Vector3.ZERO
    if Input.is_physical_key_pressed(KEY_W): motion -= camera.global_basis.z
    if Input.is_physical_key_pressed(KEY_S): motion += camera.global_basis.z
    if Input.is_physical_key_pressed(KEY_A): motion -= viewer.global_basis.x
    if Input.is_physical_key_pressed(KEY_D): motion += viewer.global_basis.x
    if Input.is_physical_key_pressed(KEY_SPACE): motion += Vector3.UP
    if Input.is_physical_key_pressed(KEY_CTRL): motion -= Vector3.UP
    viewer.position += motion.limit_length() * (18.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 7.0) * delta
    viewer.position.y = maxf(viewer.position.y,0.3)


