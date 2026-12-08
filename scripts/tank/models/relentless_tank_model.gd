class_name RelentlessTankModel
extends RefCounted
## Relentless "Heavy Modern", after Daniel's tank card (2026-12-07): a modern MBT in the Leopard
## 2A7 / Abrams mould, black and deep red blocky camo (camo_relentless.jpg), 01 on the hull side,
## GSL in white on a big boxy angular turret. Front: a wide glacis with white LED headlight strips
## on both front corners and two tow shackles on the lower plate. Seven road wheels a side behind
## heavy side skirts (thicker armoured panels up front). Turret roof: a remote weapon station with
## a chain gun (its own moving nodes "RWS" / "RWSGun", aimed by the Armor-piercing solutions perk),
## a panoramic sight and sensor boxes with blue lights, and a whip antenna with a red tip. A long
## thick gun with red bands and a big black muzzle brake. The team shows in the light strips and a
## band along the skirts.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.65). The turret node sits at
## (0, 1.65, turret_offset_z); its outline stays inside the armour profile Tank builds from
## turret_size (front face sloped back by 0.45 m per metre of height).
##
## Internal id "relentless_tank" (TankData.tank_id): Strongarm's Power Play is already called
## Relentless, so nothing for this tank uses the bare word as an id.

const TEX_CAMO := preload("res://textures/tanks/camo_relentless.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl_white.png")

const ROOF := 1.65
const TRACK_X := 1.66
const TRACK_W := 0.84
const WHEEL_R := 0.4
const WHEEL_Y := 0.44
const RED := Color(0.6, 0.05, 0.03)
const BLUE := Color(0.25, 0.55, 1.0)
const TRACK_LOOP := [
	Vector2(-3.45, 0.05), Vector2(3.4, 0.05), Vector2(3.8, 0.28), Vector2(3.94, 0.6),
	Vector2(3.72, 0.92), Vector2(-3.66, 0.94), Vector2(-4.02, 0.62), Vector2(-3.8, 0.28),
]
## Remote weapon station: yaw pivot in turret space (y is added to the turret height) and the
## chain gun's pitch pivot / muzzle in RWS space.
const RWS_POS := Vector3(-0.62, 0.04, -0.3)
const RWS_GUN_POS := Vector3(0.0, 0.4, -0.05)
const RWS_MUZZLE := Vector3(0.0, 0.0, -1.62)


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.12, 0.78, 0.0) # matt, no metal: sky reflections turned the black navy and the red pink
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.9
	m.camo.albedo_color = Color(1.0, 0.9, 0.84) # warm: the arena sky tints the black navy
	m.camo.specular_mode = BaseMaterial3D.SPECULAR_DISABLED # black stays black at glancing angles
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.4, 0.4, 0.43)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.045, 0.045, 0.05), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.26, 0.26, 0.28), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.05, 0.05, 0.058), 0.0, 0.5, 0.45)
	m.char = MeshUtil.material(Color(0.11, 0.11, 0.12), 0.0, 0.55, 0.4)
	m.paint = MeshUtil.material(RED, 0.0, 0.45, 0.25) # Relentless red (bands, trims)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.92, 0.95, 1.0), 2.6, 0.3, 0.0) # white LED headlight strips
	m.blue = MeshUtil.material(BLUE, 2.2, 0.2, 0.0) # sensor / camera lights
	m.tip = MeshUtil.material(Color(1.0, 0.12, 0.1), 2.0, 0.3, 0.0) # antenna tip
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.03, 0.04, 0.07), 0.0, 0.08, 0.9)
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
	_rws(tank, turret, m)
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


