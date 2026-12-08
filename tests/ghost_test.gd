extends Node3D
## Dev: Ghost. Headless (--fixed-fps 60), prints PASS/FAIL lines:
##   - The Unseen: F cloaks for 8.0 s (HUD "CLOAKED 8.0s"), then it ends by itself
##   - an enemy bot / kit / HUD can see and target the Ghost before, not while it's cloaked;
##     a bot that was fighting it loses it and gets a short blind-fire window; it's back after
##   - looks: enemy view = no meshes drawn at a standstill; own/ally view = see-through (alpha
##     ~0.28) purple copies; normal materials again after the reveal flicker
##   - Cloak Aid Kit: speed_mult 1.15 and top speed 22.4 m/s (vs 19.4), +65 HP/s
##   - firing breaks it; an enemy hit (a bounce) breaks it; Burn ticks don't
##   - no charge while cloaked; MatchReset clears a cloak (and the burn) back to normal

var frame := 0
var fails := 0
var arena: Arena
var g: Tank ## blue Ghost (player)
var r: Tank ## red Strongarm with a (paused) BotController
var bot: BotController
var hud: Hud
var start := Vector3(-31, 0.2, 100) # east along the open strip, clear of the oak planter at x -40
var v_plain := 0.0
var hp_a := 0
var orig_mat: Material


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	g = _tank("ghost", 0, start, -PI * 0.5, GameConfig.PLAYER_NUMBERS["ghost"])
	g.is_player = true
	r = _tank("strongarm", 1, Vector3(-20, 0.2, 80), PI * 0.5)
	bot = BotController.new()
	bot.tank = r
	bot.arena = arena
	bot.process_mode = Node.PROCESS_MODE_DISABLED # we call its pieces by hand
	r.add_child(bot)
	hud = Hud.new()
	hud.tank = r # the screen of a red player: the Ghost is an enemy
	Events.ability_used.connect(func(t, n) -> void: if t == g: print("frame %d: Ghost used %s" % [frame, n]))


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


func _cloak_now() -> void:
	g.kit.charge = 1.0
	g.intent.ability = true


func _seen_by_red() -> String:
	return "bot pick %s, kit nearest %s, engaged %s, hud plate %s" % [bot._pick_target(), r.kit.nearest_enemy(300.0), r.kit.engaged_target(), hud.shows_plate_for(g)]


func _drawn_meshes() -> int:
	var n := 0
	for mi in g._visual_meshes:
		if mi.visible:
			n += 1
	return n


func _teleport_back() -> void:
	g.global_position = start
	g._yaw = -PI * 0.5
	g.current_speed = 0.0
	g.velocity = Vector3.ZERO


