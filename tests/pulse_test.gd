extends Node3D
## Dev: Pulse. F raises the canisters (spin, hover, slam) and the healing pulse lands on allies
## in range (capped at max HP, not on Pulse, not on enemies, not on allies out of range). Then
## Pulse drops under 50% HP: the repair drone heals it for 6 s, leaves, and stays away for the
## 10 s cooldown. Headless prints PASS/FAIL lines.
## With a display, SHOTS=1 saves user://pulse_<name>.png frames (retracted, rising, risen,
## slam, ring, wide ring, drone). MOVIE=1 frames the canisters for a --write-movie render.

const PP_FRAME := 40
var frame := 0
var pulse: Tank
var near_a: Tank ## 10 m, badly hurt: gets the full 500
var near_b: Tank ## 20 m, 200 short: gets 200
var far_c: Tank ## 45 m, hurt: out of range
var enemy: Tank ## 15 m, hurt: enemies never get healed
var healed := {}
var self_by_pulse := 0
var self_by_drone := 0
var drone_frames: Array[int] = []
var drone_was_up := false
var cam: Camera3D
var shots := OS.get_environment("SHOTS") != ""
var movie := OS.get_environment("MOVIE") != ""
var drone_shot := OS.get_environment("DRONE_SHOT") != "" ## SHOTS of the repair drone only, early
var fails := 0


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	pulse = _tank("pulse", 0, Vector3(-30, 0.2, 100), -PI * 0.5, GameConfig.PLAYER_NUMBERS["pulse"])
	near_a = _tank("strongarm", 0, Vector3(-30, 0.2, 110), 0.0)
	near_b = _tank("commander", 0, Vector3(-30, 0.2, 80), PI)
	far_c = _tank("wasp", 0, Vector3(-30, 0.2, 145), 0.0)
	enemy = _tank("duo", 1, Vector3(-15, 0.2, 100), PI * 0.5)
	Events.tank_healed.connect(func(t: Node, amount: int, healer: Node) -> void:
		if t == pulse:
			if healer == pulse and pulse.kit.repair_drone_up():
				self_by_drone += amount
			else:
				self_by_pulse += amount
		else:
			healed[t.name] = healed.get(t.name, 0) + amount)
	Events.ability_used.connect(func(t, n): if t == pulse: print("frame %d: %s" % [frame, n]))
	if shots or movie:
		cam = Camera3D.new()
		cam.fov = 50.0
		add_child(cam)
		cam.make_current()


