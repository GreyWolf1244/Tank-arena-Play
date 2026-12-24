extends Node3D
## Dev: Titan (Superheavy, Legendary): Hold the Line and Return Fire. Headless (--fixed-fps 60),
## prints PASS/FAIL lines and quits 1 on any failure:
##   - data from Daniel's doc (2200 HP, 200 dmg, 3 s reload, 45 km/h), kit names, quote, blurbs,
##     tank list, progression (lane A behind Scatter), the biggest hull in the game
##   - charge: over time (30 s) and with penetrating hits; not while it runs
##   - F: walls fold out (armour on after ~0.5 s, the physical blockers at full), 8 s, speed x0.4
##   - real shells into a deployed wall: absorbed (no hull damage, reported absorbed), a shell into
##     the rear hull still hurts; a missile bursting on a wall is soaked too
##   - Daniel 2026-12-19: in Hold the Line the whole front and both sides (hull and turret) take
##     nothing, splash from the front / side arc neither; the rear zones and rear-arc splash still
##     hurt. Return Fire: every landed hit charges it (blocked included), ricochets give nothing
##   - allies within 14 m take 35% less, allies further off / enemies / the Titan itself don't
##   - Return Fire: 12% per absorbed 200 hit (scaled by damage), reload cut 60% x charge, capped
##     at 60%; holds 8 s after the walls fold in, then drains
##   - ends cleanly after 8 s: walls in, armour off, blockers off, speed back, no ring left on
##     allies; an EMP folds them early; death clears everything; MatchReset leaves it fresh
##   - bots: want it when shot at / enemy in view, not with nobody about; a live bot Titan in a
##     fight fires it and keeps driving while the walls are out

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var T: Tank ## blue Titan (player)
var A: Tank ## blue Wasp ally
var A2: Tank ## blue Pulse ally, far away
var E: Tank ## red Strongarm: shooter / enemy
var start := Vector3(4, 0.2, 120) ## open lane in front of the blue base (2026-12-23 map)
var absorbed_events := 0


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	T = _tank("titan", 0, start, 0.0, GameConfig.PLAYER_NUMBERS["titan"])
	T.is_player = true
	T.username = "TESTER"
	var pc := Node.new() # stands in for the PlayerController (the kit checks the name)
	pc.name = "PlayerController"
	T.add_child(pc)
	A = _tank("wasp", 0, start + Vector3(9, 0, 6), 0.0)
	A2 = _tank("pulse", 0, start + Vector3(-40, 0, 30), 0.0)
	E = _tank("strongarm", 1, Vector3(60, 0.2, -60), 0.0)
	hud = Hud.new()
	hud.setup(T, null)
	add_child(hud)
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		if OS.get_environment("DBG") != "":
			print("DBG hit tgt=%s zone=%s res=%s pos=%s dmg=%s" % [info.target.name if info.target else "-", info.zone, info.result, info.position, info.damage])
		if info.get("absorbed", false) and info.target == T:
			absorbed_events += 1)
	_run()


func _tank(id: String, team: int, pos: Vector3, yaw: float, number := 5) -> Tank:
	var t := Tank.new()
	t.number_index = number
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	t.name = id.capitalize().replace(" ", "").replace("-", "") + ("Blue" if team == 0 else "Red")
	add_child(t)
	return t


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _wait(sec: float) -> void:
	for i in int(round(sec * 60.0)):
		await get_tree().physics_frame


