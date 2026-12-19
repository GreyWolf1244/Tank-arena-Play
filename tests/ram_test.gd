extends Node3D
## Dev: Ram (Heavy / Ramming, Legendary): Coming through and Explosive contact. Headless
## (--fixed-fps 60), prints PASS/FAIL lines and quits 1 on any failure:
##   - data from Daniel's doc (1800 HP, 140 dmg, 1.3 s reload, 50 km/h), kit names, quote, blurbs,
##     tank list, number 5, progression (lane B between the Demolisher and Paradox), art, model
##   - charge: over time (22 s) and with penetrating hits; nothing builds while it runs
##   - Coming through: top speed x1.8, acceleration x2.2, grip; really drives faster; 5 s; ends
##     cleanly (speed back, thrusters die down, flames hidden, trail off)
##   - Explosive contact: a ram during the boost = the usual ram damage + 250, a blast, knockback
##     away and up (less on a heavier hull), +2 s; capped at 2 extensions (blasts still go off);
##     a real drive-in sets it off; the Ram takes no ram damage while boosting (and does after)
##   - no effect on allies; nothing outside the boost
##   - EMP ends it like the other Power Plays (reported, drained, EMP'D lockout)
##   - a Mimic rammed by the Ram adapts Heavy
##   - death clears it; MatchReset leaves it fresh
##   - online: a passive kit follows the host's flag (speed, thrusters, extensions)
##   - bots: want it with an enemy close ahead in clear view, not otherwise; a live bot Ram boosts
##     into an enemy and keeps moving

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var R: Tank ## blue Ram (player)
var E: Tank ## red Strongarm
var E2: Tank ## red Wasp
var E3: Tank ## red Titan (heavy hull)
var MM: Tank ## red Mimic
var F: Tank ## blue Strongarm (friend)
var start := Vector3(-80, 0.2, 100) ## 80 m clear straight ahead (-Z)


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	R = _tank("ram", 0, start, 0.0, GameConfig.PLAYER_NUMBERS["ram"])
	R.is_player = true
	R.username = "TESTER"
	var pc := Node.new()
	pc.name = "PlayerController"
	R.add_child(pc)
	E = _tank("strongarm", 1, Vector3(60, 0.2, -60), 0.0)
	E2 = _tank("wasp", 1, Vector3(70, 0.2, -60), 0.0)
	E3 = _tank("titan", 1, Vector3(80, 0.2, -60), 0.0)
	MM = _tank("mimic", 1, Vector3(95, 0.2, -60), 0.0)
	F = _tank("strongarm", 0, start + Vector3(14, 0, 10), 0.0)
	hud = Hud.new()
	hud.setup(R, null)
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


func _fire() -> void:
	R.kit.charge = 1.0
	R.intent.ability = true
	await _wait(0.05)
	R.intent.ability = false


func _pen(dmg: int) -> void:
	Events.shell_hit.emit({"shooter": R, "target": E, "zone": "hull_side", "position": E.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})


func _blasts() -> int:
	var n := 0
	for c in get_children():
		if c is ExplosionFx:
			n += 1
	return n


func _ram_dmg(a: Tank, b: Tank, closing: float) -> int:
	return mini(int(Tank.RAM_K * closing * closing * sqrt(a.hull_volume() / b.hull_volume())), Tank.RAM_MAX)


func _heal_all() -> void:
	for t: Tank in [E, E2, E3, MM, F, R]:
		t.hp = t.data.max_hp


func _place(t: Tank, ahead: float, side := 0.0) -> void:
	t.global_position = R.global_position - R.global_basis.z * ahead + R.global_basis.x * side
	t.velocity = Vector3.ZERO
	t.knock_vel = Vector3.ZERO
	t.knock_up = 0.0


