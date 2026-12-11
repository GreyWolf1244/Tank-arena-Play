extends Node3D
## Dev: Scatter (suppressor). Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - data from Daniel's units doc (1800 HP, 150 x 5, 3 s reload, 60 km/h), Legendary, kit names,
##     07 for the player, garage list / blurb / loading art / collection art / card art, model door
##   - the shotgun: one shot = five pellets of 150, grouped round the aim line; up close they all
##     land; damage falls off with range; 3 s between shots
##   - Hit the nail on the head charges over time (30 s) and with pen hits (1/2500 per point)
##   - F: the turret door opens and the pod slides out, four rockets of 500 launch 0.45 s apart
##     straight up, dive on the enemy and hit for 500 each; the door shuts after; no charge while
##     it runs; the gun still fires meanwhile
##   - Explosive ammo: a pellet that would ricochet explodes (no bounce): 60 to the tank it hit,
##     less to an enemy close by, nothing to a teammate; blast hits charge nothing
##   - EMP stops the rest of the salvo; death and MatchReset shut the door and clear it
##   - bots: want the Power Play with an enemy in rocket range, not with nobody about

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var Sc: Tank ## blue Scatter (player)
var V: Tank ## red Vehement 20 m ahead, side on
var E: Tank ## red Enforcer, parked away until the blast part
var F: Tank ## blue Strongarm teammate, parked away until the blast part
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
	Sc = _tank("scatter", 0, start, -PI * 0.5, GameConfig.PLAYER_NUMBERS["scatter"])
	Sc.is_player = true
	Sc.username = "TESTER"
	V = _tank("vehement", 1, Vector3(-16, 0.2, 100), 0.0)
	E = _tank("enforcer", 1, Vector3(-31, 0.2, 60), 0.0)
	F = _tank("strongarm", 0, Vector3(-40, 0.2, 60), 0.0)
	R = _tank("relentless_tank", 1, Vector3(-31, 0.2, 45), 0.0)
	hud = Hud.new()
	hud.setup(Sc, null)
	add_child(hud)
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		if info.shooter == Sc:
			hits.append(info))
	child_entered_tree.connect(func(n: Node) -> void:
		if n is Shell and (n as Shell).shooter == Sc:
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
	Sc.intent.has_aim = true
	Sc.intent.aim_point = p


func _press() -> void:
	Sc.intent.ability = true
	await get_tree().physics_frame
	Sc.intent.ability = false


func _pen_hit(target: Tank, extra := {}) -> void:
	var info := {"shooter": Sc, "target": target, "zone": "hull_side", "position": target.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": 150, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false}
	info.merge(extra, true)
	Events.shell_hit.emit(info)


func _door_angle() -> float:
	var n: Array = Sc.get_meta("scatter_door", [])
	return absf((n[0] as Node3D).rotation.z) if n.size() >= 3 else -1.0


func _pod_out() -> float:
	var n: Array = Sc.get_meta("scatter_door", [])
	return (n[1] as Node3D).position.x if n.size() >= 3 else -99.0


func _rockets_shown() -> int:
	var n: Array = Sc.get_meta("scatter_door", [])
	var c := 0
	if n.size() >= 3:
		for r in n[2]:
			c += int((r as Node3D).visible)
	return c


func _run() -> void:
	await _wait(0.5)
	var d := Sc.data
	var k := Sc.kit
	_check(k.id == "scatter" and k.active_name == "Hit the nail on the head" and k.passive_name == "Explosive ammo",
		"kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Scatter" and d.role == "Suppressor" and d.tier == "legendary" and d.max_hp == 1800 and d.shell_damage == 150 \
		and d.pellets == 5 and is_equal_approx(d.reload_time, 3.0) and d.magazine_size == 1 and roundi(d.forward_speed * 3.6) == 60,
		"data: Scatter, Suppressor, legendary, 1800 HP, 150 x %d, 3 s reload, %d km/h" % [d.pellets, roundi(d.forward_speed * 3.6)])
	_check(d.quote == "Need that? Sorry, pal. New sheriff in town.", "quote: %s" % d.quote)
	_check(GameConfig.TANKS.has("res://data/tanks/scatter.tres") and GameConfig.PLAYER_NUMBERS["scatter"] == 0,
		"in the garage list; player number slot 0 (07)")
	_check(MainMenu.TANK_BLURB.has("scatter") and AbilityKit.SHORT.has("scatter") and Progression.BLURB.has("scatter"), "garage blurb, collection lines, offer blurb")
	_check(ResourceLoader.exists("res://textures/loading/scatter.jpg"), "loading art")
	_check(ResourceLoader.exists("res://textures/ui/collection/scatter.webp") and ResourceLoader.exists("res://textures/ui/collection/icon_scatter.webp"), "collection art + icon")
	_check(ResourceLoader.exists("res://textures/cards/scatter.png"), "progression card cut-out")
	_check(Sc.get_meta("scatter_door", []).size() == 3 and _rockets_shown() == 4 and _door_angle() < 0.01, "model: door shut, pod with 4 rockets")
	_check(Sc.global_position.y > -1.0 and V.global_position.y > -1.0, "tanks standing")

	# ---------------------------------------------------------------- the shotgun
	_aim(V.get_center())
	await _wait(2.5) # turret settles, reticle closes
	shells.clear()
	hits.clear()
	V.hp = V.data.max_hp
	var hp0 := V.hp
	Sc.reload_left = 0.0
	Sc.intent.fire = true
	await get_tree().physics_frame
	Sc.intent.fire = false
	var fresh: Array = shells.duplicate()
	var ok5 := fresh.size() == 5
	var max_ang := 0.0
	for s in fresh:
		var sh := s as Shell
		ok5 = ok5 and sh.damage == 150 and sh.explosive
		max_ang = maxf(max_ang, rad_to_deg(sh.velocity.angle_to(-Sc.gun.global_basis.z)))
	_check(ok5, "one shot = %d pellets of 150, explosive" % fresh.size())
	_check(max_ang < d.pellet_spread + 1.0 and max_ang > d.pellet_spread * 0.4, "grouped: widest pellet %.2f deg off the aim line" % max_ang)
	_check(is_equal_approx(Sc.reload_left, 3.0), "3 s reload (%.2f)" % Sc.reload_left)
	await _wait(0.4)
	var on_v := 0
	var dmg_v := 0
	for h in hits:
		if h.target == V and h.get("source", "") == "":
			on_v += 1
	for h in hits:
		if h.target == V and int(h.result) == ArmorMath.Result.PENETRATION:
			dmg_v += int(h.damage)
	_check(on_v == 5, "20 m, side on: all five pellets land (%d)" % on_v)
	_check(hp0 - V.hp == dmg_v and dmg_v >= 4 * 112, "pellet damage adds up: %d (HP %d -> %d)" % [dmg_v, hp0, V.hp])
	var probe := Shell.new()
	probe.setup(Sc, Vector3.ZERO, d)
	_check(probe.falloff_at(20.0) == 1.0 and is_equal_approx(probe.falloff_at(72.5), 0.75) and is_equal_approx(probe.falloff_at(110.0), 0.5) and is_equal_approx(probe.falloff_at(300.0), 0.5),
		"falloff: full to 35 m, 75%% at 72 m, 50%% from 110 m")
	probe.free()
	# Rate of fire: hold the trigger 3.5 s from a fresh reload = 2 shots.
	Sc.reload_left = 0.0
	shells.clear()
	Sc.intent.fire = true
	await _wait(3.5)
	Sc.intent.fire = false
	_check(shells.size() == 10, "trigger held 3.5 s: 2 shots (%d pellets)" % shells.size())

	# ---------------------------------------------------------------- charge
	k.charge = 0.0
	await _wait(1.0)
	_check(absf(k.charge - 1.0 / 30.0) < 0.004, "charges over time: %.4f after 1 s (30 s to fill)" % k.charge)
	var c0 := k.charge
	_pen_hit(V)
	_pen_hit(V, {"result": ArmorMath.Result.NO_PENETRATION})
	_pen_hit(V, {"source": "explosive", "damage": 60})
	_pen_hit(V, {"source": "nail", "damage": 500})
	await get_tree().physics_frame
	_check(absf(k.charge - c0 - 150.0 / 2500.0) < 0.004, "a 150 pen pellet adds 6%%; non-pens, blasts and rockets add nothing (+%.3f)" % (k.charge - c0))
	_check(not k.is_ready() and k.get_active_status().ends_with("%"), "HUD: %s" % k.get_active_status())

	# ---------------------------------------------------------------- Hit the nail on the head
	if not V.alive:
		V._respawn()
		await _wait(0.2)
	V.hp = V.data.max_hp
	V.global_position = Vector3(-16, 0.2, 100)
	_aim(V.get_center())
	k.charge = 1.0
	V.invulnerable = true # hits land and report, no HP lost: all four rockets have a live target
	await get_tree().physics_frame
	_check(k.is_ready() and k.get_active_status() == "READY", "full: READY")
	hits.clear()
	var missiles: Array = []
	var grab := func(n: Node) -> void:
		if n is Missile and (n as Missile).owner_tank == Sc:
			missiles.append(n)
	child_entered_tree.connect(grab)
	await _press()
	_check(k.sc_t >= 0.0 and k.charge == 0.0 and not k.is_ready(), "F: salvo started, charge spent")
	await _wait(0.5)
	_check(_door_angle() > 2.0 and _pod_out() > 1.8 and _rockets_shown() == 4, "door swung up (%.2f rad), pod out (x %.2f), 4 rockets" % [_door_angle(), _pod_out()])
	await _wait(0.25)
	_check(missiles.size() == 1 and _rockets_shown() == 3, "first rocket away at 0.65 s (%d out, %d left)" % [missiles.size(), _rockets_shown()])
	var m0: Missile = missiles[0] if not missiles.is_empty() else null
	_check(m0 != null and m0.damage == 500 and m0.target == V and m0.pop_up and m0.source == "nail", "rocket: 500, aimed at the Vehement, launched straight up (%s, %s)" % [m0.damage if m0 != null else -1, m0.target.name if m0 != null and m0.target != null else "none"])
	await _wait(0.1)
	_check(m0 != null and is_instance_valid(m0) and m0._vel.normalized().y > 0.6, "it climbs out of the tube (dir y %.2f)" % (m0._vel.normalized().y if m0 != null and is_instance_valid(m0) else -1.0))
	# The gun still fires during the salvo.
	Sc.reload_left = 0.0
	shells.clear()
	Sc.intent.fire = true
	await get_tree().physics_frame
	Sc.intent.fire = false
	_check(shells.size() == 5, "the gun still fires during the salvo")
	var ch_mid := k.charge
	await _wait(1.4)
	_check(missiles.size() == 4 and _rockets_shown() == 0 and k.sc_fired == 4, "4 rockets, 0.45 s apart (%d)" % missiles.size())
	_check(k.charge <= ch_mid + 0.0001, "no charge while the salvo runs")
	await _wait(0.8)
	_check(k.sc_t < 0.0 and _door_angle() < 0.01 and _pod_out() < 1.0 and _rockets_shown() == 4, "door shut after 2.75 s, pod back in, rack reloaded")
	await _wait(4.0)
	var nail := 0
	var nail_ok := true
	for h in hits:
		if h.get("source", "") == "nail":
			nail += 1
			nail_ok = nail_ok and h.target == V and int(h.damage) == 500
	var nd := []
	for h in hits:
		if h.get("source", "") == "nail":
			nd.append([h.target.name, h.damage])
	_check(nail == 4 and nail_ok, "4 rockets dive onto the Vehement for 500 each (%s)" % [nd])
	child_entered_tree.disconnect(grab)
	V.invulnerable = false

	# ---------------------------------------------------------------- Explosive ammo
	if not V.alive:
		V._respawn()
		await _wait(0.2)
	V.global_position = Vector3(-16, 0.2, 100)
	V.hp = V.data.max_hp
	for t in [E, F]:
		if not t.alive:
			t._respawn()
	await _wait(0.2)
	E.global_position = V.global_position + Vector3(0, 0, 5.6) # beside the Vehement
	F.global_position = V.global_position + Vector3(0, 0, -5.8) # a teammate on the other side
	E.hp = E.data.max_hp
	F.hp = F.data.max_hp
	await _wait(0.3)
	var zone: ArmorZone = null
	for z in V.armor_zones:
		if z.zone_name == "hull_side":
			zone = z
	for explosive in [false, true]:
		var sh := Shell.new()
		sh.setup(Sc, Vector3(340, 0, 0), d)
		sh.explosive = explosive
		add_child(sh)
		sh.global_position = V.get_center() - Vector3(2, 0, 0)
		hits.clear()
		var vh := V.hp
		var eh := E.hp
		var fh := F.hp
		var c1 := k.charge
		var at := V.get_center() + Vector3(0, 0, 2.4)
		sh._handle_hit({"position": at, "normal": Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(8.0)), "collider": zone})
		var first: Dictionary = hits[0] if not hits.is_empty() else {}
		if not explosive:
			_check(not first.is_empty() and int(first.result) == ArmorMath.Result.RICOCHET and not first.get("exploded", false) and V.hp == vh and is_instance_valid(sh) and not sh.is_queued_for_deletion(),
				"a plain round at an 82 deg graze ricochets and flies on")
			if is_instance_valid(sh):
				sh.queue_free()
			continue
		var blasts := {}
		for h in hits:
			if h.get("source", "") == "explosive":
				blasts[h.target] = int(h.damage)
		_check(not first.is_empty() and int(first.result) == ArmorMath.Result.RICOCHET and first.get("exploded", false) and sh.is_queued_for_deletion(),
			"Explosive ammo: the would-be ricochet explodes instead (no bounce)")
		_check(blasts.get(V, 0) == Shell.EXPLO_DAMAGE and vh - V.hp == Shell.EXPLO_DAMAGE, "blast: %d to the tank it hit" % (vh - V.hp))
		var de := StickyMine.distance_to_tank(E, at)
		print("  E alive=%s hp %d -> %d, blasts %s" % [E.alive, eh, E.hp, blasts])
		_check(blasts.has(E) and eh - E.hp == Shell.explo_damage_at(de) and eh - E.hp < Shell.EXPLO_DAMAGE and eh - E.hp > 0,
			"blast: %d to the enemy %.1f m away" % [eh - E.hp, de])
		_check(F.hp == fh and not blasts.has(F), "blast: nothing to a teammate")
		_check(absf(k.charge - c1) < 0.0001, "blast hits charge nothing")
	E.global_position = Vector3(-31, 0.2, 60)
	F.global_position = Vector3(-40, 0.2, 60)
	await _wait(0.3)

	# ---------------------------------------------------------------- EMP
	R.global_position = Sc.global_position + Vector3(0, 0, 14)
	k.charge = 1.0
	await get_tree().physics_frame
	var before := k.sc_rockets_total
	await _press()
	await _wait(1.0) # two rockets away (0.65, 1.1 s ... the second at 1.1 > 1.0: one)
	var launched := k.sc_rockets_total - before
	R.kit._emp_blast()
	_check(R.kit.emp_stopped.has("scatter:rocket salvo"), "EMP: stops the salvo (%s)" % [R.kit.emp_stopped])
	await _wait(1.8)
	_check(k.sc_rockets_total - before == launched and launched >= 1 and k.sc_t < 0.0 and _door_angle() < 0.01,
		"EMP: no more rockets after it (%d launched), door shut" % launched)
	R.global_position = Vector3(-31, 0.2, 45)
	await _wait(2.2)

	# ---------------------------------------------------------------- death, MatchReset
	k.emp_left = 0.0
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	await _wait(0.4)
	Sc.apply_hit(99999, V)
	await get_tree().physics_frame
	_check(not Sc.alive and k.sc_t < 0.0 and _door_angle() < 0.01 and _rockets_shown() == 4, "death: door shut, salvo cleared")
	Sc._respawn()
	await _wait(0.3)
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	await _wait(0.9)
	Sc.reset_for_match()
	k.reset_all()
	print("  fresh parts: ", [k.is_fresh(), _door_angle(), _pod_out(), k._fast_hits, k._hit_times.size(), k.overcharged, k.volley_loaded, k.speed_marks.size(), k.targeting, k.pulse_t, k.is_guiding(), k.skyguard_up(), k.repair_drone_up(), k.clamp_flying(), k.cloak_left, Sc.is_cloaked(), k.aps_left, k.holos.size(), k.holo_live, k.ld_state, k.ld_leg])
	_check(k.is_fresh() and _door_angle() < 0.01 and _pod_out() < 1.0, "MatchReset: door shut, nothing carried (charge %.2f marks %d act %.1f pas %.1f emp %.1f sc %.1f)" % [k.charge, k.marks, k.active_left, k.passive_left, k.emp_left, k.sc_t])

	# ---------------------------------------------------------------- bots
	var bot := BotController.new()
	bot.tank = Sc
	bot.arena = arena
	bot.process_mode = Node.PROCESS_MODE_DISABLED # we ask it by hand
	Sc.add_child(bot)
	await get_tree().physics_frame
	_check(is_equal_approx(bot._preferred_range, 26.0), "bot keeps shotgun range (%.0f m)" % bot._preferred_range)
	bot.target = V
	bot.foe = V
	V.global_position = Sc.global_position + Vector3(60, 0, 0)
	_check(bot._want_ability(), "bot: enemy 60 m away -> Power Play")
	bot.target = null
	bot.foe = null
	E.global_position = Vector3(-31, 0.2, -60)
	V.global_position = Vector3(-16, 0.2, -60)
	R.global_position = Vector3(20, 0.2, -60)
	await get_tree().physics_frame
	_check(not bot._want_ability(), "bot: nobody about -> holds it")

	print("SCATTER TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)
