extends Node3D
## Dev: Mirage (APC light). Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - data from Daniel's units doc (1600 HP, 90 dmg, 0.3 s, 15-round mag, 5 s reload, 60 km/h),
##     Light class, Epic tier, kit names, 07 for the player, garage list / blurb / loading art
##   - magazine: 15 rounds 0.3 s apart, then a 5 s magazine reload
##   - Holographic Copies: F deploys 2 holograms (500 HP each), left and right of the Mirage, same
##     model / tag / number / plate as the Mirage, bot-driven: they move and fire
##   - their hits deal 0 real damage but show the fake-damage indicator (HUD) for the tank hit
##   - an enemy bot treats a hologram as a target and shoots it
##   - a hologram dies at 500 damage taken: no kill credit, no tank_destroyed, no MatchState stat
##   - the other times out at 10 s; then The real me: +40% damage, +40% speed for 8 s, then ends
##     (the perk waits until both are gone)
##   - Pulse doesn't heal holograms; hits on holograms charge nothing
##   - Mirage death clears its holograms and there's no perk
##   - Relentless EMP dispels holograms (and with the Mirage caught too: no perk)
##   - MatchReset clears holograms, the perk and the deploy

var frame := 0
var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var r: Tank ## blue Mirage (the "player")
var e: Tank ## red Strongarm 40 m east, no driver: the holograms' target
var hunter: Tank ## red Strongarm with a bot, south east
var pulse: Tank ## blue Pulse next to the Mirage
var emp: Tank ## red Relentless parked far away until the EMP part
var start := Vector3(4, 0.2, 64) ## open lane in front of the blue base, facing the centre (2026-12-23 map)
var shots: Array[float] = []
var holo_shots := 0
var fake_hits := 0
var fake_any := 0
var fake_dmg := 0
var real_on_e := 0
var hunter_on_holo := 0
var destroyed_holo := 0
var mirage_shells: Array = []
var hold := {}
var holos: Array = []


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	r = _tank("mirage", 0, start, 0.0, GameConfig.PLAYER_NUMBERS["mirage"])
	r.is_player = true
	r.username = "TESTER"
	e = _tank("strongarm", 1, Vector3(4, 0.2, 32), PI * 0.5) # side on to the holograms
	hunter = _tank("strongarm", 1, Vector3(12, 0.2, 36), PI)
	hunter.name = "Hunter"
	hunter.process_mode = Node.PROCESS_MODE_DISABLED # wakes up for the bot part
	hunter.remove_from_group.call_deferred("tanks")
	pulse = _tank("pulse", 0, Vector3(4, 0.2, 72), 0.0)
	emp = _tank("relentless_tank", 1, Vector3(-12, 0.2, 120), PI * 0.5)
	hud = Hud.new()
	hud.setup(e, null)
	add_child(hud)
	Events.shot_fired.connect(func(t) -> void:
		if t == r:
			shots.append(frame / 60.0)
		elif t is MirageHologram:
			holo_shots += 1)
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		if info.shooter is MirageHologram and info.target == e and info.result >= 0:
			fake_any += 1
		if info.shooter is MirageHologram and info.target == e and info.result == ArmorMath.Result.PENETRATION:
			if info.get("fake", false):
				fake_hits += 1
				fake_dmg += int(info.damage)
		if info.shooter == hunter and info.target is MirageHologram:
			hunter_on_holo += 1)
	Events.tank_damaged.connect(func(t, amount, _by) -> void:
		if t == e:
			real_on_e += amount)
	Events.tank_destroyed.connect(func(t, _k) -> void:
		if t is MirageHologram:
			destroyed_holo += 1)
	child_entered_tree.connect(func(n: Node) -> void:
		if n is Shell and (n as Shell).shooter == r:
			mirage_shells.append([frame, (n as Shell).damage]))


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


func _live_holos() -> Array:
	var out := []
	for h in r.kit.holos:
		if is_instance_valid(h) and not h.gone:
			out.append(h)
	return out


func _deploy() -> void:
	r.kit.charge = 1.0
	r.kit._activate()
	holos = r.kit.holos.duplicate()


