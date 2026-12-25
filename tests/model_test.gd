extends Node3D
## Artist-model tanks (MeshyModel, Strongarm's Meshy GLB): loads, parts move on their own,
## muzzle at the barrel tip, team colours, fallback to the code-built model.
##   godot --headless --path . res://tests/model_test.tscn            -> MODEL TEST n PASS m FAIL
##   DISPLAY=:99 godot --rendering-driver opengl3 --resolution 1600x900 --path . res://tests/model_test.tscn
##     with SHOT=match (red + blue side by side, turrets turned) -> user://strongarm_model_match.png
##          SHOT=split (hull / turret / barrel lifted apart)       -> user://strongarm_split.png
##          PERF=model|code (10 Strongarms in view, frame time + draw calls)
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
	if OS.get_environment("SHOT") != "":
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
	# Muzzle at the barrel tip.
	var gab := gun_m.get_aabb()
	var tip_local := Vector3(0, (gab.position.y + gab.end.y) * 0.5, gab.position.z) * gun_m.scale.x + gun_m.position
	var tip: Vector3 = (blue.gun.get_node("GunVisual") as Node3D).global_transform * tip_local
	var md := blue.muzzle.global_position.distance_to(tip)
	print("muzzle to barrel tip ", md)
	_check(md < 0.35, "muzzle sits at the barrel tip (%.2f m)" % md)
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
	print("MODEL TEST %d PASS %d FAIL" % [_pass, _fail])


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
