class_name LockdownModel
extends RefCounted
## Lockdown "Support/Sniper", after Daniel's reference card (2026-12-08, looks only): a long, low,
## angular hull in red / black digital block camo (camo_lockdown.jpg), white light strips across
## both front corners, GSL and 01 on the hull sides, seven road wheels behind faceted skirts. A
## small low turret carries a braced A-frame gun mount: the trunnion sits high above the roof on
## two triangulated frames, holding a boxy cradle and a very long barrel with red bands and a big
## hexagonal muzzle. Four stabilizer legs ride on the hull sides: folded flat along the skirts
## while driving, swung out and down onto the ground while "Locked and loaded" holds the tank in
## place (pose_legs, animated by the AbilityKit). The team shows in a light strip and a skirt band.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.45). The turret node sits at
## (0, 1.45, turret_offset_z); its outline stays inside the armour profile Tank builds from
## turret_size (front sloped back 0.45 m per metre of height).

const TEX_CAMO := preload("res://textures/tanks/camo_lockdown.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl_white.png")

const ROOF := 1.45
const TRACK_X := 1.62
const TRACK_W := 0.8
const WHEEL_R := 0.38
const WHEEL_Y := 0.42
const SKIRT_X := 2.1
const RED := Color(0.72, 0.05, 0.035)
const TRACK_LOOP := [
	Vector2(-3.85, 0.05), Vector2(3.8, 0.05), Vector2(4.2, 0.28), Vector2(4.32, 0.58),
	Vector2(4.1, 0.88), Vector2(-4.05, 0.9), Vector2(-4.4, 0.6), Vector2(-4.2, 0.28),
]
## Stabilizer legs: pivot (x is per side), strut length, deployed outward swing.
const LEG_PIVOTS := [Vector3(2.2, 1.12, -2.9), Vector3(2.2, 1.12, 2.7)]
const LEG_LEN := 1.36
const LEG_OUT := deg_to_rad(36.0)
const LEG_SPLAY := deg_to_rad(14.0) ## deployed legs lean out toward the hull ends (A-frame stance)


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.1, 0.9, 0.0)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.9
	m.camo.albedo_color = Color(1.0, 0.74, 0.64) # warm: the arena sky tints the black navy
	m.camo.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.38, 0.38, 0.41)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.045, 0.045, 0.05), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.26, 0.26, 0.28), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.06, 0.05, 0.05), 0.0, 0.6, 0.3)
	m.char = MeshUtil.material(Color(0.12, 0.11, 0.11), 0.0, 0.6, 0.3)
	m.paint = MeshUtil.material(RED, 0.0, 0.45, 0.2) # Lockdown red (bands, frames, trims)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.93, 0.95, 1.0), 2.8, 0.3, 0.0) # white front light strips
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.03, 0.04, 0.07), 0.0, 0.08, 0.9)
	m.bore = MeshUtil.material(Color(0.012, 0.012, 0.012), 0.0, 0.9, 0.0)
	# Muzzle ring and barrel band lights: dark red at rest, bright red-white while the pierce
	# round is loaded (set_charged).
	m.charge = MeshUtil.material(Color(1.0, 0.22, 0.12), 0.4, 0.3, 0.0)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.95, 0.95, 0.97)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.gsl.albedo_color = Color(0.95, 0.95, 0.96)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_legs(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	tank.set_meta("lockdown_charge", m.charge)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


static func _hexagon(r: float, z: float) -> PackedVector3Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	return MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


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


## A square beam from a to b (parent space).
static func _strut(tank: Tank, parent: Node3D, a: Vector3, b: Vector3, t: float, mat: Material) -> void:
	var d := b - a
	var mi := tank.add_box(parent, Vector3(t, t, d.length()), (a + b) * 0.5, mat)
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	mi.basis = Basis.looking_at(d.normalized(), up)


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
		for k in 25:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.17), Vector3(x, 0.0, -3.75 + k * 0.315), m.char)
		for k in 7:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -3.2 + k * 1.07), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, -4.12), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.58, 4.04), 0.32, side, m, TRACK_W)
		for t in 11:
			var ang := TAU * t / 11.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.09, 0.09), Vector3(x, 0.58 + sin(ang) * 0.34, 4.04 + cos(ang) * 0.34), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.14, 0.6, 0.96, -4.42), _rect(1.18, 0.4, 0.96, -3.9),
		_rect(1.18, 0.4, 0.96, 4.0), _rect(1.14, 0.5, 0.96, 4.32),
	]), Vector3.ZERO, m.camo)
	# Long low upper hull: a long shallow glacis that kinks twice (the card's faceted nose),
	# flat deck, chamfered top corners.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c), Vector2(w - c * 1.6, yt),
			Vector2(-(w - c * 1.6), yt), Vector2(-w, yt - c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.96, 0.9, 1.02, -4.56, 0.05),
		sec.call(2.08, 0.9, 1.12, -4.3, 0.07),
		sec.call(2.1, 0.9, 1.3, -3.5, 0.1),
		sec.call(2.1, 0.9, ROOF, -2.4, 0.12),
		sec.call(2.1, 0.9, ROOF, 4.1, 0.12),
		sec.call(2.04, 0.92, 1.3, 4.44, 0.08),
	]), Vector3.ZERO, m.camo)
	# The card's raised centre glacis block between the two front light housings.
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.62, 1.02, 1.12, -4.36, 0.04), sec.call(0.66, 1.18, 1.34, -3.5, 0.05), sec.call(0.66, 1.3, ROOF + 0.08, -2.5, 0.05),
	]), Vector3.ZERO, m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * SKIRT_X
		# Faceted side skirts: a raked front panel, then five long panels with dark lips.
		var segs := [[-4.3, -3.2, 0.12], [-3.16, -1.7, 0.08], [-1.66, -0.2, 0.08], [-0.16, 1.3, 0.08], [1.34, 2.8, 0.08], [2.84, 4.14, 0.08]]
		for s in segs:
			var z0: float = s[0]
			var z1: float = s[1]
			var th: float = s[2]
			var y0f := 0.84 if z0 < -4.0 else 0.66
			_side_plate(tank, hull, sx, side, [Vector2(z0, y0f), Vector2(z1, 0.66), Vector2(z1, 1.0), Vector2(z0 + 0.08, 1.0)], m.camo, th)
			tank.add_box(hull, Vector3(0.1 + th * 0.5, 0.06, z1 - z0), Vector3(sx + side * th * 0.5, 0.64, (z0 + z1) * 0.5), m.dark)
		# Upper side armour boxes above the skirts (the card's big flank panels).
		_side_plate(tank, hull, sx - side * 0.02, side, [Vector2(-2.3, 1.02), Vector2(2.5, 1.02), Vector2(2.5, ROOF - 0.06), Vector2(-2.3, ROOF - 0.06)], m.camo, 0.08)
		# Team band along the skirt tops, team light strip on the rear flank.
		tank.add_box(hull, Vector3(0.05, 0.05, 8.2), Vector3(sx + side * 0.09, 1.01, -0.05), m.team)
		tank.add_box(hull, Vector3(0.04, 0.045, 1.0), Vector3(sx + side * 0.07, 1.36, 3.4), m.light)
		# 01 forward, GSL further back, on the flank panels (the card).
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.07, 1.22, -0.75), Vector3(side, 0, 0), Vector2(0.6, 0.6), m.number, side)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.07, 1.23, 0.55), Vector3(side, 0, 0), Vector2(1.3, 0.4), m.gsl, side)
		# Front light housings on both corners with long white strips (two each, the card).
		var hx := side * 1.42
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.56, 0.94, 1.12, -4.4, hx), _rect(0.56, 0.94, 1.12, -4.56, hx), _rect(0.5, 0.97, 1.09, -4.62, hx),
		]), Vector3.ZERO, m.dark)
		tank.add_box(hull, Vector3(0.82, 0.05, 0.04), Vector3(hx, 1.05, -4.63), m.bar)
		tank.add_box(hull, Vector3(0.44, 0.04, 0.04), Vector3(hx - side * 0.16, 0.99, -4.63), m.bar)
		# Low front corners over the idlers.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.4, 0.4, 0.9, -4.15, side * TRACK_X), _rect(0.4, 0.42, 0.9, -4.4, side * TRACK_X), _rect(0.34, 0.54, 0.86, -4.5, side * TRACK_X),
		]), Vector3.ZERO, m.dark)
		# Stowage boxes on the rear deck, tail lights, mud flaps.
		ModelKit.lbox(tank, hull, Vector3(0.44, 0.22, 1.5), Vector3(side * 1.72, ROOF + 0.11, 3.3), m.camo)
		tank.add_box(hull, Vector3(0.24, 0.08, 0.05), Vector3(side * 1.8, 1.18, 4.45), m.tail)
		tank.add_box(hull, Vector3(0.78, 0.32, 0.05), Vector3(side * TRACK_X, 0.6, 4.38), m.wheel)
		# Red deck trims along the roof edges.
		tank.add_box(hull, Vector3(0.06, 0.04, 5.6), Vector3(side * 1.86, ROOF + 0.01, 0.6), m.paint)
	# Driver's periscopes, splash rail, engine deck louvres, rear exhausts.
	for k in 3:
		tank.add_box(hull, Vector3(0.17, 0.08, 0.05), Vector3(-0.24 + k * 0.24, ROOF + 0.12, -2.56), m.glass)
	tank.add_box(hull, Vector3(1.2, 0.06, 0.08), Vector3(0, 1.22, -3.6), m.dark)
	for k in 8:
		tank.add_box(hull, Vector3(2.0, 0.03, 0.09), Vector3(0, ROOF + 0.015, 2.5 + k * 0.22), m.wheel)
	for sx: float in [-0.7, 0.7]:
		tank.add_box(hull, Vector3(0.6, 0.2, 0.1), Vector3(sx, 1.12, 4.42), m.metal)


