extends Node3D
## Artist-model tanks (MeshyModel, Strongarm's Meshy GLB): loads, parts move on their own,
## muzzle at the barrel tip, team colours, fallback to the code-built model.
##   godot --headless --path . res://tests/model_test.tscn            -> MODEL TEST n PASS m FAIL
##   DISPLAY=:99 godot --rendering-driver opengl3 --resolution 1600x900 --path . res://tests/model_test.tscn
##     with SHOT=match (red + blue side by side, turrets turned) -> user://strongarm_model_match.png
##          SHOT=split (hull / turret / barrel lifted apart)       -> user://strongarm_split.png
##          PERF=model|code (10 Strongarms in view, frame time + draw calls)
##          SHOT=settings (garage with SETTINGS open) -> user://model_setting.png
##   MATCH=1: a running offline match (player Strongarm): pause screen SETTINGS button, switch
##     to Classic and back mid-match (visuals rebuilt, gameplay nodes kept), match keeps going.
##     With a display + SHOT_PATH=<png> it also saves the pause screen with SETTINGS open.
var _pass := 0
var _fail := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", what)
	else:
		_fail += 1
		print("FAIL ", what)


func _ready() -> void:
	if OS.get_environment("MATCH") != "":
		await _match_switch()
	elif OS.get_environment("SHOT") == "settings":
		await _settings_shot()
	elif OS.get_environment("SHOT") != "":
		await _shot(OS.get_environment("SHOT"))
	elif OS.get_environment("PERF") != "":
		await _perf(OS.get_environment("PERF"))
	else:
		await _tests()
	get_tree().quit()


func _make(data: TankData, team: int, pos := Vector3.ZERO, yaw := 0.0) -> Tank:
	var t := Tank.new()
	t.data = data
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(t)
	return t


func _code_copy(d: TankData) -> TankData:
	var c: TankData = d.duplicate()
	c.model_hull = ""
	return c


