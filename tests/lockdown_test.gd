extends Node3D
## Dev: Lockdown (support/sniper). Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - data from Daniel's units doc (1800 HP, 400 dmg, 4 s reload, 55 km/h), Legendary, kit names,
##     01 for the player, garage list / blurb / loading art, model legs
##   - Locked and loaded charges from 4 penetrating gun hits (non-pens, hits while stabilized and
##     the pierce round's own hit don't count)
##   - deploy 0.7 s (gun blocked), then locked: the hull holds position and heading under full
##     throttle and steer, the turret still turns, Tank.is_immobilized() true
##   - aim time drops a lot while locked
##   - the next shot: x2.5 flat damage, always penetrates (Vehement's turret front, and a grazing
##     hit that would ricochet), passes a wall and hits the tank behind it
##   - the legs retract after firing (0.5 s); Shoot and move +30% speed for 5 s, then ends
##   - locked times out at 10 s; a fresh F press cancels (the deploying press doesn't)
##   - an EMP retracts the legs with no perk; a shock stun doesn't cancel but counts toward 10 s
##   - death and MatchReset fold the legs at once and clear everything

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var L: Tank ## blue Lockdown
var V: Tank ## red Vehement facing the Lockdown (turret front on)
var S: Tank ## red Strongarm behind a wall
var R: Tank ## red Relentless, parked away until the EMP part
var hits: Array = []
var shells: Array = []
var start := Vector3(-36, 0.2, 100)


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	L = _tank("lockdown", 0, start, -PI * 0.5, GameConfig.PLAYER_NUMBERS["lockdown"])
	L.is_player = true
	L.username = "TESTER"
	V = _tank("vehement", 1, Vector3(-4, 0.2, 100), PI * 0.5)
	S = _tank("strongarm", 1, Vector3(-4, 0.2, 100), PI * 0.5)
	S.process_mode = Node.PROCESS_MODE_DISABLED
	S.visible = false
	S.global_position = Vector3(-4, -40, 100) # out of the way until the wall part
	R = _tank("relentless_tank", 1, Vector3(-31, 0.2, 45), 0.0)
	hud = Hud.new()
	hud.setup(L, null)
	add_child(hud)
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		if info.shooter == L:
			hits.append(info))
	child_entered_tree.connect(func(n: Node) -> void:
		if n is Shell and (n as Shell).shooter == L:
			shells.append(n))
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


func _aim(p: Vector3) -> void:
	L.intent.has_aim = true
	L.intent.aim_point = p


func _press() -> void:
	L.intent.ability = true
	await get_tree().physics_frame
	L.intent.ability = false


func _fill() -> void:
	L.kit.marks = AbilityKit.LOCK_HITS
	await get_tree().physics_frame


