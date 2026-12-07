extends Node3D
## Dev: Vehement. Headless prints PASS/FAIL lines:
##   - two penetrating gun hits fill Go boom; each one charges Overcharge, and firing spends it
##   - F lobs the sticky mine at the aim point: it sticks to the enemy tank, rides along while
##     that tank drives, blows FUSE s later: 400 on the tank it's stuck to, falloff on a tank
##     nearby, nothing on a tank out of range, on an ally right beside it, or on Vehement
##   - a mine on the floor sticks there and blows
##   - a normal round can't get through a Vehement turret front; an overcharged one can, and
##     sets it on fire: 5% of max HP a second for 5 s (500 on a 2000 HP tank), then it stops
##   - an overcharged round at a grazing angle still ricochets (no damage, no fire)
##   - catching fire again restarts the burn instead of stacking it
## With a display (use --fixed-fps 60): SHOTS=mine saves user://vehement_mine_stuck.png and
## vehement_mine_blast.png, SHOTS=burn saves vehement_burning.png. MOVIE=1 frames the Power
## Play for --write-movie.

var frame := 0
var veh: Tank
var a: Tank ## mine target (strongarm, red)
var b: Tank ## red, near a: falloff
var c: Tank ## red, 22 m away: out of range
var d: Tank ## blue ally right beside a: no friendly fire
var e: Tank ## red Vehement: turret front tests and burn
var f: Tank ## red: burn restart
var g: Tank ## red commander: ricochet test
var fails := 0
var mine_dmg := {}
var mine: StickyMine
var stick_frame := -1
var stick_local := Vector3.ZERO
var blast_frame := -1
var blast_pos := Vector3.ZERO
var b_expected := -1
var veh_hp0 := 0
var shell_results := []
var e_hp_after := -1
var e_hit_frame := -1
var floor_mine: StickyMine
var floor_pos := Vector3.ZERO
var floor_blast := -1
var floor_stuck_frame := -1
var f_hp0 := 0
var cam: Camera3D
var shots := OS.get_environment("SHOTS") != "" ## SHOTS=mine (mine stuck + blast) or SHOTS=burn (burning tank)
var burn_shot := OS.get_environment("SHOTS") == "burn"
var movie := OS.get_environment("MOVIE") != ""


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	# Open strip along z = 100 (the blue spawn apron) for the mine; the chevron plaza for the
	# shell tests.
	var east := -PI * 0.5 # facing +x
	veh = _tank("vehement", 0, Vector3(-50, 0.2, 100), east, GameConfig.PLAYER_NUMBERS["vehement"])
	veh.is_player = true # mine goes to the aim point
	a = _tank("strongarm", 1, Vector3(-25, 0.2, 100), east)
	b = _tank("wasp", 1, Vector3(-25, 0.2, 93.4), east)
	c = _tank("hamr-9", 1, Vector3(-3, 0.2, 100), east)
	d = _tank("commander", 0, Vector3(-25, 0.2, 106.6), east)
	e = _tank("vehement", 1, Vector3(0, 0.2, 68), 0.0)
	f = _tank("strongarm", 1, Vector3(10, 0.2, 62), 0.0)
	g = _tank("commander", 1, Vector3(-20, 0.2, 80), 0.0)
	Events.shell_hit.connect(_on_hit)
	Events.ability_used.connect(func(t, n): if t == veh: print("frame %d: %s" % [frame, n]))
	if shots or movie:
		cam = Camera3D.new()
		cam.fov = 50.0
		add_child(cam)
		cam.make_current()


func _tank(id: String, team: int, pos: Vector3, yaw: float, number := 5) -> Tank:
	var t := Tank.new()
	t.number_index = number
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	t.name = id.capitalize().replace(" ", "") + ("Blue" if team == 0 else "Red") + str(get_child_count())
	add_child(t)
	return t


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _on_hit(info: Dictionary) -> void:
	if info.get("source", "") == "mine":
		mine_dmg[info.target.name] = mine_dmg.get(info.target.name, 0) + info.damage
		return
	if OS.get_environment("DEBUG") != "" and info.shooter == veh:
		print("frame %d hit %s zone=%s result=%s pos=%s" % [frame, info.target.name if info.target else "-", info.zone, info.result, info.position])
	if info.shooter == veh and info.get("source", "") == "" and info.target != null and info.has("zone") and info.zone != "fake":
		shell_results.append(info)


