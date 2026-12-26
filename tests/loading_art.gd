extends Node3D
## Dev: renders the loading-screen art, one per tank: the tank flying off the lip of a ramp
## with its gun firing, from a low dramatic angle. Writes user://loading_<id>.png.
## Run with a display: TANK=<id> (default all). Convert with tools/make_loading_art.sh.

const TOP := Vector3(0, 0, 92)
var cam: Camera3D
var frame := 0
var ids: Array = []
var current := 0
var tank: Tank
var props: Array[Node] = []
var arena: Arena


func _ready() -> void:
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	arena._ramp(TOP, Vector3(0, 0, 1), 9.0, 11.0, 2.6, Color(0.15, 0.4, 1.0))
	for p in GameConfig.TANKS:
		ids.append((load(p) as TankData).key())
	if OS.get_environment("TANK") != "":
		ids = [OS.get_environment("TANK")]
	cam = Camera3D.new()
	cam.fov = 54.0
	add_child(cam)
	cam.make_current()
	_stage(ids[0])


func _stage(id: String) -> void:
	for n in props:
		n.queue_free()
	props.clear()
	if tank != null:
		tank.queue_free()
	var data: TankData = load("res://data/tanks/%s.tres" % id)
	tank = Tank.new()
	tank.data = data
	tank.team = 0
	tank.is_player = true
	tank.number_index = GameConfig.PLAYER_NUMBERS.get(id, 0)
	tank.respawn_delay = 0.0
	add_child(tank)
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	# Airborne just past the lip, nose up, slight roll.
	tank.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(13), deg_to_rad(-8), deg_to_rad(5))), TOP + Vector3(0.5, 2.6 + 1.2, -2.9))
	tank.turret.rotation.y = deg_to_rad(-14) if OS.get_environment("ICON") == "" else deg_to_rad(10)
	if tank.gun != null:
		tank.gun.rotation.x = deg_to_rad(-3)
	await get_tree().process_frame
	var m := tank.muzzle.global_transform
	var fwd := -m.basis.z.normalized()
	var mp := tank.fx_muzzle_position() # the drawn barrel tip (Meshy models: shorter than the gameplay muzzle)
	# Muzzle flash: hot core, stretched fireball, side jets, light.
	_glow_sphere(mp + fwd * 0.5, Vector3(0.75, 0.75, 1.6), m.basis, Color(1.0, 0.95, 0.7), 6.0)
	_glow_sphere(mp + fwd * 1.3, Vector3(1.4, 1.4, 2.6), m.basis, Color(1.0, 0.55, 0.15), 3.5, 0.85)
	_glow_sphere(mp + fwd * 2.4, Vector3(1.0, 1.0, 1.6), m.basis, Color(1.0, 0.4, 0.1), 2.5, 0.6)
	for s: float in [-1.0, 1.0]:
		_glow_sphere(mp + m.basis.x.normalized() * s * 0.7 + fwd * 0.2, Vector3(0.9, 0.35, 0.35), m.basis, Color(1.0, 0.6, 0.2), 3.0, 0.8)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 7.0
	light.omni_range = 12.0
	add_child(light)
	light.global_position = mp + fwd * 1.2
	props.append(light)
	# Shell tracer streaking ahead.
	var tr := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.12
	cm.height = 9.0
	tr.mesh = cm
	tr.material_override = _glow_mat(Color(1.0, 0.85, 0.5), 5.0, 0.9)
	add_child(tr)
	tr.global_position = mp + fwd * 9.5
	tr.global_basis = Basis.looking_at(fwd).rotated(Basis.looking_at(fwd).x, PI * 0.5)
	props.append(tr)
	# Gun smoke and dust kicked off the ramp lip.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9:
		var p := mp + fwd * (1.5 + i * 0.6) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.6), rng.randf_range(-0.6, 0.6))
		_smoke(p, 0.4 + i * 0.1, Color(0.6, 0.6, 0.6), 0.16 - i * 0.012)
	for i in 14:
		var p := TOP + Vector3(rng.randf_range(-4.0, 4.0), 2.4 + rng.randf_range(0.0, 1.4), rng.randf_range(0.2, 3.5))
		_smoke(p, rng.randf_range(0.5, 1.2), Color(0.62, 0.58, 0.52), rng.randf_range(0.18, 0.35))
	if OS.get_environment("ICON") != "":
		# App icon: from the front and a little above, tight on the tank.
		cam.fov = 40.0
		var ff := Vector3(fwd.x, 0, fwd.z).normalized()
		var rt := ff.cross(Vector3.UP)
		var c := tank.global_position + Vector3(0, 1.3, 0)
		cam.look_at_from_position(c + ff * 11.0 - rt * 3.2 + Vector3(0, 4.2, 0), c + ff * 1.2 + Vector3(0, 0.3, 0), Vector3.UP)
		return
	cam.look_at_from_position(TOP + Vector3(OS.get_environment("CX").to_float() if OS.get_environment("CX") != "" else 15.0, 1.1, OS.get_environment("CZ").to_float() if OS.get_environment("CZ") != "" else -2.0), TOP + Vector3(0.0, OS.get_environment("TY").to_float() if OS.get_environment("TY") != "" else 3.4, -7.5), Vector3.UP)


func _glow_mat(c: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(c.r, c.g, c.b, alpha)
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = mat.albedo_color * Color(minf(energy * 0.3, 1.0), minf(energy * 0.3, 1.0), minf(energy * 0.3, 1.0), 1.0)
	return mat


func _glow_sphere(p: Vector3, s: Vector3, b: Basis, c: Color, energy: float, alpha := 1.0) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	mi.mesh = sm
	mi.material_override = _glow_mat(c, energy, alpha)
	add_child(mi)
	mi.global_transform = Transform3D(b.orthonormalized().scaled_local(s), p)
	props.append(mi)


func _smoke(p: Vector3, r: float, c: Color, alpha: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(c.r, c.g, c.b, maxf(alpha, 0.05))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p
	props.append(mi)


func _process(_d: float) -> void:
	frame += 1
	if frame % 8 == 0:
		get_viewport().get_texture().get_image().save_png("user://loading_%s.png" % ids[current])
		print("LOADING ART ", ids[current])
		current += 1
		if current >= ids.size():
			get_tree().quit()
			return
		frame = 0
		_stage(ids[current])
