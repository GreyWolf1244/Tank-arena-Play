extends Node3D
## Dev: Paradox (Medium/Temporal, Mythic). Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - data from Daniel's units doc (1600 HP, 180 dmg, 2 s reload, 65 km/h), Mythic, kit names,
##     quote, number 11, garage blurb / collection lines / offer blurb, loading / card / collection
##     art, the split's lane B (Progression.BRANCH), model drums
##   - Rewind charges over time (28 s) and with pen hits (1/3000 per point), not while a stamp is set
##   - F: timestamp (charge spent at once); drive away, take damage, fire; F again: back to the
##     stamp's position, heading, turret, HP and reload/ammo; the charge does NOT come back
##   - a held F doesn't rewind; F within 0.3 s doesn't either; a stamp left alone runs out at 10 s
##     (charge still spent)
##   - Temporal residue: the afterimage stands where Paradox was, soaks hits (no HP pool, the
##     plate drops, the shooter isn't charged), lasts 3 s, then explodes: 500 to an enemy next to
##     it, less further out, nothing past 7 m, nothing to a teammate; credited to Paradox
##   - EMP: cancels a set stamp (no rewind after, charge stays spent) and dispels an afterimage
##     with no blast
##   - death / MatchReset clear the stamp and the afterimage
##   - bots: stamp when healthy in a fight, not when hurt; rewind when badly hurt since the stamp

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var P: Tank ## blue Paradox (player)
var V: Tank ## red Vehement, the shooter / blast victim
var E: Tank ## red Enforcer, parked away until the blast part (further out)
var F: Tank ## blue Strongarm teammate, parked away until the blast part
var R: Tank ## red Relentless, parked away until the EMP part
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
	P = _tank("paradox", 0, start, -PI * 0.5, GameConfig.PLAYER_NUMBERS["paradox"])
	P.is_player = true
	P.username = "TESTER"
	V = _tank("vehement", 1, Vector3(-36, 0.2, 60), 0.0)
	E = _tank("enforcer", 1, Vector3(-60, 0.2, 60), 0.0)
	F = _tank("strongarm", 0, Vector3(-70, 0.2, 60), 0.0)
	R = _tank("relentless_tank", 1, Vector3(-80, 0.2, 60), 0.0)
	hud = Hud.new()
	hud.setup(P, null)
	add_child(hud)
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


func _press() -> void:
	P.intent.ability = true
	await get_tree().physics_frame
	P.intent.ability = false
	await get_tree().physics_frame


func _park(t: Tank, pos: Vector3) -> void:
	t.global_position = pos
	t.velocity = Vector3.ZERO


