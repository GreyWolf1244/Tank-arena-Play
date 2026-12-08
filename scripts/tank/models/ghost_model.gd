class_name GhostModel
extends RefCounted
## Ghost "Flanker", after Daniel's tank card (2026-12-07): a low, long, sleek angular tank in
## black/charcoal with bold purple and white diagonal camo bands (camo_ghost.jpg), 09 on the
## turret side. A long sloped wedge nose with purple-white headlight strips in the front
## corners, seven road wheels a side behind angular side skirts, a flat wedge turret with a
## sensor box on the roof (purple-blue lenses), a whip antenna, and a long gun with white and
## purple bands near a thick slotted muzzle. The team shows in the light strips and a band
## along the skirts.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.4). The turret node sits at
## (0, 1.4, turret_offset_z); its outline stays inside the armour profile Tank builds from
## turret_size (front face sloped back by 0.45 m per metre of height).

const TEX_CAMO := preload("res://textures/tanks/camo_ghost.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const ROOF := 1.4
const TRACK_X := 1.45
const TRACK_W := 0.78
const WHEEL_R := 0.36
const WHEEL_Y := 0.42
const PURPLE := Color(0.45, 0.14, 0.92)
const LENS := Color(0.42, 0.32, 1.0)
const TRACK_LOOP := [
	Vector2(-3.3, 0.05), Vector2(3.3, 0.05), Vector2(3.68, 0.26), Vector2(3.82, 0.56),
	Vector2(3.62, 0.86), Vector2(-3.55, 0.88), Vector2(-3.9, 0.58), Vector2(-3.62, 0.26),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.15, 0.7, 0.1)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.94, 0.94, 0.94)
	m.camo.specular_mode = BaseMaterial3D.SPECULAR_DISABLED # the black stays black at glancing angles (specular washed it grey)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.45, 0.45, 0.48)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.05, 0.05, 0.055), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.28, 0.28, 0.3), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.055, 0.055, 0.065), 0.0, 0.5, 0.45)
	m.paint = MeshUtil.material(PURPLE, 0.0, 0.45, 0.25) # Ghost purple
	m.white = MeshUtil.material(Color(0.88, 0.88, 0.9), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.74, 0.6, 1.0), 1.3, 0.3, 0.0) # purple-white headlight strips
	m.lens = MeshUtil.material(LENS, 1.5, 0.2, 0.0) # sensor box lenses
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.04, 0.05, 0.09), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.95, 0.95, 0.97)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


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
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.11, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		# Block links on the ground run (the card's chunky track).
		for k in 21:
			tank.add_box(hull, Vector3(TRACK_W + 0.05, 0.055, 0.14), Vector3(x, 0.0, -3.25 + k * 0.325), m.metal)
		# Seven road wheels, idler up front, drive sprocket at the rear.
		for k in 7:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.85 + k * 0.95), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.58, -3.6), 0.28, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.56, 3.52), 0.3, side, m, TRACK_W)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.08, 0.08), Vector3(x, 0.56 + sin(ang) * 0.32, 3.52 + cos(ang) * 0.32), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks, raked up under the nose.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(0.98, 0.6, 0.9, -3.9), _rect(1.02, 0.4, 1.0, -3.3),
		_rect(1.02, 0.4, 1.0, 3.5), _rect(1.0, 0.5, 0.98, 3.78),
	]), Vector3.ZERO, m.camo)
	# Upper hull over the tracks: a long, low wedge (sharp sloped glacis) with big chamfers on
	# the top corners, sides tucked in toward the roof.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c), Vector2(w - c * 1.5, yt),
			Vector2(-(w - c * 1.5), yt), Vector2(-w, yt - c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.7, 0.78, 0.94, -4.02, 0.06),
		sec.call(1.88, 0.86, 1.08, -3.7, 0.1),
		sec.call(1.9, 0.92, 1.3, -2.7, 0.18),
		sec.call(1.9, 0.94, ROOF, -1.9, 0.2),
		sec.call(1.9, 0.94, ROOF, 3.45, 0.2),
		sec.call(1.82, 0.96, 1.24, 3.8, 0.14),
	]), Vector3.ZERO, m.camo)
	# Centre glacis ridge: a raised angular plate down the nose (the card's split front).
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.62, 0.9, 1.04, -3.86, 0.06), sec.call(0.7, 1.0, 1.34, -2.6, 0.12), sec.call(0.7, 1.0, ROOF + 0.04, -1.9, 0.12),
	]), Vector3.ZERO, m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * 1.905
		# Angular side skirts over the upper wheels: five panels, front edge raked back.
		var segs := [[-3.55, -2.1], [-2.04, -0.6], [-0.54, 0.9], [0.96, 2.4], [2.46, 3.5]]
		for s in segs:
			var z0: float = s[0]
			var z1: float = s[1]
			var y0f := 0.76 if z0 < -3.0 else 0.56
			_side_plate(tank, hull, sx, side, [Vector2(z0, y0f), Vector2(z1, 0.56), Vector2(z1, 1.0), Vector2(z0 + 0.12, 1.0)], m.camo, 0.07)
			tank.add_box(hull, Vector3(0.09, 0.07, z1 - z0), Vector3(sx + side * 0.03, 0.54, (z0 + z1) * 0.5), m.dark)
			tank.add_box(hull, Vector3(0.04, 0.045, 0.045), Vector3(sx + side * 0.08, 0.92, z0 + 0.25), m.hub)
		# Team band along the skirt tops, team light strip on the rear flank.
		tank.add_box(hull, Vector3(0.04, 0.05, 6.6), Vector3(sx + side * 0.075, 1.02, 0.0), m.team)
		tank.add_box(hull, Vector3(0.04, 0.045, 2.0), Vector3(sx + side * 0.02, 1.26, 2.0), m.light)
		# Big purple and white diagonal plates on the flank (the card's slashes).
		_side_plate(tank, hull, sx, side, [Vector2(-1.2, 1.04), Vector2(-0.7, 1.04), Vector2(-0.2, 1.36), Vector2(-0.7, 1.36)], m.white, 0.015)
		_side_plate(tank, hull, sx, side, [Vector2(-0.6, 1.04), Vector2(-0.35, 1.04), Vector2(0.15, 1.36), Vector2(-0.1, 1.36)], m.paint, 0.015)
		_side_plate(tank, hull, sx, side, [Vector2(1.5, 1.04), Vector2(1.78, 1.04), Vector2(2.28, 1.36), Vector2(2.0, 1.36)], m.paint, 0.015)
		# Headlights: a dark housing in each front corner with two purple-white strips.
		var hx := side * 1.28
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.4, 0.86, 1.06, -3.84, hx), _rect(0.4, 0.86, 1.06, -3.98, hx), _rect(0.36, 0.89, 1.03, -4.06, hx),
		]), Vector3.ZERO, m.dark)
		tank.add_box(hull, Vector3(0.6, 0.045, 0.04), Vector3(hx, 1.0, -4.07), m.bar)
		tank.add_box(hull, Vector3(0.6, 0.045, 0.04), Vector3(hx, 0.92, -4.07), m.bar)
		# Low front corners over the idlers.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.4, 0.4, 0.84, -3.7, side * TRACK_X), _rect(0.4, 0.42, 0.84, -3.92, side * TRACK_X), _rect(0.34, 0.52, 0.8, -4.02, side * TRACK_X),
		]), Vector3.ZERO, m.dark)
		# Stowage boxes on the rear deck beside the turret, tail lights, mud flaps.
		ModelKit.lbox(tank, hull, Vector3(0.38, 0.2, 1.3), Vector3(side * 1.58, ROOF + 0.1, 2.75), m.camo)
		tank.add_box(hull, Vector3(0.22, 0.07, 0.05), Vector3(side * 1.62, 1.16, 3.81), m.tail)
		tank.add_box(hull, Vector3(0.74, 0.32, 0.05), Vector3(side * TRACK_X, 0.6, 3.86), m.wheel)
		# Grab rail on each glacis edge.
		tank.add_box(hull, Vector3(0.05, 0.05, 1.0), Vector3(side * 1.45, ROOF + 0.03, -1.4), m.metal)
	# Glacis: driver's hatch and vision blocks; deck engine grille; rear exhausts.
	tank.add_box(hull, Vector3(0.8, 0.06, 0.46), Vector3(0, ROOF + 0.05, -1.7), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.16, 0.07, 0.04), Vector3(-0.22 + k * 0.22, ROOF + 0.09, -1.95), m.glass)
	for k in 6:
		tank.add_box(hull, Vector3(1.5, 0.03, 0.08), Vector3(0, ROOF + 0.015, 2.1 + k * 0.22), m.wheel)
	for sx: float in [-0.55, 0.55]:
		tank.add_box(hull, Vector3(0.44, 0.18, 0.1), Vector3(sx, 1.1, 3.82), m.metal)
		tank.add_box(hull, Vector3(0.3, 0.08, 0.04), Vector3(sx, 1.1, 3.88), m.wheel)