func _tests() -> void:
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	fs.shape = box
	fs.position.y = -0.5
	floor_body.add_child(fs)
	add_child(floor_body)
	var sd: TankData = load("res://data/tanks/strongarm.tres")
	_check(MeshyModel.available(sd), "strongarm has a model")
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false) # whatever this machine saved
	var blue := _make(sd, 0, Vector3(0, 0, 0))
	var red := _make(sd, 1, Vector3(12, 0, 0))
	await get_tree().physics_frame
	var hull_m := blue.visual.get_node_or_null("Model") as MeshInstance3D
	var tur_m := blue.turret.get_node_or_null("TurretVisual/Model") as MeshInstance3D
	var gun_m := blue.gun.get_node_or_null("GunVisual/Model") as MeshInstance3D
	_check(hull_m != null and hull_m.mesh != null, "hull model loaded")
	_check(tur_m != null and tur_m.mesh != null, "turret model loaded")
	_check(gun_m != null and gun_m.mesh != null, "barrel model loaded")
	if hull_m == null or tur_m == null or gun_m == null:
		return
	var tris := 0
	for mi: MeshInstance3D in [hull_m, tur_m, gun_m]:
		tris += mi.mesh.surface_get_array_index_len(0) / 3
	print("model tris ", tris)
	_check(tris > 9000 and tris < 12000, "about 10k triangles in the three parts")
	# Size: the model sits on the code hull box (hitboxes unchanged).
	var hab := hull_m.get_aabb()
	var hs := hab.size * hull_m.scale.x
	print("hull model size m ", hs, " code hull ", sd.hull_size)
	_check(absf(hs.z - sd.hull_size.z) < 0.5 and absf(hs.x - sd.hull_size.x) < 0.5, "model hull about the size of the gameplay hull")
	_check(absf(hull_m.global_position.y - blue.global_position.y) < 0.05, "model on the ground")
	# Turret yaws on its own.
	var hull_before := hull_m.global_transform
	var tur_before := tur_m.global_basis
	blue.set_physics_process(false)
	blue.turret.rotation.y = 1.2
	await get_tree().process_frame
	_check(hull_m.global_transform.is_equal_approx(hull_before), "hull stays put when the turret turns")
	_check(not tur_m.global_basis.is_equal_approx(tur_before), "turret model turns with the turret")
	var tdir := -tur_m.global_basis.z.normalized()
	_check(absf(tdir.angle_to(-blue.turret.global_basis.z)) < 0.01, "turret model faces where the turret aims")
	# Muzzle flash at the drawn barrel tip (the gameplay muzzle stays the code model's).
	var gab := gun_m.get_aabb()
	var tip_local := Vector3(0, (gab.position.y + gab.end.y) * 0.5, gab.position.z) * gun_m.scale.x + gun_m.position
	var tip: Vector3 = (blue.gun.get_node("GunVisual") as Node3D).global_transform * tip_local
	var md := blue.fx_muzzle_position().distance_to(tip)
	print("fx muzzle to barrel tip ", md)
	_check(blue.fx_muzzle != null and md < 0.35, "muzzle flash sits at the barrel tip (%.2f m)" % md)
	var gdir := blue.get_gun_direction()
	_check(absf(gdir.angle_to(-blue.gun.global_basis.z)) < 0.01, "gun direction follows the gun")
	# Gun pitches the barrel model.
	var gun_before := gun_m.global_basis
	blue.gun.rotation.x = 0.25
	await get_tree().process_frame
	_check(not gun_m.global_basis.is_equal_approx(gun_before), "barrel pitches with the gun")
	blue.gun.rotation.x = 0.0
	# Recoil moves the gun visual back.
	blue._kick_gun()
	await get_tree().create_timer(0.06).timeout
	var gvz: float = (blue.gun.get_node("GunVisual") as Node3D).position.z
	_check(gvz > 0.05, "barrel recoils (%.2f m)" % gvz)
	# Team colours.
	var bm := hull_m.material_override as StandardMaterial3D
	var red_hull := red.visual.get_node("Model") as MeshInstance3D
	var rm := red_hull.material_override as StandardMaterial3D
	_check(bm.albedo_texture == sd.model_albedo, "blue team: blue paint")
	_check(rm.albedo_texture == sd.model_albedo_red, "red team: red paint")
	_check(blue._trim_mat != null and blue._trim_mat.emission.is_equal_approx(Tank.TEAM_COLORS[0]), "blue team light strips")
	_check(red._trim_mat != null and red._trim_mat.emission.is_equal_approx(Tank.TEAM_COLORS[1]), "red team light strips")
	_check(bm.cull_mode == BaseMaterial3D.CULL_BACK and bm.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "standard material, single sided")
	_check(hull_m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no real-time shadow")
	# Same material shared by the three parts of one tank.
	_check(tur_m.material_override == bm and gun_m.material_override == bm, "one material per tank")
	# Wreck darkens it.
	blue.wreck_visual()
	_check(bm.albedo_color.v < 0.5, "wreck darkens the model")
	# Draw calls: count geometry instances.
	var model_geoms := _geoms(red)
	var code := _make(_code_copy(sd), 0, Vector3(-12, 0, 0))
	await get_tree().physics_frame
	var code_geoms := _geoms(code)
	print("geometry instances model=%d code=%d" % [model_geoms, code_geoms])
	_check(code.visual.get_node_or_null("Model") == null and code_geoms > 0, "empty model_hull falls back to the code-built Strongarm")
	# Other tanks unaffected.
	for id in ["wasp", "titan", "ram"]:
		var od: TankData = load("res://data/tanks/%s.tres" % id)
		var o := _make(od, 1, Vector3(0, 0, 30))
		await get_tree().physics_frame
		_check(not MeshyModel.available(od) and o.visual.get_node_or_null("Model") == null and _geoms(o) > 3, "%s keeps its code model" % id)
		o.queue_free()
	await _setting_tests(sd)
	print("MODEL TEST %d PASS %d FAIL" % [_pass, _fail])


## "Tank models" setting (GameSettings): Detailed (Meshy) vs Classic, live switching,
## persistence, gameplay identical in both.
func _setting_tests(sd: TankData) -> void:
	var start := GameSettings.tank_models()
	_check(start == GameSettings.MODELS_DETAILED or OS.get_environment("TANK_MODELS") != "" or FileAccess.file_exists(GameSettings.PATH), "default is Detailed")
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	var det := _make(sd, 0, Vector3(0, 0, -40))
	GameSettings.set_tank_models(GameSettings.MODELS_CLASSIC, false)
	var cla := _make(sd, 0, Vector3(0, 0, -40))
	await get_tree().physics_frame
	for t: Tank in [det, cla]:
		t.set_physics_process(false)
		t.global_transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0, -40))
		t.turret.rotation.y = 0.9
		t.gun.rotation.x = 0.12
	await get_tree().process_frame
	# det was built Detailed, then the switch to Classic rebuilt it live: build a fresh Detailed one.
	_check(cla.visual.get_node_or_null("Model") == null and _geoms(cla) > 3, "Classic: Strongarm builds the code model")
	_check(cla.fx_muzzle == null and not cla._meshy, "Classic: no Meshy parts")
	_check(det.visual.get_node_or_null("Model") == null, "switching to Classic rebuilt a live Detailed tank to the code model")
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	await get_tree().process_frame
	_check(det.visual.get_node_or_null("Model") != null and cla.visual.get_node_or_null("Model") != null, "switching to Detailed rebuilt both to the Meshy model")
	GameSettings.set_tank_models(GameSettings.MODELS_CLASSIC, false)
	var c2 := _make(sd, 1, Vector3(0, 0, -40))
	c2.set_physics_process(false)
	c2.global_transform = det.global_transform
	c2.turret.rotation.y = 0.9
	c2.gun.rotation.x = 0.12
	await get_tree().process_frame
	_check(not c2._meshy, "built a Classic one")
	# Gameplay values of the Classic build (c2 itself switches look below).
	var c_gun := c2.gun.position
	var c_muz := c2.muzzle.global_position
	var c_dir := c2.get_gun_direction()
	var c_sight := c2.get_sight_position()
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	var d2 := _make(sd, 1, Vector3(0, 0, -40))
	d2.set_physics_process(false)
	d2.global_transform = det.global_transform
	d2.turret.rotation.y = 0.9
	d2.gun.rotation.x = 0.12
	await get_tree().process_frame
	_check(d2._meshy, "built a Detailed one")
	# Gameplay identical between the two looks.
	_check(d2.gun.position.is_equal_approx(c_gun), "gun pivot identical (%s vs %s)" % [d2.gun.position, c_gun])
	_check(d2.muzzle.global_position.distance_to(c_muz) < 0.001, "gameplay muzzle identical (%s vs %s)" % [d2.muzzle.global_position, c_muz])
	_check(c2.muzzle.global_position.distance_to(c_muz) < 0.001, "gameplay muzzle unchanged when a live tank switches look")
	_check(d2.get_gun_direction().angle_to(c_dir) < 0.0001, "gun direction identical")
	_check(d2.get_sight_position().distance_to(c_sight) < 0.001, "gunner sight identical")
	_check(d2.armor_zones.size() == c2.armor_zones.size(), "same ArmorZones")
	var same_zones := true
	for i in d2.armor_zones.size():
		var a := d2.armor_zones[i]
		var b := c2.armor_zones[i]
		if a.zone_name != b.zone_name or a.global_position.distance_to(b.global_position) > 0.001 or not is_equal_approx(a.thickness, b.thickness):
			same_zones = false
	_check(same_zones, "ArmorZones at the same places with the same armour")
	# Live switch keeps gameplay state.
	var t := d2
	t.hp = 900
	var zone_ids: Array = []
	for z in t.armor_zones:
		zone_ids.append(z.get_instance_id())
	var mpos := t.muzzle.global_position
	var old_visual := t.visual
	var wasp: TankData = load("res://data/tanks/wasp.tres")
	var w := _make(wasp, 0, Vector3(30, 0, -40))
	await get_tree().physics_frame
	var w_visual := w.visual
	GameSettings.set_tank_models(GameSettings.MODELS_CLASSIC, false)
	await get_tree().process_frame
	_check(t.visual != old_visual and not is_instance_valid(old_visual) or old_visual.is_queued_for_deletion() or old_visual.get_parent() == null, "old visuals removed")
	_check(t.visual.get_node_or_null("Model") == null and t.turret.get_node_or_null("TurretVisual/Model") == null and t.gun.get_node_or_null("GunVisual/Model") == null, "live switch: code model on hull, turret and gun")
	_check(t.hp == 900 and absf(t.turret.rotation.y - 0.9) < 0.001 and absf(t.gun.rotation.x - 0.12) < 0.001, "live switch keeps HP and turret / gun aim")
	var ids_now: Array = []
	for z in t.armor_zones:
		ids_now.append(z.get_instance_id())
	_check(ids_now == zone_ids and is_instance_valid(t.armor_zones[0]), "live switch keeps the same ArmorZones")
	_check(t.muzzle.global_position.distance_to(mpos) < 0.001, "live switch: gameplay muzzle unchanged")
	_check(t.turret.get_node_or_null("TurretVisual") != null and t.turret.get_children().filter(func(n: Node) -> bool: return n.name == "TurretVisual").size() == 1, "one TurretVisual after the switch")
	_check(t._visual_meshes.size() > 3 and t._body_mat != null and t._trim_mat.emission.is_equal_approx(Tank.TEAM_COLORS[1]), "team colours after the switch")
	_check(w.visual == w_visual, "tanks without a Meshy model aren't rebuilt")
	# A wreck stays a wreck; the player's own-view layers come back.
	t.set_own_view_layers()
	t.alive = false
	t.wreck_visual()
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	await get_tree().process_frame
	var hm := t.visual.get_node_or_null("Model") as MeshInstance3D
	_check(hm != null and (hm.material_override as StandardMaterial3D).albedo_color.v < 0.5, "wreck stays dark after switching")
	_check(hm != null and hm.layers == Tank.VIS_LAYER_OWN, "own-view layers re-applied after switching")
	# A frozen garage-style tank (process disabled) switches too.
	var g := _make(sd, 0, Vector3(-30, 0, -40))
	g.process_mode = Node.PROCESS_MODE_DISABLED
	GameSettings.set_tank_models(GameSettings.MODELS_CLASSIC, false)
	await get_tree().process_frame
	_check(g.visual.get_node_or_null("Model") == null, "garage tank (process disabled) switches live")
	# Pictures follow the setting.
	_check(GameSettings.art_key("strongarm", "res://textures/loading", "jpg") == "strongarm_classic", "Classic: classic loading art")
	_check(GameSettings.art_key("strongarm", "res://textures/cards", "png") == "strongarm_classic", "Classic: classic Progression card")
	_check(GameSettings.art_key("wasp", "res://textures/cards", "png") == "wasp", "tanks without classic art keep theirs")
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	_check(GameSettings.art_key("strongarm", "res://textures/loading", "jpg") == "strongarm", "Detailed: the Meshy loading art")
	# Persistence: saved in user://settings.cfg and read back.
	var had := FileAccess.file_exists(GameSettings.PATH)
	var keep := FileAccess.get_file_as_string(GameSettings.PATH) if had else ""
	GameSettings.set_tank_models(GameSettings.MODELS_CLASSIC)
	var cf := ConfigFile.new()
	_check(cf.load(GameSettings.PATH) == OK and cf.get_value("graphics", "tank_models", "") == "classic", "saved to settings.cfg")
	GameSettings.reload()
	_check(GameSettings.tank_models() == GameSettings.MODELS_CLASSIC or OS.get_environment("TANK_MODELS") != "", "read back after a restart")
	var fresh := _make(sd, 0, Vector3(-30, 0, 40))
	_check(fresh.visual.get_node_or_null("Model") == null, "a new tank after restart follows the saved Classic")
	if had:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_string(keep)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	GameSettings.reload()
	print("setting restored to ", GameSettings.tank_models())


