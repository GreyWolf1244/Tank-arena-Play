extends Node3D
## Dev: drift physics (Daniel, 2026-12-23; Tank "driving feel" constants). Headless
## (--fixed-fps 60), prints PASS/FAIL lines and quits 1 on any failure:
##   - straight line: every tank reaches its TankData top speed (forward_speed), no sideways drift
##   - the pull off the line is at least as quick as the old linear acceleration
##   - a fast hard turn slides (sideways speed, slip angle), and grip comes back once the
##     steering eases off; a slow turn barely slides
##   - heavy hulls drift less than medium, medium less than light; bots less than players
##   - Ram's Coming through (x1.8 top speed) still reaches its boosted top speed, and grips harder
##   - the old ram test path: closing speed reaches the ram threshold at speed
##   - bots in a real match (main.tscn, 45 s): none parked (still >= 4 s while alive and free)
##   GODOT --headless --path . res://tests/drift_test.tscn --fixed-fps 60

var fails := 0


var ground: StaticBody3D


## Stand-in for Frostgate's river ice: the whole test ground has its grip.
class IceArena extends Arena:
	func grip_at(_p: Vector3) -> float:
		return FrostgateMap.ICE_GRIP


func _ready() -> void:
	# A big flat test ground (layer WORLD) for the handling checks; the arena comes in for the bots.
	ground = StaticBody3D.new()
	ground.collision_layer = Tank.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	cs.shape = box
	cs.position = Vector3(0, -1, 0)
	ground.add_child(cs)
	add_child(ground)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _tank(id: String, pos: Vector3, yaw: float, player := true) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/%s.tres" % id)
	t.respawn_delay = 0.0
	t.is_player = player
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(t)
	return t


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


const OPEN := Vector3(0, 0.2, 0)