static func _cyl(r: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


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
		# Chunky block links on the ground run and the top run (the card's heavy track).
		for k in 22:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.17), Vector3(x, 0.0, -3.3 + k * 0.32), m.char)
		for k in 9:
			tank.add_box(hull, Vector3(TRACK_W + 0.04, 0.05, 0.14), Vector3(x, 0.98, -3.2 + k * 0.8), m.char)
		# Seven road wheels, idler up front, drive sprocket at the rear, return rollers.
		for k in 7:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.88 + k * 0.96), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.62, -3.72), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, 3.64), 0.32, side, m, TRACK_W)
		for t in 11:
			var ang := TAU * t / 11.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.09, 0.09), Vector3(x, 0.6 + sin(ang) * 0.34, 3.64 + cos(ang) * 0.34), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks; the lower front plate rakes back under the nose.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.18, 0.62, 1.0, -4.02), _rect(1.22, 0.42, 1.0, -3.55),
		_rect(1.22, 0.42, 1.0, 3.6), _rect(1.18, 0.52, 1.0, 3.92),
	]), Vector3.ZERO, m.camo)
	# Upper hull over the tracks: wide and boxy, a long shallow glacis and a flat deck, chamfered
	# top corners.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c), Vector2(w - c * 1.4, yt),
			Vector2(-(w - c * 1.4), yt), Vector2(-w, yt - c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(2.02, 0.94, 1.12, -4.14, 0.05),
		sec.call(2.14, 0.94, 1.24, -3.86, 0.07),
		sec.call(2.15, 0.94, 1.5, -3.0, 0.09),
		sec.call(2.15, 0.94, ROOF, -2.35, 0.1),
		sec.call(2.15, 0.94, ROOF, 3.72, 0.1),
		sec.call(2.1, 0.96, 1.48, 4.02, 0.08),
	]), Vector3.ZERO, m.camo)
	# Glacis add-on armour: a raised blocky plate either side of the driver.
	for side: float in [-1.0, 1.0]:
		tank.add_mesh(hull, MeshUtil.loft([
			sec.call(0.5, 1.12, 1.2, -3.82, 0.04), sec.call(0.5, 1.4, 1.52, -2.95, 0.05), sec.call(0.5, 1.56, ROOF + 0.06, -2.4, 0.05),
		]), Vector3(side * 0.95, 0, 0), m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * 2.155
		# Heavy side skirts over the upper wheels: two thick armoured panels up front, then
		# five thinner ones, each with a dark lower lip and bolt heads.
		var segs := [[-3.95, -3.0, 0.16], [-2.96, -1.95, 0.13], [-1.91, -0.8, 0.07], [-0.76, 0.35, 0.07],
			[0.39, 1.5, 0.07], [1.54, 2.65, 0.07], [2.69, 3.74, 0.07]]
		for s in segs:
			var z0: float = s[0]
			var z1: float = s[1]
			var th: float = s[2]
			var yb := 0.62 if th > 0.1 else 0.7 # the armoured front panels hang lower
			var y0f := 0.86 if z0 < -3.5 else yb
			_side_plate(tank, hull, sx, side, [Vector2(z0, y0f), Vector2(z1, yb), Vector2(z1, 1.0), Vector2(z0 + 0.1, 1.0)], m.camo, th)
			tank.add_box(hull, Vector3(0.1 + th * 0.5, 0.07, z1 - z0), Vector3(sx + side * th * 0.5, yb - 0.02, (z0 + z1) * 0.5), m.dark)
			for k in 2:
				tank.add_box(hull, Vector3(0.04, 0.05, 0.05), Vector3(sx + side * (th + 0.01), 0.92 - k * 0.14, z0 + 0.2), m.hub)
		# Team band along the skirt tops, team light strip on the rear flank.
		tank.add_box(hull, Vector3(0.05, 0.05, 7.6), Vector3(sx + side * 0.08, 1.02, -0.1), m.team)
		tank.add_box(hull, Vector3(0.04, 0.045, 1.1), Vector3(sx + side * 0.01, 1.52, 3.2), m.light)
		# 01 on the hull side toward the rear (the card), white.
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.005, 1.29, 1.85), Vector3(side, 0, 0), Vector2(0.68, 0.68), m.number, side)
		# Headlights: a dark housing on each front corner with a long white LED strip and a
		# short one under it.
		var hx := side * 1.5
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.5, 0.98, 1.2, -4.0, hx), _rect(0.5, 0.98, 1.2, -4.14, hx), _rect(0.46, 1.01, 1.17, -4.2, hx),
		]), Vector3.ZERO, m.dark)
		tank.add_box(hull, Vector3(0.78, 0.055, 0.04), Vector3(hx, 1.12, -4.21), m.bar)
		tank.add_box(hull, Vector3(0.36, 0.04, 0.04), Vector3(hx + side * 0.2, 1.05, -4.21), m.bar)
		# Low front corners over the idlers.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.42, 0.42, 0.92, -3.75, side * TRACK_X), _rect(0.42, 0.44, 0.92, -3.98, side * TRACK_X), _rect(0.36, 0.56, 0.88, -4.08, side * TRACK_X),
		]), Vector3.ZERO, m.dark)
		# Tow shackles on the lower front plate: a bracket and a D-ring hanging off it.
		var tx := side * 0.78
		tank.add_box(hull, Vector3(0.2, 0.16, 0.12), Vector3(tx, 0.78, -4.06), m.metal)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.075
		ring.outer_radius = 0.13
		ring.rings = 14
		ring.ring_segments = 6
		tank.add_mesh(hull, ring, Vector3(tx, 0.62, -4.13), m.hub, Vector3(0, 0, PI * 0.5))
		tank.add_box(hull, Vector3(0.24, 0.04, 0.04), Vector3(tx, 0.74, -4.14), m.hub)
		# Stowage boxes on the rear fenders, tail lights, mud flaps, grab rails.
		ModelKit.lbox(tank, hull, Vector3(0.42, 0.24, 1.4), Vector3(side * 1.82, ROOF + 0.12, 2.9), m.camo)
		tank.add_box(hull, Vector3(0.24, 0.08, 0.05), Vector3(side * 1.85, 1.32, 4.03), m.tail)
		tank.add_box(hull, Vector3(0.8, 0.34, 0.05), Vector3(side * TRACK_X, 0.62, 3.98), m.wheel)
		tank.add_box(hull, Vector3(0.05, 0.05, 1.1), Vector3(side * 1.95, ROOF + 0.03, -1.6), m.metal)
	# Centre of the glacis: driver's hatch and periscopes, a dark splash rail.
	tank.add_box(hull, Vector3(0.84, 0.07, 0.6), Vector3(0, ROOF + 0.03, -2.05), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.17, 0.08, 0.05), Vector3(-0.24 + k * 0.24, ROOF + 0.08, -2.36), m.glass)
	tank.add_box(hull, Vector3(1.3, 0.06, 0.08), Vector3(0, 1.36, -3.05), m.dark)
	# Engine deck: grilles, louvres; rear plate with exhausts and a tow pintle.
	for k in 7:
		tank.add_box(hull, Vector3(2.2, 0.03, 0.09), Vector3(0, ROOF + 0.015, 2.05 + k * 0.24), m.wheel)
	tank.add_box(hull, Vector3(2.4, 0.04, 0.06), Vector3(0, ROOF + 0.02, 1.82), m.metal)
	for sx: float in [-0.7, 0.7]:
		tank.add_box(hull, Vector3(0.6, 0.22, 0.1), Vector3(sx, 1.25, 4.02), m.metal)
		tank.add_box(hull, Vector3(0.44, 0.1, 0.04), Vector3(sx, 1.25, 4.08), m.wheel)
	tank.add_box(hull, Vector3(0.3, 0.14, 0.14), Vector3(0, 0.82, 4.0), m.metal)