# ---------------------------------------------------------------- stabilizer legs

## Four legs, each its own moving part (extra_parts) so it merges on its own and swings.
static func _legs(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var legs: Array = []
	for side: float in [-1.0, 1.0]:
		for i in LEG_PIVOTS.size():
			var p: Vector3 = LEG_PIVOTS[i]
			# Hinge block on the hull side the leg swings from.
			ModelKit.lbox(tank, hull, Vector3(0.22, 0.4, 0.5), Vector3(side * (p.x - 0.14), p.y, p.z), m.dark)
			var leg := Node3D.new()
			leg.name = "Leg%d%s" % [i, "R" if side > 0.0 else "L"]
			hull.add_child(leg)
			leg.position = Vector3(side * p.x, p.y, p.z)
			tank.extra_parts.append(leg)
			# Strut along local -Y: hinge knuckle, a red-banded sleeve, a steel piston, a foot pad.
			tank.add_mesh(leg, _cyl(0.17, 0.34, 10), Vector3.ZERO, m.metal, Vector3(PI * 0.5, 0, 0))
			ModelKit.lbox(tank, leg, Vector3(0.34, 0.78, 0.4), Vector3(0, -0.42, 0), m.dark)
			tank.add_box(leg, Vector3(0.36, 0.16, 0.42), Vector3(0, -0.3, 0), m.paint)
			tank.add_box(leg, Vector3(0.36, 0.05, 0.42), Vector3(0, -0.7, 0), m.paint)
			tank.add_mesh(leg, _cyl(0.1, 0.6, 8), Vector3(0, -0.98, 0), m.metal)
			# Side brace plates: the leg reads as an A-frame from the side.
			_strut(tank, leg, Vector3(0, -0.1, -0.22), Vector3(0, -1.1, -0.06), 0.07, m.char)
			_strut(tank, leg, Vector3(0, -0.1, 0.22), Vector3(0, -1.1, 0.06), 0.07, m.char)
			ModelKit.lbox(tank, leg, Vector3(0.7, 0.12, 0.7), Vector3(0, -LEG_LEN + 0.06, 0), m.char)
			tank.add_box(leg, Vector3(0.44, 0.07, 0.44), Vector3(0, -LEG_LEN + 0.15, 0), m.metal)
			legs.append([leg, side, -1.0 if i == 0 else 1.0])
	tank.set_meta("lockdown_legs", legs)
	pose_legs(tank, 0.0)


## Legs from folded (0: lying flat along the skirts, feet toward the middle) to deployed (1: swung
## out and down onto the ground, leaning out toward the hull ends). Eased.
static func pose_legs(tank: Tank, t: float) -> void:
	var legs: Array = tank.get_meta("lockdown_legs", [])
	var e := clampf(t, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	for l in legs:
		var leg: Node3D = l[0]
		if not is_instance_valid(leg):
			continue
		var side: float = l[1]
		var end: float = l[2] # -1 front leg, +1 rear leg
		var folded := Basis(Vector3.RIGHT, end * PI * 0.5) # -Y turned to point toward the hull middle
		var deployed := Basis(Vector3.FORWARD, -side * LEG_OUT) * Basis(Vector3.RIGHT, -end * LEG_SPLAY)
		leg.basis = Basis(folded.get_rotation_quaternion().slerp(deployed.get_rotation_quaternion(), e))


## Muzzle ring and barrel band lights burn while the pierce round is loaded.
static func set_charged(tank: Tank, on: bool, clock := 0.0) -> void:
	var mat: StandardMaterial3D = tank.get_meta("lockdown_charge", null)
	if mat == null:
		return
	mat.emission_energy_multiplier = (3.2 + 0.8 * sin(clock * 9.0)) if on else 0.4
	mat.albedo_color = Color(1.0, 0.45, 0.3) if on else Color(0.5, 0.06, 0.04)


# ---------------------------------------------------------------- turret and A-frame mount

static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var bev := 0.12 * clampf((y - 0.6) / (ts.y - 0.6), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.02 - inset - bev
	var zf := -hz + 0.45 * y + 0.05 + inset + bev * 0.6
	var zr := hz - 0.05 - inset - bev * 0.5
	var face := 0.7 - bev
	var pts := PackedVector2Array([
		Vector2(-face, zf), Vector2(face, zf), Vector2(w, zf + 0.85),
		Vector2(w, zr - 0.35), Vector2(w - 0.35, zr), Vector2(-w + 0.35, zr), Vector2(-w, zr - 0.35),
		Vector2(-w, zf + 0.85),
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
		_outline(ts, 0.0, 0.08), _outline(ts, 0.1), _outline(ts, 0.6), _outline(ts, H),
	]), Vector3.ZERO, m.camo)
	var collar := _cyl(1.25, 0.1, 24)
	collar.bottom_radius = 1.3
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.1), m.metal)
	var gp := tank.data.gun_pivot
	# A-frame gun mount: on each side a red triangle of beams from the roof up to the trunnion,
	# a cross brace through the middle, and a black trunnion block on top; a cross beam ties the
	# two frames together behind the gun.
	for side: float in [-1.0, 1.0]:
		var x := side * 0.62
		var top := Vector3(side * 0.5, gp.y + 0.05, gp.z)
		var fa := Vector3(x + side * 0.12, H, -hz + 0.9)
		var ra := Vector3(x + side * 0.12, H, 0.9)
		_strut(tank, turret, fa, top, 0.22, m.paint)
		_strut(tank, turret, ra, top, 0.22, m.paint)
		_strut(tank, turret, fa.lerp(top, 0.45), ra.lerp(top, 0.45), 0.11, m.dark)
		_strut(tank, turret, Vector3(x + side * 0.12, H, -0.4), top.lerp(ra, 0.3), 0.09, m.dark)
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.26, 0.5), Vector3(x + side * 0.12, H + 0.1, -hz + 0.9), m.dark)
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.26, 0.5), Vector3(x + side * 0.12, H + 0.1, 0.9), m.dark)
		ModelKit.lbox(tank, turret, Vector3(0.24, 0.34, 0.42), top, m.dark)
		tank.add_mesh(turret, _cyl(0.13, 0.08, 10), top + Vector3(side * 0.13, 0, 0), m.metal, Vector3(0, 0, PI * 0.5))
	_strut(tank, turret, Vector3(-0.74, H + 0.3, 0.75), Vector3(0.74, H + 0.3, 0.75), 0.16, m.dark)
	_strut(tank, turret, Vector3(-0.74, H + 0.3, -hz + 0.95), Vector3(0.74, H + 0.3, -hz + 0.95), 0.12, m.dark)
	# Rear bustle box with a sensor head and the team light, hatches, sight with glass.
	ModelKit.lbox(tank, turret, Vector3(1.6, 0.42, 0.9), Vector3(0, H + 0.21, hz - 0.6), m.camo)
	tank.add_box(turret, Vector3(1.0, 0.04, 0.04), Vector3(0, H + 0.3, hz - 0.14), m.light)
	ModelKit.lbox(tank, turret, Vector3(0.44, 0.34, 0.5), Vector3(0.95, H + 0.17, -0.55), m.dark)
	tank.add_box(turret, Vector3(0.34, 0.18, 0.03), Vector3(0.95, H + 0.19, -0.81), m.glass)
	var hatch := _cyl(0.28, 0.07, 14)
	tank.add_mesh(turret, hatch, Vector3(-0.95, H + 0.035, 0.3), m.metal)
	var rod := _cyl(0.012, 2.2, 4)
	rod.bottom_radius = 0.026
	tank.add_mesh(turret, rod, Vector3(-1.05, H + 1.1, hz - 0.3), m.wheel)
	tank.add_mesh(turret, _cyl(0.03, 0.16, 6), Vector3(-1.05, H + 2.25, hz - 0.3), m.tail)
	for side: float in [-1.0, 1.0]:
		tank.add_box(turret, Vector3(0.06, 0.04, 2.0), Vector3(side * (ts.x * 0.5 - 0.14), H + 0.02, 0.2), m.paint)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Boxy cradle / recoil housing around the trunnion (the card's big block behind the barrel).
	var box := func(w: float, h: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
			Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([box.call(0.32, 0.3, 0.95, 0.08), box.call(0.38, 0.34, 0.7, 0.1), box.call(0.38, 0.34, -0.6, 0.1), box.call(0.3, 0.27, -1.0, 0.08)]), Vector3.ZERO, m.camo)
	tank.add_box(gun, Vector3(0.6, 0.06, 1.1), Vector3(0, 0.355, 0.0), m.paint) # red top stripe
	tank.add_box(gun, Vector3(0.18, 0.18, 0.5), Vector3(0.36, -0.05, -0.6), m.dark)
	# Barrel: thick sleeve, red band, a long tube with a fume extractor, more red bands, then
	# the big hexagonal muzzle with a glowing inner ring.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.26, -0.9), ModelKit.octagon(0.26, -2.2), ModelKit.octagon(0.22, -2.3)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.27, -1.5), ModelKit.octagon(0.27, -1.9)]), Vector3.ZERO, m.paint)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.19, -2.2), ModelKit.octagon(0.17, -(L - 1.2))]), Vector3.ZERO, m.dark)
	var fz := -3.3
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.18, fz), ModelKit.octagon(0.24, fz - 0.1), ModelKit.octagon(0.24, fz - 0.7), ModelKit.octagon(0.18, fz - 0.8)]), Vector3.ZERO, m.dark)
	for bz: float in [-4.5, -(L - 1.9)]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.2, bz), ModelKit.octagon(0.2, bz - 0.34)]), Vector3.ZERO, m.paint)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.205, -(L - 1.56)), ModelKit.octagon(0.205, -(L - 1.62))]), Vector3.ZERO, m.charge)
	var mz := -(L - 1.2)
	tank.add_mesh(gun, MeshUtil.loft([
		_hexagon(0.2, mz), _hexagon(0.4, mz - 0.12), _hexagon(0.42, -L + 0.12), _hexagon(0.38, -L),
	]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([_hexagon(0.43, mz - 0.4), _hexagon(0.43, mz - 0.5)]), Vector3.ZERO, m.char)
	tank.add_mesh(gun, MeshUtil.loft([_hexagon(0.26, -L - 0.005), _hexagon(0.2, -L - 0.006)], true, false), Vector3.ZERO, m.charge)
	tank.add_mesh(gun, _cyl(0.19, 0.02, 6), Vector3(0, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))
	for side: float in [-1.0, 1.0]:
		for k in 2:
			tank.add_box(gun, Vector3(0.05, 0.2, 0.16), Vector3(side * 0.39, 0, -L + 0.2 + k * 0.32), m.bore)
