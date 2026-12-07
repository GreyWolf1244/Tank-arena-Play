class_name VehementModel
extends RefCounted
## Vehement "Heavy", after Daniel's tank card (2026-12-07): "Don't make it look like a normal
## tank with extra armor bolted on. That enormous turret should be its signature."
## The biggest hull in the roster (wider and longer than HAMR-9 and Commander) on very wide
## exposed tracks with six big road wheels a side, a low wedge glacis with blue-white headlights
## and tow shackles, and on top, set well back, a huge tall slab-sided box of a turret nearly
## as long as the hull, with a heavy square mantlet and a short, massive big-bore cannon.
## Olive and dark-grey camo with bold orange and white diagonal stripes, 01 on the glacis and
## the turret flank, GSL in white on the turret side. The team shows in the lights and a band.
## Overcharge (the perk) lights the barrel bands and the muzzle ring orange: set_charged().
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.85). The turret node sits at
## (0, 1.85, turret_offset_z); its outline follows the armour profile Tank builds from
## turret_size (front face sloped back by 0.45 m per metre of height).

const TEX_CAMO := preload("res://textures/tanks/camo_vehement.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const ROOF := 1.85
const TRACK_X := 1.72
const TRACK_W := 1.15
const WHEEL_R := 0.56
const WHEEL_Y := 0.6
const ORANGE := Color(1.0, 0.45, 0.08)
const TRACK_LOOP := [
	Vector2(-3.3, 0.05), Vector2(3.3, 0.05), Vector2(3.85, 0.32), Vector2(4.05, 0.78),
	Vector2(3.8, 1.2), Vector2(-3.75, 1.22), Vector2(-4.05, 0.8), Vector2(-3.8, 0.32),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.14, 0.62, 0.3)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.92, 0.92, 0.92)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.0, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.065), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.36, 0.36, 0.34), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.95, 0.47, 0.08), 0.0, 0.5, 0.2) # Vehement orange
	m.white = MeshUtil.material(Color(0.86, 0.86, 0.82), 0.0, 0.5, 0.1)
	m.dark = MeshUtil.material(Color(0.09, 0.09, 0.085), 0.0, 0.6, 0.4)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.78, 0.9, 1.0), 3.2, 0.3, 0.0) # blue-white headlights
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	# Overcharge glow: always emission-enabled (so it never folds into the flat merged mesh),
	# energy 0 and dark metal colour while idle.
	m.charge = MeshUtil.material(Color(0.13, 0.12, 0.11), 0.0, 0.45, 0.6)
	m.charge.emission_enabled = true
	m.charge.emission = ORANGE
	m.charge.emission_energy_multiplier = 0.0
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number_dark = ModelKit.decal_mat(TEX_NUMBERS)
	m.number_dark.albedo_color = Color(0.06, 0.06, 0.06)
	var idx := tank.number_index % 16
	for nm: StandardMaterial3D in [m.number, m.number_dark]:
		nm.uv1_scale = Vector3(0.25, 0.25, 1.0)
		nm.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	tank.set_meta("vehement_charge", m.charge)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


## Overcharge indicator: the barrel bands and muzzle ring glow orange (pulsing) while the next
## round is charged; dark metal otherwise (and on a wreck).
static func set_charged(tank: Tank, on: bool, t := 0.0) -> void:
	var mat: StandardMaterial3D = tank.get_meta("vehement_charge", null)
	if mat == null:
		return
	var e := (2.6 + 0.9 * sin(t * 7.0)) if on else 0.0
	if not is_equal_approx(mat.emission_energy_multiplier, e):
		mat.emission_energy_multiplier = e
	var c := ORANGE if on else Color(0.13, 0.12, 0.11)
	if mat.albedo_color != c:
		mat.albedo_color = c


