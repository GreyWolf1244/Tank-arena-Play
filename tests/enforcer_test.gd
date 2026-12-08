extends Node3D
## Dev: Enforcer. Headless (60 physics fps), prints PASS/FAIL lines:
##   - Going somewhere?: F shoots the tread clamp down the gun line; it latches on the enemy
##     (Clamp node on it, clamped ~5 s). While clamped the tank can't drive or turn its hull,
##     but its turret turns, its gun fires and its Power Play goes off; when the 5 s are up it
##     drives again and the clamp is gone. A miss refunds 30% of the charge.
##   - Oh. You thought.: an enemy hit on Enforcer = charged rounds for 4 s; a second hit puts it
##     back to 4 s; shots fired meanwhile are electric, after it runs out they aren't.
##   - Electric Charge: each damaging charged round adds 40 (real shells); the third sets off the
##     shock: Power Play charge -30%, 3 s with no driving, no turret, no firing, no Power Play,
##     no new charge; then the buildup is 0 and the tank works again. A charged round that
##     doesn't penetrate adds nothing.
##   - decay: nothing for 3 s, then 5/s; new charge stops it and restarts the 3 s wait
##   - MatchReset clears clamps (flying and latched), buildup, shocks, charged rounds and arcs.

var frame := 0
var fails := 0
var enf: Tank
var a: Tank ## clamp target (red Strongarm)
var b: Tank ## shock target (red Commander: time-charged Power Play, for the exact 30%)
var c: Tank ## decay target (red Wasp)
var e: Tank ## red Vehement: a charged round on its turret front doesn't penetrate
var a_shots := 0
var b_shots := 0
var a_pos := Vector3.ZERO
var a_yaw := 0.0
var a_turret := 0.0
var b_pos := Vector3.ZERO
var b_turret := 0.0
var b_charge_before := 0.0
var shells_seen: Array = [] ## [frame, electric] for Enforcer's gun shells
var shock_events := 0


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var east := -PI * 0.5
	# The open strip along z = 100 (clear of the oak planter at x -40) for the clamp.
	enf = _tank("enforcer", 0, Vector3(-30, 0.2, 100), east, GameConfig.PLAYER_NUMBERS["enforcer"])
	enf.is_player = true # the clamp flies down the gun line
	a = _tank("strongarm", 1, Vector3(-10, 0.2, 100), east)
	b = _tank("commander", 1, Vector3(0, 0.2, 68), 0.0)
	c = _tank("wasp", 1, Vector3(10, 0.2, 62), 0.0)
	e = _tank("vehement", 1, Vector3(-20, 0.2, 80), 0.0)
	a.fired.connect(func() -> void: a_shots += 1)
	b.fired.connect(func() -> void: b_shots += 1)
	Events.tank_shocked.connect(func(_t, _by) -> void: shock_events += 1)
	Events.ability_used.connect(func(t, n) -> void: if t == enf or t == a or t == b: print("frame %d: %s used %s" % [frame, t.name, n]))
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Shell and (n as Shell).shooter == enf and (n as Shell).source == "":
			shells_seen.append([frame, (n as Shell).electric]))


func _tank(id: String, team: int, pos: Vector3, yaw: float, number := 5) -> Tank:
	var t := Tank.new()
	t.number_index = number
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	t.name = id.capitalize().replace(" ", "") + ("Blue" if team == 0 else "Red")
	add_child(t)
	return t


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _hit_enforcer(result: int) -> void:
	Events.shell_hit.emit({"shooter": a, "target": enf, "zone": "fake", "position": enf.get_center(),
		"result": result, "damage": 0, "effective": 0.0, "angle": 0.0,
		"overmatch": false, "source": "", "overcharged": false})


## A charged round from Enforcer's gun data, from `from` at `to`.
func _electric_shell(from: Vector3, to: Vector3) -> void:
	var s := Shell.new()
	s.setup(enf, (to - from).normalized() * enf.data.shell_speed, enf.data)
	s.electric = true
	add_child(s)
	s.global_position = from


