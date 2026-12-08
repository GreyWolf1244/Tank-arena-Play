class_name MirageModel
extends RefCounted
## Mirage "APC light", after Daniel's reference card (2026-12-08; the card is for looks only,
## the stats come from his units doc): an angular, boxy light APC hull in blue / white / black
## digital-block camo (camo_mirage.jpg). Big faceted front corner blocks over the tracks, each
## with a pair of glowing blue light strips, a raised centre glacis with tow shackles under it,
## six road wheels a side behind straight skirts with 07 on the middle skirt plate, a low wedge
## turret with a glowing blue strip on each cheek and GSL on the side, a sensor box with lenses
## on the roof, a whip antenna at the back, and a long chain-gun barrel ending in a boxy
## double-port muzzle. The team shows in the light strips along the skirts and turret.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at ROOF). The turret node sits at
## (0, ROOF, turret_offset_z); its outline stays inside the armour profile Tank builds from
## turret_size (front face sloped back by 0.45 m per metre of height).

const TEX_CAMO := preload("res://textures/tanks/camo_mirage.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl_white.png")

const ROOF := 1.5
const TRACK_X := 1.5
const TRACK_W := 0.8
const WHEEL_R := 0.4
const WHEEL_Y := 0.44
const BLUE := Color(0.28, 0.66, 1.0) ## the card's glowing light strips
const BAR_E := 1.8 ## light strip emission, idle
const TRACK_LOOP := [
	Vector2(-3.1, 0.05), Vector2(3.1, 0.05), Vector2(3.5, 0.28), Vector2(3.62, 0.6),
	Vector2(3.42, 0.9), Vector2(-3.35, 0.92), Vector2(-3.72, 0.62), Vector2(-3.45, 0.28),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.085, 0.78, 0.0) # big blocks like the card; matt, no metal (sky reflections turned white blue and black navy)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.95, 0.95, 0.96)
	m.camo.specular_mode = BaseMaterial3D.SPECULAR_DISABLED # keeps the black black (Ghost's lesson)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.42, 0.43, 0.46)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.05, 0.05, 0.055), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.26, 0.27, 0.29), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.05, 0.052, 0.06), 0.0, 0.5, 0.45)
	m.paint = MeshUtil.material(Color(0.37, 0.78, 1.0), 0.0, 0.6, 0.0) # Mirage sky blue #5EC8FF (Daniel 2026-12-08)
	m.white = MeshUtil.material(Color(0.84, 0.85, 0.87), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	# The blue strips: always emission-enabled so they stay their own material (The real me
	# pulses them bright, set_buff).
	m.bar = MeshUtil.material(BLUE, BAR_E, 0.3, 0.0)
	m.lens = MeshUtil.material(Color(0.2, 0.5, 1.0), 1.4, 0.2, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.04, 0.05, 0.09), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.012, 0.012, 0.012), 0.0, 0.9, 0.0)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.95, 0.95, 0.97)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.gsl.albedo_color = Color(0.95, 0.95, 0.96)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	tank.set_meta("mirage_glow", m.bar)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