func _fake_pen(t: Tank) -> void:
	Events.shell_hit.emit({"shooter": veh, "target": t, "zone": "fake", "position": t.get_center(),
		"result": ArmorMath.Result.PENETRATION, "damage": 600, "effective": 0.0, "angle": 0.0,
		"overmatch": false, "source": "", "overcharged": false})


## A shell from Vehement's gun data, flying from `from` toward `to`.
func _shell(from: Vector3, to: Vector3, charged: bool) -> void:
	var s := Shell.new()
	s.setup(veh, (to - from).normalized() * veh.data.shell_speed, veh.data)
	s.overcharged = charged
	add_child(s)
	s.global_position = from


func _turret_front(t: Tank) -> Vector3:
	var y := 0.55
	return t.turret.to_global(Vector3(0.0, y, -t.data.turret_size.z * 0.5 + 0.45 * y))


func _physics_process(_d: float) -> void:
	frame += 1
	if burn_shot:
		if frame == 20:
			Burn.apply(e, veh)
		var ce := e.global_position
		cam.look_at_from_position(ce + Vector3(-10.0, 5.5, -9.0), ce + Vector3(0, 1.9, 0), Vector3.UP)
		if frame == 20 + 75:
			_save("burning")
			get_tree().quit()
		return
	var it := veh.intent
	it.has_aim = true
	if frame < 30:
		it.aim_point = veh.global_position - veh.global_basis.z * 60.0 + Vector3(0, 30.0, 0) # up in the air
	if frame == 5:
		veh_hp0 = veh.hp
	if frame == 10:
		_fake_pen(e)
		_check(veh.kit.overcharged and veh.kit.marks == 1, "penetrating hit 1: Overcharge charged, 1/2 hits")
		_check(not veh.kit.is_ready(), "Go boom not ready after 1 hit")
	it.fire = frame == 11
	if frame == 13:
		_check(not veh.kit.overcharged, "firing spent the Overcharge")
		var charged := 0
		for n in get_children():
			if n is Shell and n.overcharged:
				charged += 1
		_check(charged == 1, "the round that left the gun is overcharged")
		var mat: StandardMaterial3D = veh.get_meta("vehement_charge")
		_check(mat.emission_energy_multiplier == 0.0, "barrel glow off once the charge is spent")
	if frame == 20:
		_fake_pen(e)
	if frame == 21:
		_check(veh.kit.marks == 2 and veh.kit.is_ready(), "penetrating hit 2: Go boom ready (2/2)")
		_check((veh.get_meta("vehement_charge") as StandardMaterial3D).emission_energy_multiplier > 1.0, "barrel glows while charged")
		veh.kit.overcharged = false
	if frame == 29:
		it.aim_point = a.get_center()
	it.ability = frame == 30
	if frame == 31:
		mine = veh.kit.mine
		_check(mine != null and veh.kit.marks == 0 and not veh.kit.is_ready(), "F fired the sticky mine and spent the hits")
		if mine != null:
			mine.exploded.connect(func() -> void:
				blast_frame = frame
				blast_pos = mine.global_position
				b_expected = StickyMine.damage_at(StickyMine.distance_to_tank(b, blast_pos))
				print("mine blast at %s, %.2f m from the wasp (expects %d)" % [blast_pos, StickyMine.distance_to_tank(b, blast_pos), b_expected]))
	if mine != null and is_instance_valid(mine) and mine.stuck and stick_frame < 0:
		stick_frame = frame
		stick_local = a.to_local(mine.global_position)
		_check(mine.stuck_tank == a, "mine stuck to the enemy tank it hit")
		a.intent.throttle = 1.0 # drive off with it
	if stick_frame > 0 and frame == stick_frame + 40 and is_instance_valid(mine):
		var moved := a.global_position.distance_to(a.get_meta("p0", a.global_position))
		var drift := a.to_local(mine.global_position).distance_to(stick_local)
		print("tank moved %.2f m since the stick; mine drift on the hull %.3f m" % [moved, drift])
		_check(drift < 0.05 and a.current_speed > 2.0, "mine rides along on the moving tank (drift %.3f m)" % drift)
	if frame == 32:
		a.set_meta("p0", a.global_position)
	if blast_frame > 0 and frame == blast_frame + 2:
		a.intent.throttle = 0.0
		var fuse := (blast_frame - stick_frame) / 60.0
		_check(absf(fuse - StickyMine.FUSE) < 0.05, "mine blew %.2f s after sticking" % fuse)
		print("mine damage: ", mine_dmg)
		_check(mine_dmg.get(a.name, 0) == 400, "tank it's stuck to took 400 (got %d)" % mine_dmg.get(a.name, 0))
		var bd: int = mine_dmg.get(b.name, 0)
		_check(bd == b_expected and bd > 120 and bd < 400, "tank nearby took falloff damage %d (expected %d)" % [bd, b_expected])
		_check(mine_dmg.get(c.name, 0) == 0, "tank 22 m away untouched")
		_check(mine_dmg.get(d.name, 0) == 0 and d.hp == d.data.max_hp, "ally beside the blast untouched")
		_check(veh.hp == veh_hp0, "Vehement itself untouched")
	# Floor mine.
	if frame == 300:
		floor_mine = StickyMine.new()
		add_child(floor_mine)
		floor_mine.launch(veh, Vector3(-38, 0.0, 91))
		floor_mine.exploded.connect(func() -> void: floor_blast = frame)
	if floor_mine != null and is_instance_valid(floor_mine) and floor_mine.stuck and floor_stuck_frame < 0:
		floor_stuck_frame = frame
		floor_pos = floor_mine.global_position
		_check(floor_mine.stuck_tank == null and floor_pos.y < 0.5, "mine stuck to the floor at %s" % floor_pos)
	if floor_stuck_frame > 0 and frame == floor_stuck_frame + 30 and is_instance_valid(floor_mine):
		_check(floor_mine.global_position.distance_to(floor_pos) < 0.01, "floor mine stays put")
	if frame == 460:
		_check(floor_blast > 0 and absf((floor_blast - floor_stuck_frame) / 60.0 - StickyMine.FUSE) < 0.05, "floor mine blew after the fuse")
	# Turret front: normal round stopped, overcharged round goes through and sets it alight.
	if frame == 400:
		var tp := _turret_front(e)
		_shell(tp + (-e.global_basis.z) * 12.0, tp, false)
	if frame == 430:
		var r: Dictionary = shell_results.back() if not shell_results.is_empty() else {}
		_check(r.get("target") == e and r.get("zone") == "turret_front" and r.get("result") == ArmorMath.Result.NO_PENETRATION,
			"normal round bounces off a Vehement turret front (%s, %.0f mm eff vs 260 pen)" % [r.get("zone", "?"), r.get("effective", 0.0)])
		shell_results.clear()
		var tp := _turret_front(e)
		_shell(tp + (-e.global_basis.z) * 12.0, tp, true)
	if e_hit_frame < 0 and not shell_results.is_empty() and shell_results.back().target == e and frame > 430:
		var r: Dictionary = shell_results.back()
		e_hit_frame = frame
		e_hp_after = e.hp
		_check(r.result == ArmorMath.Result.PENETRATION and r.overcharged and r.damage > 0, "overcharged round penetrates the turret front (%d dmg)" % r.damage)
		_check(Burn.is_burning(e), "the penetration set it on fire")
		shell_results.clear()
	if e_hit_frame > 0 and frame == e_hit_frame + 60:
		var b1 := (e.get_node("Burn") as Burn).dealt
		_check(absf(b1 - 100) <= 2, "burn takes 5%% of max HP a second (%d in the first second, 2000 HP tank)" % b1)
	if e_hit_frame > 0 and frame == e_hit_frame + 330:
		var lost := e_hp_after - e.hp
		_check(absf(lost - 500) <= 2 and not Burn.is_burning(e), "burn lasted 5 s for 25%% of max HP (%d) and went out" % lost)
	# Ricochet: overcharged round at 78 degrees on a commander's side plate.
	if frame == 470:
		shell_results.clear()
		var n := g.global_basis.x.normalized()
		var fwd := -g.global_basis.z.normalized()
		var hitp := g.global_position + n * (g.data.hull_size.x * 0.5) + Vector3(0, Tank.GROUND_CLEARANCE + g.data.hull_size.y * 0.35, 0)
		var dir := (-n * cos(deg_to_rad(78.0)) - fwd * sin(deg_to_rad(78.0))).normalized()
		_shell(hitp - dir * 14.0, hitp, true)
	if frame == 500:
		var r: Dictionary = {}
		for x in shell_results:
			if x.target == g:
				r = x
				break
		_check(r.get("result") == ArmorMath.Result.RICOCHET and r.get("overcharged", false), "overcharged round still ricochets at %.0f deg" % r.get("angle", 0.0))
		_check(g.hp == g.data.max_hp and not Burn.is_burning(g), "ricochet: no damage, no fire")
	# Burn restart, not stack.
	if frame == 520:
		f_hp0 = f.hp
		Burn.apply(f, veh)
	if frame == 640:
		Burn.apply(f, veh)
		var n := 0
		for ch in f.get_children():
			if ch is Burn:
				n += 1
		_check(n == 1, "catching fire again keeps one burn")
	if frame == 520 + 480:
		var lost := f_hp0 - f.hp
		var want := int(f.data.max_hp * Burn.RATE * 7.0)
		_check(absf(lost - want) <= 3 and not Burn.is_burning(f), "re-lit at 2 s: burned 7 s in all (%d of %d), no stacking" % [lost, want])
		print("VEHEMENT TEST DONE fails=%d" % fails)
		get_tree().quit()
	if cam != null:
		_frame_camera()