func _match_switch() -> void:
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	GameConfig.tank_path = "res://data/tanks/strongarm.tres"
	GameConfig.show_loading = false
	GameConfig.play_online = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	for i in 40:
		await get_tree().process_frame
	var player: Tank = main.get("player")
	var hud: Hud = main.get("hud")
	_check(player != null and player._meshy, "match: player Strongarm in the Detailed look")
	var strong: Array = get_tree().get_nodes_in_group("tanks").filter(func(t: Node) -> bool: return (t as Tank).has_model_choice())
	print("strongarms in the match: ", strong.size())
	_check(hud != null and hud._settings_btn.visible, "pause screen shows SETTINGS (mouse released)")
	if hud == null or player == null:
		return
	var zones: Array = []
	for z in player.armor_zones:
		zones.append(z.get_instance_id())
	var muz := player.muzzle.position
	hud._settings_btn.pressed.emit()
	await get_tree().process_frame
	_check(SettingsPanel.is_open() and SettingsPanel.current.get_parent() == hud, "SETTINGS opens over the match")
	SettingsPanel.current.choose(GameSettings.MODELS_CLASSIC)
	await get_tree().process_frame
	var all_classic := true
	for t in strong:
		if is_instance_valid(t) and ((t as Tank)._meshy or (t as Tank).visual.get_node_or_null("Model") != null):
			all_classic = false
	_check(all_classic, "every Strongarm in the match switched to Classic live")
	var ids: Array = []
	for z in player.armor_zones:
		ids.append(z.get_instance_id())
	_check(ids == zones and player.muzzle.position.is_equal_approx(muz), "player keeps ArmorZones and muzzle")
	if OS.get_environment("SHOT_PATH") != "":
		for i in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_PATH"))
		print("SAVED ", OS.get_environment("SHOT_PATH"))
	SettingsPanel.current.close()
	await get_tree().process_frame
	# The match keeps running: tanks move, bots fire, nobody breaks.
	var tanks_now: Array = get_tree().get_nodes_in_group("tanks")
	var pos0: Array = tanks_now.map(func(t: Node) -> Vector3: return (t as Node3D).global_position)
	var shots := [0]
	Events.shot_fired.connect(func(_t: Node) -> void: shots[0] += 1)
	await get_tree().create_timer(4.0).timeout
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	await get_tree().create_timer(2.0).timeout
	_check(player.visual.get_node_or_null("Model") != null, "back to Detailed mid-match")
	var moved := 0
	for i in tanks_now.size():
		if is_instance_valid(tanks_now[i]) and (tanks_now[i] as Node3D).global_position.distance_to(pos0[i]) > 2.0:
			moved += 1
	print("paused=%s shots=%d tanks moved=%d/%d" % [get_tree().paused, shots[0], moved, tanks_now.size()])
	_check(moved >= 5, "match kept running (bots driving)")
	GameSettings.reload()
	main.queue_free()