## The real me: the blue light strips burn bright and flicker while the buff runs.
static func set_buff(tank: Tank, on: bool, t := 0.0) -> void:
	var mat: StandardMaterial3D = tank.get_meta("mirage_glow", null)
	if mat == null:
		return
	var e := (4.5 + 1.5 * sin(t * 14.0)) if on else (BAR_E if tank.alive else 0.0)
	if not is_equal_approx(mat.emission_energy_multiplier, e):
		mat.emission_energy_multiplier = e
	var c := Color(0.55, 0.85, 1.0) if on else BLUE
	if mat.emission != c:
		mat.emission = c
		mat.albedo_color = c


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
		for k in 20:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.06, 0.15), Vector3(x, 0.0, -3.05 + k * 0.32), m.metal)
		# Six big road wheels (the card), idler up front, drive sprocket at the rear.
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.55 + k * 1.02), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.62, -3.42), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, 3.32), 0.32, side, m, TRACK_W)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.08, 0.08), Vector3(x, 0.6 + sin(ang) * 0.34, 3.32 + cos(ang) * 0.34), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks, raked up under the nose.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(0.92, 0.62, 0.92, -3.72), _rect(1.0, 0.42, 1.0, -3.15),
		_rect(1.0, 0.42, 1.0, 3.3), _rect(0.96, 0.52, 1.0, 3.6),
	]), Vector3.ZERO, m.camo)
	# Upper hull: a boxy APC body over the tracks, sides leaning in toward the roof, big
	# chamfers, a short steep glacis.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c * 1.6), Vector2(w - c * 1.3, yt),
			Vector2(-(w - c * 1.3), yt), Vector2(-w, yt - c * 1.6),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.7, 0.84, 1.08, -3.8, 0.08),
		sec.call(1.94, 0.9, 1.22, -3.55, 0.12),
		sec.call(1.96, 0.94, 1.42, -2.55, 0.2),
		sec.call(1.96, 0.94, ROOF, -1.9, 0.22),
		sec.call(1.96, 0.94, ROOF, 3.25, 0.22),
		sec.call(1.88, 0.96, 1.32, 3.62, 0.16),
	]), Vector3.ZERO, m.camo)
	# Raised centre glacis plate between the corner blocks (the card's split front).
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.66, 0.86, 1.12, -3.78, 0.06), sec.call(0.74, 0.98, 1.44, -2.5, 0.1), sec.call(0.74, 0.98, ROOF + 0.05, -1.85, 0.1),
	]), Vector3.ZERO, m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * 1.965
		var hx := side * 1.32
		# Faceted front corner block over each track, with the pair of glowing blue strips.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.5, 0.74, 1.12, -3.66, hx), _rect(0.52, 0.72, 1.2, -3.86, hx), _rect(0.44, 0.78, 1.12, -3.98, hx),
		]), Vector3.ZERO, m.camo)
		tank.add_box(hull, Vector3(0.82, 0.24, 0.04), Vector3(hx, 0.96, -4.0), m.dark)
		for lx: float in [-0.19, 0.19]:
			tank.add_box(hull, Vector3(0.32, 0.07, 0.04), Vector3(hx + lx, 0.97, -4.02), m.bar)
		# Dark lower nose plate over the idler.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.42, 0.4, 0.74, -3.5, side * TRACK_X), _rect(0.42, 0.44, 0.74, -3.74, side * TRACK_X), _rect(0.36, 0.52, 0.72, -3.84, side * TRACK_X),
		]), Vector3.ZERO, m.dark)
		# Tow shackles under the glacis.
		var sh := TorusMesh.new()
		sh.inner_radius = 0.07
		sh.outer_radius = 0.12
		sh.rings = 10
		sh.ring_segments = 6
		tank.add_mesh(hull, sh, Vector3(side * 0.48, 0.64, -3.82), m.metal, Vector3(0, 0, PI * 0.5))
		tank.add_box(hull, Vector3(0.12, 0.1, 0.12), Vector3(side * 0.48, 0.78, -3.76), m.dark)
		# Straight side skirts over the upper wheels: four panels, front one raked.
		var segs := [[-3.4, -1.9], [-1.84, -0.1], [-0.04, 1.7], [1.76, 3.3]]
		for i in segs.size():
			var z0: float = segs[i][0]
			var z1: float = segs[i][1]
			var y0f := 0.8 if i == 0 else 0.58
			_side_plate(tank, hull, sx, side, [Vector2(z0, y0f), Vector2(z1, 0.58), Vector2(z1, 1.12), Vector2(z0 + 0.1, 1.12)], m.camo, 0.07)
			tank.add_box(hull, Vector3(0.09, 0.07, z1 - z0), Vector3(sx + side * 0.03, 0.56, (z0 + z1) * 0.5), m.dark)
			for b in 2:
				tank.add_box(hull, Vector3(0.04, 0.045, 0.045), Vector3(sx + side * 0.08, 1.04, z0 + 0.2 + b * (z1 - z0 - 0.4)), m.hub)
		# 07 big on the second skirt plate, on a dark panel (the card).
		_side_plate(tank, hull, sx + side * 0.07, side, [Vector2(-1.6, 0.64), Vector2(-0.3, 0.64), Vector2(-0.3, 1.08), Vector2(-1.45, 1.08)], m.dark, 0.012)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.085, 0.86, -0.95), Vector3(side, 0, 0), Vector2(0.56, 0.56), m.number, side)
		# Upper hull flank: a white slash and a blue block (the card's angular camo plates).
		_side_plate(tank, hull, sx, side, [Vector2(0.4, 1.04), Vector2(1.1, 1.04), Vector2(1.5, 1.3), Vector2(0.8, 1.3)], m.white, 0.012)
		_side_plate(tank, hull, sx, side, [Vector2(-2.6, 1.04), Vector2(-2.0, 1.04), Vector2(-1.6, 1.3), Vector2(-2.2, 1.3)], m.paint, 0.012)
		# Team band along the skirt tops, team light strip on the rear flank.
		tank.add_box(hull, Vector3(0.04, 0.05, 6.4), Vector3(sx + side * 0.075, 1.14, 0.0), m.team)
		tank.add_box(hull, Vector3(0.04, 0.045, 1.8), Vector3(sx + side * 0.01, 1.22, 2.2), m.light)
		# Rear deck stowage, tail lights, mud flaps, grab rails on the glacis.
		ModelKit.lbox(tank, hull, Vector3(0.4, 0.22, 1.2), Vector3(side * 1.55, ROOF + 0.11, 2.6), m.camo)
		tank.add_box(hull, Vector3(0.24, 0.07, 0.05), Vector3(side * 1.62, 1.2, 3.63), m.tail)
		tank.add_box(hull, Vector3(0.76, 0.32, 0.05), Vector3(side * TRACK_X, 0.64, 3.66), m.wheel)
		tank.add_box(hull, Vector3(0.05, 0.05, 0.9), Vector3(side * 1.4, ROOF + 0.03, -1.3), m.metal)
	# Driver's hatch and vision blocks; deck engine grille; rear exhausts and the rear door.
	tank.add_box(hull, Vector3(0.82, 0.06, 0.48), Vector3(0, ROOF + 0.05, -1.6), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.16, 0.07, 0.04), Vector3(-0.22 + k * 0.22, ROOF + 0.09, -1.86), m.glass)
	for k in 6:
		tank.add_box(hull, Vector3(1.4, 0.03, 0.08), Vector3(0, ROOF + 0.015, 1.95 + k * 0.22), m.wheel)
	tank.add_box(hull, Vector3(1.0, 0.36, 0.04), Vector3(0, 1.12, 3.63), m.dark)
	for sx: float in [-0.62, 0.62]:
		tank.add_box(hull, Vector3(0.36, 0.16, 0.1), Vector3(sx, 1.18, 3.64), m.metal)