# ---------------------------------------------------------------- turret

## Big boxy turret outline at height y (turret space): a flat gun face, wedge cheeks swept back
## either side of it, long straight flanks, a bustle with chamfered rear corners. The front
## follows the armour slope; the top edges bevel in.
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var bev := 0.14 * clampf((y - 0.8) / (ts.y - 0.8), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.02 - inset - bev
	var zf := -hz + 0.45 * y + 0.05 + inset + bev * 0.6
	var zr := hz - 0.05 - inset - bev * 0.5
	var face := 0.62 - bev
	var pts := PackedVector2Array([
		Vector2(-face, zf), Vector2(face, zf), Vector2(w - 0.06, zf + 0.92), Vector2(w, zf + 1.3),
		Vector2(w, zr - 0.3), Vector2(w - 0.28, zr), Vector2(-w + 0.28, zr), Vector2(-w, zr - 0.3),
		Vector2(-w, zf + 1.3), Vector2(-w + 0.06, zf + 0.92),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, y, p.y))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	var hz := ts.z * 0.5
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(ts, 0.0, 0.08), _outline(ts, 0.1), _outline(ts, 0.8), _outline(ts, H),
	]), Vector3.ZERO, m.camo)
	var collar := _cyl(1.32, 0.1, 24)
	collar.bottom_radius = 1.38
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.2), m.metal)
	# Mantlet well the gun shield sits in.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(0.62, 0.1, 1.04, -hz + 0.32), _rect(0.62, 0.1, 1.04, -hz + 0.2), _rect(0.56, 0.15, 0.99, -hz + 0.14),
	]), Vector3.ZERO, m.dark)
	for side: float in [-1.0, 1.0]:
		var sx := side * (ts.x * 0.5 - 0.02)
		# Add-on armour blocks on the flanks (the card's boxy panels), GSL in white over them.
		_side_plate(tank, turret, sx, side, [Vector2(-0.95, 0.12), Vector2(0.75, 0.12), Vector2(0.75, 0.86), Vector2(-0.95, 0.86)], m.camo, 0.06)
		_side_plate(tank, turret, sx + side * 0.06, side, [Vector2(-0.95, 0.12), Vector2(0.75, 0.12), Vector2(0.75, 0.16), Vector2(-0.95, 0.16)], m.dark, 0.02)
		ModelKit.decal(tank, turret, Vector3(sx + side * 0.065, 0.53, -0.12), Vector3(side, 0, 0), Vector2(1.45, 0.45), m.gsl, side)
		# Smoke dischargers on the cheeks: a block of four tubes either side.
		ModelKit.lbox(tank, turret, Vector3(0.32, 0.22, 0.5), Vector3(side * 1.36, H + 0.06, -0.85), m.dark)
		for k in 4:
			var tube := _cyl(0.055, 0.28, 8)
			tube.bottom_radius = 0.065
			tank.add_mesh(turret, tube, Vector3(side * (1.3 + (k % 2) * 0.12), H + 0.1 + (k / 2) * 0.1, -1.12), m.metal, Vector3(-1.2, side * 0.25, 0))
		# Blue sensor light strips low on the cheeks, team strip at the rear.
		tank.add_box(turret, Vector3(0.04, 0.045, 0.5), Vector3(sx + side * 0.07, 0.9, -1.0), m.blue)
		tank.add_box(turret, Vector3(0.04, 0.04, 1.1), Vector3(sx + side * 0.03, 0.06, 1.55), m.light)
		# Small sensor cubes on the front corners of the roof with a blue eye.
		ModelKit.lbox(tank, turret, Vector3(0.22, 0.2, 0.22), Vector3(side * 1.18, H + 0.1, -0.35), m.dark)
		tank.add_box(turret, Vector3(0.09, 0.07, 0.03), Vector3(side * 1.18, H + 0.12, -0.47), m.blue)
		# Stowage bins on the bustle sides.
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.5, 1.2), Vector3(side * (ts.x * 0.5 + 0.12), 0.48, 1.45), m.camo)
	# Gunner's sight on the right front of the roof: an armoured box with glass doors.
	ModelKit.lbox(tank, turret, Vector3(0.52, 0.36, 0.7), Vector3(0.6, H + 0.18, -1.05), m.camo)
	tank.add_box(turret, Vector3(0.4, 0.2, 0.03), Vector3(0.6, H + 0.2, -1.41), m.glass)
	tank.add_box(turret, Vector3(0.08, 0.06, 0.03), Vector3(0.78, H + 0.31, -1.42), m.blue)
	# Commander's panoramic sight on the right rear: a camera head on a post, two blue lights.
	tank.add_mesh(turret, _cyl(0.12, 0.3, 10), Vector3(0.58, H + 0.15, 0.35), m.metal)
	ModelKit.lbox(tank, turret, Vector3(0.46, 0.36, 0.44), Vector3(0.58, H + 0.48, 0.35), m.dark)
	ModelKit.lbox(tank, turret, Vector3(0.5, 0.05, 0.48), Vector3(0.58, H + 0.68, 0.35), m.camo)
	tank.add_box(turret, Vector3(0.36, 0.2, 0.03), Vector3(0.58, H + 0.48, 0.12), m.glass)
	for lx: float in [-0.1, 0.1]:
		tank.add_mesh(turret, _cyl(0.045, 0.03, 10), Vector3(0.58 + lx, H + 0.48, 0.11), m.blue, Vector3(PI * 0.5, 0, 0))
	# Hatches; a rear sensor mast with a blue light; antenna with a red tip on the rear right.
	var hatch := _cyl(0.3, 0.07, 14)
	hatch.bottom_radius = 0.32
	tank.add_mesh(turret, hatch, Vector3(0.58, H + 0.035, 0.95), m.metal)
	tank.add_mesh(turret, hatch, Vector3(-0.6, H + 0.035, 0.75), m.metal)
	ModelKit.lbox(tank, turret, Vector3(0.18, 0.28, 0.18), Vector3(-1.1, H + 0.14, 1.7), m.dark)
	tank.add_box(turret, Vector3(0.07, 0.07, 0.03), Vector3(-1.1, H + 0.22, 1.6), m.blue)
	tank.add_box(turret, Vector3(0.14, 0.1, 0.14), Vector3(1.22, H + 0.05, 1.85), m.metal)
	tank.add_box(turret, Vector3(0.12, 0.22, 0.12), Vector3(1.22, H + 0.2, 1.85), m.paint)
	var rod := _cyl(0.012, 2.4, 4)
	rod.bottom_radius = 0.026
	tank.add_mesh(turret, rod, Vector3(1.22, H + 1.5, 1.85), m.wheel)
	var tip := _cyl(0.03, 0.18, 6)
	tank.add_mesh(turret, tip, Vector3(1.22, H + 2.75, 1.85), m.tip)
	# Bustle rack at the rear.
	tank.add_box(turret, Vector3(2.6, 0.06, 0.06), Vector3(0, H - 0.08, hz + 0.3), m.metal)
	tank.add_box(turret, Vector3(2.6, 0.06, 0.06), Vector3(0, 0.25, hz + 0.3), m.metal)
	for k in 5:
		tank.add_box(turret, Vector3(0.06, H - 0.3, 0.06), Vector3(-1.25 + k * 0.625, 0.08 + (H - 0.3) * 0.5 + 0.1, hz + 0.3), m.metal)
	# Red panel trims along the roof edge (the card's red lip over the cheeks).
	for side: float in [-1.0, 1.0]:
		tank.add_box(turret, Vector3(0.06, 0.04, 2.2), Vector3(side * (ts.x * 0.5 - 0.16), H + 0.02, 0.4), m.paint)


