class_name DuoModel
extends RefCounted
## Duo "Striker", after Daniel's card: a big main battle tank on six road wheels, black with
## blue and white slashes, 07 and GSL on the flanks, blue light bars in the nose, a long
## angular turret ringed with sensor boxes, and a long gun with white bands and a muzzle
## brake. Two whip antennas. The team shows in the lights and a team-colour band.
## (Built from the Ripoff model's parts list, re-proportioned.)
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at about 1.6).

const TEX_CAMO := preload("res://textures/tanks/camo_duo.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.45
const TRACK_W := 0.78
const WHEEL_R := 0.38
const WHEEL_Y := 0.46
const TRACK_LOOP := [
	Vector2(-2.7, 0.05), Vector2(2.75, 0.05), Vector2(3.2, 0.26), Vector2(3.38, 0.62),
	Vector2(3.18, 0.95), Vector2(-3.1, 0.97), Vector2(-3.42, 0.68), Vector2(-3.15, 0.28),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.17, 0.55, 0.35)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.92, 0.92, 0.92)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.34, 0.34, 0.34), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.14, 0.32, 0.88), 0.0, 0.5, 0.25) # Duo blue
	m.white = MeshUtil.material(Color(0.88, 0.88, 0.86), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.45, 0.7, 1.0), 3.0, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.02, 0.02, 0.02), 0.0, 0.9, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_sides(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


static func _running_gear(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * TRACK_X
		var n := TRACK_LOOP.size()
		for i in n:
			var a: Vector2 = TRACK_LOOP[i]
			var b: Vector2 = TRACK_LOOP[(i + 1) % n]
			var d := b - a
			var mid := (a + b) * 0.5
			var inward := Vector2(d.y, -d.x).normalized() * 0.05
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.11, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.4 + k * 0.96), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.62, 3.1), 0.32, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.66, -3.08), 0.3, side, m, TRACK_W)
		for k in 3:
			tank.add_box(hull, Vector3(0.14, 0.12, 0.26), Vector3(x, 1.0, -1.9 + k * 1.9), m.wheel)