func _run() -> void:
	await _wait(0.5)
	var d := R.data
	var k := R.kit
	_check(k.id == "ram" and k.active_name == "Coming through" and k.passive_name == "Explosive contact", "kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Ram" and d.role == "Heavy/Ramming" and d.max_hp == 1800 and d.shell_damage == 140 and is_equal_approx(d.reload_time, 1.3) \
		and roundi(d.forward_speed * 3.6) == 50 and d.tier == "legendary" and d.role_class == "heavy" and is_equal_approx(d.shell_penetration, 200.0),
		"data: 1800 HP, 140, 1.3 s, %d km/h, legendary, heavy, pen 200" % roundi(d.forward_speed * 3.6))
	_check(d.armor_hull_front > 2.5 * d.armor_hull_side and d.armor_hull_rear < d.armor_hull_side, "armour: thick prow, weaker sides and rear")
	_check(d.quote == "Excuse me…", "quote")
	_check(GameConfig.TANKS.has("res://data/tanks/ram.tres") and GameConfig.PLAYER_NUMBERS["ram"] == 5 and MainMenu.TANK_BLURB.has("ram") \
		and AbilityKit.SHORT.has("ram") and Progression.BLURB.has("ram") and AbilityKit.INFO["ram"][2] == 22.0, "tank list, number 5, blurbs, 22 s")
	_check(Progression.LANE_B_MORE == ["ram", "paradox"] and Progression.TREE["demolisher"] == ["ram"] and Progression.TREE["ram"] == ["paradox"] \
		and not "ram" in Progression.tree_keys(), "progression: lane B between the Demolisher and Paradox")
	_check(ResourceLoader.exists("res://textures/loading/ram.jpg") and ResourceLoader.exists("res://textures/cards/ram.png") \
		and ResourceLoader.exists("res://textures/ui/collection/ram.webp") and ResourceLoader.exists("res://textures/ui/collection/icon_ram.webp"),
		"loading art, card cut-out, collection art + icon")
	_check(R.get_meta("ram_flames", []).size() == 2 and R.get_meta("ram_trails", []).size() == 2 and R.get_meta("ram_thrust_mat", null) != null,
		"model: two thrusters with flames and exhaust trails")
	_check(k.rm_left == 0.0 and k.rm_flare == 0.0 and k.rm_ext == 0 and k.get_passive_status() == "", "fresh")

	# ---------------------------------------------------------------- charge
	k.charge = 0.0
	await _wait(2.2)
	_check(absf(k.charge - 2.2 / 22.0) < 0.01, "charges over 22 s (%.3f after 2.2 s)" % k.charge)
	var c0 := k.charge
	_pen(200)
	_check(absf(k.charge - c0 - 0.2) < 0.01, "a 200 pen adds 20%% (%.3f)" % (k.charge - c0))

	# ---------------------------------------------------------------- unboosted baseline
	R.intent.throttle = 1.0
	await _wait(0.5)
	var base_v := R.current_speed
	R.intent.throttle = 0.0
	await _wait(1.5)
	R.global_position = start
	R.current_speed = 0.0
	await _wait(0.1)

	# ---------------------------------------------------------------- Coming through
	await _fire()
	_check(k.ram_boosting() and k.rm_uses == 1 and k.charge == 0.0 and absf(k.rm_left - (AbilityKit.RAM_TIME - 0.05)) < 0.05,
		"F: Coming through, 5 s (%.2f left)" % k.rm_left)
	_check(is_equal_approx(R.speed_mult, 1.8) and absf(R.speed_mult * R.accel_mult - 2.2) < 0.001 and is_equal_approx(R.traction, 1.8),
		"top speed x1.8, acceleration x2.2, grip x1.8 (%.2f, %.2f)" % [R.speed_mult, R.speed_mult * R.accel_mult])
	_check(not k.is_ready(), "not ready while boosting")
	R.intent.throttle = 1.0
	await _wait(0.5)
	var boost_v := R.current_speed
	_check(boost_v > base_v * 1.9, "accelerates about 2.2x harder (0.5 s: %.1f vs %.1f m/s)" % [boost_v, base_v])
	await _wait(0.8)
	if OS.get_environment("DBG") != "":
		print("DBG pos ", R.global_position, " v ", R.current_speed)
	_check(R.current_speed > 23.0, "near 90 km/h (%.1f km/h)" % (R.current_speed * 3.6))
	R.intent.throttle = 0.0
	_check(k.rm_flare > 0.99 and (R.get_meta("ram_flames")[0][0] as MeshInstance3D).visible and (R.get_meta("ram_trails")[0] as CPUParticles3D).emitting,
		"thrusters flaring, flames out, exhaust trail on")
	_check((R.get_meta("ram_thrust_mat") as StandardMaterial3D).emission_energy_multiplier > 5.0, "thruster slats glow hot")
	_check(k.get_active_status().begins_with("BOOST") and k.get_passive_status() == "+2s  0/2", "HUD lines: %s / %s" % [k.get_active_status(), k.get_passive_status()])
	var c2 := k.charge
	await _wait(1.0)
	_pen(300)
	_check(k.charge == c2, "nothing charges while boosting")
	while k.rm_left > 0.0:
		await get_tree().physics_frame
	_check(k.rm_ends.get("time", 0) == 1 and is_equal_approx(R.speed_mult, 1.0) and is_equal_approx(R.accel_mult, 1.0) and is_equal_approx(R.traction, 1.0),
		"ends after 5 s: speed, acceleration and grip back")
	await _wait(0.8)
	_check(k.rm_flare == 0.0 and not (R.get_meta("ram_flames")[0][0] as MeshInstance3D).visible and not (R.get_meta("ram_trails")[0] as CPUParticles3D).emitting,
		"thrusters died down, flames hidden, trail off")
	_check(k.is_fresh() or k.rm_uses == 1, "ended cleanly")

	# ---------------------------------------------------------------- outside the boost: a plain ram
	R.global_position = start
	R.current_speed = 0.0
	await _wait(0.2)
	_heal_all()
	_place(E, 6.0)
	var eh := E.hp
	var b0 := _blasts()
	R._ram_hit(E, E.global_position, 10.0)
	_check(eh - E.hp == _ram_dmg(R, E, 10.0) and k.rm_blasts == 0 and _blasts() == b0 and E.knock_vel == Vector3.ZERO,
		"no boost: plain ram damage only (%d), no blast, no knockback" % (eh - E.hp))

	# ---------------------------------------------------------------- Explosive contact
	await _fire()
	_heal_all()
	_place(E, 6.0)
	var left0 := k.rm_left
	eh = E.hp
	b0 = _blasts()
	R._ram_hit(E, E.global_position + Vector3(0, 1, 0), 10.0)
	var want := _ram_dmg(R, E, 10.0) + AbilityKit.RAM_BONUS
	_check(eh - E.hp == want and k.rm_bonus_dmg == AbilityKit.RAM_BONUS, "boosted ram: ram damage + 250 (%d, want %d)" % [eh - E.hp, want])
	_check(k.rm_blasts == 1 and _blasts() == b0 + 1, "a blast at the contact point (ExplosionFx)")
	var away := (E.global_position - R.global_position)
	away.y = 0.0
	_check(E.knock_vel.length() > 8.0 and E.knock_vel.normalized().dot(away.normalized()) > 0.95 and E.knock_up > 1.5,
		"knockback away and up (%.1f m/s, up %.1f)" % [E.knock_vel.length(), E.knock_up])
	_check(absf(k.rm_left - left0 - 2.0) < 0.02 and k.rm_ext == 1 and absf(k.rm_total - 7.0) < 0.05, "+2 s (%.2f -> %.2f), 1/2" % [left0, k.rm_left])
	var e_knock := E.knock_vel.length()
	var e_pos0 := E.global_position
	await _wait(0.6)
	var shoved := E.global_position - e_pos0
	shoved.y = 0.0
	_check(shoved.length() > 1.5, "E really got shoved (%.1f m)" % shoved.length())
	# Heavier hull: less shove.
	_place(E3, 7.0, 6.0)
	R._ram_hit(E3, E3.global_position, 10.0)
	_check(E3.knock_vel.length() < e_knock * 0.8 and E3.knock_vel.length() < AbilityKit.RAM_KNOCK, "heavier Titan shoved less (%.1f m/s)" % E3.knock_vel.length())
	_check(k.rm_ext == 2 and absf(k.rm_total - 9.0) < 0.05, "second enemy: +2 s again, 2/2")
	var left2 := k.rm_left
	_place(E2, 6.0, -6.0)
	var e2h := E2.hp
	R._ram_hit(E2, E2.global_position, 10.0)
	_check(k.rm_ext == 2 and absf(k.rm_left - left2) < 0.02, "capped: a third boosted ram adds nothing (%.2f)" % k.rm_left)
	_check(e2h - E2.hp == mini(_ram_dmg(R, E2, 10.0) + AbilityKit.RAM_BONUS, e2h) and k.rm_blasts == 3, "...but still blows up for the bonus")
	_check(k.get_passive_status() == "+2s  2/2", "HUD pips 2/2")

	# The Ram takes no ram damage while boosting.
	_heal_all()
	_place(E, 6.0)
	var rh := R.hp
	E._ram_hit(R, R.global_position, 12.0)
	_check(R.hp == rh, "boosting Ram rammed hard: no damage (hp %d)" % R.hp)
	# Allies: nothing.
	var fh := F.hp
	var ext0 := k.rm_ext
	var bl0 := k.rm_blasts
	k.on_ram(F, F.global_position, 10.0)
	_check(F.hp == fh and k.rm_blasts == bl0 and k.rm_ext == ext0 and F.knock_vel == Vector3.ZERO, "an ally: no blast, damage or shove")

	# A real drive-in.
	_heal_all()
	k.rm_left = 4.0
	k.rm_ext = 0
	R.global_position = start
	R.current_speed = 0.0
	R.global_basis = Basis()
	R._yaw = 0.0
	await _wait(0.1)
	_place(E, 16.0)
	E.global_basis = Basis(Vector3.UP, PI * 0.5) # broadside on
	E._yaw = PI * 0.5
	await _wait(0.2)
	var blasts_before := k.rm_blasts
	eh = E.hp
	R.intent.throttle = 1.0
	var tt := 0.0
	while tt < 2.0 and k.rm_blasts == blasts_before:
		await get_tree().physics_frame
		tt += 1.0 / 60.0
	R.intent.throttle = 0.0
	_check(k.rm_blasts == blasts_before + 1 and eh - E.hp > AbilityKit.RAM_BONUS and R.hp == R.data.max_hp,
		"driving into an enemy: Explosive contact (%d damage, Ram hp %d)" % [eh - E.hp, R.hp])
	_check(k.rm_ext == 1, "...and +2 s")
	await _wait(1.0)

	# ---------------------------------------------------------------- EMP
	var stopped := k.stop_power_play()
	_check(stopped == "coming through" and not k.ram_boosting() and k.rm_ends.get("emp", 0) == 1 and is_equal_approx(R.speed_mult, 1.0),
		"EMP stops it (%s)" % stopped)
	await _fire()
	k.charge = 1.0
	var what := k.emp_hit(E)
	_check(what == "coming through" and k.emp_left > 0.0 and k.charge < 1.0 and not k.is_ready(), "emp_hit: stopped, drained, EMP'D (%s)" % what)
	k.emp_left = 0.0
	await _wait(0.8)
	_check(k.rm_flare == 0.0, "thrusters off after the EMP")
	# After the boost the Ram can be hurt by rams again.
	_heal_all()
	rh = R.hp
	E._ram_hit(R, R.global_position, 12.0)
	_check(R.hp < rh, "not boosting: rammed Ram takes damage (%d)" % (rh - R.hp))

	# ---------------------------------------------------------------- Mimic
	_heal_all()
	MM.kit.mm_next = "medium"
	_place(MM, 7.0, 12.0)
	R._ram_hit(MM, MM.global_position, 9.0)
	_check(MM.kit.mm_next == "heavy", "a Mimic rammed by the Ram adapts Heavy (%s)" % MM.kit.mm_next)

	# ---------------------------------------------------------------- online passive kit
	k.net_passive = true
	k.rm_net_state(true, 3.0, 1)
	await _wait(0.4)
	_check(k.ram_boosting() and is_equal_approx(R.speed_mult, 1.8) and k.rm_flare > 0.99 and k.rm_ext == 1 and absf(k.rm_total - 7.0) < 0.01,
		"online: the host's flag boosts and lights the thrusters")
	k.rm_net_state(false, 0.0, 0)
	await _wait(0.8)
	_check(not k.ram_boosting() and is_equal_approx(R.speed_mult, 1.0) and k.rm_flare == 0.0, "online: flag off, back to normal")
	k.net_passive = false

	# ---------------------------------------------------------------- death / reset
	await _fire()
	R.apply_hit(99999, E)
	await _wait(0.1)
	_check(not R.alive and k.rm_left == 0.0 and k.rm_flare == 0.0 and k.rm_ends.get("death", 0) == 1, "death: boost gone")
	R._respawn()
	await _wait(0.2)
	k.reset_all()
	_check(k.is_fresh() and is_equal_approx(R.speed_mult, 1.0) and is_equal_approx(R.accel_mult, 1.0), "MatchReset: fresh")

	# ---------------------------------------------------------------- bots
	var bot := BotController.new()
	bot.tank = R
	bot.arena = arena
	bot.process_mode = Node.PROCESS_MODE_DISABLED
	R.add_child(bot)
	await get_tree().physics_frame
	_place(E, 200.0)
	_place(E2, 200.0, 30.0)
	_place(E3, 200.0, -30.0)
	_place(MM, 200.0, 60.0)
	await _wait(0.1)
	_check(not bot._want_ability(), "bot: nobody close -> holds it")
	_place(E, 30.0)
	await _wait(0.1)
	if OS.get_environment("DBG") != "":
		print("DBG bot R ", R.global_position, " E ", E.global_position, " ang ", bot._angle_to(E.global_position), " los ", bot._has_los(R.get_sight_position(), E.get_center()), " alive ", E.alive)
	_check(bot._want_ability() and bot._ram_target == E, "bot: enemy 30 m ahead in view -> boosts at it")
	_place(E, 30.0, 0.0)
	E.global_position = R.global_position + R.global_basis.z * 30.0
	await _wait(0.1)
	_check(not bot._want_ability(), "bot: enemy behind -> holds it")
	bot.queue_free()
	R.remove_child(R.get_node("PlayerController"))
	R.is_player = false
	await get_tree().physics_frame

	R.global_position = Vector3(200, 0.2, -200)
	var B := _tank("ram", 1, Vector3(-36, 0.2, 100), -PI * 0.5) # facing +X down a long clear lane
	var live := BotController.new()
	live.name = "Bot"
	live.tank = B
	live.arena = arena
	live.game = game
	live.personality = "capture"
	B.add_child(live)
	E.global_position = Vector3(200, 0.2, 200)
	E2.global_position = Vector3(210, 0.2, 200)
	E3.global_position = Vector3(220, 0.2, 200)
	MM.global_position = Vector3(230, 0.2, 200)
	F.global_position = Vector3(4, 0.2, 100) # a blue target 40 m ahead of the red bot
	B.kit.charge = 1.0
	var started := -1.0
	var moved := 0.0
	var last := B.global_position
	var t := 0.0
	while t < 20.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if started < 0.0 and B.kit.ram_boosting():
			started = t
			last = B.global_position
		if OS.get_environment("DBG") != "" and int(t * 60.0) % 20 == 0:
			print("DBG live t=%.1f B %s F %s v %.1f boost %s tgt %s thr %.2f st %.2f" % [t, B.global_position, F.global_position, B.current_speed, B.kit.ram_boosting(), live._ram_target, B.intent.throttle, B.intent.steer])
		if started >= 0.0 and B.kit.ram_boosting():
			moved += B.global_position.distance_to(last)
			last = B.global_position
		if started >= 0.0 and not B.kit.ram_boosting():
			break
	_check(started >= 0.0 and B.kit.rm_uses >= 1, "live bot boosted (%.1f s in)" % started)
	_check(moved > 15.0, "live bot kept moving while boosting (%.1f m)" % moved)
	_check(B.kit.rm_blasts >= 1, "live bot drove into the enemy: Explosive contact (%d, ends %s)" % [B.kit.rm_blasts, B.kit.rm_ends])

	print("RAM TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)