## The remote weapon station: a yaw node on the roof (RWS) with the chain gun on a pitch node
## (RWSGun). Both are extra_parts, so they merge like the gun and turn on their own.
static func _rws(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var H := tank.data.turret_size.y
	tank.add_mesh(turret, _cyl(0.36, 0.06, 16), Vector3(RWS_POS.x, H + 0.03, RWS_POS.z), m.metal)
	var rws := Node3D.new()
	rws.name = "RWS"
	turret.add_child(rws)
	rws.position = RWS_POS + Vector3(0, H, 0)
	tank.extra_parts.append(rws)
	tank.add_mesh(rws, _cyl(0.3, 0.12, 14), Vector3(0, 0.06, 0), m.dark)
	ModelKit.lbox(tank, rws, Vector3(0.58, 0.34, 0.68), Vector3(0, 0.28, 0.05), m.dark)
	ModelKit.lbox(tank, rws, Vector3(0.62, 0.05, 0.72), Vector3(0, 0.47, 0.05), m.camo)
	# Sight head on the right of the cradle (glass and a blue eye), ammo box on the left.
	ModelKit.lbox(tank, rws, Vector3(0.22, 0.24, 0.34), Vector3(0.38, 0.38, -0.02), m.dark)
	tank.add_box(rws, Vector3(0.17, 0.15, 0.03), Vector3(0.38, 0.38, -0.2), m.glass)
	tank.add_box(rws, Vector3(0.06, 0.05, 0.03), Vector3(0.43, 0.43, -0.21), m.blue)
	ModelKit.lbox(tank, rws, Vector3(0.22, 0.3, 0.42), Vector3(-0.37, 0.32, 0.08), m.char)
	var g := Node3D.new()
	g.name = "RWSGun"
	rws.add_child(g)
	g.position = RWS_GUN_POS
	tank.extra_parts.append(g)
	# Chain gun: receiver, feed chute, a long barrel in a perforated jacket, a flash hider.
	ModelKit.lbox(tank, g, Vector3(0.22, 0.22, 0.7), Vector3(0, 0, -0.08), m.metal)
	tank.add_box(g, Vector3(0.14, 0.06, 0.2), Vector3(-0.15, -0.02, 0.0), m.char)
	var jacket := _cyl(0.078, 0.66, 10)
	tank.add_mesh(g, jacket, Vector3(0, 0, -0.72), m.dark, Vector3(PI * 0.5, 0, 0))
	var barrel := _cyl(0.046, 1.32, 8)
	tank.add_mesh(g, barrel, Vector3(0, 0, -0.96), m.metal, Vector3(PI * 0.5, 0, 0))
	var hider := _cyl(0.064, 0.16, 8)
	tank.add_mesh(g, hider, Vector3(0, 0, -1.56), m.dark, Vector3(PI * 0.5, 0, 0))
	tank.add_mesh(g, _cyl(0.03, 0.02, 8), Vector3(0, 0, -1.635), m.bore, Vector3(PI * 0.5, 0, 0))
	var mz := Marker3D.new()
	mz.name = "RWSMuzzle"
	g.add_child(mz)
	mz.position = RWS_MUZZLE
	tank.set_meta("rws", [rws, g, mz])


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Big angular gun shield in the mantlet.
	var sh := func(w: float, h: float, z: float) -> PackedVector3Array:
		var c := 0.1
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
			Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.56, 0.32, 0.1), sh.call(0.56, 0.32, -0.42), sh.call(0.44, 0.26, -0.6)]), Vector3.ZERO, m.camo)
	tank.add_box(gun, Vector3(0.18, 0.14, 0.22), Vector3(0.36, 0.2, -0.5), m.dark) # coax port
	# Like the card, from the turret out: collar, a thick black sleeve, a red band, the black
	# tube with its fume extractor, a long red section, then the big black muzzle brake.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.3, -0.56), ModelKit.octagon(0.3, -0.95), ModelKit.octagon(0.25, -1.02)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.24, -1.0), ModelKit.octagon(0.24, -1.95), ModelKit.octagon(0.205, -2.05)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.19, -2.0), ModelKit.octagon(0.172, -(L - 1.0))]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.198, -2.1), ModelKit.octagon(0.196, -2.45)]), Vector3.ZERO, m.paint)
	var fz := -2.62
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.19, fz), ModelKit.octagon(0.245, fz - 0.1), ModelKit.octagon(0.245, fz - 0.6), ModelKit.octagon(0.19, fz - 0.7)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.19, -3.45), ModelKit.octagon(0.18, -(L - 1.06))]), Vector3.ZERO, m.paint)
	for bz: float in [-3.5, -L + 1.12]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.2, bz), ModelKit.octagon(0.2, bz - 0.06)]), Vector3.ZERO, m.char)
	var mz := -(L - 1.02)
	tank.add_mesh(gun, MeshUtil.loft([
		ModelKit.octagon(0.18, mz), ModelKit.octagon(0.3, mz - 0.08), ModelKit.octagon(0.3, -L + 0.06), ModelKit.octagon(0.27, -L),
	]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.31, mz - 0.3), ModelKit.octagon(0.31, mz - 0.38)]), Vector3.ZERO, m.char)
	# Ports: three a side through the brake, plus a top pair.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			tank.add_box(gun, Vector3(0.05, 0.15, 0.13), Vector3(side * 0.285, 0, -L + 0.16 + k * 0.26), m.bore)
	for k in 2:
		tank.add_box(gun, Vector3(0.13, 0.05, 0.12), Vector3(0, 0.285, -L + 0.22 + k * 0.32), m.bore)
	tank.add_mesh(gun, _cyl(0.16, 0.02, 14), Vector3(0, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))


