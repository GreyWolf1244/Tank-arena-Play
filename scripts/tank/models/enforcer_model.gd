class_name EnforcerModel
extends RefCounted
## Enforcer "Medium", after Daniel's tank card (2026-12-07): a black/charcoal tank with big
## angular white armour panels crossed by blue diagonal stripes, GSL on the turret flank and
## 04 on the hull side. Up front a heavy ram bumper: a beam with yellow-black hazard blocks
## and a ram block in front of each track, blue headlight strips in the nose corners. Six road
## wheels a side behind segmented side skirts, an angular faceted turret with a box sensor /
## camera on the roof and a tall antenna, and a fairly long gun with a blue band near a thick
## muzzle. The team shows in the light strips and a band along the skirts.
## "Oh. You thought." (the perk) lights the blue band and throws arcs along the barrel:
## set_charged().
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.6). The turret node sits at
## (0, 1.6, turret_offset_z); its outline stays inside the armour profile Tank builds from
## turret_size (front face sloped back by 0.45 m per metre of height).

const TEX_CAMO := preload("res://textures/tanks/camo_enforcer.jpg")
const TEX_HAZARD := preload("res://textures/tanks/hazard.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const ROOF := 1.6
const TRACK_X := 1.5
const TRACK_W := 0.86
const WHEEL_R := 0.4
const WHEEL_Y := 0.46
const BLUE := Color(0.12, 0.42, 1.0)
const BAND_IDLE := Color(0.1, 0.3, 0.95)
const TRACK_LOOP := [
	Vector2(-3.0, 0.05), Vector2(3.0, 0.05), Vector2(3.4, 0.28), Vector2(3.55, 0.62),
	Vector2(3.35, 0.95), Vector2(-3.3, 0.97), Vector2(-3.6, 0.66), Vector2(-3.35, 0.28),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.16, 0.55, 0.3)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.94, 0.94, 0.94)
	m.hazard = ModelKit.tex_mat(TEX_HAZARD, 1.6, 0.6, 0.2)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.55, 0.55, 0.57)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.06, 0.06, 0.065), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.3, 0.3, 0.31), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.55, 0.45)
	m.paint = MeshUtil.material(Color(0.1, 0.32, 0.95), 0.0, 0.5, 0.25) # Enforcer blue
	m.white = MeshUtil.material(Color(0.87, 0.87, 0.86), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.25, 0.55, 1.0), 1.6, 0.3, 0.0) # blue headlight strips
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.04, 0.06, 0.09), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	# Charged rounds glow: always emission-enabled so it stays its own material; a dim blue
	# band while idle, bright and pulsing while the perk runs.
	m.charge = MeshUtil.material(BAND_IDLE, 0.0, 0.4, 0.3)
	m.charge.emission_enabled = true
	m.charge.emission = BLUE
	m.charge.emission_energy_multiplier = 0.35
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.gsl.albedo_color = Color(0.07, 0.07, 0.08) # dark GSL on the white turret panel
	m.number_dark = ModelKit.decal_mat(TEX_NUMBERS)
	m.number_dark.albedo_color = Color(0.06, 0.06, 0.06)
	var idx := tank.number_index % 16
	m.number_dark.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number_dark.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_bumper(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	tank.set_meta("enforcer_charge", m.charge)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


## Charged rounds indicator: the blue barrel band pulses bright while the perk runs (the arcs
## along the barrel are AbilityKit's ElectricArcs). Dim blue otherwise; dark on a wreck.
static func set_charged(tank: Tank, on: bool, t := 0.0) -> void:
	var mat: StandardMaterial3D = tank.get_meta("enforcer_charge", null)
	if mat == null:
		return
	var e := (2.8 + 1.2 * sin(t * 17.0) * sin(t * 5.0)) if on else (0.35 if tank.alive else 0.0)
	if not is_equal_approx(mat.emission_energy_multiplier, e):
		mat.emission_energy_multiplier = e


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## A flat plate on a side face (x = const), as a thin loft through four (z, y) corners.
static func _side_plate(tank: Tank, parent: Node3D, x: float, side: float, quad: Array, mat: Material, thick := 0.025) -> void:
	var ring := func(xx: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p: Vector2 in quad:
			out.append(Vector3(xx, p.y, p.x))
		return out
	tank.add_mesh(parent, MeshUtil.loft([ring.call(x - side * 0.004), ring.call(x + side * thick)]), Vector3.ZERO, mat)


# ---------------------------------------------------------------- running gear

static func _running_gear(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * TRACK_X
		var n := TRACK_LOOP.size()
		for i in n:
			var a: Vector2 = TRACK_LOOP[i]
			var b: Vector2 = TRACK_LOOP[(i + 1) % n]
			var d := b - a
			var mid := (a + b) * 0.5
			var inward := Vector2(d.y, -d.x).normalized() * 0.06
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.12, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		# Block-link grousers on the ground run (the card's chunky track).
		for k in 19:
			tank.add_box(hull, Vector3(TRACK_W + 0.05, 0.06, 0.15), Vector3(x, 0.0, -2.95 + k * 0.328), m.metal)
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.45 + k * 0.98), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.64, -3.28), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.62, 3.22), 0.32, side, m, TRACK_W)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.09, 0.09), Vector3(x, 0.62 + sin(ang) * 0.34, 3.22 + cos(ang) * 0.34), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.04, 0.5, 1.0, -3.5), _rect(1.06, 0.4, 1.15, -3.0),
		_rect(1.06, 0.4, 1.15, 3.2), _rect(1.04, 0.5, 1.1, 3.5),
	]), Vector3.ZERO, m.camo)
	# Upper hull over the tracks: faceted, with big chamfers on the top corners.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c), Vector2(w - c * 1.2, yt),
			Vector2(-(w - c * 1.2), yt), Vector2(-w, yt - c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.78, 0.98, 1.2, -3.56, 0.08),
		sec.call(1.96, 1.08, 1.42, -3.22, 0.14),
		sec.call(1.98, 1.1, ROOF, -2.62, 0.22),
		sec.call(1.98, 1.1, ROOF, 3.18, 0.22),
		sec.call(1.9, 1.12, 1.44, 3.52, 0.16),
	]), Vector3.ZERO, m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * 1.985
		# Segmented side skirts over the upper wheels, lower front edge raked back.
		var segs := [[-3.15, -1.62], [-1.56, -0.04], [0.02, 1.58], [1.64, 3.18]]
		for s in segs:
			var z0: float = s[0]
			var z1: float = s[1]
			var y0f := 0.78 if z0 < -3.0 else 0.62
			_side_plate(tank, hull, sx, side, [Vector2(z0, y0f), Vector2(z1, 0.62), Vector2(z1, 1.12), Vector2(z0, 1.12)], m.camo, 0.07)
			tank.add_box(hull, Vector3(0.09, 0.08, z1 - z0), Vector3(sx + side * 0.03, 0.6, (z0 + z1) * 0.5), m.dark)
			for b in 2:
				tank.add_box(hull, Vector3(0.04, 0.05, 0.05), Vector3(sx + side * 0.08, 1.02, z0 + 0.2 + b * (z1 - z0 - 0.4)), m.hub)
		# Team band along the skirt tops, light strip on the hull flank.
		tank.add_box(hull, Vector3(0.04, 0.06, 6.0), Vector3(sx + side * 0.075, 1.14, 0.05), m.team)
		tank.add_box(hull, Vector3(0.04, 0.05, 2.2), Vector3(sx + side * 0.02, 1.5, 1.6), m.light)
		# 04 on the hull side, dark on a white plate (like the card), front half.
		_side_plate(tank, hull, sx, side, [Vector2(-1.75, 1.16), Vector2(-0.8, 1.16), Vector2(-0.95, 1.52), Vector2(-1.75, 1.52)], m.white, 0.02)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.025, 1.34, -1.3), Vector3(side, 0, 0), Vector2(0.62, 0.62), m.number_dark, side)
		# Blue diagonal stripes on the rear flank.
		for k in 2:
			var z0 := 0.4 + k * 0.42
			_side_plate(tank, hull, sx, side, [Vector2(z0, 1.12), Vector2(z0 + 0.2, 1.12), Vector2(z0 + 0.5, 1.56), Vector2(z0 + 0.3, 1.56)], m.paint, 0.015)
		# Headlights: blue strips in the nose corners, two per side.
		tank.add_box(hull, Vector3(0.7, 0.2, 0.06), Vector3(side * 1.32, 1.2, -3.43), m.dark)
		tank.add_box(hull, Vector3(0.56, 0.06, 0.05), Vector3(side * 1.32, 1.25, -3.47), m.bar)
		tank.add_box(hull, Vector3(0.56, 0.06, 0.05), Vector3(side * 1.32, 1.15, -3.47), m.bar)
		# Stowage boxes on the rear deck beside the turret, tail lights, mud flaps.
		ModelKit.lbox(tank, hull, Vector3(0.42, 0.26, 1.1), Vector3(side * 1.66, ROOF + 0.13, 2.55), m.camo)
		tank.add_box(hull, Vector3(0.22, 0.08, 0.05), Vector3(side * 1.7, 1.35, 3.53), m.tail)
		tank.add_box(hull, Vector3(0.8, 0.36, 0.05), Vector3(side * TRACK_X, 0.66, 3.56), m.wheel)
		# Grab rails on the glacis edges.
		tank.add_box(hull, Vector3(0.05, 0.05, 0.9), Vector3(side * 1.55, ROOF + 0.04, -2.1), m.metal)
	# Glacis: driver's hatch and vision blocks, a centre panel line, the deck engine grille.
	tank.add_box(hull, Vector3(0.9, 0.08, 0.5), Vector3(0, ROOF + 0.02, -2.3), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.18, 0.08, 0.04), Vector3(-0.24 + k * 0.24, ROOF + 0.06, -2.56), m.glass)
	for k in 5:
		tank.add_box(hull, Vector3(1.6, 0.03, 0.08), Vector3(0, ROOF + 0.015, 2.0 + k * 0.22), m.wheel)
	# Rear plate: exhausts.
	for sx: float in [-0.55, 0.55]:
		tank.add_box(hull, Vector3(0.46, 0.22, 0.1), Vector3(sx, 1.25, 3.54), m.metal)
		tank.add_box(hull, Vector3(0.32, 0.1, 0.04), Vector3(sx, 1.25, 3.6), m.wheel)


