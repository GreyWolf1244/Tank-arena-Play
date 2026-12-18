extends Node3D
## Dev: Mimic (Assault / Adaptive, Legendary): Adaptability and Evolution. Headless
## (--fixed-fps 60), prints PASS/FAIL lines and quits 1 on any failure:
##   - data from Daniel's doc (1600 HP, 170 dmg, 2.5 s reload, 65 km/h), kit names, quote, blurbs,
##     tank list, number 3, progression (lane A behind the Titan), every tank has a role_class
##   - charge: over time only (25 s), hits add nothing, nothing builds while it runs
##   - nobody has hit it: adapts Medium (+25% speed, +25% armour), lime, panels flip and back
##   - each class from a real hit: Light +50% speed, Heavy +75% max HP (+HP now, slow heal,
##     taken back in proportion, never kills), Assault reload / 1.2, Support 7%/s capped at max
##   - a Mirage hologram counts as its owner; own team's hits don't count
##   - Evolution: 6, 7.5, 9 ... capped at 15; carries over a death, MatchReset resets it
##   - EMP ends it like the other Power Plays (reported, drained, EMP'D lockout)
##   - online: a passive kit follows the host's state (class, timer, max HP)
##   - bots: want it when hurt and recently hit; a live bot Mimic fires it and keeps moving

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var M: Tank ## blue Mimic (player)
var W: Tank ## red Wasp (light)
var V: Tank ## red Vehement (heavy)
var H: Tank ## red HAMR-9 (assault)
var P: Tank ## red Pulse (support)
var F: Tank ## blue Strongarm (friend)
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
	M = _tank("mimic", 0, start, 0.0, GameConfig.PLAYER_NUMBERS["mimic"])
	M.is_player = true
	M.username = "TESTER"
	var pc := Node.new()
	pc.name = "PlayerController"
	M.add_child(pc)
	W = _tank("wasp", 1, Vector3(60, 0.2, -60), 0.0)
	V = _tank("vehement", 1, Vector3(70, 0.2, -60), 0.0)
	H = _tank("hamr-9", 1, Vector3(80, 0.2, -60), 0.0)
	P = _tank("pulse", 1, Vector3(90, 0.2, -60), 0.0)
	F = _tank("strongarm", 0, start + Vector3(12, 0, 8), 0.0)
	hud = Hud.new()
	hud.setup(M, null)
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


