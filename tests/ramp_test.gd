extends Node3D
## Dev: ramps (2026-12-23 ramp glitch). Headless (--fixed-fps 60); prints PASS/FAIL and quits 1
## on any failure. Drives tanks of several sizes up and down every ramp in Arena.ramps, straight
## and with a steering wiggle, and checks:
##   - the hull never shakes: pitch/roll rate never flips direction while above 0.35 rad/s
##     (the old glitch flipped it every frame at the foot and crest), pitch/roll rate stays
##     under 1.5 rad/s, yaw only moves with the steering
##   - it gets to the top (and back down to the ground)
## RAMP_TANKS=wasp,titan  RAMPS=0-9  narrow the run.
##   GODOT --headless --path . res://tests/ramp_test.tscn --fixed-fps 60

var fails := 0
var runs := 0
var arena: Arena
const MAX_RATE := 1.5
const FLIP_RATE := 0.35


func _ready() -> void:
	arena = GameConfig.make_arena(OS.get_environment("MAP"))
	add_child(arena)
	_run()


func _check(ok: bool, what: String) -> void:
	if not ok or OS.get_environment("VERBOSE") != "":
		print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	await get_tree().physics_frame
	var tanks := ["wasp", "strongarm", "titan", "ram"]
	if OS.get_environment("RAMP_TANKS") != "":
		tanks = OS.get_environment("RAMP_TANKS").split(",")
	var lo := 0
	var hi := arena.ramps.size() - 1
	if OS.get_environment("RAMPS") != "":
		var p := OS.get_environment("RAMPS").split("-")
		lo = int(p[0])
		hi = int(p[p.size() - 1])
	print("ramps in the arena: %d (testing %d-%d) tanks %s" % [arena.ramps.size(), lo, hi, tanks])
	var worst := 0.0
	for ri in range(lo, hi + 1):
		for id in tanks:
			for wiggle in [false, true]:
				var a: Dictionary = await _drive(id, ri, true, wiggle)
				var b: Dictionary = await _drive(id, ri, false, wiggle)
				worst = maxf(worst, maxf(a.rate, b.rate))
	print("RAMP TEST DONE runs=%d fails=%d worst pitch/roll rate %.2f rad/s" % [runs, fails, worst])
	get_tree().quit(1 if fails > 0 else 0)


func _drive(id: String, ri: int, up: bool, wiggle: bool) -> Dictionary:
	runs += 1
	var r: Dictionary = arena.ramps[ri]
	var down: Vector3 = r.down
	var t := Tank.new()
	t.data = load("res://data/tanks/%s.tres" % id)
	t.respawn_delay = 0.0
	var yaw := atan2(down.x, down.z)
	# Run-up: as long as the ground in front of the foot is clear (cover sits near some ramps).
	var start: Vector3 = r.top + down * (float(r.length) + 0.6 + t.data.hull_size.z * 0.5) + Vector3(0, 0.15, 0)
	for gap in [4.0, 2.5, 1.5]:
		var p: Vector3 = r.top + down * (float(r.length) + gap + t.data.hull_size.z * 0.5) + Vector3(0, 0.15, 0)
		if _clear(p, yaw, t.data.hull_size):
			start = p
			break
	if not up:
		yaw += PI
		start = r.top - down * 1.0 + Vector3(0, float(r.h) + 0.15, 0) # nose just over the crest (decks are cluttered behind)
	t.transform = Transform3D(Basis(Vector3.UP, yaw), start)
	add_child(t)
	await get_tree().physics_frame
	var dt := 1.0 / 60.0
	var prev := Vector2(_pitch(t), _roll(t))
	var prev_rate := Vector2.ZERO
	var max_rate := 0.0
	var flips := 0
	var yaw_err := 0.0
	var reached := false
	var base_y: float = (r.top as Vector3).y # 0 on the stadium; Frostgate's slipways start on the ice
	var top_y: float = base_y + float(r.h)
	var limit := int((float(r.length) + 16.0) / maxf(t.data.forward_speed * 0.45, 1.0) * 60.0) + 120
	for i in limit:
		t.intent.throttle = 1.0
		t.intent.steer = sin(i * dt * 7.0) * 0.5 if wiggle else 0.0
		var yaw0 := t._yaw
		await get_tree().physics_frame
		var now := Vector2(_pitch(t), _roll(t))
		var rate := (now - prev) / dt
		if i > 3:
			max_rate = maxf(max_rate, maxf(absf(rate.x), absf(rate.y)))
			for k in 2:
				if absf(rate[k]) > FLIP_RATE and absf(prev_rate[k]) > FLIP_RATE and signf(rate[k]) != signf(prev_rate[k]):
					flips += 1
		var steer_yaw := absf(t.intent.steer) * deg_to_rad(t.data.hull_turn_rate) * dt
		yaw_err = maxf(yaw_err, absf(wrapf(t._yaw - yaw0, -PI, PI)) - steer_yaw)
		if OS.get_environment("TRACE") != "":
			print("  %d y %.2f pitch %.3f roll %.3f rate %s floor %s v %.2f along %.2f" % [i, t.global_position.y, now.x, now.y, rate, t.is_on_floor(), t.current_speed, (t.global_position - (r.top as Vector3)).dot(down)])
		prev = now
		prev_rate = rate
		# Done once the hull is clear of the ramp: on the top (up) or back on the ground (down).
		var along: float = (t.global_position - (r.top as Vector3)).dot(down) # 0 at the top edge, length at the foot
		if up and t.global_position.y > top_y - 0.2 and along < -1.0:
			reached = true
			break
		if not up and t.global_position.y < base_y + 1.2 and along + t.data.hull_size.z * 0.5 > float(r.length) + 0.5 and t.is_on_floor():
			reached = true
			break
	var what := "%s ramp %d %s%s" % [id, ri, "up" if up else "down", " wiggle" if wiggle else ""]
	_check(flips == 0 and max_rate < MAX_RATE and yaw_err < 0.002,
		"%s: smooth (pitch/roll rate %.2f rad/s, direction flips %d, yaw off steering %.4f)" % [what, max_rate, flips, yaw_err])
	_check(reached, "%s: reaches the %s (y %.2f)" % [what, "top" if up else "ground", t.global_position.y])
	t.queue_free()
	await get_tree().physics_frame
	return {"rate": max_rate}


## Nothing solid where a hull of this size would sit (layer WORLD, a little above the ground).
func _clear(p: Vector3, yaw: float, size: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 0.6, size.y + 0.4, size.z + 0.6)
	q.shape = box
	q.collision_mask = Tank.LAYER_WORLD
	q.transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.5 + box.size.y * 0.5, 0))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _pitch(t: Tank) -> float:
	return asin(clampf(-t.global_basis.z.y, -1.0, 1.0))


func _roll(t: Tank) -> float:
	return asin(clampf(t.global_basis.x.y, -1.0, 1.0))