## The ram bumper: a heavy beam across the nose with two hazard blocks, and a ram block in
## front of each track with a hazard face and a blue strip.
static func _bumper(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	ModelKit.lbox(tank, hull, Vector3(2.3, 0.34, 0.34), Vector3(0, 0.78, -3.66), m.metal)
	ModelKit.lbox(tank, hull, Vector3(2.0, 0.08, 0.3), Vector3(0, 0.98, -3.62), m.dark)
	for side: float in [-1.0, 1.0]:
		# Hazard blocks on the beam.
		ModelKit.lbox(tank, hull, Vector3(0.5, 0.6, 0.36), Vector3(side * 0.72, 0.8, -3.86), m.hazard)
		ModelKit.lbox(tank, hull, Vector3(0.56, 0.1, 0.42), Vector3(side * 0.72, 1.14, -3.85), m.dark)
		ModelKit.lbox(tank, hull, Vector3(0.56, 0.1, 0.42), Vector3(side * 0.72, 0.46, -3.85), m.dark)
		# Ram blocks in front of the tracks: chamfered dark steel with a hazard face.
		var rx := side * TRACK_X
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.42, 0.3, 1.0, -3.5, rx), _rect(0.42, 0.3, 1.0, -3.78, rx), _rect(0.34, 0.38, 0.92, -3.92, rx),
		]), Vector3.ZERO, m.dark)
		ModelKit.lbox(tank, hull, Vector3(0.5, 0.26, 0.04), Vector3(rx, 0.56, -3.93), m.hazard)
		tank.add_box(hull, Vector3(0.44, 0.06, 0.04), Vector3(rx, 0.8, -3.94), m.bar)
		for k in 2:
			tank.add_box(hull, Vector3(0.06, 0.06, 0.05), Vector3(rx + (k - 0.5) * 0.5, 0.92, -3.93), m.hub)