# ---------------------------------------------------------------- turret

## Flat wedge turret outline at height y (turret space): a pointed nose either side of the gun,
## long straight flanks, a clipped rear. The front follows the armour slope.
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var knee := 0.32
	var top_in := 0.3 * clampf((y - knee) / (ts.y - knee), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.02 - inset - top_in
	var zf := -hz + 0.45 * y + 0.04 + inset
	var zr := hz - 0.06 - inset - 0.25 * top_in
	var front := 0.5 - top_in * 0.4
	var pts := PackedVector2Array([
		Vector2(-front, zf), Vector2(front, zf), Vector2(w, zf + 1.05), Vector2(w, zr - 0.35),
		Vector2(w - 0.3, zr), Vector2(-w + 0.3, zr), Vector2(-w, zr - 0.35), Vector2(-w, zf + 1.05),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, y, p.y))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(ts, 0.0, 0.06), _outline(ts, 0.08), _outline(ts, 0.32), _outline(ts, H),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.12
	collar.bottom_radius = 1.18
	collar.height = 0.1
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.1), m.metal)
	# Mantlet base the gun shield sits in.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(0.5, 0.08, 0.62, -1.55), _rect(0.5, 0.08, 0.62, -1.72), _rect(0.44, 0.13, 0.57, -1.78),
	]), Vector3.ZERO, m.dark)
	for side: float in [-1.0, 1.0]:
		var sx := side * (ts.x * 0.5 - 0.02)
		# White slash on the cheek, purple band on the flank, 09 in white on the purple (the card).
		_side_plate(tank, turret, sx, side, [Vector2(-0.95, 0.08), Vector2(-0.55, 0.08), Vector2(-0.2, 0.32), Vector2(-0.6, 0.32)], m.white, 0.02)
		_side_plate(tank, turret, sx, side, [Vector2(-0.4, 0.08), Vector2(0.95, 0.08), Vector2(1.15, 0.32), Vector2(-0.15, 0.32)], m.paint, 0.016)
		ModelKit.decal(tank, turret, Vector3(sx + side * 0.03, 0.2, 0.35), Vector3(side, 0, 0), Vector2(0.58, 0.58), m.number, side)
		# Purple-blue light strip on the cheek (the card's turret strip), team strip low at the rear.
		tank.add_box(turret, Vector3(0.04, 0.045, 0.7), Vector3(sx + side * 0.02, 0.27, -0.95), m.lens)
		tank.add_box(turret, Vector3(0.04, 0.04, 1.0), Vector3(sx + side * 0.03, 0.05, 1.05), m.light)
		# Smoke dischargers on the rear corners, vision block on each cheek.
		for k in 2:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.06
			tube.bottom_radius = 0.07
			tube.height = 0.26
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, Vector3(side * (0.95 - k * 0.05), H + 0.04, 1.1 + k * 0.17), m.metal, Vector3(-1.0, side * 0.6, 0))
		tank.add_box(turret, Vector3(0.18, 0.08, 0.24), Vector3(side * 0.5, H + 0.04, -0.9), m.metal)
		tank.add_box(turret, Vector3(0.13, 0.05, 0.03), Vector3(side * 0.5, H + 0.05, -1.03), m.glass)
	# Roof: the sensor box (a low wide pod on a post, two purple-blue lenses and a light bar),
	# commander's hatch, a rear bustle rack and the whip antenna.
	tank.add_box(turret, Vector3(0.3, 0.12, 0.3), Vector3(0, H + 0.06, -0.35), m.metal)
	ModelKit.lbox(tank, turret, Vector3(1.0, 0.26, 0.55), Vector3(0, H + 0.24, -0.35), m.dark)
	ModelKit.lbox(tank, turret, Vector3(1.04, 0.05, 0.6), Vector3(0, H + 0.39, -0.35), m.camo)
	tank.add_box(turret, Vector3(0.86, 0.16, 0.03), Vector3(0, H + 0.24, -0.64), m.glass)
	for lx: float in [-0.24, 0.24]:
		var lens := CylinderMesh.new()
		lens.top_radius = 0.07
		lens.bottom_radius = 0.07
		lens.height = 0.04
		lens.radial_segments = 12
		tank.add_mesh(turret, lens, Vector3(lx, H + 0.24, -0.66), m.lens, Vector3(PI * 0.5, 0, 0))
	tank.add_box(turret, Vector3(0.16, 0.03, 0.03), Vector3(0, H + 0.33, -0.65), m.lens)
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.26
	hatch.bottom_radius = 0.28
	hatch.height = 0.07
	hatch.radial_segments = 12
	tank.add_mesh(turret, hatch, Vector3(-0.45, H + 0.035, 0.55), m.metal)
	tank.add_box(turret, Vector3(1.8, 0.07, 0.06), Vector3(0, H - 0.12, 1.83), m.metal)
	for k in 4:
		tank.add_box(turret, Vector3(0.06, 0.36, 0.06), Vector3(-0.81 + k * 0.54, 0.4, 1.83), m.metal)
	tank.add_box(turret, Vector3(0.12, 0.08, 0.12), Vector3(0.8, H + 0.04, 1.3), m.metal)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.01
	rod.bottom_radius = 0.022
	rod.height = 2.2
	rod.radial_segments = 4
	tank.add_mesh(turret, rod, Vector3(0.8, H + 1.15, 1.3), m.wheel)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Angular gun shield in the mantlet.
	var sh := func(w: float, h: float, z: float) -> PackedVector3Array:
		var c := 0.08
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
			Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.4, 0.24, 0.05), sh.call(0.4, 0.24, -0.4), sh.call(0.3, 0.19, -0.58)]), Vector3.ZERO, m.camo)
	# Collar, tube, fume extractor, the white / purple bands, thick slotted muzzle.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.22, -0.55), ModelKit.octagon(0.22, -0.9), ModelKit.octagon(0.17, -0.97)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.135, -0.95), ModelKit.octagon(0.12, -(L - 0.72))]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.14, -2.0), ModelKit.octagon(0.19, -2.14), ModelKit.octagon(0.19, -2.7), ModelKit.octagon(0.14, -2.84)]), Vector3.ZERO, m.dark)
	var bands := [[L - 2.1, L - 1.78, m.white], [L - 1.7, L - 1.48, m.paint], [L - 1.42, L - 1.24, m.white], [L - 1.16, L - 1.0, m.paint]]
	for b in bands:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.142, -float(b[0])), ModelKit.octagon(0.14, -float(b[1]))]), Vector3.ZERO, b[2])
	var mz := -(L - 0.72)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.14, mz), ModelKit.octagon(0.235, mz - 0.07), ModelKit.octagon(0.235, -L + 0.05), ModelKit.octagon(0.21, -L)]), Vector3.ZERO, m.dark)
	# Slots: three a side through the muzzle brake, plus a top and bottom pair.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			tank.add_box(gun, Vector3(0.04, 0.12, 0.1), Vector3(side * 0.22, 0, -L + 0.14 + k * 0.17), m.bore)
	for k in 2:
		tank.add_box(gun, Vector3(0.1, 0.04, 0.1), Vector3(0, 0.22, -L + 0.2 + k * 0.22), m.bore)
	var bore := CylinderMesh.new()
	bore.top_radius = 0.12
	bore.bottom_radius = 0.12
	bore.height = 0.02
	bore.radial_segments = 12
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))
