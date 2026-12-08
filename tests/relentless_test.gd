extends Node3D
## Dev: Relentless (id "relentless_tank"). Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - magazine: 3 rounds 1.5 s apart, then a 7 s magazine reload (HUD "AMMO n / 3", "CLIP RELOAD")
##   - EMP Heaven: every enemy within 30 m has its running Power Play stopped (Ghost cloak, Wasp
##     drone, Enforcer charged rounds, Vehement Overcharge, Commander volley, HAMR-9 lock-on),
##     loses 15% of its MAX charge (hit kits: 15% of the goal in hits, at least one), is EMP'D for
##     2 s (no Power Play, no charge gained), then charges again; an enemy 50+ m away and an ally
##     next to it are untouched; Relentless's own charge is spent
##   - charge: +10% per penetrating main-gun hit
##   - Armor-piercing solutions: 3 pen hits within 6 s -> 6 chain-gun rounds (100 dmg, 250 pen,
##     source "aps") from the RWS at the tank hit, most of them landing; then it rearms (hits
##     don't count); 3 hits spread over 7 s don't trigger it; a 4th hit that makes 3 in 4.5 s does
##   - MatchReset clears EMP'D, a burst in progress and the RWS pose

var frame := 0
var fails := 0
var arena: Arena
var r: Tank ## blue Relentless
var e: Tank ## red Strongarm 25 m east: the chain gun's target
var far: Tank ## red Strongarm way out of range
var ally: Tank ## blue Pulse right next to Relentless
var v := {} ## id -> red tank inside the EMP radius
var start := Vector3(-31, 0.2, 100)
var shots: Array[float] = []
var aps_shells: Array = [] ## [damage, penetration, source] of every chain-gun round launched
var aps_hits := 0
var aps_pens := 0
var hold := {}


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	r = _tank("relentless_tank", 0, start, -PI * 0.5, GameConfig.PLAYER_NUMBERS["relentless_tank"])
	r.is_player = true
	e = _tank("strongarm", 1, Vector3(-6, 0.2, 100), PI * 0.5)
	far = _tank("strongarm", 1, Vector3(-31, 0.2, 45), 0.0)
	ally = _tank("pulse", 0, Vector3(-24, 0.2, 100), -PI * 0.5)
	var spots := {"ghost": Vector3(-31, 0.2, 86), "wasp": Vector3(-31, 0.2, 114), "enforcer": Vector3(-20, 0.2, 90),
		"vehement": Vector3(-20, 0.2, 111), "commander": Vector3(-43, 0.2, 89), "hamr-9": Vector3(-43, 0.2, 111),
		"duo": Vector3(-12, 0.2, 91), "ripoff": Vector3(-12, 0.2, 109), "pulse": Vector3(-38, 0.2, 95)}
	for id in spots:
		v[id] = _tank(id, 1, spots[id], 0.0)
	Events.shot_fired.connect(func(t) -> void:
		if t == r:
			shots.append(frame / 60.0))
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		if info.shooter == r and info.get("source", "") == "aps" and info.target == e:
			aps_hits += 1
			if info.result == ArmorMath.Result.PENETRATION:
				aps_pens += 1)
	child_entered_tree.connect(func(n: Node) -> void:
		if n is Shell and (n as Shell).shooter == r and (n as Shell).source == "aps":
			aps_shells.append([(n as Shell).damage, (n as Shell).penetration, (n as Shell).source]))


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


func _pen_hit(on: Tank) -> void:
	Events.shell_hit.emit({"shooter": r, "target": on, "zone": "hull_side", "position": on.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": 200, "effective": 150.0, "angle": 10.0,
		"overmatch": false, "source": "", "overcharged": false, "electric": false})