# ---------------------------------------------------------------- turret

## Faceted turret outline at height y (turret space): a narrow front between angled cheeks,
## vertical flanks up to the knee, then a chamfer in to the roof.
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var knee := 0.6
	var top_in := 0.26 * clampf((y - knee) / (ts.y - knee), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.02 - inset - top_in
	var zf := -hz + 0.45 * y + 0.04 + inset
	var zr := hz - 0.06 - inset - 0.3 * top_in
	var front := 0.62 - top_in * 0.5
	var pts := PackedVector2Array([
		Vector2(-front, zf), Vector2(front, zf), Vector2(w, zf + 0.62), Vector2(w, zr - 0.42),
		Vector2(w - 0.32, zr), Vector2(-w + 0.32, zr), Vector2(-w, zr - 0.42), Vector2(-w, zf + 0.62),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, y, p.y))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(ts, 0.0, 0.06), _outline(ts, 0.1), _outline(ts, 0.6), _outline(ts, H),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.18
	collar.bottom_radius = 1.24
	collar.height = 0.12
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.1), m.metal)
	# Mantlet base the gun shield sits in.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(0.62, 0.12, 0.76, -1.5), _rect(0.62, 0.12, 0.76, -1.66), _rect(0.56, 0.18, 0.7, -1.72),
	]), Vector3.ZERO, m.dark)
	for side: float in [-1.0, 1.0]:
		var sx := side * (ts.x * 0.5 - 0.02)
		# Big white flank panel with two blue diagonal stripes and a dark GSL (the card).
		_side_plate(tank, turret, sx, side, [Vector2(-1.08, 0.12), Vector2(1.1, 0.12), Vector2(1.1, 0.58), Vector2(-1.08, 0.58)], m.white, 0.02)
		for b in [[0.38, 0.16], [0.64, 0.08]]:
			var z0: float = b[0]
			var w: float = b[1]
			_side_plate(tank, turret, sx + side * 0.02, side, [Vector2(z0, 0.12), Vector2(z0 + w, 0.12), Vector2(z0 + w + 0.3, 0.58), Vector2(z0 + 0.3, 0.58)], m.paint, 0.012)
		ModelKit.decal(tank, turret, Vector3(sx + side * 0.025, 0.36, -0.42), Vector3(side, 0, 0), Vector2(1.45, 0.45), m.gsl, side)
		# Team light strip low on the flank, blue strip on the cheek.
		tank.add_box(turret, Vector3(0.04, 0.05, 1.6), Vector3(sx + side * 0.03, 0.08, 0.1), m.light)
		# Smoke dischargers on the rear corners, vision blocks on the cheeks.
		for k in 3:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.065
			tube.bottom_radius = 0.075
			tube.height = 0.28
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, Vector3(side * (1.0 - k * 0.05), H + 0.05, 0.75 + k * 0.17), m.metal, Vector3(-1.0, side * 0.6, 0))
		tank.add_box(turret, Vector3(0.2, 0.12, 0.26), Vector3(side * 0.72, H + 0.06, -0.95), m.metal)
		tank.add_box(turret, Vector3(0.15, 0.06, 0.03), Vector3(side * 0.72, H + 0.07, -1.09), m.glass)
	# Roof: the box sensor / camera on a post (front centre-right), commander's cupola, hatch,
	# a rear bustle rack and the antenna.
	tank.add_box(turret, Vector3(0.16, 0.22, 0.16), Vector3(0.3, H + 0.11, -0.45), m.metal)
	ModelKit.lbox(tank, turret, Vector3(0.66, 0.34, 0.5), Vector3(0.3, H + 0.38, -0.45), m.dark)
	ModelKit.lbox(tank, turret, Vector3(0.7, 0.06, 0.54), Vector3(0.3, H + 0.58, -0.45), m.metal)
	tank.add_box(turret, Vector3(0.36, 0.2, 0.03), Vector3(0.3, H + 0.38, -0.71), m.glass)
	tank.add_box(turret, Vector3(0.08, 0.08, 0.03), Vector3(0.3, H + 0.38, -0.73), m.bar)
	for sxx: float in [-0.04, 0.64]:
		tank.add_box(turret, Vector3(0.03, 0.06, 0.2), Vector3(sxx, H + 0.4, -0.5), m.bar)
	var cup := CylinderMesh.new()
	cup.top_radius = 0.32
	cup.bottom_radius = 0.36
	cup.height = 0.2
	cup.radial_segments = 12
	tank.add_mesh(turret, cup, Vector3(-0.5, H + 0.1, 0.35), m.metal)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		tank.add_box(turret, Vector3(0.1, 0.06, 0.04), Vector3(-0.5 + sin(a) * 0.3, H + 0.19, 0.35 + cos(a) * 0.3), m.glass)
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.28
	hatch.bottom_radius = 0.3
	hatch.height = 0.08
	hatch.radial_segments = 12
	tank.add_mesh(turret, hatch, Vector3(0.45, H + 0.04, 0.6), m.metal)
	tank.add_box(turret, Vector3(2.0, 0.08, 0.06), Vector3(0, H - 0.2, 1.72), m.metal)
	tank.add_box(turret, Vector3(2.0, 0.08, 0.06), Vector3(0, 0.25, 1.72), m.metal)
	for k in 4:
		tank.add_box(turret, Vector3(0.06, 0.6, 0.06), Vector3(-0.9 + k * 0.6, 0.48, 1.72), m.metal)
	tank.add_box(turret, Vector3(0.14, 0.1, 0.14), Vector3(-0.85, H + 0.05, 1.2), m.metal)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.01
	rod.bottom_radius = 0.022
	rod.height = 2.4
	rod.radial_segments = 4
	tank.add_mesh(turret, rod, Vector3(-0.85, H + 1.3, 1.2), m.wheel)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Angular gun shield in the mantlet.
	var sh := func(w: float, h: float, z: float) -> PackedVector3Array:
		var c := 0.1
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
			Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.5, 0.3, 0.05), sh.call(0.5, 0.3, -0.45), sh.call(0.4, 0.24, -0.62)]), Vector3.ZERO, m.camo)
	# Collar, tube, fume extractor, blue band, thick muzzle.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.27, -0.6), ModelKit.octagon(0.27, -0.95), ModelKit.octagon(0.2, -1.02)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.16, -1.0), ModelKit.octagon(0.145, -(L - 0.62))]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.17, -2.1), ModelKit.octagon(0.22, -2.25), ModelKit.octagon(0.22, -2.85), ModelKit.octagon(0.17, -3.0)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.168, -(L - 1.3)), ModelKit.octagon(0.168, -(L - 0.9))]), Vector3.ZERO, m.charge)
	var mz := -(L - 0.62)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.17, mz), ModelKit.octagon(0.27, mz - 0.08), ModelKit.octagon(0.27, -L + 0.06), ModelKit.octagon(0.24, -L)]), Vector3.ZERO, m.metal)
	for side: float in [-1.0, 1.0]:
		tank.add_box(gun, Vector3(0.05, 0.14, 0.26), Vector3(side * 0.255, 0, -L + 0.28), m.bore)
	var bore := CylinderMesh.new()
	bore.top_radius = 0.15
	bore.bottom_radius = 0.15
	bore.height = 0.02
	bore.radial_segments = 12
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))