func _physics_process(_d: float) -> void:
	frame += 1
	g.intent.aim_point = g.global_position + Vector3(40, 1.5, 0)
	g.intent.has_aim = true
	if frame == 5:
		_check(bot._pick_target() == g and r.kit.nearest_enemy(300.0) == g and hud.shows_plate_for(g), "visible Ghost: seen and targeted (%s)" % _seen_by_red())
		orig_mat = g._visual_meshes[0].material_override
		g.intent.throttle = 1.0
	if frame == 100:
		v_plain = g.current_speed
		_check(absf(v_plain - g.data.forward_speed) < 0.2, "uncloaked top speed %.2f m/s (70 km/h = 19.44)" % v_plain)
		g.intent.throttle = 0.0
		_teleport_back()
		g.hp = 650
		g.kit.charge = 0.0
	if frame == 110:
		_cloak_now()
	if frame == 111:
		g.intent.ability = false
		hp_a = g.hp
		_check(g.kit.is_cloaked() and g.is_cloaked(), "F -> cloaked")
		_check(absf(g.kit.cloak_left - AbilityKit.CLOAK_TIME) < 0.04, "cloak 8.0 s (%.3f left)" % g.kit.cloak_left)
		_check(g.kit.get_active_status() == "CLOAKED 8.0s", "HUD status '%s'" % g.kit.get_active_status())
		_check(g.is_hidden_from(1) and not g.is_hidden_from(0), "hidden from red, not from blue")
		_check(is_equal_approx(g.speed_mult, AbilityKit.CLOAK_SPEED), "speed_mult %.2f while cloaked" % g.speed_mult)
		g.intent.throttle = 1.0
	if frame == 112:
		_check(bot._pick_target() == null and r.kit.nearest_enemy(300.0) == null and r.kit.engaged_target() == null and not hud.shows_plate_for(g),
			"cloaked Ghost: not seen, not targeted, no health plate (%s)" % _seen_by_red())
	if frame == 171:
		var got := g.hp - hp_a
		_check(absf(got - 65) <= 2, "Cloak Aid Kit heals 5%%/s: +%d HP in 1 s (want 65)" % got)
	if frame == 200:
		var v := g.current_speed
		var want := g.data.forward_speed * AbilityKit.CLOAK_SPEED
		_check(absf(v - want) < 0.25 and v > v_plain * 1.13, "cloaked top speed %.2f m/s (want %.2f, +%.0f%%)" % [v, want, (v / v_plain - 1.0) * 100.0])
		g.intent.throttle = 0.0
		_teleport_back()
	if frame == 230:
		_check(g.kit.charge == 0.0, "no Power Play charge while cloaked (%.3f)" % g.kit.charge)
		Tank.view_team = 1 # the red side's eyes
	if frame == 232:
		_check(_drawn_meshes() == 0, "enemy view: Ghost not drawn at a standstill (%d of %d meshes)" % [_drawn_meshes(), g._visual_meshes.size()])
		Tank.view_team = 0
	if frame == 234:
		var m := g._visual_meshes[0].material_override as StandardMaterial3D
		var ok := m != orig_mat and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.albedo_color.a > 0.2 and m.albedo_color.a < 0.33
		_check(ok and _drawn_meshes() > 0, "own/ally view: see-through copy (alpha %.2f, %d meshes drawn)" % [m.albedo_color.a, _drawn_meshes()])
	if frame == 111 + 474:
		_check(g.kit.is_cloaked(), "still cloaked at 7.9 s (%.2f left)" % g.kit.cloak_left)
	if frame == 111 + 484:
		_check(not g.kit.is_cloaked() and int(g.kit.cloak_breaks.get("time", 0)) == 1, "cloak ends at 8 s by itself %s" % [g.kit.cloak_breaks])
		_check(is_equal_approx(g.speed_mult, 1.0), "speed back to normal")
		_check(bot._pick_target() == g and hud.shows_plate_for(g), "revealed: seen again")
	if frame == 111 + 484 + 40:
		_check(g._visual_meshes[0].material_override == orig_mat and _drawn_meshes() == g._visual_meshes.size(), "own materials back after the reveal flicker")

	# ---------------------------------------------------------------- firing breaks it
	var f0 := 650
	if frame == f0:
		_cloak_now()
	if frame == f0 + 1:
		g.intent.ability = false
	if frame == f0 + 10:
		_check(g.kit.is_cloaked(), "cloaked again")
		g.reload_left = 0.0
		g.intent.fire = true
	if frame == f0 + 11:
		g.intent.fire = false
		_check(not g.kit.is_cloaked() and int(g.kit.cloak_breaks.get("fired", 0)) == 1, "firing breaks the cloak %s" % [g.kit.cloak_breaks])

	# ---------------------------------------------------------------- a hit breaks it; bots lose it
	var h0 := 720
	if frame == h0:
		bot.target = g
		bot.foe = g
		bot._last_seen = g.global_position
		_cloak_now()
	if frame == h0 + 1:
		g.intent.ability = false
		bot._decide()
		_check(bot.target == null and bot.foe == null and bot._blind_t > 1.0, "bot fighting the Ghost loses it, blind fire %.1f s at its last spot" % bot._blind_t)
	if frame == h0 + 20:
		Events.shell_hit.emit({"shooter": r, "target": g, "zone": "hull_side", "position": g.get_center(),
			"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "effective": 0.0, "angle": 0.0,
			"overmatch": false, "source": "", "overcharged": false})
		_check(not g.kit.is_cloaked() and int(g.kit.cloak_breaks.get("hit", 0)) == 1, "an enemy hit (even a bounce) breaks the cloak %s" % [g.kit.cloak_breaks])

	# ---------------------------------------------------------------- burn doesn't; MatchReset clears
	var b0 := 800
	if frame == b0:
		_cloak_now()
	if frame == b0 + 1:
		g.intent.ability = false
		Burn.apply(g, r)
	if frame == b0 + 90:
		_check(g.kit.is_cloaked() and Burn.is_burning(g), "Burn ticks don't break the cloak (%.1f s left)" % g.kit.cloak_left)
		MatchReset.reset(self)
		var bad := MatchReset.audit(self)
		_check(bad.is_empty(), "MatchReset clean: %s" % [bad])
		_check(not g.is_cloaked() and g.kit.cloak_left == 0.0 and g.kit.is_fresh(), "MatchReset clears the cloak")
		_check(g._visual_meshes[0].material_override == orig_mat and _drawn_meshes() == g._visual_meshes.size(), "MatchReset: own materials back, all drawn")
	if frame == b0 + 95:
		hud.free()
		print("GHOST TEST DONE fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