func _frame_camera() -> void:
	# Close on the mine riding the strongarm, then the blast, then the burning Vehement.
	var c0 := a.global_position
	if frame < 160:
		var m := mine if mine != null and is_instance_valid(mine) else null
		var at := c0 + Vector3(0, 1.4, 0)
		if m != null and not m.stuck:
			at = (m.global_position + at) * 0.5
		var from := c0 + Vector3(-9.5, 4.6, 2.2)
		if movie and (stick_frame < 0 or frame < stick_frame + 6):
			# Launch: over Vehement's shoulder, watching the mine leave the gun; hard cut to the
			# close-up a moment after it sticks.
			var vp := veh.global_position
			from = vp + Vector3(-7.0, 4.2, 4.5)
			at = vp.lerp(c0, 0.6) + Vector3(0, 1.2, 0)
		cam.look_at_from_position(from, at, Vector3.UP)
		if shots and stick_frame > 0 and frame == stick_frame + 48:
			_save("mine_stuck")
		if shots and blast_frame > 0 and frame == blast_frame + 4:
			_save("mine_blast")
			get_tree().quit()
		if movie and blast_frame > 0 and frame > blast_frame + 50:
			get_tree().quit()
	elif e_hit_frame > 0:
		var ce := e.global_position
		cam.look_at_from_position(ce + Vector3(-11.0, 6.0, -10.0), ce + Vector3(0, 1.8, 0), Vector3.UP)
		if shots and frame == e_hit_frame + 90:
			_save("burning")
		if shots and frame == e_hit_frame + 92:
			get_tree().quit()


func _save(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://vehement_%s.png" % n)
	print("SHOT ", n)
