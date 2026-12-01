extends Node3D
## Gallery display for a campaign enemy body (Sapper Bot Pursuer or alien
## Gunner), driven directly on a loop: no AI, collision or damage. Spawn and
## death loops rebuild the body each cycle.

const SAPPER := preload("res://scripts/enemies/sapper_avatar.gd")
const ALIEN := preload("res://scripts/enemies/alien_avatar.gd")

const PURSUER_MODES: Array[String] = [
	"Pursuer spawn", "Pursuer idle", "Pursuer crawl", "Pursuer turn",
	"Pursuer attack", "Pursuer hit", "Pursuer death",
]
const GUNNER_MODES: Array[String] = [
	"Gunner idle", "Gunner run", "Gunner aim", "Gunner fire",
	"Gunner hit", "Gunner death",
]

# Pursuer attack phases (campaign_melee_enemy.gd defaults).
const WINDUP := 0.45
const CUT := 0.2
const RECOVERY := 0.65
# Gunner shot rhythm (campaign_gunner.gd defaults).
const SHOT_INTERVAL := 1.5
const TELL_SECONDS := 0.45

var mode: String = "Pursuer idle"
var elapsed: float = 0.0
var avatar: Node3D
var title: Label3D
var cycle_index: int = -1
var last_shot_cycle: int = -1
var since_shot: float = 99.0
var hit_cycle: int = -1


func _ready() -> void:
	title = Label3D.new()
	title.text = mode.to_upper()
	title.font_size = 52
	title.pixel_size = 0.006
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.no_depth_test = true
	title.modulate = Color("ffd2b8")
	add_child(title)
	_build()
	_process(0.0)


func is_pursuer() -> bool:
	return mode.begins_with("Pursuer")


func _build() -> void:
	if is_instance_valid(avatar):
		avatar.queue_free()
	avatar = (SAPPER if is_pursuer() else ALIEN).new()
	avatar.name = "EnemyBody"
	add_child(avatar)
	title.position.y = 1.8 if is_pursuer() else 2.7


## Rebuilds the body at the start of each loop for one-way animations.
func _restart_each(length: float) -> float:
	var index := floori(elapsed / length)
	if index != cycle_index:
		cycle_index = index
		if index > 0:
			_build()
	return fposmod(elapsed, length)


func _process(delta: float) -> void:
	elapsed += delta
	var motion := Vector3.ZERO
	var pitch := 0.0
	var swing := false
	var swing_time := 0.0
	var tell := 0.0
	var gun_time := 0.5
	var aiming := false

	match mode:
		"Pursuer spawn":
			_restart_each(2.5)
		"Pursuer crawl":
			motion = Vector3.FORWARD * 6.0
		"Pursuer turn":
			rotation.y = deg_to_rad(85.0) * sin(elapsed * 0.75)
		"Pursuer attack":
			var t := fposmod(elapsed, 1.8) - 0.3
			if t >= 0.0 and t < WINDUP:
				swing = true
				swing_time = lerpf(0.0, 0.18, t / WINDUP)
				tell = t / WINDUP
			elif t >= WINDUP and t < WINDUP + CUT:
				swing = true
				swing_time = lerpf(0.18, 0.34, (t - WINDUP) / CUT)
				tell = 1.0
			elif t >= WINDUP + CUT and t < WINDUP + CUT + RECOVERY:
				swing = true
				var r := (t - WINDUP - CUT) / RECOVERY
				swing_time = lerpf(0.34, 0.5, r)
				tell = 1.0 - r
		"Pursuer hit", "Gunner hit":
			aiming = true
			var index := floori(elapsed / 1.6)
			if index != hit_cycle and fposmod(elapsed, 1.6) > 0.4:
				hit_cycle = index
				avatar.flinch(avatar.global_position + avatar.global_basis * Vector3(0.4, 1.0, -1.0))
		"Pursuer death":
			var t := _restart_each(4.0)
			if t > 0.8 and avatar.has_method("break_apart") and not avatar.broken:
				avatar.break_apart()
		"Gunner run":
			motion = Vector3.FORWARD * 5.0
		"Gunner aim":
			aiming = true
			pitch = deg_to_rad(25.0) * sin(elapsed * 1.2)
		"Gunner fire":
			aiming = true
			var shot_cycle := floori(elapsed / SHOT_INTERVAL)
			var shot_elapsed := fposmod(elapsed, SHOT_INTERVAL)
			if shot_cycle != last_shot_cycle:
				if last_shot_cycle >= 0:
					since_shot = 0.0
				last_shot_cycle = shot_cycle
			else:
				since_shot += delta
			gun_time = 1.0 + since_shot if since_shot < 0.3 else lerpf(0.5, 0.95, shot_elapsed / SHOT_INTERVAL)
			tell = maxf(smoothstep(SHOT_INTERVAL - TELL_SECONDS, SHOT_INTERVAL, shot_elapsed), 1.0 - since_shot / 0.25)
		"Gunner death":
			var t := _restart_each(7.0)
			if t > 0.5 and not avatar.dead:
				avatar.play_death()

	if not is_instance_valid(avatar):
		return

	avatar.update_turn_in_place(global_rotation.y, motion.length(), true, false, true, delta)
	avatar.update_locomotion(motion, true, false, delta, true, false, Vector3.ZERO)
	avatar.update_sword_swing(swing, swing_time, 0, delta)
	avatar.update_gun_sequence(not is_pursuer(), gun_time, 1.5166667, delta)
	if avatar.has_method("set_aiming"):
		avatar.set_aiming(aiming)
	avatar.set_tell(tell)
	avatar.update_aim(pitch, global_basis.x, delta)