func _side_shot(t: Tank) -> void:
	var p := t.get_center() + Vector3(0, 0.1, 0)
	_electric_shell(p + t.global_basis.x * 7.0, p)


func _physics_process(_d: float) -> void:
	frame += 1
	# ---------------------------------------------------------------- clamp
	if frame < 12:
		enf.intent.aim_point = a.get_center()
		enf.intent.has_aim = true
	if frame == 12:
		enf.kit.charge = 1.0
		enf.intent.ability = true
	if frame == 13:
		enf.intent.ability = false
		_check(enf.kit.clamp_flying(), "clamp in flight after F (charge %.2f)" % enf.kit.charge)
	if frame == 40:
		_check(a.clamped_left > 4.0 and a.clamped_left <= TreadClamp.DURATION, "target clamped (%.2f s left)" % a.clamped_left)
		_check(a.get_node_or_null(TreadClamp.NODE_NAME) != null, "clamp latched on the target's tracks")
		_check(enf.kit.charge < 0.05, "a hit spends the charge (%.2f)" % enf.kit.charge)
		a_pos = a.global_position
		a_yaw = a.global_basis.get_euler().y
		a_turret = a.turret.rotation.y
		a.intent.throttle = 1.0
		a.intent.steer = 1.0
		a.intent.aim_point = a.global_position + Vector3(0, 1.5, -40) # turn the turret north
		a.intent.has_aim = true
		a.intent.fire = true
		a.kit.marks = AbilityKit.RELENTLESS_MARKS
		a.intent.ability = true
	if frame == 120:
		var moved := Vector2(a.global_position.x - a_pos.x, a.global_position.z - a_pos.z).length()
		_check(moved < 0.3, "clamped tank doesn't drive (%.2f m)" % moved)
		_check(absf(angle_difference(a.global_basis.get_euler().y, a_yaw)) < 0.02, "clamped tank's hull doesn't turn")
		_check(absf(angle_difference(a.turret.rotation.y, a_turret)) > deg_to_rad(20.0), "clamped tank's turret turns (%.0f deg)" % rad_to_deg(angle_difference(a_turret, a.turret.rotation.y)))
		_check(a_shots >= 1, "clamped tank fires (%d shots)" % a_shots)
		_check(a.kit.active_left > 0.0, "clamped tank uses its Power Play (Relentless %.1f s)" % a.kit.active_left)
		a.intent.ability = false
		a.intent.fire = false
		# Miss: clamp straight up over everything.
		enf.intent.aim_point = enf.global_position + Vector3(0, 60, -5)
		enf.kit.charge = 1.0
	if frame == 150:
		enf.intent.ability = true
	if frame == 151:
		enf.intent.ability = false
	if frame == 260:
		_check(not enf.kit.clamp_flying(), "missed clamp is gone")
		_check(absf(enf.kit.charge - TreadClamp.MISS_REFUND) < 0.08, "a miss refunds 30%% of the charge (%.2f)" % enf.kit.charge)
	if frame == 40 + int(TreadClamp.DURATION * 60.0) + 15:
		_check(a.clamped_left <= 0.0, "clamp runs out after 5 s")
		_check(a.get_node_or_null(TreadClamp.NODE_NAME) == null, "clamp node removed")
		a_pos = a.global_position
	if frame == 40 + int(TreadClamp.DURATION * 60.0) + 75:
		var moved := Vector2(a.global_position.x - a_pos.x, a.global_position.z - a_pos.z).length()
		_check(moved > 1.0, "drives again after the clamp (%.1f m in 1 s)" % moved)
		a.intent.throttle = 0.0
		a.intent.steer = 0.0

	# ---------------------------------------------------------------- perk
	if frame == 450:
		_check(enf.kit.passive_left <= 0.0 and not enf.kit.charged_rounds(), "no charged rounds before being hit")
		_hit_enforcer(ArmorMath.Result.NO_PENETRATION) # a bounce counts as a hit too
		_check(is_equal_approx(enf.kit.passive_left, AbilityKit.CHARGED_TIME), "hit -> charged rounds 4.0 s (%.2f)" % enf.kit.passive_left)
	if frame == 450 + 120:
		_check(absf(enf.kit.passive_left - 2.0) < 0.05, "perk timer runs down (%.2f after 2 s)" % enf.kit.passive_left)
		_hit_enforcer(ArmorMath.Result.PENETRATION)
		_check(is_equal_approx(enf.kit.passive_left, AbilityKit.CHARGED_TIME), "second hit resets it to 4.0 s (%.2f)" % enf.kit.passive_left)
		_check(enf.kit.get_passive_status().begins_with("CHARGED ROUNDS"), "HUD status '%s'" % enf.kit.get_passive_status())
		enf.reload_left = 0.0
		enf.intent.fire = true
	if frame == 450 + 122:
		enf.intent.fire = false
	if frame == 450 + 125:
		_check(shells_seen.size() == 1 and shells_seen[0][1], "shot fired during the perk is a charged round %s" % [shells_seen])
	if frame == 450 + 120 + 250:
		_check(enf.kit.passive_left <= 0.0, "perk ends 4 s after the last hit")
		enf.reload_left = 0.0
		enf.intent.fire = true
	if frame == 450 + 120 + 252:
		enf.intent.fire = false
	if frame == 450 + 120 + 255:
		_check(shells_seen.size() == 2 and not shells_seen[1][1], "shot after the perk is a normal round %s" % [shells_seen])

	# ---------------------------------------------------------------- Electric Charge + shock
	var s0 := 900
	if frame == s0:
		b.kit.charge = 0.8
		_side_shot(b)
	if frame == s0 + 20:
		_check(is_equal_approx(b.shock, Tank.SHOCK_PER_HIT), "1st charged pen: buildup 40 (%.0f)" % b.shock)
		_side_shot(b)
	if frame == s0 + 40:
		_check(is_equal_approx(b.shock, Tank.SHOCK_PER_HIT * 2.0), "2nd charged pen: buildup 80 (%.0f)" % b.shock)
		_check(not b.is_stunned(), "not shocked below 100")
		b_charge_before = b.kit.charge
		_side_shot(b)
	if frame == s0 + 50:
		_check(b.is_stunned() and shock_events == 1, "3rd hit reaches 100: SHOCKED (%.2f s)" % b.stunned_left)
		var want := b_charge_before * (1.0 - Tank.SHOCK_PP_LOSS)
		_check(absf(b.kit.charge - want) < 0.02, "Power Play charge -30%%: %.3f -> %.3f (want %.3f)" % [b_charge_before, b.kit.charge, want])
		_check(b.get_node_or_null("Shock") != null, "sparks/arcs on the shocked tank")
		b_pos = b.global_position
		b_turret = b.turret.rotation.y
		b_shots = 0
		b.intent.throttle = 1.0
		b.intent.steer = 1.0
		b.intent.aim_point = b.global_position + Vector3(40, 1.5, 0)
		b.intent.has_aim = true
		b.intent.fire = true
		b.reload_left = 0.0
		_check(not b.add_shock(40.0, enf) and is_equal_approx(b.shock, Tank.SHOCK_MAX), "no new charge while shocked")
	if frame == s0 + 60:
		b.kit.charge = 1.0
		b.intent.ability = true
	if frame == s0 + 50 + 170:
		var moved := Vector2(b.global_position.x - b_pos.x, b.global_position.z - b_pos.z).length()
		_check(moved < 0.3, "shocked tank doesn't drive (%.2f m)" % moved)
		_check(absf(angle_difference(b.turret.rotation.y, b_turret)) < 0.001, "shocked tank's turret doesn't turn")
		_check(b_shots == 0, "shocked tank doesn't fire (%d shots)" % b_shots)
		_check(not b.kit.volley_loaded and b.kit.charge > 0.99, "shocked tank can't use its Power Play")
		b.intent.ability = false
	if frame == s0 + 50 + 190:
		_check(not b.is_stunned(), "shock over after 3 s")
		_check(b.shock == 0.0, "buildup back to 0 after the shock (%.1f)" % b.shock)
	if frame == s0 + 50 + 250:
		var moved := Vector2(b.global_position.x - b_pos.x, b.global_position.z - b_pos.z).length()
		_check(moved > 1.0, "drives again after the shock (%.1f m)" % moved)
		_check(absf(angle_difference(b.turret.rotation.y, b_turret)) > deg_to_rad(10.0), "turret turns again")
		_check(b_shots >= 1, "fires again (%d)" % b_shots)
		b.intent.throttle = 0.0
		b.intent.steer = 0.0
		b.intent.fire = false
		# A charged round that can't get through Vehement's turret front: no charge.
		var y := 0.55
		var tf := e.turret.to_global(Vector3(0.0, y, -e.data.turret_size.z * 0.5 + 0.45 * y))
		_electric_shell(tf + Vector3(0, 0.05, -8.0), tf)
	if frame == s0 + 50 + 270:
		_check(e.shock == 0.0 and e.hp == e.data.max_hp, "charged round that doesn't penetrate adds no charge (shock %.0f hp %d)" % [e.shock, e.hp])

	# ---------------------------------------------------------------- decay
	var d0 := 1300
	if frame == d0:
		c.add_shock(40.0, enf)
	if frame == d0 + 170: # 2.83 s
		_check(is_equal_approx(c.shock, 40.0), "no decay for 3 s (%.2f at 2.8 s)" % c.shock)
	if frame == d0 + 300: # 5 s: decayed for 2 s
		_check(absf(c.shock - 30.0) < 0.6, "decays 5/s after 3 s (%.2f at 5 s, want 30)" % c.shock)
		c.add_shock(40.0, enf)
	if frame == d0 + 300 + 150:
		_check(absf(c.shock - 70.0) < 0.01, "new charge stops the decay (%.2f 2.5 s later, want 70)" % c.shock)
	if frame == d0 + 300 + 300:
		_check(absf(c.shock - 60.0) < 0.6, "decay restarts 3 s after the new charge (%.2f 5 s later, want 60)" % c.shock)

	# ---------------------------------------------------------------- MatchReset
	var r0 := 1950
	if frame == r0:
		a.clamp_tracks(TreadClamp.DURATION, enf)
		var cl := TreadClamp.new()
		add_child(cl)
		cl._latch(a, a.get_center())
		c.add_shock(60.0, enf)
		b.add_shock(100.0, enf)
		_hit_enforcer(ArmorMath.Result.PENETRATION)
		enf.kit.charge = 1.0
		enf.intent.aim_point = enf.global_position + Vector3(0, 40, -5)
		enf.intent.ability = true
	if frame == r0 + 3:
		enf.intent.ability = false
		var before := "clamped %.1f latched %s shock %.0f stunned %.1f perk %.1f flying %s arcs %s" % [
			a.clamped_left, a.get_node_or_null(TreadClamp.NODE_NAME) != null, c.shock, b.stunned_left,
			enf.kit.passive_left, enf.kit.clamp_flying(), enf.gun.get_node_or_null("ChargeArcs") != null]
		print("before reset: ", before)
		MatchReset.reset(self)
		var bad := MatchReset.audit(self)
		_check(bad.is_empty(), "MatchReset clears clamp, charge, shock, perk, arcs: %s" % [bad])
		_check(enf.kit.is_fresh(), "Enforcer kit fresh right after reset")
	if frame == r0 + 6:
		_check(a.clamped_left == 0.0 and a.get_node_or_null(TreadClamp.NODE_NAME) == null, "no clamp after reset")
		_check(c.shock == 0.0 and not b.is_stunned() and b.get_node_or_null("Shock") == null, "no charge or shock after reset")
		_check(not enf.kit.charged_rounds() and enf.gun.get_node_or_null("ChargeArcs") == null, "Enforcer: no charged rounds or barrel arcs after reset")
		var flying := 0
		for n in get_children():
			if n is TreadClamp and not n.is_queued_for_deletion():
				flying += 1
		_check(flying == 0, "no clamp in the air after reset")
		print("ENFORCER TEST DONE fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