# ---------------------------------------------------------------- turret

## Low wedge turret outline at height y (turret space): pointed cheeks either side of the gun,
## straight flanks, a clipped rear bustle. The front follows the armour slope.
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var knee := 0.34
	var top_in := 0.28 * clampf((y - knee) / (ts.y - knee), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.02 - inset - top_in
	var zf := -hz + 0.45 * y + 0.04 + inset
	var zr := hz - 0.06 - inset - 0.25 * top_in
	var front := 0.56 - top_in * 0.4
	var pts := PackedVector2Array([
		Vector2(-front, zf), Vector2(front, zf), Vector2(w, zf + 0.95), Vector2(w, zr - 0.4),
		Vector2(w - 0.32, zr), Vector2(-w + 0.32, zr), Vector2(-w, zr - 0.4), Vector2(-w, zf + 0.95),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, y, p.y))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(ts, 0.0, 0.06), _outline(ts, 0.08), _outline(ts, 0.34), _outline(ts, H),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.1
	collar.bottom_radius = 1.16
	collar.height = 0.1
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.05), m.metal)
	# Mantlet base the gun's receiver sits in.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(0.46, 0.1, 0.66, -1.62), _rect(0.46, 0.1, 0.66, -1.84), _rect(0.4, 0.14, 0.62, -1.9),
	]), Vector3.ZERO, m.dark)
	for side: float in [-1.0, 1.0]:
		var sx := side * (ts.x * 0.5 - 0.02)
		# Dark flank panel with GSL in white on it, a blue block at the cheek (the card).
		_side_plate(tank, turret, sx, side, [Vector2(-0.35, 0.1), Vector2(1.05, 0.1), Vector2(1.1, 0.52), Vector2(-0.25, 0.52)], m.dark, 0.016)
		ModelKit.decal(tank, turret, Vector3(sx + side * 0.03, 0.31, 0.4), Vector3(side, 0, 0), Vector2(1.15, 0.36), m.gsl, side)
		_side_plate(tank, turret, sx, side, [Vector2(-0.9, 0.1), Vector2(-0.42, 0.1), Vector2(-0.32, 0.52), Vector2(-0.7, 0.52)], m.paint, 0.016)
		# The card's glowing blue strip on each cheek, team strip low at the rear.
		tank.add_box(turret, Vector3(0.05, 0.06, 0.62), Vector3(sx + side * 0.03, 0.36, -0.75), m.bar)
		tank.add_box(turret, Vector3(0.04, 0.04, 0.9), Vector3(sx + side * 0.03, 0.05, 1.15), m.light)
		# Blue strip along the front edge of each pointed cheek (the card), lying on the slant.
		var yy := 0.42
		var o: PackedVector3Array = _outline(ts, yy)
		var a3: Vector3 = o[1] if side > 0.0 else o[0]
		var b3: Vector3 = o[2] if side > 0.0 else o[7]
		var dir := (b3 - a3).normalized()
		var nrm := Vector3(dir.z, 0, -dir.x) * side
		var strip := tank.add_box(turret, Vector3(0.5, 0.06, 0.04), a3.lerp(b3, 0.5) + nrm * 0.025, m.bar)
		strip.rotation.y = atan2(-dir.z, dir.x) if side > 0.0 else atan2(dir.z, -dir.x)
		# Smoke dischargers on the rear corners, vision block on each cheek top.
		for k in 2:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.06
			tube.bottom_radius = 0.07
			tube.height = 0.26
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, Vector3(side * (1.0 - k * 0.05), H + 0.04, 1.15 + k * 0.17), m.metal, Vector3(-1.0, side * 0.6, 0))
		tank.add_box(turret, Vector3(0.2, 0.08, 0.26), Vector3(side * 0.55, H + 0.04, -0.75), m.metal)
		tank.add_box(turret, Vector3(0.14, 0.05, 0.03), Vector3(side * 0.55, H + 0.05, -0.89), m.glass)
	# Roof: the sensor box (the card's boxy pod on a post: two dark lenses and a blue one),
	# commander's hatch, a rear bustle rack and the whip antenna.
	tank.add_box(turret, Vector3(0.3, 0.14, 0.3), Vector3(0.1, H + 0.07, -0.2), m.metal)
	ModelKit.lbox(tank, turret, Vector3(1.1, 0.34, 0.6), Vector3(0.1, H + 0.3, -0.2), m.dark)
	ModelKit.lbox(tank, turret, Vector3(1.14, 0.05, 0.64), Vector3(0.1, H + 0.49, -0.2), m.camo)
	ModelKit.lbox(tank, turret, Vector3(0.34, 0.3, 0.06), Vector3(0.48, H + 0.3, -0.51), m.paint)
	tank.add_box(turret, Vector3(0.62, 0.2, 0.03), Vector3(-0.08, H + 0.3, -0.52), m.glass)
	for lx: float in [-0.26, 0.06]:
		var lens := CylinderMesh.new()
		lens.top_radius = 0.085
		lens.bottom_radius = 0.085
		lens.height = 0.05
		lens.radial_segments = 12
		tank.add_mesh(turret, lens, Vector3(lx, H + 0.3, -0.54), m.dark, Vector3(PI * 0.5, 0, 0))
	tank.add_box(turret, Vector3(0.14, 0.1, 0.03), Vector3(0.48, H + 0.32, -0.55), m.lens)
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.26
	hatch.bottom_radius = 0.28
	hatch.height = 0.07
	hatch.radial_segments = 12
	tank.add_mesh(turret, hatch, Vector3(-0.5, H + 0.035, 0.6), m.metal)
	tank.add_box(turret, Vector3(1.9, 0.07, 0.06), Vector3(0, H - 0.14, 1.88), m.metal)
	for k in 4:
		tank.add_box(turret, Vector3(0.06, 0.4, 0.06), Vector3(-0.84 + k * 0.56, 0.42, 1.88), m.metal)
	tank.add_box(turret, Vector3(0.12, 0.1, 0.12), Vector3(0.82, H + 0.05, 1.25), m.metal)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.01
	rod.bottom_radius = 0.022
	rod.height = 2.4
	rod.radial_segments = 4
	tank.add_mesh(turret, rod, Vector3(0.82, H + 1.25, 1.25), m.wheel)