## Sloped side armour over the tracks, with the number, the GSL mark and the slashes.
static func _sides(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var sec := func(top: float, bottom: float, outer: float, z: float) -> PackedVector3Array:
			return MeshUtil.ring(PackedVector2Array([
				Vector2(1.0, bottom), Vector2(outer - 0.05, bottom), Vector2(outer + 0.06, bottom + (top - bottom) * 0.4),
				Vector2(outer - 0.22, top), Vector2(1.0, top),
			]), Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([
			sec.call(1.12, 0.92, 1.7, -3.55),
			sec.call(1.42, 0.68, 1.9, -2.9),
			sec.call(1.5, 0.66, 1.92, 2.7),
			sec.call(1.36, 0.8, 1.78, 3.4),
		]), Vector3.ZERO, m.camo)
		# Orange and white slashes running up and back.
		for k in 3:
			var col: Material = m.white if k == 1 else m.paint
			var s := tank.add_box(hull, Vector3(0.03, 0.82, 0.34 if k != 1 else 0.24), Vector3(side * 1.935, 1.07, 0.6 + k * 0.42), col)
			s.rotation.x = -0.55
		var s2 := tank.add_box(hull, Vector3(0.03, 0.8, 0.5), Vector3(side * 1.93, 1.07, 2.35), m.paint)
		s2.rotation.x = -0.55
		ModelKit.decal(tank, hull, Vector3(side * 1.945, 1.08, -0.75), Vector3(side * 0.96, 0.28, 0.0).normalized(), Vector2(1.0, 1.0), m.number, side)
		ModelKit.decal(tank, hull, Vector3(side * 1.92, 1.16, 1.55 if side > 0 else 1.55), Vector3(side * 0.96, 0.28, 0.0).normalized(), Vector2(1.1, 0.34), m.gsl, side)
		tank.add_box(hull, Vector3(0.05, 0.07, 5.8), Vector3(side * 1.8, 1.47, 0.0), m.team)
		# Nose light bar on each front corner, tow hook, tail light.
		tank.add_box(hull, Vector3(0.72, 0.08, 0.05), Vector3(side * 1.25, 1.02, -3.48), m.bar)
		tank.add_box(hull, Vector3(0.14, 0.12, 0.05), Vector3(side * 0.75, 1.02, -3.47), m.light)
		tank.add_box(hull, Vector3(0.16, 0.2, 0.14), Vector3(side * 0.95, 0.66, -3.42), m.metal)
		tank.add_box(hull, Vector3(0.24, 0.09, 0.05), Vector3(side * 1.6, 1.2, 3.42), m.tail)


static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var sec := func(xb: float, yb: float, ys: float, xr: float, yt: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-xb, yb), Vector2(xb, yb), Vector2(xb, ys), Vector2(xr, yt), Vector2(-xr, yt), Vector2(-xb, ys),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	# Long wedge: a sharp nose rising to a flat deck.
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.0, 0.62, 0.9, 0.8, 0.98, -3.5),
		sec.call(1.05, 0.48, 1.15, 0.9, 1.3, -2.6),
		sec.call(1.05, 0.44, 1.3, 0.92, 1.55, -1.2),
		sec.call(1.05, 0.44, 1.3, 0.92, 1.55, 2.9),
		sec.call(1.0, 0.52, 1.2, 0.86, 1.4, 3.45),
	]), Vector3.ZERO, m.camo)
	# Glacis slash and a white chevron.
	var g1 := tank.add_box(hull, Vector3(1.86, 0.03, 0.34), Vector3(0, 1.17, -2.95), m.paint)
	g1.rotation.x = 0.33
	var g2 := tank.add_box(hull, Vector3(1.86, 0.03, 0.12), Vector3(0, 1.27, -2.62), m.white)
	g2.rotation.x = 0.33
	tank.add_box(hull, Vector3(0.6, 0.06, 0.04), Vector3(0, 0.95, -3.52), m.bar)
	# Driver's hatch and vision blocks, engine deck grilles, exhausts.
	tank.add_box(hull, Vector3(0.55, 0.08, 0.5), Vector3(0.55, 1.58, -1.6), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.12, 0.07, 0.05), Vector3(0.38 + k * 0.17, 1.6, -1.87), m.glass)
	for k in 5:
		tank.add_box(hull, Vector3(1.5, 0.05, 0.14), Vector3(0, 1.58, 1.7 + k * 0.26), m.wheel)
	for sx: float in [-0.6, 0.6]:
		tank.add_box(hull, Vector3(0.4, 0.22, 0.12), Vector3(sx, 1.1, 3.48), m.metal)
	# Stowage boxes on the rear deck.
	ModelKit.lbox(tank, hull, Vector3(0.6, 0.32, 1.2), Vector3(-1.3, 1.62, 2.4), m.camo)
	ModelKit.lbox(tank, hull, Vector3(0.6, 0.32, 1.2), Vector3(1.3, 1.62, 2.4), m.camo)
	tank.add_box(hull, Vector3(0.62, 0.04, 0.26), Vector3(1.3, 1.79, 2.0), m.paint)
	tank.add_box(hull, Vector3(0.62, 0.04, 0.26), Vector3(-1.3, 1.79, 2.0), m.paint)