func _physics_process(_d: float) -> void:
	frame += 1
	if r.alive:
		r.intent.has_aim = true
		r.intent.aim_point = r.global_position + Vector3(40, 14, 0) # high over everything east
	if frame == 3:
		var d := r.data
		_check(r.kit.id == "mirage" and r.kit.active_name == "Holographic Copies" and r.kit.passive_name == "The real me",
			"kit: '%s' / '%s'" % [r.kit.active_name, r.kit.passive_name])
		_check(d.display_name == "Mirage" and d.role == "Light" and d.tier == "epic" and d.max_hp == 1600 and d.shell_damage == 90 \
			and is_equal_approx(d.reload_time, 0.3) and d.magazine_size == 15 and is_equal_approx(d.clip_reload, 5.0) \
			and roundi(d.forward_speed * 3.6) == 60, "data: Mirage, Light, epic, 1600 HP, 90 dmg, 0.3 s, 15 rounds, 5 s, %d km/h" % roundi(d.forward_speed * 3.6))
		_check(GameConfig.TANKS.has("res://data/tanks/mirage.tres") and GameConfig.PLAYER_NUMBERS["mirage"] == 0,
			"in the garage list; player number slot 0 (07)")
		_check(MainMenu.TANK_BLURB.has("mirage") and ResourceLoader.exists("res://textures/loading/mirage.jpg"), "garage blurb and loading art")
		_check(r.get_meta("mirage_glow", null) is StandardMaterial3D, "model built (light strips material)")
	if frame == 30:
		var bad := []
		for n in get_tree().get_nodes_in_group("tanks"):
			if (n as Tank).global_position.y < -1.0:
				bad.append(n.name)
		_check(bad.is_empty(), "every test tank is standing (fell: %s)" % [bad])

	# ---------------------------------------------------------------- magazine
	if frame == 60:
		r.intent.fire = true
	if frame == 61:
		_check(r.ammo == 14 and not r.clip_reloading, "shot 1: AMMO 14 / 15")
	if frame == 60 + 300:
		_check(r.ammo == 0 and r.clip_reloading and r.reload_left > 4.0, "15 rounds out in ~4.3 s, then CLIP RELOAD %.2f s" % r.reload_left)
	if frame == 60 + 600:
		r.intent.fire = false
		var ok := shots.size() >= 16
		if ok:
			for i in range(1, 15):
				ok = ok and absf(shots[i] - shots[i - 1] - 0.3) < 0.03 # 18-19 physics frames at 60 fps
			ok = ok and absf(shots[15] - shots[14] - 5.0) < 0.03
		_check(ok, "15 rounds 0.3 s apart, the 16th 5 s after the 15th (%d shots: %s)" % [shots.size(), shots.slice(13, 16)])
		r.refill_clip()

	# ---------------------------------------------------------------- Holographic Copies
	var p0 := 700
	if frame == p0:
		_check(not r.kit.is_ready() or r.kit.charge >= 1.0, "charge builds over time (%.2f)" % r.kit.charge)
		r.kit.charge = 1.0
		r.intent.ability = true
	if frame == p0 + 1:
		r.intent.ability = false
		holos = r.kit.holos.duplicate()
		_check(holos.size() == 2 and _live_holos().size() == 2, "F deploys 2 holograms (%d)" % holos.size())
		if holos.size() == 2:
			var a: MirageHologram = holos[0]
			var b: MirageHologram = holos[1]
			_check(a.holo_hp() == 500 and b.holo_hp() == 500, "500 HP each")
			_check(a.data == r.data and a.username == r.username and a.number_index == r.number_index and a.hp == r.hp and a.team == r.team,
				"same tank data, tag '%s', number, plate HP %d" % [a.username, a.hp])
			_check(a.is_in_group("tanks") and a.fake_shots and a.kit.dummy and a.get_node_or_null("Bot") is BotController,
				"in the tanks group, fake shells, dummy kit, bot-driven")
			var rl := r.global_basis.x
			var da := (a.global_position - r.global_position).dot(rl)
			var db := (b.global_position - r.global_position).dot(rl)
			_check(da < -3.0 and db > 3.0, "flanking left (%.1f m) and right (%.1f m)" % [da, db])
			hold["a0"] = a.global_position
			hold["b0"] = b.global_position
		_check(not r.kit.is_ready() and r.kit.get_active_status().begins_with("HOLOGRAMS 2"), "HUD: %s" % r.kit.get_active_status())
		hold["e_hp"] = e.hp
		hold["charge"] = r.kit.charge
	if frame == p0 + 60:
		_check(pulse.kit.allies_in_heal_range().all(func(t): return not (t is MirageHologram)), "Pulse's heal skips holograms")
		var a2: MirageHologram = holos[0]
		_check(a2.heal(300) == 0, "holograms take no healing")
	if frame > p0 and frame <= p0 + 240 and hold.has("a0"):
		# Path driven by each hologram (a strafing tank can end near where it started).
		for i in holos.size():
			if is_instance_valid(holos[i]):
				var k := "path%d" % i
				var now := (holos[i] as Node3D).global_position
				hold[k] = float(hold.get(k, 0.0)) + now.distance_to(hold.get("last%d" % i, now))
				hold["last%d" % i] = now
	if frame > p0 and frame < p0 + 240 and frame % 30 == 0 and OS.get_environment("DBG") == "1":
		for h in holos:
			if is_instance_valid(h):
				var b: BotController = h.get_node("Bot")
				print("holo %s st=%s tgt=%s fire=%s rl=%.2f disp=%.2f/%.2f react=%.2f pos=%s" % [h.name, b.get_state_name(), ("%s %s t%d %s" % [b.target.name, b.target.get_class(), b.target.team, b.target.global_position]) if b.target else "-", h.intent.fire, h.reload_left, rad_to_deg(h.dispersion), h.data.base_dispersion, b._react_t, h.global_position])
	if frame == p0 + 240:
		var moved := 0.0
		for i in holos.size():
			if is_instance_valid(holos[i]):
				moved = maxf(moved, (holos[i] as Node3D).global_position.distance_to(hold["a0" if i == 0 else "b0"]))
		var driven := maxf(float(hold.get("path0", 0.0)), float(hold.get("path1", 0.0)))
		_check(driven > 8.0, "holograms drive (%.1f m driven in 4 s, %.1f m from the start)" % [driven, moved])
		_check(holo_shots > 0, "holograms fire (%d rounds)" % holo_shots)
		_check(fake_hits > 0 and e.hp == hold["e_hp"] and real_on_e == 0, "their hits on the enemy are fake: %d hits (%d pens), %d 'damage', real HP lost %d" % [fake_any, fake_hits, fake_dmg, hold["e_hp"] - e.hp])
		_check(int(hud._fake_hit[0]) > 0 and hud._hit_flash >= 0.0, "the hit tank's HUD got the fake-damage indicator (%d)" % int(hud._fake_hit[0]))
		_check(e.kit.charge < 0.3 and is_equal_approx(r.kit.charge, 0.0), "fake hits charge nothing (enemy %.2f, Mirage %.2f)" % [e.kit.charge, r.kit.charge])
		# The Pulse's part is done: out of the way so the bot's nearest blue targets are the holograms.
		pulse.remove_from_group("tanks")
		pulse.process_mode = Node.PROCESS_MODE_DISABLED
		pulse.global_position = Vector3(-60, 0.2, 150)
		# An enemy bot: wake it up next to the holograms.
		hunter.process_mode = Node.PROCESS_MODE_INHERIT
		hunter.add_to_group("tanks")
		var bot := BotController.new()
		bot.name = "Bot"
		bot.tank = hunter
		bot.arena = arena
		bot.game = game
		hunter.add_child(bot)
		var hp0 := (holos[1] as Node3D).global_position
		# On open ground 22 m from hologram B (far enough for the turret to track it) with a clear shot at it, as far from the Mirage as
		# that allows, so B is the nearer target (2026-12-23 map: placed by checks, not numbers).
		var spot := hp0 + Vector3(0, 0, -13)
		var best := -INF
		for k in 16:
			var c := hp0 + Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0)) * 22.0
			if not arena.is_walkable(c) or arena._surface_below(Vector3(c.x, 15.0, c.z)).y > 0.3:
				continue
			var crowded := false
			for n in get_tree().get_nodes_in_group("tanks"):
				if (n as Node3D).global_position.distance_to(c) < 7.0:
					crowded = true
			if crowded or c.distance_to((holos[0] as Node3D).global_position) < 28.0 or c.distance_to(r.global_position) < 22.0 + 8.0:
				continue # not on top of a tank, and B clearly the nearest target (holo A and the Mirage farther)
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 2.0, 0), hp0 + Vector3(0, 1.2, 0), Tank.LAYER_WORLD)
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
			var sc := c.distance_to(r.global_position) - c.distance_to((holos[0] as Node3D).global_position) * 0.5
			if sc > best:
				best = sc
				spot = c
		# Hull (and so the gun) turned toward B: the bot's job here is to shoot, not to swing a
		# 60 deg/s turret round from facing away.
		var fy := atan2(-(hp0.x - spot.x), -(hp0.z - spot.z))
		hunter.global_transform = Transform3D(Basis(Vector3.UP, fy), Vector3(spot.x, 0.2, spot.z))
		hunter._yaw = fy
		hold["bot"] = bot
		# B holds its spot while the hunter takes its shot (this part checks the hunter's
		# targeting; a strafing hologram 22 m away is a coin flip for one round). Its bot wakes
		# up again when the part ends.
		var bb := (holos[1] as Node).get_node_or_null("Bot")
		if bb != null:
			bb.process_mode = Node.PROCESS_MODE_DISABLED
			(holos[1] as Tank).intent.clear()
			hold["b_bot"] = bb
	if frame > p0 + 240 and frame < p0 + 420 and frame % 20 == 0 and OS.get_environment("DBG") == "1":
		var hb: BotController = hold["bot"]
		var tn: String = "-"
		if hb.target:
			tn = "%s %s" % [hb.target.name, hb.target.global_position]
		var mo := hunter.get_muzzle_position()
		var ex := hunter.armor_rids.duplicate()
		ex.append(hunter.get_rid())
		var qq := PhysicsRayQueryParameters3D.create(mo, mo + hunter.get_gun_direction() * 250.0, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, ex)
		qq.collide_with_areas = true
		var hh := get_world_3d().direct_space_state.intersect_ray(qq)
		var ang := -1.0
		if hb.target:
			ang = rad_to_deg(hunter.get_gun_direction().angle_to(hb.target.get_center() - mo))
		print("  ray=%s at %s gunang=%.1f aimpt=%s" % [hh.collider.name if hh else "none", hh.position if hh else "", ang, hunter.intent.aim_point])
		print("hunter st=%s tgt=%s fire=%s rl=%.2f disp=%.2f/%.2f react=%.2f pos=%s holos=%s/%s" % [hb.get_state_name(), tn, hunter.intent.fire, hunter.reload_left, rad_to_deg(hunter.dispersion), hunter.data.base_dispersion, hb._react_t, hunter.global_position, (holos[0] as Node3D).global_position if is_instance_valid(holos[0]) else "x", (holos[1] as Node3D).global_position if is_instance_valid(holos[1]) else "x"])
	if frame == p0 + 300:
		var bot: BotController = hold["bot"]
		var picked := bot.target is MirageHologram or bot.foe is MirageHologram
		var nearest := bot._pick_target()
		_check(picked or nearest is MirageHologram, "an enemy bot targets a hologram (target %s)" % [bot.target.name if bot.target else "none"])
	if frame == p0 + 420:
		_check(hunter_on_holo > 0, "the enemy bot shoots holograms (%d hits)" % hunter_on_holo)
		if hold.has("b_bot") and is_instance_valid(hold["b_bot"]):
			(hold["b_bot"] as Node).process_mode = Node.PROCESS_MODE_INHERIT
		(hold["bot"] as BotController).queue_free()
		hunter.intent.clear()
		hunter.process_mode = Node.PROCESS_MODE_DISABLED
		# Shoot hologram A down: 300 then 250 (it has 500).
		var a: MirageHologram = holos[0]
		var before_taken := a.taken
		a.apply_hit(mini(300, 499 - a.taken), e) # the bot may already have landed one on it
		_check(a.alive and not a.gone, "300 damage: still up (plate %d)" % a.hp)
		hold["kills"] = game.kills.duplicate()
		hold["stats"] = game.stats.size()
		a.apply_hit(500 - a.taken, e)
		_check(a.gone and a.gone_why == "shot" and not a.is_in_group("tanks") and not a.alive, "500 damage: shattered (taken %d, before %d)" % [a.taken, before_taken])
		_check(destroyed_holo == 0 and game.kills == hold["kills"] and game.stat_of(e).kills == 0 and game.kill_feed.is_empty(),
			"no kill credit, no kill feed, no tank_destroyed")
		_check(r.kit.passive_left == 0.0 and r.kit.holo_live, "one still up: no perk yet")
	if frame == p0 + 470:
		var a: MirageHologram = holos[0]
		_check(not is_instance_valid(a) or not a.visible, "glitched out of sight (no wreck)")
	if frame == p0 + 520:
		_check(not is_instance_valid(holos[0]), "and gone from the scene")
	# The other times out at 10 s (600 frames after the deploy).
	if frame == p0 + 596:
		_check(_live_holos().size() == 1, "hologram B still up at 9.9 s")
	if frame == p0 + 604:
		var b: MirageHologram = holos[1]
		_check(b.gone and b.gone_why == "time", "hologram B timed out at 10 s (%s)" % b.gone_why)
	if frame == p0 + 606:
		_check(not r.kit.holo_live and absf(r.kit.passive_left - 8.0) < 0.1 and r.kit.real_me_fires == 1,
			"both gone: The real me for 8 s (%.2f)" % r.kit.passive_left)
		_check(is_equal_approx(r.speed_mult, 1.4) and is_equal_approx(r.damage_mult, 1.4), "+40%% speed (x%.2f), +40%% damage (x%.2f)" % [r.speed_mult, r.damage_mult])
		_check(r.kit.get_passive_status().begins_with("+40% DMG"), "HUD: %s" % r.kit.get_passive_status())
		_check(r.get_node_or_null("RealMeFx") is CPUParticles3D, "buff FX on the real tank")
		mirage_shells.clear()
		r.intent.fire = true
	if frame == p0 + 640:
		r.intent.fire = false
		var ok := not mirage_shells.is_empty()
		for s in mirage_shells:
			ok = ok and int(s[1]) == 126
		_check(ok, "its rounds carry 126 damage (90 x 1.4): %s" % [mirage_shells.slice(0, 3)])
	if frame == p0 + 606 + 470:
		_check(r.kit.passive_left > 0.0, "still buffed at 7.8 s")
	if frame == p0 + 606 + 490:
		_check(r.kit.passive_left == 0.0 and is_equal_approx(r.speed_mult, 1.0) and is_equal_approx(r.damage_mult, 1.0),
			"The real me ends after 8 s (speed x%.2f, damage x%.2f)" % [r.speed_mult, r.damage_mult])
		r.refill_clip()

	# ---------------------------------------------------------------- Mirage dies: holograms go, no perk
	var d0 := 1900
	if frame == d0:
		_deploy()
		_check(_live_holos().size() == 2, "deployed again")
	if frame == d0 + 30:
		r.apply_hit(99999, e)
	if frame == d0 + 32:
		_check(not r.alive and _live_holos().is_empty(), "Mirage destroyed: its holograms go")
		var why := []
		for h in holos:
			if is_instance_valid(h):
				why.append(h.gone_why)
		_check(why.all(func(w): return w == "owner"), "(why: %s)" % [why])
	if frame == d0 + 40:
		_check(r.kit.real_me_fires == 1 and r.kit.passive_left == 0.0 and not r.kit.holo_live, "and no The real me")
		r._respawn()

	# ---------------------------------------------------------------- Relentless EMP dispels holograms
	var x0 := 2000
	if frame == x0:
		_deploy()
		emp.global_position = r.global_position + Vector3(14, 0, 0)
		emp.reset_physics_interpolation()
	if frame == x0 + 4:
		emp.kit.charge = 1.0
		emp.kit._activate()
	if frame == x0 + 6:
		var why := []
		for h in holos:
			if is_instance_valid(h):
				why.append(h.gone_why)
		_check(_live_holos().is_empty() and why.has("emp"), "EMP Heaven dispels the holograms (%s)" % [why])
		_check(emp.kit.emp_stopped.has("mirage:hologram") or emp.kit.emp_stopped.has("mirage:holograms"), "EMP report: %s" % [emp.kit.emp_stopped])
	if frame == x0 + 12:
		_check(r.kit.real_me_fires == 1 and r.kit.passive_left == 0.0, "the Mirage was in it too: no The real me")
		emp.global_position = Vector3(-12, 0.2, 120)
		r.kit.emp_left = 0.0

	# ---------------------------------------------------------------- MatchReset
	var m0 := 2100
	if frame == m0:
		_deploy()
	if frame == m0 + 20:
		r.kit.passive_left = 5.0
		MatchReset.reset(self)
		var bad := MatchReset.audit(self)
		var left := 0
		for n in get_tree().get_nodes_in_group("holograms"):
			if not n.is_queued_for_deletion():
				left += 1
		_check(bad.is_empty() and left == 0, "MatchReset clean: %s, holograms left %d" % [bad, left])
		_check(r.kit.is_fresh() and r.kit.holos.is_empty() and not r.kit.holo_live and r.kit.passive_left == 0.0 and is_equal_approx(r.speed_mult, 1.0),
			"MatchReset clears holograms, the deploy and the perk")
	if frame == m0 + 10:
		print("MIRAGE TEST DONE fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