func _physics_process(_d: float) -> void:
	frame += 1
	r.intent.has_aim = true
	r.intent.aim_point = r.global_position + Vector3(40, 12, 0) # high over everything east
	if frame == 3:
		_check(r.kit.id == "relentless_tank" and r.kit.active_name == "EMP Heaven" and r.kit.passive_name == "Armor-piercing solutions",
			"kit id %s, '%s' / '%s' (Strongarm's still '%s')" % [r.kit.id, r.kit.active_name, r.kit.passive_name, AbilityKit.INFO["strongarm"][0]])
		_check(r.data.display_name.to_upper() == "RELENTLESS" and r.data.tier == "legendary" and r.data.max_hp == 1700 and r.data.shell_damage == 200 \
			and roundi(r.data.forward_speed * 3.6) == 60, "data: RELENTLESS, legendary, 1700 HP, 200 dmg, %d km/h" % roundi(r.data.forward_speed * 3.6))
		_check(RelentlessTankModel.rws_nodes(r).size() == 3, "model has the RWS (yaw, pitch, muzzle)")
	if frame == 30:
		var bad := []
		for n in get_tree().get_nodes_in_group("tanks"):
			if (n as Tank).global_position.y < -1.0:
				bad.append(n.name)
		_check(bad.is_empty(), "every test tank is standing (fell: %s)" % [bad])

	# ---------------------------------------------------------------- magazine
	if frame == 60:
		r.intent.fire = true
	if frame == 60 + 1:
		_check(r.ammo == 2 and not r.clip_reloading, "shot 1: AMMO 2 / 3")
	if frame == 60 + 92:
		_check(r.ammo == 1, "shot 2 after 1.5 s: AMMO 1 / 3 (shots at %s)" % [shots])
	if frame == 60 + 186:
		_check(r.ammo == 0 and r.clip_reloading and absf(r.reload_left - 6.93) < 0.06, "shot 3: magazine empty, CLIP RELOAD %.2f s" % r.reload_left)
	if frame == 60 + 640:
		r.intent.fire = false
		var ok := shots.size() == 4
		if ok:
			ok = absf(shots[1] - shots[0] - 1.5) < 0.03 and absf(shots[2] - shots[1] - 1.5) < 0.03 and absf(shots[3] - shots[2] - 7.0) < 0.03
		_check(ok, "3 rounds 1.5 s apart, next one 7 s after the third (shots at %s)" % [shots])
		_check(r.ammo == 2, "fresh magazine after the reload (AMMO %d / 3)" % r.ammo)

	# ---------------------------------------------------------------- EMP Heaven
	var p0 := 760
	if frame == p0:
		v["ghost"].kit.charge = 1.0
		v["ghost"].kit._activate() # cloaked
		v["wasp"].kit.charge = 1.0
		v["wasp"].kit._activate() # drone up
		v["wasp"].kit.charge = 0.5
		v["enforcer"].kit.passive_left = 4.0 # charged rounds
		v["enforcer"].kit.charge = 0.6
		v["vehement"].kit.overcharged = true
		v["vehement"].kit.marks = 2
		v["commander"].kit.volley_loaded = true
		v["commander"].kit.charge = 0.1
		v["hamr-9"].kit.marks = 6
		v["hamr-9"].kit.targeting = true
		v["hamr-9"].kit.active_left = 8.0
		v["duo"].kit.marks = 10
		v["duo"].kit._activate() # Skyguard inbound
		v["ripoff"].kit.charge = 1.0
		v["ripoff"].kit._activate() # guided missile up
		v["pulse"].kit.charge = 1.0
		v["pulse"].kit._activate() # canisters rising
		v["enforcer"].kit._fire_clamp() # a clamp in flight too
		far.kit.marks = 3
		ally.kit.charge = 0.8
		e.kit.marks = 2
		e.kit.active_left = 5.0 # Strongarm's Relentless buff (the Power Play that shares the name)
	if frame == p0 + 2:
		_check(v["ghost"].kit.is_cloaked() and v["wasp"].kit._drone != null and v["ghost"].kit.pp_active() and v["wasp"].kit.pp_active()
			and v["enforcer"].kit.pp_active() and v["vehement"].kit.pp_active() and v["commander"].kit.pp_active() and v["hamr-9"].kit.pp_active()
			and v["duo"].kit.pp_active() and v["ripoff"].kit.pp_active() and v["pulse"].kit.pp_active() and v["enforcer"].kit.clamp_flying(),
			"set up: Ghost cloaked, Wasp drone up, Enforcer charged + clamp flying, Vehement overcharged, Commander volley loaded, HAMR-9 locking on, Duo Skyguard, Ripoff missile, Pulse canisters")
		_check(e.kit.pp_active() and not far.kit.pp_active(), "Strongarm in range has its Relentless buff running, the far one nothing")
		hold["far_active"] = 5.0
		far.kit.active_left = 5.0 # a Relentless buff running, but far away
		r.kit.charge = 1.0
		r.intent.ability = true
	if frame == p0 + 3:
		r.intent.ability = false
		_check(r.kit.charge == 0.0, "EMP Heaven spent the charge")
		_check(r.kit.emp_caught == 10, "caught the 10 enemies within 30 m (got %d), not the far one" % r.kit.emp_caught)
		_check(v["duo"].kit.skyguard._phase == Skyguard.Phase.EXIT and v["duo"].kit.marks == 0, "Duo: Skyguard breaks off and leaves")
		_check(not is_instance_valid(v["ripoff"].kit.guiding) or v["ripoff"].kit.guiding._detonate, "Ripoff: guided missile loses guidance and goes off")
		var pk: AbilityKit = v["pulse"].kit
		_check(pk.pulse_t < 0.0 and not pk._pulse_fired and pk.active_left == 0.0, "Pulse: canisters dropped before the heal")
		_check(not v["enforcer"].kit.clamp_flying() and v["enforcer"].kit.charge > 0.0, "Enforcer: clamp in flight dropped (no refund)")
		print("  stopped: ", r.kit.emp_stopped)
		var g: AbilityKit = v["ghost"].kit
		_check(not g.is_cloaked() and int(g.cloak_breaks.get("emp", 0)) == 1, "Ghost: cloak broken %s" % [g.cloak_breaks])
		var w: AbilityKit = v["wasp"].kit
		_check(w._drone == null and absf(w.charge - 0.35) < 0.005 and get_tree().get_nodes_in_group("tanks").size() > 0, "Wasp: drone gone, charge 0.50 -> %.3f (-0.15 of max)" % w.charge)
		var drones := 0
		for n in get_children():
			if n is Drone and not n.is_queued_for_deletion():
				drones += 1
		_check(drones == 0, "no live drone left in the world (%d)" % drones)
		var en: AbilityKit = v["enforcer"].kit
		_check(en.passive_left == 0.0 and not en.charged_rounds() and absf(en.charge - 0.45) < 0.005, "Enforcer: charged rounds off, charge 0.60 -> %.3f" % en.charge)
		hold["pulse_hp"] = 0
		var ve: AbilityKit = v["vehement"].kit
		_check(not ve.overcharged and ve.marks == 1, "Vehement: Overcharge off, hits 2 -> %d (15%% of 2 rounds to 0, at least 1)" % ve.marks)
		var co: AbilityKit = v["commander"].kit
		_check(not co.volley_loaded and co.charge == 0.0, "Commander: volley unloaded, charge 0.10 -> %.3f (floor 0)" % co.charge)
		var hm: AbilityKit = v["hamr-9"].kit
		_check(not hm.targeting and hm.marks == 5, "HAMR-9: lock-on stopped, hits 6 -> %d" % hm.marks)
		_check(e.kit.marks == 1 and e.kit.emp_left > 0.0 and e.kit.active_left == 0.0, "Strongarm in range: Relentless buff stopped, marks 2 -> %d, EMP'D" % e.kit.marks)
		var all_emp := true
		for id in v:
			all_emp = all_emp and absf(v[id].kit.emp_left - AbilityKit.EMP_LOCKOUT) < 0.02
		_check(all_emp, "every enemy in range EMP'D for 2.0 s (Ghost: '%s')" % v["ghost"].kit.get_active_status())
		_check(far.kit.emp_left == 0.0 and far.kit.marks == 3 and far.kit.active_left > 4.9, "enemy 55 m away untouched (marks %d, buff %.1f s)" % [far.kit.marks, far.kit.active_left])
		_check(ally.kit.emp_left == 0.0 and ally.kit.charge >= 0.8, "ally Pulse next to it untouched (charge %.2f)" % ally.kit.charge)
		_check(r.kit.emp_left == 0.0, "Relentless doesn't EMP itself")
	if frame == p0 + 60:
		var en: AbilityKit = v["enforcer"].kit
		_check(absf(en.charge - 0.45) < 0.005, "EMP'D: no charge gained over 1 s (Enforcer %.3f)" % en.charge)
		en.charge = 1.0
		v["wasp"].kit.charge = 1.0
		v["wasp"].intent.ability = true
	if frame == p0 + 61:
		v["wasp"].intent.ability = false
		_check(absf(v["enforcer"].kit.charge - 0.45) < 0.005 and v["wasp"].kit._drone == null and not v["wasp"].kit.is_ready(),
			"EMP'D: charge held, Power Play can't be used (Wasp ready=%s)" % v["wasp"].kit.is_ready())
	if frame == p0 + 125:
		var en: AbilityKit = v["enforcer"].kit
		_check(en.emp_left == 0.0 and en.charge > 0.45, "after 2 s: EMP'D over, charging again (%.3f)" % en.charge)

	# ---------------------------------------------------------------- hits charge it; the perk
	var k0 := 900
	if frame == k0:
		r.kit.charge = 0.2
		_pen_hit(e)
		_check(absf(r.kit.charge - 0.3) < 0.002, "a penetrating hit adds 10%% (0.20 -> %.3f)" % r.kit.charge)
		_check(r.kit.aps_left == 0, "1 hit: no chain gun yet (%s)" % r.kit.get_passive_status())
	if frame == k0 + 120:
		_pen_hit(e)
		_check(r.kit.aps_left == 0 and r.kit.get_passive_status() == "2/3 HITS in 6 s", "2 hits: no chain gun yet (%s)" % r.kit.get_passive_status())
		hold["e_hp"] = e.hp
	if frame == k0 + 240:
		_pen_hit(e) # third hit, 4 s after the first
		_check(r.kit.aps_left == AbilityKit.APS_ROUNDS and r.kit.aps_bursts == 1 and r.kit.aps_target == e,
			"3 hits in 4 s: Armor-piercing solutions, 6 rounds queued at the tank hit")
		hold["charge"] = r.kit.charge
	if frame == k0 + 250:
		var nodes := RelentlessTankModel.rws_nodes(r)
		var to_e := (e.get_center() - RelentlessTankModel.rws_muzzle(r)).normalized()
		_check(RelentlessTankModel.rws_dir(r).angle_to(to_e) < 0.2, "the RWS turned onto the target (%.2f rad off)" % RelentlessTankModel.rws_dir(r).angle_to(to_e))
	if frame == k0 + 360:
		_check(r.kit.aps_fired == 6 and r.kit.aps_left == 0, "6 chain-gun rounds fired (%d)" % r.kit.aps_fired)
		var ok := aps_shells.size() == 6
		for sh in aps_shells:
			ok = ok and sh[0] == 100 and is_equal_approx(sh[1], 250.0) and sh[2] == "aps"
		_check(ok, "each round: 100 damage, 250 mm pen, source aps (%s)" % [aps_shells])
		_check(aps_hits >= 5 and aps_pens >= 4, "they land on the target: %d hits, %d pens" % [aps_hits, aps_pens])
		_check(hold.get("e_hp", 0) - e.hp >= 400, "target took %d HP from the burst" % (hold.get("e_hp", 0) - e.hp))
		_check(r.kit.passive_cooldown > 5.0 and r.kit.get_passive_status().begins_with("rearming"), "then it rearms (%s)" % r.kit.get_passive_status())
		var want: float = hold["charge"] + 120.0 / 60.0 / 30.0 # just the time
		_check(absf(r.kit.charge - want) < 0.005, "chain-gun hits don't charge EMP Heaven (%.3f, time alone %.3f)" % [r.kit.charge, want])
		_pen_hit(e)
		_pen_hit(e)
		_pen_hit(e)
		_check(r.kit.aps_left == 0 and r.kit.aps_bursts == 1, "hits while rearming don't count")
		e.hp = e.data.max_hp

	# ---------------------------------------------------------------- spread out: no trigger
	var n0 := 1700
	if frame == n0:
		_check(r.kit.passive_cooldown == 0.0, "rearmed")
		_pen_hit(e)
	if frame == n0 + 210:
		_pen_hit(e)
	if frame == n0 + 420:
		_pen_hit(e) # 7 s after the first: the first has dropped out of the 6 s window
		_check(r.kit.aps_left == 0 and r.kit.aps_bursts == 1, "3 hits over 7 s: no chain gun (%s)" % r.kit.get_passive_status())
	if frame == n0 + 480:
		_pen_hit(e) # hits at 3.5, 7.0, 8.0 s: three within 4.5 s
		_check(r.kit.aps_left == AbilityKit.APS_ROUNDS and r.kit.aps_bursts == 2, "a 4th hit making 3 in 4.5 s triggers it")
	if frame == n0 + 486:
		v["ghost"].kit.emp_hit(r) # a fresh EMP'D state to clear too
	if frame == n0 + 490:
		_check(r.kit.aps_left > 0 and r.kit.aps_left < AbilityKit.APS_ROUNDS or r.kit.aps_left == AbilityKit.APS_ROUNDS, "burst in progress (%d left)" % r.kit.aps_left)
		MatchReset.reset(self)
		var bad := MatchReset.audit(self)
		_check(bad.is_empty(), "MatchReset clean: %s" % [bad])
		_check(r.kit.aps_left == 0 and r.kit.aps_target == null and r.kit.emp_left == 0.0 and v["ghost"].kit.emp_left == 0.0 and r.kit.is_fresh(),
			"MatchReset clears the burst and EMP'D")
		var nodes := RelentlessTankModel.rws_nodes(r)
		_check((nodes[0] as Node3D).rotation == Vector3.ZERO and (nodes[1] as Node3D).rotation == Vector3.ZERO, "MatchReset puts the RWS back forward")
	if frame == n0 + 500:
		print("RELENTLESS TEST DONE fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
