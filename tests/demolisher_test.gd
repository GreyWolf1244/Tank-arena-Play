extends Node3D
## Dev: Demolisher (Assault, Legendary), Missile rain, Burning sensation, and ramming damage.
## Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - data from Daniel's units doc (1700 HP, 200 dmg, 2.5 s reload, 55 km/h), kit names, quote,
##     garage / collection / offer blurbs, in the tank list and the tree (after Vehement)
##   - Missile rain: charges over time (28 s) and with pen hits; F starts the bomb-bay intro
##     (player): invulnerable at once, bay camera current, lead held; after 3 s the lead flies with
##     its own camera, 8 swarm missiles out; control lost after 3 s; the lead hits, the swarm dives
##     on the impact, everything ends, invulnerable off
##   - bot Demolisher: no intro, lead + swarm straight away
##   - Burning sensation: 3 pens on a target -> Burn II (7%/s for 3 s); bounces add less
##   - ramming: a Vehement at speed into a Wasp hurts it a lot; a slow Wasp into a Vehement barely

var fails := 0
var arena: Arena
var game: MatchState
var hud: Hud
var P: Tank ## blue Demolisher (player)
var W: Tank ## red Wasp: target / burn victim
var V: Tank ## red Vehement (ram test)
var B: Tank ## red Demolisher bot
var start := Vector3(-36, 0.2, 100)
var r_impact := Vector3.ZERO


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	P = _tank("demolisher", 0, start, -PI * 0.5, GameConfig.PLAYER_NUMBERS["demolisher"])
	P.is_player = true
	P.username = "TESTER"
	var pc := Node.new() # stands in for the PlayerController (the kit checks the name)
	pc.name = "PlayerController"
	P.add_child(pc)
	W = _tank("wasp", 1, Vector3(-36, 0.2, 60), 0.0)
	V = _tank("vehement", 1, Vector3(-90, 0.2, 40), 0.0)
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


func _hit(target: Tank, dmg: int, pen := true) -> void:
	Events.shell_hit.emit({"shooter": P, "target": target, "zone": "hull_side", "position": target.get_center(),
		"result": ArmorMath.Result.PENETRATION if pen else ArmorMath.Result.NO_PENETRATION, "damage": dmg if pen else 0,
		"effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": "", "overcharged": false, "electric": false, "fake": false, "pierce": false})