## A decal quad with an explicit "text right" axis (for faces that aren't hull sides).
static func _decal_x(tank: Tank, parent: Node3D, pos: Vector3, normal: Vector3, xdir: Vector3, size: Vector2, mat: Material) -> void:
	var q := QuadMesh.new()
	q.size = size
	var zax := normal.normalized()
	var mi := tank.add_mesh(parent, q, pos + zax * 0.012, mat)
	var xax := (xdir - zax * xdir.dot(zax)).normalized()
	mi.basis = Basis(xax, zax.cross(xax).normalized(), zax)


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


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
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.14, d.length() + 0.08), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		# Chunky track grousers on the lower and upper runs (the card's big block links).
		for k in 20:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.16), Vector3(x, 0.0, -3.2 + k * 0.337), m.metal)
		for k in 21:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.06, 0.16), Vector3(x, 1.3, -3.6 + k * 0.355), m.metal)
		# Six big road wheels, idler at the front, toothed sprocket at the rear.
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.9 + k * 1.16), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.8, -3.72), 0.38, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.8, 3.7), 0.42, side, m, TRACK_W)
		for t in 12:
			var ang := TAU * t / 12.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.11, 0.11), Vector3(x, 0.8 + sin(ang) * 0.44, 3.7 + cos(ang) * 0.44), m.metal)
			tooth.rotation.x = ang
		# Return rollers on the top run.
		for k in 3:
			var rr := CylinderMesh.new()
			rr.top_radius = 0.12
			rr.bottom_radius = 0.12
			rr.height = TRACK_W * 0.5
			rr.radial_segments = 8
			tank.add_mesh(hull, rr, Vector3(x, 1.08, -2.0 + k * 2.0), m.hub, Vector3(0, 0, PI * 0.5))


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.1, 0.6, 1.16, -4.0), _rect(1.12, 0.42, 1.3, -3.4),
		_rect(1.12, 0.42, 1.3, 3.6), _rect(1.1, 0.56, 1.3, 4.02),
	]), Vector3.ZERO, m.camo)
	# Upper hull and fenders, full width over the tracks: low wedge nose, flat deck.
	var sec := func(w: float, yb: float, yt: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - 0.12), Vector2(w - 0.14, yt),
			Vector2(-(w - 0.14), yt), Vector2(-w, yt - 0.12),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(2.18, 1.12, 1.42, -4.1),
		sec.call(2.32, 1.27, 1.85, -2.98),
		sec.call(2.32, 1.27, 1.85, 3.72),
		sec.call(2.24, 1.3, 1.7, 4.08),
	]), Vector3.ZERO, m.camo)
	# Fender lips over the top of the tracks, with the team band and bolts.
	for side: float in [-1.0, 1.0]:
		ModelKit.lbox(tank, hull, Vector3(0.1, 0.2, 7.2), Vector3(side * 2.3, 1.2, 0.3), m.camo)
		tank.add_box(hull, Vector3(0.04, 0.08, 6.4), Vector3(side * 2.335, 1.56, 0.35), m.team)
		for k in 9:
			tank.add_box(hull, Vector3(0.04, 0.06, 0.06), Vector3(side * 2.335, 1.72, -2.6 + k * 0.78), m.hub)
		# Headlights: dark housings on the nose corners with blue-white bars (two per side).
		var hz := -4.11
		tank.add_box(hull, Vector3(0.78, 0.22, 0.06), Vector3(side * 1.62, 1.28, hz), m.dark)
		tank.add_box(hull, Vector3(0.3, 0.09, 0.05), Vector3(side * 1.44, 1.28, hz - 0.02), m.bar)
		tank.add_box(hull, Vector3(0.3, 0.09, 0.05), Vector3(side * 1.82, 1.28, hz - 0.02), m.bar)
		# Tow shackles on the lower nose plate.
		var ring := TorusMesh.new()
		ring.inner_radius = 0.1
		ring.outer_radius = 0.2
		ring.rings = 8
		ring.ring_segments = 6
		tank.add_mesh(hull, ring, Vector3(side * 0.62, 0.66, -4.12), m.hub, Vector3(PI * 0.5, 0, PI * 0.5))
		tank.add_box(hull, Vector3(0.24, 0.24, 0.2), Vector3(side * 0.62, 0.86, -4.04), m.metal)
		# 01 on the glacis, reading from the front, on a white slash.
		var gl_n := Vector3(0, 1.12, -0.42).normalized()
		_decal_x(tank, hull, Vector3(side * 1.25, 1.63, -3.55), gl_n, Vector3(-1, 0, 0), Vector2(0.75, 0.75), m.number)
		# Stowage boxes on the fenders beside the turret, tail lights, mud flaps.
		ModelKit.lbox(tank, hull, Vector3(0.5, 0.32, 1.3), Vector3(side * 2.0, 2.01, -2.45), m.camo)
		tank.add_box(hull, Vector3(0.52, 0.04, 1.32), Vector3(side * 2.0, 2.18, -2.45), m.dark)
		tank.add_box(hull, Vector3(0.24, 0.09, 0.05), Vector3(side * 1.95, 1.5, 4.1), m.tail)
		tank.add_box(hull, Vector3(1.0, 0.42, 0.05), Vector3(side * TRACK_X, 0.82, 4.1), m.wheel)
	# Nose details: centre light bar, a heavy bumper plate, driver vision block on the glacis.
	tank.add_box(hull, Vector3(1.4, 0.16, 0.12), Vector3(0, 1.02, -4.04), m.metal)
	tank.add_box(hull, Vector3(0.7, 0.07, 0.04), Vector3(0, 1.22, -4.1), m.bar)
	tank.add_box(hull, Vector3(0.62, 0.1, 0.3), Vector3(0, 1.88, -2.7), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.14, 0.08, 0.04), Vector3(-0.2 + k * 0.2, 1.9, -2.86), m.glass)
	# Rear plate: exhausts and a grille strip.
	for sx: float in [-0.6, 0.6]:
		tank.add_box(hull, Vector3(0.5, 0.26, 0.12), Vector3(sx, 1.28, 4.06), m.metal)
		tank.add_box(hull, Vector3(0.36, 0.12, 0.04), Vector3(sx, 1.28, 4.13), m.wheel)