func _settings_shot() -> void:
	var had := FileAccess.file_exists(GameSettings.PATH)
	var keep := FileAccess.get_file_as_string(GameSettings.PATH) if had else ""
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	GameConfig.tank_path = "res://data/tanks/strongarm.tres"
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	for i in 30:
		await get_tree().process_frame
	(menu as MainMenu).open_settings()
	for i in 4:
		await get_tree().process_frame
	SettingsPanel.current.choose(OS.get_environment("CHOICE") if OS.get_environment("CHOICE") != "" else GameSettings.MODELS_DETAILED)
	if OS.get_environment("NOPANEL") == "1":
		SettingsPanel.current.close()
	for i in 20:
		await get_tree().process_frame
	var path := OS.get_environment("SHOT_PATH") if OS.get_environment("SHOT_PATH") != "" else "user://model_setting.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("SAVED ", path)
	if had:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_string(keep)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	GameSettings.reload()


func _geoms(n: Node) -> int:
	var c := 0
	for k in n.get_children():
		if k is GeometryInstance3D and (k as GeometryInstance3D).visible:
			c += 1
		c += _geoms(k)
	return c


func _env() -> void:
	var arena: Arena = GameConfig.make_arena("stadium")
	add_child(arena)


func _shot(which: String) -> void:
	_env()
	var sd: TankData = load("res://data/tanks/strongarm.tres")
	var base := Vector3(0, 0, 96)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	if which == "match":
		var b := _make(sd, 0, base + Vector3(-4.5, 0, 0), deg_to_rad(-20))
		var r := _make(sd, 1, base + Vector3(4.5, 0, 0), deg_to_rad(20))
		for t: Tank in [b, r]:
			t.set_physics_process(false)
		b.turret.rotation.y = deg_to_rad(55)
		b.gun.rotation.x = deg_to_rad(6)
		r.turret.rotation.y = deg_to_rad(-70)
		cam.look_at_from_position(base + Vector3(2.0, 5.5, -17.0), base + Vector3(0, 1.3, 0), Vector3.UP)
	else:
		var t := _make(sd, 0, base, deg_to_rad(90))
		t.set_physics_process(false)
		t.turret.position.y += 1.7
		t.turret.rotation.y = deg_to_rad(-20)
		t.gun.position.y += 0.9
		t.gun.position.z -= 1.4
		t.gun.rotation.x = deg_to_rad(8)
		cam.look_at_from_position(base + Vector3(-3.0, 3.6, -13.0), base + Vector3(-1.0, 2.3, 0), Vector3.UP)
	for i in 12:
		await get_tree().process_frame
	for t in get_children():
		if t is Tank:
			print("tank ", t.global_position, " hull ", (t as Tank).visual.get_node("Model").global_position, " turret ", (t as Tank).turret.global_position)
	var path := "user://strongarm_%s.png" % ("model_match" if which == "match" else "split")
	get_viewport().get_texture().get_image().save_png(path)
	print("SAVED ", ProjectSettings.globalize_path(path))


func _perf(which: String) -> void:
	_env()
	var sd: TankData = load("res://data/tanks/strongarm.tres")
	if which == "code":
		sd = _code_copy(sd)
	var base := Vector3(0, 0, 60)
	var t0 := Time.get_ticks_msec()
	for i in 10:
		var t := _make(sd, i % 2, base + Vector3(-18 + (i % 5) * 9.0, 0, (i / 5) * 12.0), deg_to_rad(20.0 * i))
		t.set_physics_process(false)
		t.turret.rotation.y = deg_to_rad(15.0 * i)
	print("BUILD_MS %d" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	cam.look_at_from_position(base + Vector3(0, 9, -24), base + Vector3(0, 0, 6), Vector3.UP)
	for i in 8:
		await get_tree().process_frame
	var t1 := Time.get_ticks_usec()
	var n := 15
	for i in n:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t1) / 1000.0 / n
	print("PERF %s frame=%.2fms draws=%d objs=%d prims=%dk vmem=%.1fMB" % [which, ms,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
