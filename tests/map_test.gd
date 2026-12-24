extends Node3D
## Dev: the 2026-12-23 map (Daniel's reference). Headless (--fixed-fps 60); prints PASS/FAIL,
## quits 1 on any failure. Checks:
##   - every spawn is on open ground, clear of cover, facing the centre
##   - every ramp has 8 m clear at its foot and crest (tanks got stuck on cover there before)
##   - the zone and every hotspot (decks, balconies, terraces, docks, tunnels) is reachable on
##     the nav mesh from both spawns, ending on the right level (tunnel vs deck above it)
##   - both skyway tunnels and both hangar tunnels: a Titan with its walls out and a Wasp
##     drive straight through; both skyways: drive up one end, along the deck, down the other
##   - nothing falls out of the world: 40 tanks dropped on random nav points, driving
##     random throttle/steer for 12 s, stay inside the walls and above the floor
##   GODOT --headless --path . res://tests/map_test.tscn --fixed-fps 60
var fails := 0
var arena: Arena
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 23
	arena = GameConfig.make_arena(OS.get_environment("MAP"))
	add_child(arena)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	# The nav map syncs in the background; with --fixed-fps that takes a few hundred frames.
	var n := 0
	while (NavigationServer3D.map_get_iteration_id(arena.nav_map) == 0 or NavigationServer3D.map_get_closest_point(arena.nav_map, arena.get_spawn(0, 2).origin) == Vector3.ZERO) and n < 3000:
		await get_tree().process_frame
		n += 1
	print("nav map iteration ", NavigationServer3D.map_get_iteration_id(arena.nav_map), " regions ", NavigationServer3D.map_get_regions(arena.nav_map).size())
	var space := get_world_3d().direct_space_state
	print("map SIZE %.0f (area %.0f m2), ramps %d, hotspots %d" % [arena.field_size, arena.field_size * arena.field_size, arena.ramps.size(), arena.hotspots().size()])
	# ---------------------------------------------------------------- spawns
	for team in 2:
		for slot in 5:
			var xf := arena.get_spawn(team, slot)
			var box := Vector3(6.5, 3.0, 9.5) # a Titan plus a margin
			var clear := _box_clear(xf.origin + Vector3(0, 1.8, 0), xf.basis, box)
			var fwd := -xf.basis.z
			var faces := fwd.dot(-Vector3(xf.origin.x, 0, xf.origin.z).normalized()) > 0.8
			_check(clear and faces and absf(xf.origin.y - 0.2) < 0.01, "spawn team %d slot %d at %s: clear %s, faces the centre %s" % [team, slot, xf.origin, clear, faces])
	# ---------------------------------------------------------------- ramp approaches
	for i in arena.ramps.size():
		var r: Dictionary = arena.ramps[i]
		var down: Vector3 = r.down
		var top: Vector3 = r.top
		var basis := Basis(Vector3.UP, atan2(down.x, down.z))
		var w: float = float(r.width) - 1.2
		var foot := top + down * (float(r.length) + 4.3) + Vector3(0, 1.4, 0)
		var crest := top - down * 4.3 + Vector3(0, float(r.h) + 1.4, 0)
		var ok_f := _box_clear(foot, basis, Vector3(w, 2.0, 7.8))
		var ok_c := _box_clear(crest, basis, Vector3(w, 2.0, 7.8))
		_check(ok_f and ok_c, "ramp %d (top %s, %.0f m wide, %.1f m high): 8 m clear at foot %s, crest %s" % [i, top, r.width, r.h, ok_f, ok_c])
	# ---------------------------------------------------------------- nav reachability
	var spots := [{"name": "zone", "pos": arena.zone_center + Vector3(0, arena.zone_height, 0), "kind": "high" if arena.zone_height > 1.0 else "ground"}]
	for k in 8: # the whole zone, not just its middle: points round its rim are reachable too
		var a := k * TAU / 8.0
		spots.append({"name": "zone_rim%d" % k, "pos": arena.zone_center + Vector3(cos(a) * (arena.zone_radius - 3.0), arena.zone_height, sin(a) * (arena.zone_radius - 3.0)), "kind": "zone"})
	spots.append_array(arena.hotspots())
	for team in 2:
		var from := arena.get_spawn(team, 2).origin
		for h in spots:
			var to: Vector3 = arena._surface_below(h.pos)
			var raw := NavigationServer3D.map_get_path(arena.nav_map, from, to, true)
			var end: Vector3 = raw[raw.size() - 1] if raw.size() > 0 else Vector3.INF
			var miss := end.distance_to(to)
			var level_ok := absf(end.y - to.y) < 1.2
			if String(h.name).begins_with("zone") and arena.zone_min_y > -INF:
				# A raised zone deck with things standing on it (Frostgate's generator housing):
				# reaching the zone itself is what counts.
				level_ok = arena.in_zone(end + Vector3(0, 0.3, 0))
				miss = minf(miss, 0.0 if level_ok else miss)
			_check(raw.size() > 1 and miss < 2.0 and level_ok, "nav team %d -> %s %s (%s): end %s, miss %.1f m" % [team, h.name, to, h.kind, end, miss])
	# ---------------------------------------------------------------- tunnels
	for tn in arena.tunnels():
		var c: Vector3 = tn[0]
		# Along the tunnel's long axis (x when equal: the stadium's skyway/hangar tunnels).
		var ax := Vector3(1, 0, 0) if float(tn[1]) >= float(tn[2]) else Vector3(0, 0, 1)
		var half := maxf(float(tn[1]), float(tn[2]))
		var out := maxf(15.0, half + 4.0)
		for id in ["titan", "wasp"]:
			for dir: float in [1.0, -1.0]:
				# From 15 m out (the skyway tunnels' inner mouths face the hub's side ramps, which
				# end 4 m short of them) to 15 m past the far mouth.
				var start := c - ax * dir * out + Vector3(0, 0.3, 0)
				var res: Dictionary = await _drive(id, start, ax * dir, out * 2.0, id == "titan")
				var under := _roof_over(c + Vector3(0, 1, 0))
				_check(res.done and res.min_y > -0.5 and under, "tunnel %s: %s%s drives through heading %s (%.1f s, roof %s)" % [c, id, " walls out" if id == "titan" else "", ax * dir, res.t, under])
	# ---------------------------------------------------------------- skyways end to end
	for sx: float in ([1.0, -1.0] if arena is StadiumMap else []):
		var x0 := sx * StadiumMap.SKY_X
		var L := Arena._ramp_len(StadiumMap.SKY_TOP)
		for id in ["titan", "wasp", "ram"]:
			for dz: float in [1.0, -1.0]:
				var start := Vector3(x0, 0.3, -dz * (StadiumMap.SKY_HALF.y + L + 8.0))
				var res: Dictionary = await _drive(id, start, Vector3(0, 0, dz), (StadiumMap.SKY_HALF.y + L + 6.0) * 2.0, false)
				_check(res.done and res.max_y > StadiumMap.SKY_TOP - 0.3 and res.min_y > -0.5, "skyway x=%+.0f: %s drives over it end to end heading %+d z (top y %.1f, %.1f s)" % [x0, id, int(dz), res.max_y, res.t])
	# ---------------------------------------------------------------- raised centre hub
	if arena is StadiumMap:
		var hh := StadiumMap.HUB_HALF
		var rl := Arena._ramp_len(StadiumMap.HUB_H)
		_check(arena.in_zone(Vector3(0, StadiumMap.HUB_H, 0)) and arena.zone_height == StadiumMap.HUB_H, "zone is on the hub top (y %.1f, r %.0f)" % [arena.zone_height, arena.zone_radius])
		# Nothing on the hub top inside the zone: rays straight down land on the deck.
		var blocked := 0
		for gx in range(-13, 14, 2):
			for gz in range(-13, 14, 2):
				if Vector2(gx, gz).length() > arena.zone_radius - 0.5:
					continue
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(gx, 12, gz), Vector3(gx, -1, gz), Tank.LAYER_WORLD))
				if hit.is_empty() or absf(hit.position.y - StadiumMap.HUB_H) > 0.05:
					blocked += 1
		_check(blocked == 0, "hub top: the zone is clear deck (%d blocked points)" % blocked)
		for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			for id in ["wasp", "titan"]:
				var start := -d * (hh + rl + 8.0) + Vector3(0, 0.3, 0)
				var res: Dictionary = await _drive(id, start, d, (hh + rl + 6.0) * 2.0, false)
				_check(res.done and res.max_y > StadiumMap.HUB_H - 0.3 and res.min_y > -0.5, "hub: %s drives up, across the star and down heading %s (top y %.1f, %.1f s)" % [id, d, res.max_y, res.t])
	# ---------------------------------------------------------------- Frostgate
	if arena is FrostgateMap:
		_check(arena.in_zone(Vector3(0, 7.2, 10)) and arena.in_zone(Vector3(-10, 7.2, -9)) and not arena.in_zone(Vector3(0, 0.4, 13)) and not arena.in_zone(Vector3(13, 3.5, 0)),
			"zone counts only tanks on the Crown deck (y > %.0f)" % arena.zone_min_y)
		_check(arena.grip_at(Vector3(-130, -1.6, 60)) < 0.8 and arena.grip_at(Vector3(-90, 0.4, 60)) == 1.0 and arena.grip_at(Vector3(-153, 6.4, 80)) == 1.0,
			"ice is slippery (grip x%.2f), snow and the shelf are not" % arena.grip_at(Vector3(-130, -1.6, 60)))
		for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			for id in ["wasp", "titan"]:
				var start := -d * (FrostgateMap.CROWN_HALF + 36.0 + 8.0) + Vector3(0, 0.3, 0)
				var res: Dictionary = await _drive(id, start, d, 8.0 + 36.0 + 5.0, false)
				_check(res.done and res.max_y > FrostgateMap.CROWN_H - 0.3, "Crown: %s drives up the ramp heading %s onto the deck (top y %.1f, %.1f s)" % [id, d, res.max_y, res.t])
		# Slipways: off the ice onto the snow
		for z: float in [-134.0, -74.0, -40.0, 40.0, 74.0, 134.0]:
			var res2: Dictionary = await _drive("strongarm", Vector3(-119, -1.7, z), Vector3(1, 0, 0), 26.0, false)
			_check(res2.done and res2.max_y > -0.2, "slipway z %+.0f: off the ice up onto the snow (top y %.1f)" % [z, res2.max_y])
	# ---------------------------------------------------------------- nobody falls out
	var tanks: Array = []
	var keys := ["wasp", "strongarm", "titan", "ram", "lockdown"]
	for i in 40:
		var p := NavigationServer3D.map_get_random_point(arena.nav_map, 1, false)
		var t := _tank(keys[i % keys.size()], p + Vector3(0, 0.4, 0), _rng.randf() * TAU)
		t.set_meta("start", p)
		tanks.append(t)
	var worst := INF
	var out := 0
	for f in 12 * 60:
		for k in tanks.size():
			var t: Tank = tanks[k]
			if f % 90 == 0:
				t.intent.throttle = _rng.randf_range(-0.6, 1.0)
				t.intent.steer = _rng.randf_range(-1.0, 1.0)
		await get_tree().physics_frame
		for t: Tank in tanks:
			worst = minf(worst, t.global_position.y)
			if absf(t.global_position.x) > arena.field_size * 0.5 or absf(t.global_position.z) > arena.field_size * 0.5 or t.global_position.y < arena.min_floor - 2.0:
				out += 1
				if not t.has_meta("out"):
					t.set_meta("out", true)
					print("   OUT %s at %s (frame %d, started %s)" % [t.data.key(), t.global_position, f, t.get_meta("start")])
	_check(out == 0 and worst > arena.min_floor - 1.0, "40 tanks driving at random for 12 s: none left the world (lowest y %.2f)" % worst)
	for t in tanks:
		t.queue_free()
	print("MAP TEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _tank(id: String, pos: Vector3, yaw: float) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/%s.tres" % id)
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(t)
	return t