## A real enemy shell report on the Mimic (a bounce: no damage, still an attack).
func _bounce(from: Tank) -> void:
	Events.shell_hit.emit({"shooter": from, "target": M, "zone": "hull_front", "position": M.get_center(),
		"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})


func _fire() -> void:
	M.kit.charge = 1.0
	M.intent.ability = true
	await _wait(0.05)
	M.intent.ability = false


func _armor_ratio() -> float:
	for z in M.armor_zones:
		if z.base_thickness > 0.0:
			return z.thickness / z.base_thickness
	return 1.0


func _adapt_color() -> Color:
	var mats: Array = M.get_meta("mimic_mats", [])
	return (mats[0] as StandardMaterial3D).albedo_color if not mats.is_empty() else Color.BLACK


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.03 and absf(a.g - b.g) < 0.03 and absf(a.b - b.b) < 0.03


func _panel_out() -> float:
	var e: Dictionary = M.get_meta("mimic_panels", [])[0]
	return absf((e.node as Node3D).position.x - (e.at as Vector3).x)


func _run() -> void:
	await _wait(0.5)
	var d := M.data
	var k := M.kit
	_check(k.id == "mimic" and k.active_name == "Adaptability" and k.passive_name == "Evolution", "kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Mimic" and d.max_hp == 1600 and d.shell_damage == 170 and is_equal_approx(d.reload_time, 2.5) \
		and roundi(d.forward_speed * 3.6) == 65 and d.tier == "legendary" and d.role_class == "assault",
		"data: 1600 HP, 170, 2.5 s, %d km/h, legendary, assault" % roundi(d.forward_speed * 3.6))
	_check(d.quote == "NO tank outmatches me!", "quote")
	_check(GameConfig.TANKS.has("res://data/tanks/mimic.tres") and GameConfig.PLAYER_NUMBERS["mimic"] == 3 and MainMenu.TANK_BLURB.has("mimic") \
		and AbilityKit.SHORT.has("mimic") and Progression.BLURB.has("mimic"), "tank list, number 3, blurbs")
	_check(Progression.LANE_A_MORE == ["titan", "mimic"] and Progression.TREE["titan"].has("mimic") and not "mimic" in Progression.tree_keys(),
		"progression: lane A behind the Titan, not a tree tank")
	var classes := {}
	for p in GameConfig.TANKS:
		var o: TankData = load(p)
		classes[o.key()] = o.role_class
	_check(classes.size() == 18 and classes.values().all(func(c) -> bool: return c in AbilityKit.ADAPT_CLASSES)
		and classes["wasp"] == "light" and classes["titan"] == "heavy" and classes["pulse"] == "support" and classes["hamr-9"] == "assault"
		and classes["strongarm"] == "medium", "every tank has a class: %s" % [classes])
	_check(ResourceLoader.exists("res://textures/loading/mimic.jpg") and ResourceLoader.exists("res://textures/cards/mimic.png") \
		and ResourceLoader.exists("res://textures/ui/collection/mimic.webp") and ResourceLoader.exists("res://textures/ui/collection/icon_mimic.webp"),
		"loading art, card cut-out, collection art + icon")
	_check(M.get_meta("mimic_panels", []).size() == 8 and _panel_out() < 0.01, "eight flip panels, stowed")
	_check(d != load("res://data/tanks/mimic.tres"), "the Mimic drives its own TankData copy")
	_check(k.mm_next == "medium" and k.mm_dur == 6.0 and _near(_adapt_color(), MimicModel.CLASS_COLORS["medium"]), "fresh: next Medium, 6 s, lime")

	# ---------------------------------------------------------------- charge
	k.charge = 0.0
	await _wait(2.5)
	_check(absf(k.charge - 2.5 / 25.0) < 0.02, "charges over 25 s (%.3f after 2.5 s)" % k.charge)
	var c0 := k.charge
	Events.shell_hit.emit({"shooter": M, "target": W, "zone": "hull_side", "position": W.get_center(), "result": ArmorMath.Result.PENETRATION,
		"damage": 400, "effective": 0.0, "angle": 0.0, "overmatch": false, "source": "", "fake": false, "pierce": false})
	_check(absf(k.charge - c0) < 0.005, "hits add no charge (over time only)")

	# ---------------------------------------------------------------- default Medium
	await _fire()
	_check(k.adapting() and k.mm_class == "medium" and absf(k.mm_left - 6.0) < 0.1,
		"nobody hit it: adapts Medium for 6 s (%.2f)" % k.mm_left)
	_check(is_equal_approx(k.mm_dur, 7.5), "Evolution: next one 7.5 s")
	await _wait(0.1)
	_check(is_equal_approx(M.speed_mult, 1.25) and absf(_armor_ratio() - 1.25) < 0.001 and is_equal_approx(M.reload_mult, 1.0),
		"Medium: +25%% speed, +25%% armour (%.2f, %.2f)" % [M.speed_mult, _armor_ratio()])
	var cc := k.charge
	await _wait(0.3)
	_check(k.charge == cc and not k.is_ready(), "no charge while it runs, not ready")
	_check(k.mm_flip > 0.3 and k.mm_flip < 1.0 and _panel_out() > 0.15, "panels mid-flip (%.2f, out %.2f m)" % [k.mm_flip, _panel_out()])
	await _wait(0.4)
	_check(k.mm_flip == 1.0, "panels flipped")
	_check(k.get_active_status().begins_with("MEDIUM"), "status: %s" % k.get_active_status())
	await _wait(5.3)
	_check(not k.adapting() and k.mm_ends.get("time", 0) == 1 and is_equal_approx(M.speed_mult, 1.0) and absf(_armor_ratio() - 1.0) < 0.001,
		"ends after 6 s: speed and armour back (%s)" % [k.mm_ends])
	await _wait(0.7)
	_check(k.mm_flip == 0.0 and _panel_out() < 0.01 and _near(_adapt_color(), MimicModel.CLASS_COLORS["medium"]), "panels flipped back, lime again")

	# ---------------------------------------------------------------- Light
	_bounce(W)
	_check(k.mm_next == "light" and k.get_active_status() == "NEXT: LIGHT", "a Wasp bounce: next Light (%s)" % k.get_active_status())
	_bounce(V)
	M.apply_hit(10, W)
	_check(k.mm_next == "light", "the last attacker wins (Vehement bounce then Wasp damage)")
	await _fire()
	await _wait(0.8)
	_check(k.mm_class == "light" and is_equal_approx(M.speed_mult, 1.5) and absf(_armor_ratio() - 1.0) < 0.001 and absf(k.mm_total - 7.5) < 0.01,
		"Light: +50%% speed, 7.5 s (%.2f, %.1f s)" % [M.speed_mult, k.mm_total])
	_check(_near(_adapt_color(), MimicModel.CLASS_COLORS["light"]), "Light: hex panels cyan")
	k.stop_power_play()
	await _wait(0.7)

	# ---------------------------------------------------------------- Heavy
	M.hp = 1000
	V.global_position = M.global_position + Vector3(0, 0, -40)
	M.apply_hit(100, V) # 900
	_check(k.mm_next == "heavy", "Vehement damage: next Heavy")
	await _fire()
	_check(M.data.max_hp == 2800 and M.hp >= 2100 and M.hp <= 2101, "Heavy: max HP 2800, +1200 HP now (%d / %d)" % [M.hp, M.data.max_hp])
	_check(load("res://data/tanks/mimic.tres").max_hp == 1600, "the shared Mimic data is untouched")
	var h0 := M.hp
	await _wait(2.0)
	_check(M.hp - h0 >= 45 and M.hp - h0 <= 52, "heals slowly: 1.5%% of 1600 a second (+%d in 2 s)" % (M.hp - h0))
	M.hp = 1400
	k.stop_power_play() # (EMP-style end)
	_check(M.data.max_hp == 1600 and M.hp == 800, "Heavy ends: max 1600, HP scaled 1400 -> %d" % M.hp)
	await _fire()
	M.hp = 1
	k.mm_left = 0.02
	await _wait(0.1)
	_check(M.alive and M.hp == 1 and M.data.max_hp == 1600, "Heavy end never kills (hp %d)" % M.hp)
	await _fire()
	M.hp = 2790
	await _wait(1.5)
	_check(M.hp == 2800, "Heavy heal capped at the boosted max (%d)" % M.hp)
	k.stop_power_play()
	_check(M.hp == 1600, "and back to 1600 (%d)" % M.hp)
	await _wait(0.7)

	# ---------------------------------------------------------------- Assault
	_bounce(H)
	await _fire()
	await _wait(0.1)
	_check(k.mm_class == "assault" and absf(M.reload_mult - 1.0 / 1.2) < 0.001 and is_equal_approx(M.speed_mult, 1.0),
		"Assault: reload x%.3f (20%% faster)" % M.reload_mult)
	await _wait(0.6)
	_check(_near(_adapt_color(), MimicModel.CLASS_COLORS["assault"]), "Assault: red")
	k.stop_power_play()
	await _wait(0.7)

	# ---------------------------------------------------------------- Support
	M.hp = 800
	M.apply_hit(10, P) # 790
	await _fire()
	var s0 := M.hp
	await _wait(1.0)
	var got := M.hp - s0
	_check(got >= 108 and got <= 116, "Support: 7%% of 1600 a second (+%d in 1 s)" % got)
	M.hp = 1590
	await _wait(0.5)
	_check(M.hp == 1600 and M.data.max_hp == 1600, "Support heal capped at max HP (%d)" % M.hp)
	await _wait(0.2)
	_check(_near(_adapt_color(), MimicModel.CLASS_COLORS["support"]), "Support: white-gold")
	k.stop_power_play()
	await _wait(0.7)

	# ---------------------------------------------------------------- holograms, own team, other damage
	var holo := MirageHologram.new()
	holo.data = load("res://data/tanks/mirage.tres")
	holo.team = 1
	holo.source = V
	k._mm_note(holo)
	_check(k.mm_next == "heavy", "a hologram counts as its owner's class (owner Vehement -> heavy)")
	holo.free()
	_bounce(F)
	M.apply_hit(5, F)
	_check(k.mm_next == "heavy", "own team's hits don't count")
	Burn.apply(M, W)
	await _wait(1.1)
	_check(k.mm_next == "light", "burn damage counts as the tank that set it (Wasp -> light)")
	await _wait(3.0) # the burn runs out
	M.hp = 1600

	# ---------------------------------------------------------------- Evolution
	k.mm_dur = AbilityKit.MIMIC_BASE_TIME
	var durs: Array = []
	for i in 8:
		await _fire()
		durs.append(snappedf(k.mm_total, 0.1))
		k.stop_power_play()
		k.emp_left = 0.0
	_check(durs == [6.0, 7.5, 9.0, 10.5, 12.0, 13.5, 15.0, 15.0], "Evolution: %s" % [durs])
	_check(k.get_passive_status().contains("MAX"), "perk status: %s" % k.get_passive_status())
	await _wait(0.7)

	# ---------------------------------------------------------------- EMP
	k.mm_dur = 9.0
	_bounce(V)
	await _fire()
	await _wait(0.5)
	k.charge = 0.5
	var what := k.emp_hit(H)
	_check(what == "adapt:heavy" and not k.adapting() and k.mm_ends.get("emp", 0) >= 1 and M.data.max_hp == 1600, "EMP ends it (%s), max HP back" % what)
	_check(k.emp_left > 0.0 and absf(k.charge - (0.5 - AbilityKit.EMP_DRAIN)) < 0.01,
		"EMP'D: drained and locked out like the others (charge %.2f)" % k.charge)
	k.charge = 1.0
	_check(not k.is_ready(), "not ready while EMP'D")
	k.emp_left = 0.0
	k._emp_hold_charge = 1.0
	await _wait(0.8)
	_check(k.mm_flip == 0.0 and is_equal_approx(M.speed_mult, 1.0), "panels back after the EMP")

	# ---------------------------------------------------------------- death, respawn, reset
	_bounce(V)
	await _fire()
	_check(M.data.max_hp == 2800, "Heavy on")
	var dur_before := k.mm_dur
	M.apply_hit(9000, V)
	await _wait(0.1)
	_check(not M.alive and M.data.max_hp == 1600 and not k.adapting() and k.mm_flip == 0.0 and k.mm_ends.get("death", 0) == 1,
		"death: boost off, max HP back, panels stowed")
	M._respawn()
	await _wait(0.2)
	_check(M.hp == 1600 and is_equal_approx(k.mm_dur, dur_before) and k.mm_next == "heavy" and _near(_adapt_color(), MimicModel.CLASS_COLORS["medium"]),
		"respawn: 1600 HP, Evolution (%.1f s) and last attacker carried, lime" % k.mm_dur)
	await _fire()
	await _wait(0.3)
	M.reset_for_match()
	k.reset_all()
	_check(k.is_fresh() and M.data.max_hp == 1600 and k.mm_dur == 6.0 and k.mm_next == "medium" and _panel_out() < 0.01,
		"MatchReset: fresh (6 s, Medium, panels in)")

	# ---------------------------------------------------------------- online client view
	var C := _tank("mimic", 1, Vector3(-80, 0.2, 40), 0.0)
	C.kit.net_passive = true
	C.kit.mm_net_state(true, 8.0, AbilityKit.class_index("heavy"), 2800)
	await _wait(0.8)
	_check(C.kit.adapting() and C.kit.mm_class == "heavy" and C.data.max_hp == 2800 and C.kit.mm_flip == 1.0
		and _near((C.get_meta("mimic_mats")[0] as StandardMaterial3D).albedo_color, MimicModel.CLASS_COLORS["heavy"]),
		"client: host's Heavy shows (orange, flipped, max 2800)")
	C.kit.mm_net_state(false, 0.0, -1, 0)
	await _wait(0.8)
	_check(not C.kit.adapting() and C.data.max_hp == 1600 and C.kit.mm_flip == 0.0, "client: back when the host says it ended")
	C.queue_free()

	# ---------------------------------------------------------------- bots
	var bot := BotController.new()
	bot.tank = M
	bot.arena = arena
	bot.process_mode = Node.PROCESS_MODE_DISABLED
	M.add_child(bot)
	await get_tree().physics_frame
	bot.target = V
	bot.foe = V
	M.hp = 1600
	k.hit_taken_t = k._clock
	_check(not bot._want_ability(), "bot: hit but healthy -> holds it")
	M.hp = 1000
	_check(bot._want_ability(), "bot: hit and under 70% -> adapts")
	k.hit_taken_t = -99.0
	_check(not bot._want_ability(), "bot: not hit lately, 62% -> holds it")
	M.hp = 400
	_check(bot._want_ability(), "bot: under 35% with a target -> adapts")
	M.hp = 1600
	bot.queue_free()
	M.remove_child(M.get_node("PlayerController"))
	M.is_player = false
	await get_tree().physics_frame

	var B := _tank("mimic", 1, Vector3(-60, 0.2, 20), 0.0)
	var live := BotController.new()
	live.name = "Bot"
	live.tank = B
	live.arena = arena
	live.game = game
	live.personality = "capture"
	B.add_child(live)
	await _wait(0.3)
	B.kit.charge = 1.0
	B.hp = 900
	M.global_position = Vector3(-60, 0.2, -25)
	var started := -1.0
	var moved := 0.0
	var last := B.global_position
	var t := 0.0
	while t < 20.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if int(t * 60.0) % 30 == 0:
			Events.shell_hit.emit({"shooter": M, "target": B, "zone": "hull_front", "position": B.get_center(),
				"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "effective": 0.0, "angle": 0.0, "overmatch": false, "source": ""})
		if started < 0.0 and B.kit.adapting():
			started = t
			last = B.global_position
		if started >= 0.0 and B.kit.adapting():
			moved += B.global_position.distance_to(last)
			last = B.global_position
		if started >= 0.0 and not B.kit.adapting():
			break
	_check(started >= 0.0 and B.kit.mm_uses >= 1, "live bot adapted (%.1f s in, %s)" % [started, B.kit.mm_ends])
	_check(moved > 8.0, "live bot kept moving while adapted (%.1f m)" % moved)

	print("MIMIC TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)