func _hit(target: Tank, dmg: int, pen := true) -> void:
	Events.shell_hit.emit({"shooter": T, "target": target, "zone": "hull_side", "position": target.get_center(),
		"result": ArmorMath.Result.PENETRATION if pen else ArmorMath.Result.NO_PENETRATION, "damage": dmg if pen else 0,
		"effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})


## Fires a real enemy shell from `from` at `at` and waits for it to land.
func _shoot(from: Vector3, at: Vector3, dmg := 200) -> void:
	var s := Shell.new()
	s.setup(E, (at - from).normalized() * 300.0, E.data)
	s.damage = dmg
	s.penetration = 400.0
	add_child(s)
	s.global_position = from
	await _wait(0.4)


func _wall(side: float) -> Node3D:
	for e in T.get_meta("titan_walls", []):
		if is_equal_approx(float(e.side), side):
			return e.node
	return null


func _run() -> void:
	await _wait(0.5)
	var d := T.data
	var k := T.kit
	_check(k.id == "titan" and k.active_name == "Hold the Line" and k.passive_name == "Return Fire", "kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Titan" and d.max_hp == 2200 and d.shell_damage == 200 and is_equal_approx(d.reload_time, 3.0) \
		and roundi(d.forward_speed * 3.6) == 45 and d.tier == "legendary", "data: 2200 HP, 200, 3 s, %d km/h, legendary" % roundi(d.forward_speed * 3.6))
	_check(d.quote == "'Impenetrable' does seem to solve the problem a lot of the time", "quote")
	_check(GameConfig.TANKS.has("res://data/tanks/titan.tres") and GameConfig.PLAYER_NUMBERS["titan"] == 9 and MainMenu.TANK_BLURB.has("titan") \
		and AbilityKit.SHORT.has("titan") and Progression.BLURB.has("titan"), "tank list, number 9, blurbs")
	_check(Progression.LANE_A_MORE.has("titan") and Progression.TREE["scatter"].has("titan") and not "titan" in Progression.tree_keys(),
		"progression: lane A behind Scatter, not a tree tank")
	var biggest := true
	for p in GameConfig.TANKS:
		var o: TankData = load(p)
		if o.key() != "titan" and o.hull_size.x * o.hull_size.y * o.hull_size.z >= d.hull_size.x * d.hull_size.y * d.hull_size.z:
			biggest = false
	_check(biggest, "the biggest hull in the game")
	_check(ResourceLoader.exists("res://textures/loading/titan.jpg") and ResourceLoader.exists("res://textures/cards/titan.png") \
		and ResourceLoader.exists("res://textures/ui/collection/titan.webp") and ResourceLoader.exists("res://textures/ui/collection/icon_titan.webp"),
		"loading art, card cut-out, collection art + icon")
	_check(T.get_meta("titan_walls", []).size() == 2 and not TitanModel.walls_solid(T), "two walls, stowed, armour off")
	_check(T.global_position.y > -1.0, "standing")

	# ---------------------------------------------------------------- charge
	k.charge = 0.0
	await _wait(3.0)
	_check(absf(k.charge - 3.0 / 30.0) < 0.02, "charges over 30 s (%.3f after 3 s)" % k.charge)
	var c0 := k.charge
	_hit(E, 200)
	_check(absf(k.charge - c0 - 0.2) < 0.01, "a 200 pen adds 20%% (%.3f)" % (k.charge - c0))
	var c1 := k.charge
	_hit(E, 0, false)
	_check(is_equal_approx(k.charge, c1), "a non-pen adds nothing")

	# ---------------------------------------------------------------- Hold the Line
	k.charge = 1.0
	_check(k.is_ready(), "ready at full charge")
	T.intent.ability = true
	await _wait(0.1)
	T.intent.ability = false
	_check(k.holding() and k.tt_holds == 1 and k.charge == 0.0, "F: Hold the Line (%.1f s left)" % k.tt_left)
	_check(absf(k.tt_left - (AbilityKit.HOLD_TIME - 0.1)) < 0.05, "8 s")
	_check(is_equal_approx(T.speed_mult, AbilityKit.HOLD_SPEED), "speed x0.4 (%.2f)" % T.speed_mult)
	await _wait(0.5)
	_check(TitanModel.walls_solid(T), "walls solid after 0.6 s (pose %.2f)" % k.tt_wall)
	await _wait(0.5)
	_check(is_equal_approx(k.tt_wall, 1.0), "walls fully out after 1.1 s")
	var bodies_on := 0
	for e in T.get_meta("titan_walls", []):
		bodies_on += int(not (e.body as CollisionShape3D).disabled)
	_check(bodies_on == 2, "both physical blockers on")
	var wr := _wall(1.0)
	var wl := _wall(-1.0)
	_check(wr.global_position.distance_to(T.global_position) > 2.5 and (T.to_local(wr.global_transform * Vector3(0, 0, TitanModel.WALL_LEN))).x > 5.0,
		"right wall swung out (rear end at x %.1f)" % T.to_local(wr.global_transform * Vector3(0, 0, TitanModel.WALL_LEN)).x)
	_check(T.to_local(wl.global_transform * Vector3(0, 0, TitanModel.WALL_LEN)).x < -5.0, "left wall swung out")
	var c2 := k.charge
	await _wait(1.0)
	_check(k.charge == c2, "no charge while holding")
	_hit(E, 300)
	_check(k.charge == c2, "no hit charge while holding")
	# Drive: 40% speed.
	T.intent.throttle = 1.0
	await _wait(2.5)
	_check(T.current_speed > 4.0 and T.current_speed < 5.3, "drives at 40%% (%.1f m/s of 12.5)" % T.current_speed)
	T.intent.throttle = 0.0
	await _wait(1.0)

	# ---------------------------------------------------------------- walls absorb shells
	k.tt_left = AbilityKit.HOLD_TIME # (the test takes its time: keep the walls out)
	var hp0 := T.hp
	var rf0 := k.rf_charge
	for side: float in [1.0, -1.0]:
		var w := _wall(side)
		var c := w.global_transform * TitanModel.WALL_BOX_AT
		var n := (w.global_basis.x * side).normalized()
		var ab := k.tt_absorbed
		await _shoot(c + n * 5.0 + Vector3(0, 0.5, 0), c + Vector3(0, 0.5, 0))
		print("INFO side %+.0f wall at %s normal %s absorbed %d -> %d" % [side, c, n, ab, k.tt_absorbed])
	_check(T.hp == hp0, "two side shells into the walls: no hull damage (hp %d -> %d)" % [hp0, T.hp])
	_check(k.tt_absorbed == 2 and absorbed_events == 2, "both absorbed (%d, %d events)" % [k.tt_absorbed, absorbed_events])
	_check(absf(k.rf_charge - rf0 - 2.0 * AbilityKit.RF_PER_HIT) < 0.001, "Return Fire +12%% each (%.2f)" % k.rf_charge)
	# A front-quarter shot (45 deg off the nose) lands on a wall too.
	var fq := T.global_position + (-T.global_basis.z + T.global_basis.x).normalized() * 14.0 + Vector3(0, 1.6, 0)
	await _shoot(fq, T.get_center() + Vector3(0, 0.3, 0))
	_check(T.hp == hp0 and k.tt_absorbed == 3, "front-quarter shell absorbed by the wall (hp %d, absorbed %d)" % [T.hp, k.tt_absorbed])
	# A big hit counts for more, a small one for less.
	var rf1 := k.rf_charge
	var w2 := _wall(1.0)
	var c3 := w2.global_transform * TitanModel.WALL_BOX_AT
	await _shoot(c3 + (w2.global_basis.x).normalized() * 25.0, c3, 400)
	_check(absf(k.rf_charge - rf1 - 2.0 * AbilityKit.RF_PER_HIT) < 0.001, "a 400 hit adds 24%% (%.3f)" % (k.rf_charge - rf1))
	# The rear is open.
	var rear := T.global_position + T.global_basis.z * 25.0 + Vector3(0, 1.3, 0)
	await _shoot(rear, T.global_position + Vector3(0, 1.3, 0))
	_check(T.hp < hp0, "a shell into the rear hull still hurts (hp %d -> %d)" % [hp0, T.hp])
	# Own team's shells pass through the walls.
	var before_abs := k.tt_absorbed
	var fs := Shell.new()
	fs.setup(A, Vector3.ZERO, A.data)
	fs.velocity = (-w2.global_basis.x).normalized() * 300.0
	add_child(fs)
	fs.global_position = c3 + (w2.global_basis.x).normalized() * 20.0
	await _wait(0.3)
	_check(k.tt_absorbed == before_abs, "ally shells pass through")
	# A missile bursting on a wall is soaked.
	var hp1 := T.hp
	var m := Missile.new()
	m.owner_tank = E
	m.damage = 300
	m.direct = true
	m.delay = 0.0
	add_child(m)
	var w3 := _wall(-1.0)
	var c4 := w3.global_transform * TitanModel.WALL_BOX_AT
	m.global_position = c4 + (-w3.global_basis.x).normalized() * 3.0
	m._walled = T
	m._explode(c4)
	await _wait(0.1)
	_check(T.hp == hp1 and k.tt_absorbed == before_abs + 1, "missile burst on the wall soaked (hp %d, absorbed %d)" % [T.hp, k.tt_absorbed])

	# ---------------------------------------------------------------- front and sides invincible
	k.tt_left = AbilityKit.HOLD_TIME
	_check(k.titan_blocks(Vector3.INF, "hull_front") and k.titan_blocks(Vector3.INF, "hull_side") and k.titan_blocks(Vector3.INF, "hull_lower") \
		and k.titan_blocks(Vector3.INF, "turret_front") and k.titan_blocks(Vector3.INF, "turret_side") and k.titan_blocks(Vector3.INF, "wall") \
		and not k.titan_blocks(Vector3.INF, "hull_rear") and not k.titan_blocks(Vector3.INF, "turret_rear"),
		"zones: front / side / lower hull and turret blocked, rear zones open")
	var hp3 := T.hp
	var shielded := [0]
	var on_sh := func(info: Dictionary) -> void:
		if info.target == T and info.get("shielded", false):
			shielded[0] += 1
	Events.shell_hit.connect(on_sh)
	await _shoot(T.global_position - T.global_basis.z * 11.0 + Vector3(0, 1.5, 0), T.global_position + Vector3(0, 1.2, 0))
	_check(T.hp == hp3 and shielded[0] >= 1, "a penetrating shell into the front: no damage, reported blocked (hp %d -> %d, %d)" % [hp3, T.hp, shielded[0]])
	var tc := T.turret.global_position + Vector3(0, 0.9, 0)
	await _shoot(tc + T.global_basis.x * 18.0 + Vector3(0, 9.0, 0), tc)
	_check(T.hp == hp3, "a plunging shell into the turret side: no damage (hp %d)" % T.hp)
	await _shoot(tc - T.global_basis.x * 18.0 + Vector3(0, 9.0, 0), tc)
	_check(T.hp == hp3, "the other turret side: no damage (hp %d)" % T.hp)
	T.apply_hit(300, E, T.global_position - T.global_basis.z * 5.0, "turret_side")
	_check(T.hp == hp3, "apply_hit on turret_side: nothing")
	T.apply_hit(300, E, T.global_position + T.global_basis.z * 5.0, "turret_rear")
	_check(hp3 - T.hp == 300, "apply_hit on turret_rear: full damage (%d)" % (hp3 - T.hp))
	var hp4 := T.hp
	var mf := Missile.new()
	mf.owner_tank = E
	mf.damage = 300
	mf.direct = true
	mf.delay = 0.0
	add_child(mf)
	var front_at := T.global_position - T.global_basis.z * 5.2 + Vector3(0, 1.0, 0)
	mf.global_position = front_at
	mf._explode(front_at)
	await _wait(0.1)
	_check(T.hp == hp4, "missile burst in front: no splash damage (hp %d -> %d)" % [hp4, T.hp])
	var mr := Missile.new()
	mr.owner_tank = E
	mr.damage = 300
	mr.direct = true
	mr.delay = 0.0
	add_child(mr)
	var rear_at := T.global_position + T.global_basis.z * 5.2 + Vector3(0, 1.0, 0)
	mr.global_position = rear_at
	mr._explode(rear_at)
	await _wait(0.1)
	_check(T.hp < hp4, "missile burst behind: splash still hurts (hp %d -> %d)" % [hp4, T.hp])
	var mine_hp := T.hp
	var side_at := T.global_position + T.global_basis.x * 4.0 + Vector3(0, 0.5, 0)
	_check(AbilityKit.titan_splash_block(T, side_at, E, 200, "mine", "mine") and T.hp == mine_hp, "mine-style splash from the side: blocked")
	Events.shell_hit.disconnect(on_sh)
	# Return Fire: blocked hits charge, ricochets don't.
	k.rf_charge = 0.0
	Events.shell_hit.emit({"shooter": E, "target": T, "zone": "hull_front", "position": T.get_center(),
		"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "nominal": 200, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})
	_check(absf(k.rf_charge - AbilityKit.RF_PER_HIT) < 0.001, "a blocked 200 hit on the hull: Return Fire +12%% (%.3f)" % k.rf_charge)
	var rfr := k.rf_charge
	Events.shell_hit.emit({"shooter": E, "target": T, "zone": "hull_side", "position": T.get_center(),
		"result": ArmorMath.Result.RICOCHET, "damage": 0, "nominal": 200, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})
	_check(is_equal_approx(k.rf_charge, rfr), "a ricochet: no Return Fire (%.3f)" % k.rf_charge)
	Events.shell_hit.emit({"shooter": E, "target": T, "zone": "hull_rear", "position": T.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": 200, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})
	_check(absf(k.rf_charge - rfr - AbilityKit.RF_PER_HIT) < 0.001, "a penetrating rear hit charges too (%.3f)" % k.rf_charge)
	T.hp = T.data.max_hp

	# ---------------------------------------------------------------- allies covered
	k.tt_left = AbilityKit.HOLD_TIME
	A.global_position = T.global_position + Vector3(8, 0, 6)
	A2.global_position = T.global_position + Vector3(-30, 0, 20)
	E.global_position = T.global_position + Vector3(0, 0, 10)
	await _wait(0.2)
	_check(is_equal_approx(AbilityKit.titan_damage_mult(A), AbilityKit.HOLD_ALLY_MULT), "ally 10 m away covered")
	var ah := A.hp
	A.apply_hit(400, E)
	_check(ah - A.hp == 260, "ally takes 35%% less (400 -> %d)" % (ah - A.hp))
	var a2h := A2.hp
	A2.apply_hit(400, E)
	_check(a2h - A2.hp == 400, "ally 36 m away: full damage (%d)" % (a2h - A2.hp))
	var eh := E.hp
	E.apply_hit(400, T)
	_check(eh - E.hp == 400, "enemy near the Titan: full damage")
	var th := T.hp
	T.apply_hit(100, E)
	_check(th - T.hp == 100, "the Titan itself: full damage to the hull")
	_check(A.find_child("TitanShield", false, false) != null and A2.find_child("TitanShield", false, false) == null \
		and E.find_child("TitanShield", false, false) == null and T.find_child("TitanShield", false, false) == null,
		"shield ring on the covered ally only")
	E.global_position = Vector3(60, 0.2, -60)

	# ---------------------------------------------------------------- Return Fire -> reload
	var rf := k.rf_charge
	var cut := AbilityKit.RF_MAX_CUT * rf
	_check(absf(T.reload_mult - (1.0 - cut)) < 0.001, "reload x%.2f at %.0f%% charge" % [T.reload_mult, rf * 100.0])
	T.reload_left = 0.0
	T.intent.fire = true
	await _wait(0.05)
	T.intent.fire = false
	_check(absf(T.reload_total - 3.0 * (1.0 - cut)) < 0.06, "reload after a shot %.2f s (3 s x %.2f)" % [T.reload_total, 1.0 - cut])
	for i in 20:
		k._rf_add(200)
	_check(is_equal_approx(k.rf_charge, 1.0) and absf(T.reload_mult - 0.4) < 0.001, "capped: charge 100%%, reload -60%% (x%.2f)" % T.reload_mult)
	await _wait(3.2)
	T.reload_left = 0.0
	T.intent.fire = true
	await _wait(0.05)
	T.intent.fire = false
	_check(absf(T.reload_total - 1.2) < 0.06, "reload at full Return Fire: %.2f s (3 s - 60%%)" % T.reload_total)

	# ---------------------------------------------------------------- ends cleanly
	k.tt_left = 2.0
	while k.tt_left > 0.0:
		await get_tree().physics_frame
	_check(not k.holding() and k.tt_ends.get("time", 0) == 1, "Hold the Line over after 8 s")
	_check(is_equal_approx(T.speed_mult, 1.0), "speed back to full")
	await _wait(0.8)
	var bodies_off := 0
	for e in T.get_meta("titan_walls", []):
		bodies_off += int((e.body as CollisionShape3D).disabled)
	_check(k.tt_wall == 0.0 and not TitanModel.walls_solid(T) and bodies_off == 2, "walls folded in, armour and blockers off")
	await _wait(0.1)
	_check(A.find_child("TitanShield", false, false) == null and AbilityKit.titan_damage_mult(A) == 1.0, "allies no longer covered, ring gone")
	_check(is_equal_approx(k.rf_charge, 1.0), "Return Fire holds after the walls fold in")
	var hp2 := T.hp
	var w4 := _wall(1.0)
	var c5 := T.global_position + T.global_basis.x * 6.0 + Vector3(0, 1.2, 0)
	await _shoot(c5 + T.global_basis.x * 20.0, T.get_center())
	_check(T.hp < hp2, "stowed: a side shell hits the hull again (hp %d -> %d)" % [hp2, T.hp])
	await _wait(AbilityKit.RF_HOLD - 1.8)
	_check(k.rf_charge > 0.9, "still held at %.1f s (%.2f)" % [AbilityKit.RF_HOLD, k.rf_charge])
	await _wait(2.5)
	_check(k.rf_charge < 0.65 and k.rf_charge > 0.3, "then drains (%.2f 2.5 s later)" % k.rf_charge)
	await _wait(3.0)
	_check(k.rf_charge == 0.0 and is_equal_approx(T.reload_mult, 1.0), "drained to 0, reload back to 3 s")
	_check(not T.invulnerable and T.alive, "nothing left on")

	# ---------------------------------------------------------------- EMP, death, reset
	k.charge = 1.0
	T.intent.ability = true
	await _wait(0.1)
	T.intent.ability = false
	await _wait(1.0)
	var stopped := k.stop_power_play()
	_check(stopped == "walls" and not k.holding() and k.tt_ends.get("emp", 0) == 1, "EMP folds the walls (%s)" % stopped)
	await _wait(0.8)
	_check(k.tt_wall == 0.0 and is_equal_approx(T.speed_mult, 1.0), "folded in after the EMP")
	k.charge = 1.0
	T.intent.ability = true
	await _wait(0.1)
	T.intent.ability = false
	await _wait(1.0)
	k._rf_add(200)
	T.apply_hit(5000, E)
	await _wait(0.1)
	_check(not T.alive and k.tt_wall == 0.0 and k.rf_charge == 0.0 and not TitanModel.walls_solid(T) and AbilityKit.titans.is_empty(),
		"death: walls in at once, Return Fire gone, unregistered")
	T._respawn()
	await _wait(0.2)
	k.charge = 1.0
	T.intent.ability = true
	await _wait(0.1)
	T.intent.ability = false
	await _wait(0.5)
	T.reset_for_match()
	k.reset_all()
	_check(k.is_fresh() and k.tt_wall == 0.0 and not TitanModel.walls_solid(T), "MatchReset: fresh, walls in")

	# ---------------------------------------------------------------- bots
	var bot := BotController.new()
	bot.tank = T
	bot.arena = arena
	bot.process_mode = Node.PROCESS_MODE_DISABLED # we ask it by hand
	T.add_child(bot)
	await get_tree().physics_frame
	_check(is_equal_approx(bot._preferred_range, 30.0), "bot fights at heavy range (%.0f m)" % bot._preferred_range)
	bot.target = E
	bot.foe = E
	E.global_position = T.global_position + Vector3(0, 0, -70)
	_check(bot._want_ability(), "bot: enemy in view 70 m -> Hold the Line")
	bot.target = null
	k.hit_taken_t = k._clock
	_check(bot._want_ability(), "bot: shot at, fighting a remembered enemy -> Hold the Line")
	k.hit_taken_t = -99.0
	_check(not bot._want_ability(), "bot: enemy out of sight, not shot at -> holds it")
	bot.foe = null
	_check(not bot._want_ability(), "bot: nobody about -> holds it")
	bot.queue_free()
	T.remove_child(T.get_node("PlayerController"))
	T.is_player = false
	await get_tree().physics_frame

	# A live bot Titan in a fight: fires it when shot at, and keeps driving with the walls out.
	var B := _tank("titan", 1, Vector3(-60, 0.2, 20), 0.0)
	var live := BotController.new()
	live.name = "Bot"
	live.tank = B
	live.arena = arena
	live.game = game
	live.personality = "capture"
	B.add_child(live)
	await _wait(0.3)
	B.kit.charge = 1.0
	T.global_position = Vector3(-60, 0.2, -25)
	var started := -1.0
	var moved := 0.0
	var last := B.global_position
	var t := 0.0
	while t < 20.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if int(t * 60.0) % 30 == 0:
			# Somebody keeps shooting at it.
			Events.shell_hit.emit({"shooter": T, "target": B, "zone": "hull_front", "position": B.get_center(),
				"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "effective": 0.0, "angle": 0.0, "overmatch": false, "source": ""})
		if started < 0.0 and B.kit.holding():
			started = t
			last = B.global_position
		if started >= 0.0 and B.kit.holding():
			moved += B.global_position.distance_to(last)
			last = B.global_position
		if started >= 0.0 and not B.kit.holding():
			break
	_check(started >= 0.0, "live bot fired Hold the Line (%.1f s in)" % started)
	_check(moved > 6.0, "live bot kept driving with the walls out (%.1f m in 8 s)" % moved)
	_check(B.kit.tt_ends.get("time", 0) >= 1 or B.kit.holding(), "live bot's Hold the Line ran its course")

	print("TITAN TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)
