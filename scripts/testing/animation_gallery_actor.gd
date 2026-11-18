extends Node3D
## Isolated presentation driver: no combat actors or input ownership.
const AVATAR := preload("res://scripts/player/animation/world_character.gd")
var mode: String = "Idle"
var elapsed: float = 0.0
var avatar: Node3D
var title: Label3D
func _ready() -> void:
    avatar = Node3D.new()
    avatar.set_script(AVATAR)
    avatar.eye_height = 2.0625
    add_child(avatar)
    avatar.set_body_layer(1)
    title = Label3D.new()
    title.text = mode.to_upper()
    title.position.y = 3.15
    title.font_size = 52
    title.pixel_size = 0.006
    title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    title.no_depth_test = true
    title.modulate = Color("b8f5ff")
    add_child(title)
    _process(0.0)
func _process(delta: float) -> void:
    elapsed += delta
    var motion := Vector3.ZERO
    var grounded := true
    var sliding := false
    var dashing := false
    var swing := false
    var swing_time := 0.0
    var parry := false
    var success := false
    var action_time := 0.0
    var dash_direction := Vector3.FORWARD
    var gun_active := false
    var gun_time := 0.0
    avatar.position.y = 0.0
    var cycle := fposmod(elapsed, 2.0)
    match mode:
        "Run forward": motion = Vector3.FORWARD * 8.0
        "Run backward": motion = Vector3.BACK * 8.0
        "Strafe left": motion = Vector3.LEFT * 8.0
        "Strafe right": motion = Vector3.RIGHT * 8.0
        "Jump / land":
            var jump_time := cycle - 0.3
            if jump_time >= 0.0 and jump_time < 1.0:
                grounded = false
                avatar.position.y = 8.0 * jump_time * (1.0 - jump_time)
                motion = Vector3(0, 8.0 - 16.0 * jump_time, -5.0)
        "Slide forward", "Slide backward":
            sliding = cycle < 1.55
            motion = (Vector3.FORWARD if mode == "Slide forward" else Vector3.BACK) * (12.0 if sliding else 0.0)
        "Dash forward", "Dash backward", "Dash left", "Dash right":
            if mode == "Dash backward": dash_direction = Vector3.BACK
            elif mode == "Dash left": dash_direction = Vector3.LEFT
            elif mode == "Dash right": dash_direction = Vector3.RIGHT
            dashing = cycle >= 0.3 and cycle < 0.55
            motion = dash_direction * (45.0 if dashing else 0.0)
        "Sword swing":
            swing_time = fposmod(elapsed, 1.2) - 0.25
            swing = swing_time >= 0.0 and swing_time < 0.5
        "Parry":
            action_time = cycle - 0.3
            parry = action_time >= 0.0 and action_time < 32.0 / 60.0
        "Parry deflect":
            action_time = cycle - 0.3
            parry = action_time >= 0.0 and action_time < 0.16
            success = action_time >= 0.16 and action_time < 1.26
            if success: action_time -= 0.16
        "Gun draw / return":
            gun_time = fposmod(elapsed,2.8) - 0.3
            gun_active = gun_time >= 0.0 and gun_time < 1.5166667
        "Gun aim":
            gun_active = true
            gun_time = 0.75
        "Gun fire / recoil":
            gun_time = 0.75 + fposmod(elapsed,1.5)
            gun_active = gun_time < 1.5166667
        "Turn left", "Turn right":
            var direction := 1.0 if mode == "Turn left" else -1.0
            rotation.y = direction * deg_to_rad(85.0) * sin(elapsed * 0.75)
            avatar.update_turn_in_place(rotation.y,0.0,true,false,true,delta)
    avatar.update_locomotion(motion,grounded,sliding,delta,true,dashing,dash_direction)
    avatar.update_sword_swing(swing,maxf(swing_time,0.0),0,delta)
    avatar.update_sword_parry(parry,success,maxf(action_time,0.0),delta)
    avatar.update_gun_sequence(gun_active,maxf(gun_time,0.0),1.5166667,delta)
    avatar.update_aim(0.0,global_basis.x,delta)
    title.position.y = avatar.position.y + avatar.fitted_bounds.size.y + 0.7