func _pen_hit(target: Tank, dmg: int) -> void:
	Events.shell_hit.emit({"shooter": P, "target": target, "zone": "hull_side", "position": target.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _run() -> void:
	await _wait(0.5)
	var d := P.data
	var k := P.kit
	_check(k.id == "paradox" and k.active_name == "Rewind" and k.passive_name == "Temporal residue", "kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Paradox" and d.role == "Medium/Temporal" and d.tier == "mythic" and d.max_hp == 1600 and d.shell_damage == 180 \
		and is_equal_approx(d.reload_time, 2.0) and d.magazine_size == 1 and roundi(d.forward_speed * 3.6) == 65,
		"data: Paradox, Medium/Temporal, mythic, 1600 HP, 180, 2 s reload, %d km/h" % roundi(d.forward_speed * 3.6))
	_check(d.quote == "Whoops. Wrong move.", "quote: %s" % d.quote)
	_check(Tiers.label(d.tier) == "MYTHIC" and Tiers.badge(d.tier) != null and Tiers.color(d.tier) == Color("ff3b4e"), "Mythic tier: name, badge, colour")
	_check(GameConfig.TANKS.has("res://data/tanks/paradox.tres") and GameConfig.PLAYER_NUMBERS["paradox"] == 11, "in the tank list; player number slot 11 (11)")
	_check(MainMenu.TANK_BLURB.has("paradox") and AbilityKit.SHORT.has("paradox") and Progression.BLURB.has("paradox"), "garage blurb, collection lines, offer blurb")
	_check(ResourceLoader.exists("res://textures/loading/paradox.jpg") and ResourceLoader.exists("res://textures/cards/paradox.png"), "loading art + card cut-out")
	_check(ResourceLoader.exists("res://textures/ui/collection/paradox.webp") and ResourceLoader.exists("res://textures/ui/collection/icon_paradox.webp"), "collection art + icon")
	_check(Progression.LANE_B_MORE.has("paradox") and Progression.TREE["demolisher"].has("paradox"), "Progression: Paradox behind the Demolisher in lane B")
	_check(P.get_meta("paradox_glow", null) != null and is_equal_approx((P.get_meta("paradox_glow") as StandardMaterial3D).emission_energy_multiplier, ParadoxModel.RING_E), "model: drum rings, idle glow")
	_check(P.global_position.y > -1.0, "standing")

	# ---------------------------------------------------------------- charge
	k.charge = 0.0
	await _wait(2.8)
	_check(absf(k.charge - 2.8 / 28.0) < 0.012, "charges over time: 2.8 s -> %.3f (28 s to full)" % k.charge)
	var c0 := k.charge
	_pen_hit(V, 300)
	_check(absf(k.charge - c0 - 0.1) < 0.005, "a 300 pen hit adds 10%% (%.3f)" % (k.charge - c0))
	_check(not k.is_ready(), "not ready below full")

	# ---------------------------------------------------------------- stamp, then rewind
	k.charge = 1.0
	P.hp = 1500
	P.reload_left = 0.0
	P.turret.rotation.y = 0.4
	await get_tree().physics_frame
	var stamp_pos := P.global_position
	var stamp_yaw := P.global_basis.get_euler().y
	var stamp_turret := P.turret.rotation.y
	await _press()
	_check(k.rw_left > 9.5 and not k.rw_stamp.is_empty() and k.rw_stamps == 1, "F: timestamp set (%.2f s left)" % k.rw_left)
	_check(k.charge == 0.0 and not k.is_ready(), "the charge is spent at the stamp")
	_check(is_equal_approx((P.get_meta("paradox_glow") as StandardMaterial3D).emission_energy_multiplier, ParadoxModel.RING_E_SET), "drum rings bright while the stamp is set")
	var mk = k._rw_marker
	_check(mk != null and is_instance_valid(mk) and _flat(mk.global_position, stamp_pos) < 0.1, "the driver's marker sits at the stamp")
	# Hold F: no rewind.
	P.intent.ability = true
	await _wait(0.6)
	_check(k.rw_rewinds == 0 and k.rw_left > 0.0, "holding F doesn't rewind")
	P.intent.ability = false
	await get_tree().physics_frame
	# Charge doesn't build while the stamp is set.
	_check(k.charge < 0.001, "no charge while the stamp is set (%.3f)" % k.charge)
	_pen_hit(V, 900)
	_check(k.charge < 0.001, "pen hits charge nothing while the stamp is set")
	# Drive off, turn, take damage, fire.
	P.intent.throttle = 1.0
	P.intent.steer = 0.6
	await _wait(1.6)
	P.intent.throttle = 0.0
	P.intent.steer = 0.0
	await _wait(0.4)
	P.turret.rotation.y = -1.2
	P.apply_hit(900, V)
	P._fire()
	var moved := _flat(P.global_position, stamp_pos)
	var from_pos := P.global_position
	_check(moved > 10.0 and P.hp == 600 and P.reload_left > 1.5, "drove %.1f m, 600 HP, reloading (%.1f s)" % [moved, P.reload_left])
	await _press()
	_check(k.rw_rewinds == 1 and k.rw_left == 0.0 and k.rw_stamp.is_empty(), "F again: rewound, stamp used up")
	_check(_flat(P.global_position, stamp_pos) < 0.2 and absf(angle_difference(P.global_basis.get_euler().y, stamp_yaw)) < 0.02,
		"back at the stamp: %.2f m off, heading %.3f off" % [_flat(P.global_position, stamp_pos), angle_difference(P.global_basis.get_euler().y, stamp_yaw)])
	_check(absf(P.turret.rotation.y - stamp_turret) < 0.05 or P.intent.has_aim, "turret back to its stamp pose (%.2f vs %.2f)" % [P.turret.rotation.y, stamp_turret])
	_check(P.hp == 1500, "HP back to the stamp's 1500 (%d)" % P.hp)
	_check(P.reload_left < 0.05 and P.ammo == 1, "reload back to the stamp's (ready) (%.2f)" % P.reload_left)
	_check(k.charge < 0.02, "Power Play not restored (%.3f)" % k.charge)
	_check(is_equal_approx((P.get_meta("paradox_glow") as StandardMaterial3D).emission_energy_multiplier, ParadoxModel.RING_E), "drum rings idle again")
	_check(k._rw_marker == null or not is_instance_valid(k._rw_marker) or k._rw_marker.is_queued_for_deletion(), "marker gone")

	# ---------------------------------------------------------------- Temporal residue
	var a = k.afterimage
	_check(a != null and is_instance_valid(a) and a is ParadoxAfterimage and _flat(a.global_position, from_pos) < 0.3, "afterimage left where Paradox was")
	_check(a.is_in_group("tanks") and a.team == P.team and a.alive and absf(a.turret.rotation.y - (-1.2)) < 0.05, "it's a target in the tanks group, frozen in Paradox's pose")
	await _wait(0.5)
	_check(_flat(a.global_position, from_pos) < 0.3 and a.global_position.y > from_pos.y - 0.3, "it stays put")
	# It soaks enemy fire: no HP pool, never shot down early; the shooter isn't charged.
	var vc := V.kit.charge
	var shp: int = a.hp
	a.apply_hit(800, V)
	a.apply_hit(800, V)
	a.apply_hit(800, V)
	_check(a.alive and not a.gone and a.absorbed == 2400 and a.hp < shp and a.hp >= 1, "soaked 2400 and still there (plate %d)" % a.hp)
	_check(P.hp == 1500, "Paradox takes none of it")
	Events.shell_hit.emit({"shooter": V, "target": a, "zone": "hull_side", "position": a.get_center(), "result": ArmorMath.Result.PENETRATION,
		"damage": 400, "effective": 0.0, "angle": 0.0, "overmatch": false, "source": "", "fake": false})
	_check(absf(V.kit.charge - vc) < 0.02, "hits on the afterimage charge the shooter nothing")
	# Blast: V touching it, E 5.5 m off the hull, F (teammate) right next to it, R 10 m off.
	var ab: Vector3 = a.global_position
	var side: Vector3 = a.global_basis.x.normalized()
	var hs: Vector3 = a.data.hull_size
	_park(V, ab + side * (hs.x + 0.5))
	_park(E, ab - side * (hs.x * 0.5 + 5.5 + E.data.hull_size.x * 0.5))
	_park(F, ab + a.global_basis.z.normalized() * (hs.z + 1.0))
	_park(R, ab - a.global_basis.z.normalized() * (hs.z * 0.5 + 10.0 + R.data.hull_size.z * 0.5))
	V.hp = V.data.max_hp
	E.hp = E.data.max_hp
	F.hp = F.data.max_hp
	R.hp = R.data.max_hp
	var kills0: int = game.stat_of(P).get("damage", 0)
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(a) and not a.gone and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().physics_frame
	_check(is_instance_valid(a) and a.blasted, "after 3 s it explodes")
	var dv: int = V.data.max_hp - V.hp
	var de: int = E.data.max_hp - E.hp
	_check(dv == 500, "enemy touching it: 500 (%d)" % dv)
	var exp_e: int = ParadoxAfterimage.damage_at(StickyMine.distance_to_tank(E, a.get_center()))
	_check(de > 0 and de < 500 and de == exp_e, "enemy %.1f m out: %d (falloff)" % [StickyMine.distance_to_tank(E, a.get_center()), de])
	_check(R.hp == R.data.max_hp, "enemy 10 m out: nothing")
	_check(F.hp == F.data.max_hp, "teammate next to it: nothing")
	_check(int(game.stat_of(P).get("damage", 0)) - kills0 >= 500, "the blast is credited to Paradox (+%d damage)" % (int(game.stat_of(P).get("damage", 0)) - kills0))
	await _wait(1.3)
	_check(not is_instance_valid(a) or a.is_queued_for_deletion(), "afterimage gone after the blast")

	# ---------------------------------------------------------------- the 10 s window
	_park(V, Vector3(-36, 0.2, 60))
	_park(E, Vector3(-60, 0.2, 60))
	_park(F, Vector3(-70, 0.2, 60))
	_park(R, Vector3(-80, 0.2, 60))
	await _wait(0.3)
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	var rw0: int = k.rw_rewinds
	await _press() # straight away (< 0.3 s): ignored
	_check(k.rw_rewinds == rw0 and k.rw_left > 0.0, "F again within 0.3 s doesn't rewind")
	await _wait(9.0)
	_check(k.rw_left > 0.0 and k.rw_left < 1.0, "still set at 9.1 s (%.2f left)" % k.rw_left)
	await _wait(1.0)
	_check(k.rw_left == 0.0 and k.rw_stamp.is_empty() and int(k.rw_ends.get("expired", 0)) == 1, "runs out at 10 s")
	_check(k.charge < 0.05, "charge still spent after it ran out (%.3f)" % k.charge)
	await _press()
	_check(k.rw_rewinds == rw0 and k.rw_stamps == 2, "F after it ran out does nothing (not ready)")

	# ---------------------------------------------------------------- EMP
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	_park(R, P.global_position + Vector3(0, 0, 18))
	await get_tree().physics_frame
	R.kit._emp_blast()
	_check(R.kit.emp_stopped.has("paradox:timestamp") and k.rw_left == 0.0 and int(k.rw_ends.get("emp", 0)) == 1, "EMP cancels the stamp (%s)" % [R.kit.emp_stopped])
	_check(k.charge < 0.01, "charge stays spent after the EMP")
	await _wait(0.4)
	await _press()
	_check(k.rw_rewinds == rw0, "no rewind after the EMP")
	# EMP on an afterimage: dispelled, no blast.
	k.emp_left = 0.0
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	P.intent.throttle = 1.0
	await _wait(1.0)
	P.intent.throttle = 0.0
	await _wait(0.3)
	await _press()
	var a2 = k.afterimage
	_check(a2 != null and is_instance_valid(a2) and not a2.gone, "second afterimage out")
	_park(R, a2.global_position + Vector3(0, 0, 14))
	_park(V, a2.global_position + Vector3(6, 0, 0))
	V.hp = V.data.max_hp
	await get_tree().physics_frame
	R.kit._emp_blast()
	_check(a2.gone and a2.gone_why == "emp" and not a2.blasted and V.hp == V.data.max_hp, "EMP dispels the afterimage, no blast")
	_park(V, Vector3(-36, 0.2, 60))
	_park(R, Vector3(-80, 0.2, 60))

	# ---------------------------------------------------------------- death, MatchReset
	await _wait(1.0)
	k.emp_left = 0.0
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	P.apply_hit(99999, V)
	await get_tree().physics_frame
	_check(not P.alive and k.rw_left == 0.0 and int(k.rw_ends.get("death", 0)) == 1, "death clears the stamp")
	P._respawn()
	await _wait(0.3)
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	P.intent.throttle = 1.0
	await _wait(0.8)
	P.intent.throttle = 0.0
	await _press()
	var a3 = k.afterimage
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	P.reset_for_match()
	k.reset_all()
	_check(k.is_fresh() and k.rw_left == 0.0 and (a3 == null or not is_instance_valid(a3) or a3.is_queued_for_deletion()), "MatchReset: no stamp, no afterimage (charge %.2f)" % k.charge)

	# ---------------------------------------------------------------- bots
	var bot := BotController.new()
	bot.tank = P
	bot.arena = arena
	bot.process_mode = Node.PROCESS_MODE_DISABLED # we ask it by hand
	P.add_child(bot)
	await get_tree().physics_frame
	bot.target = V
	bot.foe = V
	_park(V, P.global_position + Vector3(60, 0, 0))
	P.hp = P.data.max_hp
	_check(bot._want_ability(), "bot: healthy with an enemy 60 m away -> timestamp")
	P.hp = 900
	_check(not bot._want_ability(), "bot: hurt -> no new timestamp")
	bot.target = null
	bot.foe = null
	_park(V, Vector3(-36, 0.2, -60))
	_park(E, Vector3(-60, 0.2, -60))
	_park(R, Vector3(20, 0.2, -60))
	P.hp = P.data.max_hp
	_check(not bot._want_ability(), "bot: nobody about -> holds it")
	# Rewind choice.
	k.charge = 1.0
	await get_tree().physics_frame
	await _press()
	await _wait(0.6)
	P.hp = 1300
	bot._paradox_tick(0.016)
	await _wait(0.1)
	var before_rw: int = k.rw_rewinds
	_check(not P.intent.ability, "bot: still healthy (1300) -> keeps the stamp")
	P.hp = 500
	bot._paradox_tick(0.016)
	_check(P.intent.ability, "bot: badly hurt since the stamp (500 vs 1600) -> presses F")
	await get_tree().physics_frame
	P.intent.ability = false
	await get_tree().physics_frame
	_check(k.rw_rewinds == before_rw + 1 and P.hp == P.data.max_hp, "bot rewind went through (HP %d)" % P.hp)

	print("PARADOX TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)