# ---------------------------------------------------------------- turret

## Turret outline at height y (turret space), following the armour profile: front face slopes
## back 0.45 m per metre of height, flat slab sides at +-1.8, rear drops in at the top.
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var zf := -hz + 0.45 * y + inset
	var knee := ts.y * 0.45
	var zr := (hz if y <= knee else hz - 0.15 * (y - knee) / (ts.y - knee)) - inset
	var w := ts.x * 0.5 - inset
	var c := 0.42 # front corner chamfer
	var pts := PackedVector2Array([
		Vector2(-w + c, zf), Vector2(w - c, zf), Vector2(w, zf + c), Vector2(w, zr - 0.22),
		Vector2(w - 0.2, zr), Vector2(-w + 0.2, zr), Vector2(-w, zr - 0.22), Vector2(-w, zf + c),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, y, p.y))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(ts, 0.0, 0.08), _outline(ts, 0.12), _outline(ts, H - 0.12), _outline(ts, H, 0.1),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.6
	collar.bottom_radius = 1.68
	collar.height = 0.14
	collar.radial_segments = 24
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.4), m.metal)
	# Mantlet base: a heavy armoured block on the turret face that the gun shield sits in.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(1.08, 0.14, H - 0.16, -2.2), _rect(1.08, 0.14, H - 0.16, -2.7), _rect(1.0, 0.22, H - 0.24, -2.8),
	]), Vector3.ZERO, m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * 1.8
		var sn := Vector3(side, 0, 0)
		# Bold diagonal stripes on the rear half of the flank: orange, white, orange.
		var bands := [[0.25, 0.42, m.paint], [0.72, 0.28, m.white], [1.05, 0.2, m.paint]]
		for b in bands:
			var z0: float = b[0]
			var w: float = b[1]
			var lean := 0.55 # tops lean back
			var ring := func(xx: float) -> PackedVector3Array:
				return PackedVector3Array([
					Vector3(xx, 0.14, z0), Vector3(xx, 0.14, z0 + w), Vector3(xx, H - 0.14, z0 + w + lean), Vector3(xx, H - 0.14, z0 + lean)])
			tank.add_mesh(turret, MeshUtil.loft([ring.call(sx - side * 0.005), ring.call(sx + side * 0.025)]), Vector3.ZERO, b[2])
		# White number plate at the rear corner with a dark 01, like the card.
		tank.add_box(turret, Vector3(0.03, 0.86, 0.86), Vector3(sx + side * 0.012, H * 0.55, 2.05), m.white)
		ModelKit.decal(tank, turret, Vector3(sx + side * 0.03, H * 0.55, 2.05), sn, Vector2(0.8, 0.8), m.number_dark, side)
		# GSL in white, big, on the front half of the flank.
		ModelKit.decal(tank, turret, Vector3(sx + side * 0.005, H * 0.56, -0.9), sn, Vector2(2.3, 0.72), m.gsl, side)
		# Team light strip low along the flank, smoke dischargers on the front corners.
		tank.add_box(turret, Vector3(0.05, 0.07, 3.2), Vector3(sx + side * 0.02, 0.22, 0.4), m.light)
		for k in 3:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.08
			tube.bottom_radius = 0.09
			tube.height = 0.34
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, Vector3(side * (1.42 - k * 0.05), H + 0.06, -1.55 + k * 0.2), m.metal, Vector3(-1.0, side * 0.5, 0))
		# Vision blocks on the front corners.
		tank.add_box(turret, Vector3(0.24, 0.16, 0.34), Vector3(side * 1.25, H + 0.08, -1.7), m.metal)
		tank.add_box(turret, Vector3(0.18, 0.08, 0.03), Vector3(side * 1.25, H + 0.1, -1.88), m.glass)
		# Roof edge sensor boxes and a grab rail.
		for k in 3:
			tank.add_box(turret, Vector3(0.2, 0.14, 0.24), Vector3(side * 1.52, H + 0.07, 0.0 + k * 0.85), m.metal)
		tank.add_box(turret, Vector3(0.05, 0.05, 2.4), Vector3(side * 1.68, H - 0.35, 0.55), m.metal)
	# Roof: commander's cupola and loader's hatch toward the rear, gunner's sight up front,
	# an armoured vent and the rear stowage rack.
	var cup := CylinderMesh.new()
	cup.top_radius = 0.42
	cup.bottom_radius = 0.48
	cup.height = 0.26
	cup.radial_segments = 14
	tank.add_mesh(turret, cup, Vector3(0.62, H + 0.13, 0.85), m.metal)
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.36
	hatch.bottom_radius = 0.38
	hatch.height = 0.1
	hatch.radial_segments = 14
	tank.add_mesh(turret, hatch, Vector3(-0.62, H + 0.05, 1.1), m.metal)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		tank.add_box(turret, Vector3(0.12, 0.08, 0.05), Vector3(0.62 + sin(a) * 0.4, H + 0.24, 0.85 + cos(a) * 0.4), m.glass)
	ModelKit.lbox(tank, turret, Vector3(0.5, 0.36, 0.55), Vector3(-0.75, H + 0.18, -1.2), m.camo)
	tank.add_box(turret, Vector3(0.36, 0.16, 0.03), Vector3(-0.75, H + 0.24, -1.49), m.glass)
	ModelKit.lbox(tank, turret, Vector3(1.1, 0.12, 0.8), Vector3(0.0, H + 0.06, -0.3), m.camo)
	for k in 4:
		tank.add_box(turret, Vector3(0.9, 0.04, 0.08), Vector3(0, H + 0.13, -0.6 + k * 0.2), m.wheel)
	tank.add_box(turret, Vector3(3.2, 0.1, 0.08), Vector3(0, H - 0.25, 2.78), m.metal)
	tank.add_box(turret, Vector3(3.2, 0.1, 0.08), Vector3(0, 0.45, 2.78), m.metal)
	for k in 5:
		tank.add_box(turret, Vector3(0.07, 0.95, 0.07), Vector3(-1.5 + k * 0.75, 0.85, 2.78), m.metal)
	# One short antenna.
	tank.add_box(turret, Vector3(0.16, 0.12, 0.16), Vector3(-1.25, H + 0.06, 2.1), m.metal)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.012
	rod.bottom_radius = 0.024
	rod.height = 1.6
	rod.radial_segments = 4
	tank.add_mesh(turret, rod, Vector3(-1.25, H + 0.9, 2.1), m.wheel)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Heavy square gun shield, chamfered, sitting in the mantlet base.
	var sh := func(w: float, h: float, z: float) -> PackedVector3Array:
		var c := 0.14
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
			Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([sh.call(0.86, 0.68, 0.1), sh.call(0.86, 0.68, -0.6), sh.call(0.7, 0.56, -0.88)]), Vector3.ZERO, m.camo)
	for side: float in [-1.0, 1.0]:
		tank.add_box(gun, Vector3(0.08, 0.8, 0.44), Vector3(side * 0.88, 0, -0.3), m.metal) # trunnion cheeks
	# Collar, thick recoil sleeve, the tube, three Overcharge bands, a huge muzzle.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.56, -0.86), ModelKit.octagon(0.56, -1.1), ModelKit.octagon(0.48, -1.2)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.48, -1.2), ModelKit.octagon(0.48, -1.95), ModelKit.octagon(0.41, -2.05)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.4, -2.05), ModelKit.octagon(0.39, -(L - 0.95))]), Vector3.ZERO, m.metal)
	for z in [-2.2, -2.5, -2.8]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.415, z), ModelKit.octagon(0.415, z - 0.14)]), Vector3.ZERO, m.charge)
	var mz := -(L - 0.95)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.42, mz), ModelKit.octagon(0.58, mz - 0.14), ModelKit.octagon(0.58, -L + 0.08), ModelKit.octagon(0.53, -L)]), Vector3.ZERO, m.metal)
	# Muzzle ports (the card's slots) and the glowing ring round a big dark bore.
	for side: float in [-1.0, 1.0]:
		tank.add_box(gun, Vector3(0.06, 0.24, 0.4), Vector3(side * 0.55, 0, -L + 0.44), m.bore)
	var ringm := CylinderMesh.new()
	ringm.top_radius = 0.44
	ringm.bottom_radius = 0.44
	ringm.height = 0.02
	ringm.radial_segments = 16
	tank.add_mesh(gun, ringm, Vector3(0, 0, -L - 0.005), m.charge, Vector3(PI * 0.5, 0, 0))
	var bore := CylinderMesh.new()
	bore.top_radius = 0.33
	bore.bottom_radius = 0.33
	bore.height = 0.02
	bore.radial_segments = 16
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.02), m.bore, Vector3(PI * 0.5, 0, 0))