func _pen_hit(target: Tank, extra := {}) -> void:
	var info := {"shooter": L, "target": target, "zone": "hull_side", "position": target.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": 400, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false}
	info.merge(extra, true)
	Events.shell_hit.emit(info)


## Frames until the reticle closes from 5x base to 1.1x base, standing still, turret settled.
func _aim_close_time() -> float:
	var base := deg_to_rad(L.data.base_dispersion)
	L.dispersion = base * 5.0
	var n := 0
	while L.dispersion > base * 1.1 and n < 600:
		await get_tree().physics_frame
		n += 1
	return n / 60.0


func _legs_angle() -> float:
	var legs: Array = L.get_meta("lockdown_legs", [])
	if legs.is_empty():
		return -1.0
	var leg: Node3D = legs[0][0]
	return rad_to_deg((leg.basis * Vector3.DOWN).angle_to(Vector3.DOWN))


func _run() -> void:
	await _wait(0.5)
	var d := L.data
	var k := L.kit
	_check(k.id == "lockdown" and k.active_name == "Locked and loaded" and k.passive_name == "Shoot and move",
		"kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Lockdown" and d.tier == "legendary" and d.max_hp == 1800 and d.shell_damage == 400 \
		and is_equal_approx(d.reload_time, 4.0) and d.magazine_size == 1 and roundi(d.forward_speed * 3.6) == 55,
		"data: Lockdown, legendary, 1800 HP, 400 dmg, 4 s reload, %d km/h, role %s" % [roundi(d.forward_speed * 3.6), d.role])
	_check(d.quote == "Locking down and loading up…", "quote: %s" % d.quote)
	_check(GameConfig.TANKS.has("res://data/tanks/lockdown.tres") and GameConfig.PLAYER_NUMBERS["lockdown"] == 15,
		"in the garage list; player number slot 15 (01)")
	_check(MainMenu.TANK_BLURB.has("lockdown") and ResourceLoader.exists("res://textures/loading/lockdown.jpg"), "garage blurb and loading art")
	_check(L.get_meta("lockdown_legs", []).size() == 4, "model built with 4 stabilizer legs")
	_check(L.global_position.y > -1.0 and V.global_position.y > -1.0, "tanks standing")
	_check(absf(_legs_angle() - 90.0) < 2.0, "legs folded flat (%.0f deg from straight down)" % _legs_angle())

	# ---------------------------------------------------------------- charge
	_check(k.uses_marks() and k.mark_goal() == 4 and not k.is_ready(), "marks-based, goal 4, not ready at start")
	_pen_hit(V, {"result": ArmorMath.Result.NO_PENETRATION})
	_pen_hit(V, {"source": "aps"})
	_check(k.marks == 0, "non-pens and non-gun hits don't count (%d)" % k.marks)
	for i in 3:
		_pen_hit(V)
	await get_tree().physics_frame
	_check(k.marks == 3 and not k.is_ready() and k.get_active_status() == "3/4 HITS", "3 pen hits: %s" % k.get_active_status())
	_pen_hit(V)
	await get_tree().physics_frame
	_check(k.marks == 4 and k.is_ready() and k.get_active_status() == "READY", "4 pen hits: READY")

	# ---------------------------------------------------------------- aim time, normal
	_aim(V.get_center() + Vector3(0, 0.6, 0))
	await _wait(2.5) # turret settles on V
	var t_idle: float = await _aim_close_time()

	# ---------------------------------------------------------------- deploy
	var p0 := L.global_position
	var yaw0 := L.global_basis.get_euler().y
	await _press()
	_check(k.ld_state == AbilityKit.LD_DEPLOY and k.marks == 0 and L.is_immobilized() and k.blocks_gun(), "F: deploying, marks spent, immobilized, gun blocked")
	var shots0 := shells.size()
	L.intent.fire = true
	L.intent.throttle = 1.0
	L.intent.steer = 1.0
	await _wait(0.5)
	_check(shells.size() == shots0, "no firing while the legs deploy")
	L.intent.fire = false
	await _wait(0.3)
	_check(k.ld_state == AbilityKit.LD_LOCKED and absf(_legs_angle() - rad_to_deg(LockdownModel.LEG_OUT)) < 8.0,
		"locked after 0.7 s, legs down (%.0f deg out)" % _legs_angle())
	_pen_hit(V)
	await get_tree().physics_frame
	_check(k.marks == 0, "hits while stabilized don't count")
	var tr0 := L.turret.rotation.y
	_aim(L.global_position + Vector3(10, 1, -30)) # off to the left
	await _wait(1.0)
	var moved := L.global_position.distance_to(p0)
	var turned := absf(angle_difference(L.global_basis.get_euler().y, yaw0))
	_check(moved < 0.15 and turned < 0.01, "holds position under full throttle and steer (moved %.2f m, turned %.3f rad)" % [moved, turned])
	_check(absf(angle_difference(L.turret.rotation.y, tr0)) > 0.3, "the turret still turns (%.2f rad)" % absf(angle_difference(L.turret.rotation.y, tr0)))
	L.intent.throttle = 0.0
	L.intent.steer = 0.0
	_aim(V.get_center() + Vector3(0, 0.6, 0))
	await _wait(1.6)
	var t_lock: float = await _aim_close_time()
	_check(t_lock < t_idle * 0.25 and t_lock < 0.6, "aim time drops: %.2f s normal -> %.2f s locked" % [t_idle, t_lock])
	_check(k.get_active_status().begins_with("LOCKED - FIRE!"), "HUD: %s" % k.get_active_status())

	# ---------------------------------------------------------------- the pierce shot on Vehement's turret front
	var plain := ArmorMath.evaluate(Vector3(1, 0, 0), Vector3(-1, 0, 0).rotated(Vector3.UP, deg_to_rad(30.0)), V.data.armor_turret_front, d.shell_penetration * 1.05, d.shell_caliber, false)
	_check(plain.result != ArmorMath.Result.PENETRATION, "a normal round (best roll) doesn't pen Vehement's turret front angled 30 deg (%d mm vs %d effective)" % [int(d.shell_penetration * 1.05), int(plain.effective)])
	L.reload_left = 0.0
	V.hp = V.data.max_hp
	hits.clear()
	_aim(V.turret.global_position + Vector3(0, 0.55, 0))
	await _wait(0.6)
	var hp0 := V.hp
	L.intent.fire = true
	await get_tree().physics_frame
	L.intent.fire = false
	var ps: Shell = shells[-1] if not shells.is_empty() else null
	_check(ps != null and ps.pierce and ps.damage == 1000 and ps.velocity.length() > d.shell_speed * 1.5,
		"pierce round: 1000 damage (x2.5), %.0f m/s" % (ps.velocity.length() if ps != null else 0.0))
	_check(k.ld_state == AbilityKit.LD_RETRACT and k.ld_ends.get("fired", 0) == 1, "firing starts the retract")
	await _wait(0.3)
	var vh: Dictionary = {}
	for h in hits:
		if h.target == V:
			vh = h
	_check(not vh.is_empty() and vh.result == ArmorMath.Result.PENETRATION and vh.damage == 1000 and V.hp == hp0 - 1000,
		"hits Vehement (%s): PENETRATION, 1000 damage, HP %d -> %d" % [vh.get("zone", "-"), hp0, V.hp])
	_check(not vh.is_empty() and str(vh.zone).begins_with("turret"), "on the turret (%s)" % vh.get("zone", "-"))
	_check(k.marks == 0, "the pierce round's own hit doesn't count")
	await _wait(0.3)
	_check(k.ld_state == AbilityKit.LD_IDLE and absf(_legs_angle() - 90.0) < 2.0 and not L.is_immobilized(), "legs retracted after 0.5 s")

	# ---------------------------------------------------------------- Shoot and move
	_check(k.passive_left > 4.8 and is_equal_approx(L.speed_mult, 1.3) and k.shoot_move_fires == 1, "Shoot and move: +30%% speed, %.1f s" % k.passive_left)
	L.intent.throttle = 1.0
	_aim(L.global_position + Vector3(60, 2, 0))
	await _wait(1.6)
	_check(L.current_speed > d.forward_speed * 1.2, "drives faster: %.1f km/h (top %.0f)" % [L.current_speed * 3.6, d.forward_speed * 3.6])
	L.intent.throttle = -1.0
	await _wait(3.6)
	L.intent.throttle = 0.0
	_check(k.passive_left == 0.0 and is_equal_approx(L.speed_mult, 1.0), "ends after 5 s")
	await _wait(1.5)

	# ---------------------------------------------------------------- always penetrates: a grazing hit
	for pierce in [false, true]:
		var sh := Shell.new()
		sh.setup(L, Vector3(500, 0, 0), d)
		sh.pierce = pierce
		add_child(sh)
		sh.global_position = V.get_center() - Vector3(2, 0, 0)
		var zone: ArmorZone = null
		for z in V.armor_zones:
			if z.zone_name == "hull_side":
				zone = z
		hits.clear()
		V.invulnerable = true
		sh._handle_hit({"position": V.get_center(), "normal": Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(8.0)), "collider": zone})
		V.invulnerable = false
		var res: int = hits[-1].result if not hits.is_empty() else -9
		if pierce:
			_check(res == ArmorMath.Result.PENETRATION, "pierce round at an 82 deg graze: PENETRATION (%d)" % res)
		else:
			_check(res == ArmorMath.Result.RICOCHET, "normal round at an 82 deg graze: RICOCHET (%d)" % res)
		if is_instance_valid(sh):
			sh.queue_free()

	# ---------------------------------------------------------------- through a wall
	V.process_mode = Node.PROCESS_MODE_DISABLED
	V.global_position = Vector3(-4, -60, 100)
	S.process_mode = Node.PROCESS_MODE_INHERIT
	S.visible = true
	S.global_position = Vector3(-4, 0.2, 100)
	S.hp = S.data.max_hp
	var wall := StaticBody3D.new()
	wall.collision_layer = Tank.LAYER_WORLD
	var ws := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 8.0, 12.0)
	ws.shape = bs
	wall.add_child(ws)
	var wm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	wm.mesh = bm
	wall.add_child(wm)
	add_child(wall)
	wall.global_position = Vector3(-18, 4.0, 100)
	await _wait(0.5)
	var q := PhysicsRayQueryParameters3D.create(L.get_muzzle_position(), S.get_center(), Tank.LAYER_WORLD)
	var blk := get_world_3d().direct_space_state.intersect_ray(q)
	_check(not blk.is_empty() and blk.collider == wall, "a wall stands between Lockdown and the Strongarm")
	_aim(S.get_center())
	await _wait(2.0)
	L.reload_left = 0.0
	hits.clear()
	L.intent.fire = true # a normal round first: the wall stops it
	await get_tree().physics_frame
	L.intent.fire = false
	await _wait(0.4)
	_check(hits.size() >= 1 and hits[0].target == null, "a normal round stops at the wall")
	await _fill()
	await _press()
	await _wait(1.0)
	L.reload_left = 0.0
	hits.clear()
	var shp := S.hp
	L.intent.fire = true
	await get_tree().physics_frame
	L.intent.fire = false
	await _wait(0.4)
	var sh_hit: Dictionary = {}
	for h in hits:
		if h.target == S:
			sh_hit = h
	_check(not sh_hit.is_empty() and sh_hit.result == ArmorMath.Result.PENETRATION and S.hp == shp - 1000,
		"the pierce round goes through the wall and hits the Strongarm: %d damage" % (shp - S.hp))
	if OS.get_environment("SHOT") == "wall":
		return # tests/lockdown_shot keeps the scene here
	await _wait(1.0)
	wall.queue_free()

	# ---------------------------------------------------------------- 10 s timeout
	await _wait(5.0) # Shoot and move runs out
	await _fill()
	await _press()
	await _wait(0.8)
	L.add_shock(100.0) # a shock stun doesn't cancel the lock, its time counts
	await _wait(1.0)
	_check(L.is_stunned() and k.ld_state == AbilityKit.LD_LOCKED, "shocked while locked: still locked")
	await _wait(8.6)
	_check(k.ld_state == AbilityKit.LD_LOCKED, "still locked at 9.6 s (%.1f)" % k.ld_t)
	await _wait(0.6)
	_check(k.ld_state != AbilityKit.LD_LOCKED and k.ld_ends.get("time", 0) == 1, "locked ends at 10 s (shock time counted)")
	await _wait(0.6)
	_check(k.ld_state == AbilityKit.LD_IDLE and k.passive_left > 4.0, "timeout: retracted, Shoot and move follows")
	await _wait(5.2)

	# ---------------------------------------------------------------- cancel
	var sm_before := k.shoot_move_fires
	await _fill()
	L.intent.ability = true # held from the deploying press right through into locked
	await _wait(1.2)
	_check(k.ld_state == AbilityKit.LD_LOCKED, "the deploying press (held) doesn't cancel")
	L.intent.ability = false
	await _wait(0.3)
	await _press()
	_check(k.ld_state == AbilityKit.LD_RETRACT and k.ld_ends.get("cancel", 0) == 1, "a fresh F press cancels")
	await _wait(0.6)
	_check(k.ld_state == AbilityKit.LD_IDLE and k.passive_left > 4.0 and k.shoot_move_fires == sm_before + 1, "cancel: Shoot and move follows")
	await _wait(5.2)

	# ---------------------------------------------------------------- EMP
	R.global_position = L.global_position + Vector3(0, 0, 14)
	await _fill()
	await _press()
	await _wait(1.0)
	var fires := k.shoot_move_fires
	R.kit._emp_blast()
	_check(k.ld_state == AbilityKit.LD_RETRACT and k.ld_ends.get("emp", 0) == 1 and R.kit.emp_stopped.has("lockdown:stabilizers"),
		"EMP: the legs retract (%s)" % [R.kit.emp_stopped])
	await _wait(0.7)
	_check(k.ld_state == AbilityKit.LD_IDLE and k.passive_left == 0.0 and k.shoot_move_fires == fires, "EMP: no Shoot and move")
	R.global_position = Vector3(-31, 0.2, 45)
	await _wait(2.2) # EMP'D wears off

	# ---------------------------------------------------------------- death, MatchReset
	await _fill()
	await _press()
	await _wait(1.0)
	L.apply_hit(99999, S)
	await get_tree().physics_frame
	_check(not L.alive and k.ld_state == AbilityKit.LD_IDLE and k.ld_leg == 0.0 and absf(_legs_angle() - 90.0) < 2.0 \
		and not L.is_immobilized(), "death: legs folded at once, state cleared")
	L._respawn()
	await _wait(0.3)
	await _fill()
	await _press()
	await _wait(1.2)
	k.passive_left = 2.0
	L.reset_for_match()
	k.reset_all()
	await get_tree().physics_frame
	_check(k.is_fresh() and k.ld_leg == 0.0 and absf(_legs_angle() - 90.0) < 2.0 and not L.is_immobilized() and is_equal_approx(L.speed_mult, 1.0),
		"MatchReset: legs folded, nothing carried")

	print("LOCKDOWN TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)