## Drives a tank straight along dir (steering back onto the line) for up to `dist` metres.
func _drive(id: String, start: Vector3, dir: Vector3, dist: float, walls: bool) -> Dictionary:
	var t := _tank(id, start, atan2(-dir.x, -dir.z))
	await get_tree().physics_frame
	if walls and t.kit != null:
		t.kit.charge = 1.0
		t.intent.ability = true
		await get_tree().physics_frame
		t.intent.ability = false
	var res := {"done": false, "t": 0.0, "min_y": INF, "max_y": -INF}
	var limit := int(dist / maxf(t.data.forward_speed * 0.12, 1.0) * 60.0) + 600
	for i in limit:
		if walls and t.kit != null:
			t.kit.tt_left = maxf(t.kit.tt_left, 2.0) # keep the walls out the whole way
		var rel := t.global_position - start
		var along := rel.dot(dir)
		var off := rel - dir * along
		off.y = 0.0
		var side := dir.cross(Vector3.UP).normalized()
		var fwd := -t.global_basis.z
		fwd.y = 0.0
		var ang := fwd.normalized().signed_angle_to(dir - side * clampf(off.dot(side) * 0.1, -0.5, 0.5), Vector3.UP)
		t.intent.steer = clampf(-ang / 0.3, -1.0, 1.0)
		t.intent.throttle = 1.0
		await get_tree().physics_frame
		res.min_y = minf(res.min_y, t.global_position.y)
		res.max_y = maxf(res.max_y, t.global_position.y)
		if along >= dist:
			res.done = true
			res.t = i / 60.0
			break
	if not res.done:
		print("   stopped at %s after %d frames" % [t.global_position, limit])
	t.queue_free()
	await get_tree().physics_frame
	return res


func _box_clear(center: Vector3, basis: Basis, size: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	q.shape = box
	q.collision_mask = Tank.LAYER_WORLD
	q.transform = Transform3D(basis, center)
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _roof_over(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, 12, 0), Tank.LAYER_WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