func _run() -> void:
	await _wait(0.5)
	var d := P.data
	var k := P.kit
	_check(k.id == "demolisher" and k.active_name == "Missile rain" and k.passive_name == "Burning sensation", "kit: '%s' / '%s'" % [k.active_name, k.passive_name])
	_check(d.display_name == "Demolisher" and d.role == "Assault" and d.max_hp == 1700 and d.shell_damage == 200 \
		and is_equal_approx(d.reload_time, 2.5) and roundi(d.forward_speed * 3.6) == 55,
		"data: 1700 HP, 200, 2.5 s, %d km/h" % roundi(d.forward_speed * 3.6))
	_check(d.quote == "Go boom, go win", "quote")
	_check(GameConfig.TANKS.has("res://data/tanks/demolisher.tres") and MainMenu.TANK_BLURB.has("demolisher") \
		and AbilityKit.SHORT.has("demolisher") and Progression.BLURB.has("demolisher") and Progression.BRANCH[1] == "demolisher",
		"tank list, blurbs, branch B")
	_check(P.global_position.y > -1.0, "standing")

	# ---------------------------------------------------------------- Burning sensation
	_hit(W, 200)
	_hit(W, 0, false)
	_check(absf(W.fire_charge - 50.0) < 0.1, "a pen adds 35 and a bounce 15 (%.0f)" % W.fire_charge)
	_hit(W, 200)
	_check(not Burn.is_burning(W) and W.fire_charge > 80.0, "85: not burning yet")
	_hit(W, 200)
	var b := W.get_node_or_null(Burn.NODE_NAME) as Burn
	_check(b != null and Burn.is_burning(W) and is_equal_approx(b.rate, 0.07) and is_equal_approx(b.left, 3.0) and W.fire_charge == 0.0,
		"100 -> Burn II (7%%/s, 3 s), charge cleared")
	var hp0 := W.hp
	await _wait(3.3)
	var lost := hp0 - W.hp
	_check(absf(lost - 1300 * 0.07 * 3.0) < 15.0, "Burn II took %d of 1300 (~273)" % lost)
	W.hp = W.data.max_hp

	# ---------------------------------------------------------------- charge
	k.charge = 0.0
	await _wait(2.8)
	_check(absf(k.charge - 0.1) < 0.012, "charges over time: 2.8 s -> %.3f (28 s)" % k.charge)
	var c0 := k.charge
	_hit(W, 200)
	_check(absf(k.charge - c0 - 0.2) < 0.01, "a 200 pen adds 20%% (%.3f)" % (k.charge - c0))
	W.fire_charge = 0.0

	# ---------------------------------------------------------------- Missile rain (player)
	k.charge = 1.0
	P.intent.aim_point = W.get_center()
	P.intent.has_aim = true
	P.intent.ability = true
	await get_tree().physics_frame
	P.intent.ability = false
	await get_tree().physics_frame
	var r := k.rain
	k.guiding.exploded.connect(func() -> void: r_impact = k.guiding.last_pos)
	_check(r != null and k.rain_intro() and k.in_missile_view() and not k.is_guiding(), "F: bomb-bay intro running")
	_check(P.invulnerable and k.charge == 0.0, "invulnerable at once, charge spent")
	_check(get_viewport().get_camera_3d() == r._cam, "the bay camera is live")
	var hp1 := P.hp
	P.apply_hit(500, W)
	_check(P.hp == hp1, "hits do nothing while it runs")
	var w_hp := W.hp
	await _wait(1.0)
	_check(r._doors[0].position.x < -0.85, "doors opening at 1.0 s (%.2f)" % r._doors[0].position.x)
	await _wait(2.2)
	_check(not k.rain_intro() and k.is_guiding() and not k.guiding.held, "after 3 s: flying the point missile")
	_check(get_viewport().get_camera_3d() == k.guiding._cam, "the missile camera is live")
	_check(r.swarm.size() == 8 and r.swarm_alive() == 8, "8 swarm missiles out (%d)" % r.swarm_alive())
	_check(k.guiding.in_control(), "in control")
	await _wait(3.2)
	_check(not k.is_guiding() or not k.guiding.in_control(), "control lost after 3 s")
	var t := 0.0
	while is_instance_valid(r) and not r.is_queued_for_deletion() and t < 20.0:
		await _wait(0.25)
		t += 0.25
	_check(not is_instance_valid(r) or r.is_queued_for_deletion(), "Missile rain over (%.1f s after control ended)" % t)
	await get_tree().physics_frame
	_check(not P.invulnerable and not k.rain_live() and not k.in_missile_view(), "invulnerable off, back on the tank")
	print("INFO impact %s wasp %s" % [r_impact, W.get_center()])
	print("INFO wasp took %d from the rain" % (w_hp - W.hp))
	_check(k.charge < 0.2, "charge didn't build while it ran (%.2f)" % k.charge)

	# ---------------------------------------------------------------- bot Demolisher
	W.hp = W.data.max_hp
	W.global_position = Vector3(-80, 0.2, 60)
	B = _tank("demolisher", 1, Vector3(-36, 0.2, 60), 0.0)
	await _wait(0.3)
	var target_blue := _tank("strongarm", 0, Vector3(-60, 0.2, 60), 0.0)
	await _wait(0.2)
	B.kit.charge = 1.0
	B.intent.ability = true
	await get_tree().physics_frame
	B.intent.ability = false
	await get_tree().physics_frame
	B.kit.guiding.exploded.connect(func() -> void: print("INFO bot impact %s target %s" % [B.kit.guiding.last_pos, target_blue.get_center()]))
	_check(B.kit.rain_live() and not B.kit.rain_intro() and B.kit.is_guiding() and B.kit.rain.swarm_alive() == 8, "bot: no intro, lead + swarm straight away")
	var t2 := 0.0
	while B.kit.rain_live() and t2 < 20.0:
		await _wait(0.25)
		t2 += 0.25
	_check(not B.kit.rain_live() and not B.invulnerable, "bot rain over in %.1f s" % t2)
	print("INFO strongarm took %d from the bot rain" % (target_blue.data.max_hp - target_blue.hp))
	B.queue_free()
	target_blue.queue_free()

	# ---------------------------------------------------------------- ramming
	P.global_position = Vector3(-36, 0.2, 140)
	# (2026-12-23 map: in the open lane in front of the blue base, along -Z)
	var wasp2 := _tank("wasp", 0, Vector3(6, 0.2, 91), 0.0)
	V.global_position = Vector3(6, 0.2, 135)
	V._yaw = 0.0 # -Z: toward the Wasp
	await _wait(0.3)
	var whp := wasp2.hp
	var t3 := 0.0
	while wasp2.hp == whp and t3 < 6.0:
		V.intent.throttle = 1.0
		await get_tree().physics_frame
		t3 += 1.0 / 60.0
	V.intent.throttle = 0.0
	print("INFO V at %s wasp2 at %s speed %.1f" % [V.global_position, wasp2.global_position, V.current_speed])
	var ram := whp - wasp2.hp
	_check(ram > 150, "Vehement at speed rams a Wasp: %d damage" % ram)
	# A Wasp creeping into a Vehement.
	await _wait(1.5)
	wasp2.global_position = Vector3(14, 0.2, 40)
	V.global_position = Vector3(12, 0.2, 100)
	V._yaw = -PI * 0.5
	var wasp3 := _tank("wasp", 0, Vector3(-6, 0.2, 100), -PI * 0.5)
	await _wait(0.4)
	var vhp := V.hp
	for i in 150:
		wasp3.intent.throttle = 0.35
		await get_tree().physics_frame
	wasp3.intent.throttle = 0.0
	_check(vhp - V.hp < 40, "slow Wasp into a Vehement: %d damage" % (vhp - V.hp))

	print("DEMOLISHER TEST DONE fails=%d" % fails)
	get_tree().quit()
