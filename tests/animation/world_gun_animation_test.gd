extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,message: String) -> void:
    if ok: print("PASS: ",message)
    else:
        failures += 1
        push_error(message)
func run() -> void:
    var avatar = load("res://scripts/player/animation/world_character.gd").new()
    root.add_child(avatar)
    avatar.set_body_layer(1<<12)
    var gun = avatar.gun_pose
    check(not gun.attachment.visible and avatar.katana_attachment.visible,"Idle shows sword and hides revolver")
    var hand: int = avatar.skeleton.find_bone("DEF-hand.R")
    var elbow: int = avatar.skeleton.find_bone("DEF-forearm.R")
    var upper: int = avatar.skeleton.find_bone("DEF-upper_arm.R")
    var upper_length: float = avatar.skeleton.get_bone_global_pose(upper).origin.distance_to(avatar.skeleton.get_bone_global_pose(elbow).origin)
    var lower_length: float = avatar.skeleton.get_bone_global_pose(elbow).origin.distance_to(avatar.skeleton.get_bone_global_pose(hand).origin)
    var worst := 0.0
    for i in range(92):
        var time := i/60.0
        avatar.update_locomotion(Vector3.FORWARD*8,true,false,1.0/60.0)
        avatar.update_gun_sequence(true,minf(time,gun.reference.get_duration()),gun.reference.get_duration(),1.0/60.0)
        avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
        var a: Vector3 = avatar.skeleton.get_bone_global_pose(upper).origin
        var b: Vector3 = avatar.skeleton.get_bone_global_pose(elbow).origin
        var c: Vector3 = avatar.skeleton.get_bone_global_pose(hand).origin
        worst = maxf(worst,maxf(a.distance_to(b)/upper_length,b.distance_to(c)/lower_length))
        if i == 45:
            check(gun.attachment.visible and not avatar.katana_attachment.visible,"Draw swaps sword for world gun")
            check(gun.weight > 0.99,"Aim hold fully blends in while running")
            var muzzle_direction: Vector3 = (gun.weapon.global_basis * Vector3.BACK).normalized()
            check(muzzle_direction.dot(Vector3.FORWARD)>0.98,"World revolver aims forward")
        if i == 61: check(gun.recoil>0.5,"Shot produces recoil at firing time")
    check(gun.shot_count == 1,"One muzzle flash per sequence")
    check(gun.weapon.layers == 1<<12 and gun.flash.layers == 1<<12,"Gun and muzzle flash inherit owner body layer")
    check(worst < 1.10,"Gun retargeting preserves arm lengths")
    for i in range(120):
        avatar.update_gun_sequence(false,1.52,1.52,1.0/60.0)
        avatar.update_locomotion(Vector3.ZERO,true,false,1.0/60.0)
        avatar.update_aim(0.0,Vector3.RIGHT,1.0/60.0)
    check(gun.weight == 0.0 and not gun.attachment.visible and avatar.katana_attachment.visible,"Completion and cancellation restore sword hold")
    avatar.free()
    quit(failures)