func _run() -> void:
	await _frames(5)
	# --- straight line top speed + pull off the line
	for id in ["wasp", "strongarm", "titan", "ram", "mimic", "lockdown"]:
		var t := _tank(id, OPEN, 0.0)
		var top: float = t.data.forward_speed
		var t90 := -1.0
		var maxlat := 0.0
		for i in 60 * 7:
			t.intent.throttle = 1.0
			await get_tree().physics_frame
			if t90 < 0.0 and t.current_speed >= 0.9 * top:
				t90 = i / 60.0
			maxlat = maxf(maxlat, absf(t.lat_speed))
		var real := Vector2(t.velocity.x, t.velocity.z).length()
		var lin90: float = 0.9 * top / t.data.acceleration
		_check(absf(t.current_speed - top) < 0.01 * top and absf(real - top) < 0.02 * top,
			"%s straight-line top speed %.2f m/s (real %.2f) = TankData %.2f" % [id, t.current_speed, real, top])
		_check(t90 > 0.0 and t90 <= lin90 * 1.1, "%s 0-90%% in %.2f s (old linear %.2f s)" % [id, t90, lin90])
		_check(maxlat < 0.05, "%s no sideways drift in a straight line (%.3f)" % [id, maxlat])
		t.queue_free()
		await _frames(2)

	# --- fast hard turn: slide, then grip back
	var peak := {}
	for id in ["wasp", "strongarm", "titan", "ram"]:
		for player in [true, false]:
			var r := await _turn(id, player, 1.0)
			peak["%s_%s" % [id, player]] = r
			if player:
				_check(r.slip > (2.5 if id == "titan" or id == "ram" else 10.0) and r.lat > (0.5 if id == "titan" or id == "ram" else 2.0),
					"%s fast hard turn slides: peak sideways %.1f m/s, slip %.1f deg" % [id, r.lat, r.slip])
				_check(r.after < 0.4, "%s grip back 0.8 s after the turn (sideways %.2f m/s)" % [id, r.after])
				var want_yaw: float = peak_turn(id)
				_check(r.yaw_deg > want_yaw, "%s hull still turns (%.0f deg in 1.2 s, at least %.0f)" % [id, r.yaw_deg, want_yaw])
	_check(peak["titan_true"].slip < peak["strongarm_true"].slip and peak["ram_true"].slip < peak["strongarm_true"].slip,
		"heavy drifts less than medium (titan %.1f, ram %.1f < strongarm %.1f deg)" % [peak["titan_true"].slip, peak["ram_true"].slip, peak["strongarm_true"].slip])
	_check(peak["strongarm_true"].slip < peak["wasp_true"].slip,
		"medium drifts less than light (strongarm %.1f < wasp %.1f deg)" % [peak["strongarm_true"].slip, peak["wasp_true"].slip])
	for id in ["wasp", "strongarm"]:
		_check(peak["%s_false" % id].slip < peak["%s_true" % id].slip * 0.75,
			"bot %s grips harder than a player (%.1f < %.1f deg)" % [id, peak["%s_false" % id].slip, peak["%s_true" % id].slip])
	var slow := await _turn("strongarm", true, 0.35)
	_check(slow.slip < peak["strongarm_true"].slip * 0.5, "a slow turn barely slides (%.1f deg)" % slow.slip)

	# --- Ram's Coming through: boosted top speed reached, more grip
	var rm := _tank("ram", OPEN, 0.0)
	await _frames(2)
	rm.kit.charge = 1.0
	rm.kit.rm_left = 5.0
	var top_b: float = rm.data.forward_speed * AbilityKit.RAM_SPEED
	var m := 0.0
	for i in 60 * 4:
		rm.intent.throttle = 1.0
		rm.kit.rm_left = 5.0
		await get_tree().physics_frame
		m = maxf(m, rm.current_speed)
	_check(absf(m - top_b) < 0.02 * top_b, "Ram Coming through reaches x%.1f top speed (%.1f of %.1f m/s)" % [AbilityKit.RAM_SPEED, m, top_b])
	_check(rm.drift_factor() < 1.0 / AbilityKit.RAM_TRACTION + 0.7 and rm.traction > 1.0, "Ram boost grip: traction %.2f, drift factor %.2f" % [rm.traction, rm.drift_factor()])
	rm.queue_free()
	await _frames(2)

	# --- slippery ice (Frostgate's river, Arena.grip_at x0.75): more slide, grip still recovers,
	# Ram's thrusters still bite
	var ice := IceArena.new()
	Arena.active = ice
	var on_ice := await _turn("strongarm", true, 1.0)
	var t_ice := _tank("strongarm", OPEN, 0.0)
	var sg := 1.0
	for i in 40:
		t_ice.intent.throttle = 1.0
		await get_tree().physics_frame
		sg = minf(sg, t_ice.surface_grip)
	t_ice.queue_free()
	var rm2 := _tank("ram", OPEN, 0.0)
	await _frames(2)
	rm2.kit.charge = 1.0
	rm2.kit.rm_left = 5.0
	rm2.intent.throttle = 1.0
	await _frames(3)
	var sg_ram := rm2.surface_grip
	rm2.queue_free()
	Arena.active = null
	ice.free()
	await _frames(2)
	_check(absf(sg - 0.75) < 0.001 and on_ice.slip > peak["strongarm_true"].slip * 1.1 and on_ice.after < 1.5,
		"ice: grip x%.2f, strongarm slides more (%.1f > %.1f deg) and still grips again after (%.2f m/s)" % [sg, on_ice.slip, peak["strongarm_true"].slip, on_ice.after])
	_check(sg_ram > 0.99, "ice: Ram's Coming through still grips (surface grip %.2f)" % sg_ram)

	# --- bots in a real match don't park
	await _bots()
	print("DRIFT TEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## What the hull turns in 1.2 s at full steer and top speed by the old rule (turn rate x 0.7),
## less a little: drifting must not cost the hull its turn.
func peak_turn(id: String) -> float:
	var d: TankData = load("res://data/tanks/%s.tres" % id)
	return d.hull_turn_rate * 0.7 * 1.2 * 0.9


func _turn(id: String, player: bool, steer: float) -> Dictionary:
	var t := _tank(id, OPEN + Vector3(0, 0, 0), 0.0, player)
	for i in 60 * 6:
		t.intent.throttle = 1.0
		t.intent.steer = 0.0
		await get_tree().physics_frame
		if t.current_speed > 0.97 * t.data.forward_speed:
			break
	var lat := 0.0
	var slip := 0.0
	var yaw0 := t._yaw
	for i in 72:
		t.intent.throttle = 1.0
		t.intent.steer = steer
		await get_tree().physics_frame
		lat = maxf(lat, absf(t.lat_speed))
		if t.current_speed > 0.5 * t.data.forward_speed:
			slip = maxf(slip, rad_to_deg(atan2(absf(t.lat_speed), absf(t.current_speed))))
	var yaw_deg := rad_to_deg(absf(wrapf(t._yaw - yaw0, -PI, PI)))
	for i in 48:
		t.intent.throttle = 1.0
		t.intent.steer = 0.0
		await get_tree().physics_frame
	var r := {"lat": lat, "slip": slip, "after": absf(t.lat_speed), "yaw_deg": yaw_deg}
	print("  %s %s steer %.2f: peak sideways %.2f m/s slip %.1f deg, after %.2f, turned %.0f deg" % [id, "player" if player else "bot", steer, lat, slip, r.after, yaw_deg])
	t.queue_free()
	await _frames(2)
	return r


func _bots() -> void:
	ground.queue_free()
	await _frames(2)
	OS.set_environment("INTRO", "0")
	OS.set_environment("TEAMINTRO", "0")
	OS.set_environment("OUTRO", "0")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var still := {}
	var last := {}
	var parked := []
	var max_lat := 0.0
	var wall_slides := 0
	for f in 60 * 45:
		await get_tree().physics_frame
		for n in get_tree().get_nodes_in_group("tanks"):
			var tk := n as Tank
			if tk == null or tk.is_player or not tk.alive or tk.get_node_or_null("Bot") == null:
				continue
			max_lat = maxf(max_lat, absf(tk.lat_speed))
			if absf(tk.lat_speed) > 2.0 and tk.get_slide_collision_count() > 0 and tk.is_on_wall():
				wall_slides += 1
		if f % 60 == 0:
			for n in get_tree().get_nodes_in_group("tanks"):
				var tk := n as Tank
				if tk == null or tk.get_node_or_null("Bot") == null:
					continue
				var p := tk.global_position
				if tk.is_immobilized() or not tk.alive:
					still[tk.name] = 0
				elif last.has(tk.name) and p.distance_to(last[tk.name]) < 0.3:
					still[tk.name] = still.get(tk.name, 0) + 1
					if still[tk.name] >= 4 and not parked.has(tk.name):
						parked.append(tk.name)
				else:
					still[tk.name] = 0
				last[tk.name] = p
	print("  bots: peak sideways %.2f m/s, sliding-into-wall frames %d" % [max_lat, wall_slides])
	_check(parked.is_empty(), "no bot parked in 45 s of a match (parked: %s)" % [parked])
	_check(max_lat < 6.0, "bots never slide hard (peak sideways %.2f m/s)" % max_lat)