# ---------------------------------------------------------------- remote weapon station (perk)

## [RWS yaw node, RWSGun pitch node, muzzle marker], or [] for a tank without one.
static func rws_nodes(tank: Tank) -> Array:
	return tank.get_meta("rws", [])


## Turns the RWS toward `world_point` at `rate` rad/s (yaw on RWS, pitch on RWSGun).
## Returns how far off the chain gun still points, in radians (INF without an RWS).
static func aim_rws(tank: Tank, world_point: Vector3, rate: float, delta: float) -> float:
	var n := rws_nodes(tank)
	if n.size() < 3 or not is_instance_valid(n[0]):
		return INF
	var rws: Node3D = n[0]
	var g: Node3D = n[1]
	var parent := rws.get_parent() as Node3D
	var local := parent.to_local(world_point) - rws.position
	var yaw := atan2(-local.x, -local.z)
	rws.rotation.y += clampf(angle_difference(rws.rotation.y, yaw), -rate * delta, rate * delta)
	var gl := rws.to_local(world_point) - g.position
	var pitch := clampf(atan2(gl.y, Vector2(gl.x, gl.z).length()), deg_to_rad(-12.0), deg_to_rad(45.0))
	g.rotation.x = move_toward(g.rotation.x, pitch, rate * delta)
	var mz: Marker3D = n[2]
	var dir := -mz.global_basis.z
	return dir.angle_to(world_point - mz.global_position)


static func rws_muzzle(tank: Tank) -> Vector3:
	var n := rws_nodes(tank)
	if n.size() < 3 or not is_instance_valid(n[2]):
		return tank.turret.global_position + Vector3(0, 1.0, 0)
	return (n[2] as Marker3D).global_position


static func rws_dir(tank: Tank) -> Vector3:
	var n := rws_nodes(tank)
	if n.size() < 3 or not is_instance_valid(n[2]):
		return -tank.turret.global_basis.z
	return -(n[2] as Marker3D).global_basis.z


## Back to facing forward along the turret.
static func reset_rws(tank: Tank) -> void:
	var n := rws_nodes(tank)
	if n.size() < 3 or not is_instance_valid(n[0]):
		return
	(n[0] as Node3D).rotation = Vector3.ZERO
	(n[1] as Node3D).rotation = Vector3.ZERO