static func _outline(scale: float, z_shift: float, y: float) -> PackedVector3Array:
	var pts := PackedVector2Array([
		Vector2(-0.55, -1.95), Vector2(0.55, -1.95), Vector2(1.35, -1.25), Vector2(1.45, 0.6),
		Vector2(1.3, 1.75), Vector2(-1.3, 1.75), Vector2(-1.45, 0.6), Vector2(-1.35, -1.25),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(0.94, 0.0, 0.0), _outline(1.0, 0.0, 0.42), _outline(0.86, 0.1, 0.84),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.2
	collar.bottom_radius = 1.28
	collar.height = 0.12
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.1), m.metal)
	for side: float in [-1.0, 1.0]:
		tank.add_box(turret, Vector3(0.04, 0.07, 2.2), Vector3(side * 1.44, 0.16, 0.2), m.team)
		var s := tank.add_box(turret, Vector3(0.03, 0.6, 0.3), Vector3(side * 1.42, 0.44, -0.5), m.paint)
		s.rotation.x = -0.5
		var w := tank.add_box(turret, Vector3(0.03, 0.6, 0.14), Vector3(side * 1.42, 0.44, -0.18), m.white)
		w.rotation.x = -0.5
		# Side stowage / smoke dischargers.
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.42, 1.2), Vector3(side * 1.52, 0.42, 0.9), m.camo)
		for k in 3:
			tank.add_box(turret, Vector3(0.14, 0.14, 0.2), Vector3(side * 1.25, 0.95, -1.0 + k * 0.22), m.metal)
	# Sensor boxes along the roof, each with a lit lens facing out.
	var sensors := [Vector3(-0.85, 0.98, -0.6), Vector3(-0.35, 1.02, -0.9), Vector3(0.45, 1.0, -0.75), Vector3(0.95, 0.98, -0.3), Vector3(0.0, 1.06, 0.4)]
	for p: Vector3 in sensors:
		ModelKit.lbox(tank, turret, Vector3(0.36, 0.3, 0.42), p, m.camo)
		tank.add_box(turret, Vector3(0.12, 0.12, 0.04), p + Vector3(0, 0.02, -0.22), m.light)
	tank.add_box(turret, Vector3(0.62, 0.08, 0.6), Vector3(0.55, 0.88, 0.7), m.metal)
	# Two whip antennas at the back.
	for ax: float in [-0.85, 0.9]:
		var rod := CylinderMesh.new()
		rod.top_radius = 0.012
		rod.bottom_radius = 0.025
		rod.height = 2.6
		rod.radial_segments = 4
		tank.add_mesh(turret, rod, Vector3(ax, 0.84 + 1.3, 1.35), m.wheel)
		tank.add_box(turret, Vector3(0.14, 0.12, 0.14), Vector3(ax, 0.84, 1.35), m.metal)


static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.5, 0.3), ModelKit.octagon(0.5, -0.45), ModelKit.octagon(0.34, -0.7)]), Vector3.ZERO, m.camo)
	var L := tank.data.barrel_length
	var tube := CylinderMesh.new()
	tube.top_radius = 0.15
	tube.bottom_radius = 0.19
	tube.height = L - 0.9
	tube.radial_segments = 12
	tank.add_mesh(gun, tube, Vector3(0, 0, -(0.6 + L - 0.3) * 0.5), m.metal, Vector3(PI * 0.5, 0, 0))
	# Thermal sleeve bands: black, white, black, white, as on the card.
	var bands := [[-1.3, 0.5, m.wheel], [-2.1, 0.45, m.white], [-3.1, 0.4, m.wheel], [-3.9, 0.35, m.white]]
	for b in bands:
		var sl := CylinderMesh.new()
		sl.top_radius = 0.205
		sl.bottom_radius = 0.205
		sl.height = b[1]
		sl.radial_segments = 12
		tank.add_mesh(gun, sl, Vector3(0, 0, b[0]), b[2], Vector3(PI * 0.5, 0, 0))
	var brake := CylinderMesh.new()
	brake.top_radius = 0.27
	brake.bottom_radius = 0.27
	brake.height = 0.5
	brake.radial_segments = 8
	tank.add_mesh(gun, brake, Vector3(0, 0, -L + 0.22), m.wheel, Vector3(PI * 0.5, 0, 0))
	var bore := CylinderMesh.new()
	bore.top_radius = 0.12
	bore.bottom_radius = 0.12
	bore.height = 0.02
	bore.radial_segments = 10
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.04), m.bore, Vector3(PI * 0.5, 0, 0))
	for side: float in [-1.0, 1.0]:
		tank.add_box(gun, Vector3(0.12, 0.2, 0.3), Vector3(side * 0.27, 0, -L + 0.22), m.bore)
