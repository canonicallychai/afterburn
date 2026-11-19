extends RefCounted
## Snapshot presentation only. All gameplay is resolved by the host's weapons.
const FLOATS := ["health", "ammo", "cooldown", "stability", "swing_time", "parry_time", "success_time", "gun_time", "death_time"]
const FLAGS := ["enabled", "dead", "swing", "queued", "parry", "success", "locked", "gun"]

static func capture(actor: Node) -> Dictionary:
	var blade := actor.get_node("Camera3D/BladeHolder")
	var gun := actor.get_node("Camera3D/WeaponHolder")
	return {"health":actor.health, "ammo":gun.ammo_charge, "cooldown":gun.shot_cooldown_remaining,
		"stability":blade.stability, "locked":blade.stability_locked, "swing":blade.swing_active,
		"swing_time":blade.swing_elapsed, "swing_index":blade.swing_index, "queued":blade.queued_swing, "parry":blade.parry_active,
		"parry_time":blade.parry_elapsed, "success":blade.parry_success_active,
		"success_time":blade.parry_success_elapsed, "gun":gun.sequence_active, "gun_time":gun.sequence_elapsed,
		"dead":actor.death_state.active, "death_time":actor.death_state.remaining, "enabled":actor.combat_enabled}

static func valid(data: Variant) -> bool:
	if not data is Dictionary: return false
	for key in FLOATS:
		if not (data.get(key) is float or data.get(key) is int) or not is_finite(float(data[key])) or data[key] < 0: return false
	for key in FLAGS:
		if not data.get(key) is bool: return false
	return data.get("swing_index") is int and data.swing_index in [0,1] and data.health <= 150 and data.ammo <= 200 and data.stability <= 1 and data.death_time <= 60 and data.cooldown <= 60 and data.swing_time <= 5 and data.parry_time <= 5 and data.success_time <= 5 and data.gun_time <= 10 and (not data.dead or data.health == 0)

static func apply(actor: Node, authoritative: Dictionary, action_ack: int = 0) -> void:
	var data := authoritative.duplicate()
	var visual := capture(actor)
	actor.pending_predictions = actor.pending_predictions.filter(func(item): return item.id > action_ack and item.age < 1.5)
	if actor.predicted_local and data.enabled and not data.dead:
		if not actor.pending_predictions.is_empty() or (data.queued and visual.swing and data.swing_index != visual.swing_index):
			for key in ["swing","swing_time","swing_index","queued","parry","parry_time","success","success_time","gun","gun_time"]:
				data[key] = visual[key]
		else:
			# Keep the local animation's lead when confirmed; rejected actions fall
			# back to the host pose instead of affecting gameplay.
			if data.swing and visual.swing and data.swing_index == visual.swing_index: data.swing_time = maxf(data.swing_time,visual.swing_time)
			if data.parry and visual.parry: data.parry_time = maxf(data.parry_time,visual.parry_time)
			if data.gun and visual.gun: data.gun_time = maxf(data.gun_time,visual.gun_time)
	else:
		actor.clear_prediction()
	var combat: Node = actor.combat
	var previous: float = combat.health
	combat.health = data.health
	combat.health_meter.set_health(data.health)
	if data.health < previous:
		combat.hit_remaining = 0.15
		combat.damaged.emit(previous - data.health)
	if data.dead and not actor.death_state.active:
		actor.death_state.enter()
	if data.dead:
		actor.death_state.remaining = data.death_time
		actor.death_state.finished = data.death_time <= 0
	actor.combat_enabled = data.enabled
	var blade := actor.get_node("Camera3D/BladeHolder")
	var gun := actor.get_node("Camera3D/WeaponHolder")
	var pose := blade.get_node("Blade")
	if data.swing and (not blade.swing_active or blade.swing_index != data.swing_index):
		pose.play_swing(data.swing_index)
	elif data.parry and not blade.parry_active:
		pose.play_parry()
	elif data.success and not blade.parry_success_active:
		pose.play_parry_success()
	elif not data.swing and not data.parry and not data.success and (blade.swing_active or blade.parry_active or blade.parry_success_active):
		pose.play_return()
	blade.swing_active = data.swing
	blade.queued_swing = data.queued
	blade.swing_elapsed = data.swing_time
	blade.swing_index = data.swing_index
	blade.parry_active = data.parry
	blade.parry_elapsed = data.parry_time
	blade.parry_success_active = data.success
	blade.parry_success_elapsed = data.success_time
	blade.stability = data.stability
	blade.stability_locked = data.locked
	blade.gun_active = data.gun
	blade.visible = not data.gun
	gun.sequence_active = data.gun
	gun.sequence_elapsed = data.gun_time
	gun.shot_cooldown_remaining = data.cooldown
	gun._set_ammo_charge(data.ammo)
	gun.visible = data.gun
	if data.gun: gun._apply_pose(data.gun_time)