func _tank(id: String, team: int, pos: Vector3, yaw: float, number := 5) -> Tank:
	var t := Tank.new()
	t.number_index = number
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	t.name = id.capitalize() + ("Blue" if team == 0 else "Red")
	add_child(t)
	return t


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _physics_process(_d: float) -> void:
	frame += 1
	var it := pulse.intent
	it.has_aim = true
	it.aim_point = pulse.global_position - pulse.global_basis.z * 60.0 + Vector3(0, 1.5, 0) # straight ahead (fire stays off)
	if frame == 5:
		near_a.hp = 300
		near_b.hp = near_b.data.max_hp - 200
		far_c.hp = 200
		enemy.hp = 300
		pulse.hp = 900 # hurt but above 50%: no drone yet, and the pulse must not heal Pulse
		if drone_shot:
			pulse.hp = 600
	if frame == PP_FRAME - 1:
		pulse.kit.charge = 1.0
		_check(pulse.kit.is_ready(), "Power Play ready with a full charge")
		print("heal_value=%d (bots fire at 400+)" % pulse.kit.heal_value())
	it.ability = frame == PP_FRAME and not drone_shot
	if frame == PP_FRAME + 1:
		_check(pulse.kit.pulse_t >= 0.0 and not pulse.kit.is_ready(), "canister animation running, not ready again")
	var t := pulse.kit.pulse_t
	if frame % 6 == 0 and t >= 0.0:
		var c := pulse.get_meta("pulse_canisters")[0] as Node3D
		print("t=%.2f canister y=%.2f spin=%.1f glow=%.1f" % [t, c.position.y, c.rotation.y, (pulse.get_meta("pulse_glow") as StandardMaterial3D).emission_energy_multiplier])
	if frame == PP_FRAME + 200:
		print("healed: ", healed, " pulse self (from pulse)=", self_by_pulse)
		_check(healed.get(near_a.name, 0) == 500, "ally at 10 m healed 500 (got %d)" % healed.get(near_a.name, 0))
		_check(healed.get(near_b.name, 0) == 200 and near_b.hp == near_b.data.max_hp, "ally at 20 m healed only to max HP (got %d)" % healed.get(near_b.name, 0))
		_check(healed.get(far_c.name, 0) == 0, "ally at 45 m out of range, not healed")
		_check(healed.get(enemy.name, 0) == 0, "enemy not healed")
		_check(self_by_pulse == 0 and pulse.hp == 900, "the pulse doesn't heal Pulse itself")
		_check(pulse.kit.pulse_t < 0.0, "canisters back down")
		pulse.hp = 600 # under 50%: the drone should come out
	var up := pulse.kit.repair_drone_up()
	if up and not drone_was_up:
		drone_frames.append(frame)
		print("frame %d: repair drone out (hp %d)" % [frame, pulse.hp])
	if drone_was_up and not up:
		print("frame %d: repair drone left (hp %d, healed itself %d)" % [frame, pulse.hp, self_by_drone])
	drone_was_up = up
	if frame == PP_FRAME + 640:
		pulse.hp = 500 # still on cooldown: no drone for a while
	if frame == 2000:
		print("drone deploys at frames ", drone_frames)
		_check(drone_frames.size() >= 2, "drone deployed twice")
		if drone_frames.size() >= 2:
			var gap := (drone_frames[1] - drone_frames[0]) / 60.0
			_check(gap >= AbilityKit.REPAIR_TIME + AbilityKit.REPAIR_COOLDOWN - 0.2, "second drone waited for the cooldown after the first left (%.1f s apart)" % gap)
		_check(self_by_drone >= 240 and self_by_drone <= 560, "drone healing per sortie about 270 (total %d over two)" % self_by_drone)
		print("PULSE TEST DONE fails=%d" % fails)
		get_tree().quit()
	if cam != null:
		_frame_camera()


## Camera work for SHOTS / MOVIE: close on the bustle for the canisters, wide for the ring,
## and on the drone once it's out.
func _frame_camera() -> void:
	var b := pulse.global_basis
	var c := pulse.global_position
	var back := b.z.normalized()
	var right := b.x.normalized()
	var f := frame - PP_FRAME
	if drone_shot:
		f = 999
	var close_from := c + back * 5.0 - right * 4.2 + Vector3(0, 3.7, 0)
	var close_at := c + back * 1.2 + Vector3(0, 2.3, 0)
	if f < (98 if movie else 112):
		cam.look_at_from_position(close_from, close_at, Vector3.UP)
	elif f < 200:
		var u := smoothstep(0.0, 1.0, clampf((f - 98) / 22.0, 0.0, 1.0)) if movie else 1.0
		var wide_from := c + back * 26.0 - right * 18.0 + Vector3(0, 19.0, 0)
		cam.look_at_from_position(close_from.lerp(wide_from, u), close_at.lerp(c + Vector3(0, 0.5, 0), u), Vector3.UP)
	else:
		var d := pulse.kit.repair_drone
		var at := c + Vector3(0, 2.6, 0)
		if d != null and is_instance_valid(d):
			at = (d.global_position + c + Vector3(0, 1.6, 0)) * 0.5
		cam.look_at_from_position(c + back * 6.0 + right * 7.0 + Vector3(0, 3.6, 0), at, Vector3.UP)
	if movie and f > 175:
		get_tree().quit()
	if not shots:
		return
	if drone_shot:
		if frame == 100 or frame == 130:
			get_viewport().get_texture().get_image().save_png("user://pulse_drone%s.png" % ("" if frame == 100 else "_2"))
			print("SHOT drone")
		if frame == 131:
			get_tree().quit()
		return
	var names := {PP_FRAME - 2: "retracted", PP_FRAME + 30: "rising", PP_FRAME + 75: "risen", PP_FRAME + 96: "slam",
		PP_FRAME + 104: "ring_close", PP_FRAME + 126: "ring_wide", PP_FRAME + 200 + 150: "drone"}
	if names.has(frame - 1):
		get_viewport().get_texture().get_image().save_png("user://pulse_%s.png" % names[frame - 1])
		print("SHOT ", names[frame - 1])
	if frame > PP_FRAME + 200 + 152 and shots:
		get_tree().quit()