# ---------------------------------------------------------------- gun

## The chain gun: a boxy receiver in the mantlet, a long plain barrel with a cooling jacket,
## and the card's double-port muzzle (a square block with two bores side by side).
static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	var sh := func(w: float, h: float, z: float) -> PackedVector3Array:
		var c := 0.07
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
			Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	# Receiver: camo shield then a dark block.
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.36, 0.24, 0.05), sh.call(0.36, 0.24, -0.35), sh.call(0.3, 0.2, -0.5)]), Vector3.ZERO, m.camo)
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.24, 0.17, -0.48), sh.call(0.24, 0.17, -1.05), sh.call(0.2, 0.14, -1.12)]), Vector3.ZERO, m.dark)
	tank.add_box(gun, Vector3(0.1, 0.12, 0.4), Vector3(0.26, -0.02, -0.8), m.metal) # feed chute
	# Barrel with a cooling jacket (blue band, the card) and a plain tube to the muzzle.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.13, -1.1), ModelKit.octagon(0.115, -(L - 0.56))]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.18, -1.12), ModelKit.octagon(0.18, -2.2), ModelKit.octagon(0.14, -2.28)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.185, -1.4), ModelKit.octagon(0.185, -1.7)]), Vector3.ZERO, m.paint)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.125, -(L - 1.4)), ModelKit.octagon(0.125, -(L - 1.18))]), Vector3.ZERO, m.white)
	# Double-port muzzle block: wider than tall, two bores side by side.
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.17, 0.14, -(L - 0.62)), sh.call(0.34, 0.2, -(L - 0.52)),
		sh.call(0.34, 0.2, -L + 0.04), sh.call(0.31, 0.18, -L)]), Vector3.ZERO, m.dark)
	for bx: float in [-0.16, 0.16]:
		var bore := CylinderMesh.new()
		bore.top_radius = 0.1
		bore.bottom_radius = 0.1
		bore.height = 0.02
		bore.radial_segments = 12
		tank.add_mesh(gun, bore, Vector3(bx, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))
	# Vent slots along the block's sides.
	for side: float in [-1.0, 1.0]:
		for k in 2:
			tank.add_box(gun, Vector3(0.04, 0.12, 0.1), Vector3(side * 0.34, 0, -L + 0.14 + k * 0.18), m.bore)
