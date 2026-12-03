class_name StrongarmModel
extends RefCounted
## Strongarm, the starter medium tank, after Daniel's showcase art: a long faceted hull on
## six road wheels with open running gear, angled armour skirts carrying the tank number,
## glowing headlight strips on the track pods, a low arrowhead turret with the winged-star
## emblem, a commander sight, antennas and smoke launchers, and a long gun with a fume
## extractor, painted bands and a heavy muzzle brake. Gunmetal with angular team-colour and
## white camo, chipped and dusty (baked textures, no shaders).
##
## Coordinates are tank-local: +Y up, -Z forward. The hull sits on the ground at y = 0.
## Everything is built from boxes, cylinders and lofted rings, then merged per material by Tank.

const TEX_CAMO_BLUE := preload("res://textures/tanks/camo_blue.jpg")
const TEX_CAMO_RED := preload("res://textures/tanks/camo_red.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_EMBLEM := preload("res://textures/tanks/emblem.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.42 ## centre of each track
const TRACK_W := 0.8
const WHEEL_R := 0.36
const WHEEL_Y := 0.46
const TURRET_SHIFT := 0.2 ## turret outline moved back so the armor box matches it

## Track loop (z, y), outer path, clockwise seen from the right.
const TRACK_LOOP := [
	Vector2(-2.55, 0.05), Vector2(2.6, 0.05), Vector2(3.02, 0.26), Vector2(3.28, 0.64),
	Vector2(3.06, 0.98), Vector2(-2.95, 1.0), Vector2(-3.26, 0.7), Vector2(-3.0, 0.28),
]


## Builds the visuals into hull, turret and gun nodes. Returns the materials Tank needs
## to recolour on death: {body, trim, accent, track}.
static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var light_col: Color = Tank.TEAM_COLORS[team]
	var team_col := Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09)
	var m := {}
	m.camo = _tex_mat(TEX_CAMO_BLUE if team == 0 else TEX_CAMO_RED, 0.26, 0.55, 0.4)
	m.camo.albedo_color = Color(0.88, 0.88, 0.88)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.metal = _tex_mat(TEX_METAL, 0.9, 0.48, 0.65)
	m.track = _tex_mat(TEX_TRACK, 1.3, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.1, 0.105, 0.11), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.38, 0.39, 0.4), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(team_col, 0.0, 0.5, 0.3)
	m.white = MeshUtil.material(Color(0.82, 0.83, 0.82), 0.0, 0.55, 0.2)
	m.light = MeshUtil.material(light_col, 3.5, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.emblem = _decal_mat(TEX_EMBLEM)
	m.number = _decal_mat(TEX_NUMBERS)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_skirts(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


# ---------------------------------------------------------------- running gear

static func _running_gear(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * TRACK_X
		# Track belt: one plate per edge of the loop, so the wheels show through.
		var n := TRACK_LOOP.size()
		for i in n:
			var a: Vector2 = TRACK_LOOP[i]
			var b: Vector2 = TRACK_LOOP[(i + 1) % n]
			var d := b - a
			var mid := (a + b) * 0.5
			var inward := Vector2(d.y, -d.x).normalized() * 0.05
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.1, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		# Road wheels with rubber tyre, dished face and hub.
		for k in 6:
			var z := -2.15 + k * 0.86
			_wheel(tank, hull, Vector3(x, WHEEL_Y, z), WHEEL_R, side, m)
		# Idler (front), drive sprocket with teeth (rear), return rollers.
		_wheel(tank, hull, Vector3(x, 0.66, -2.98), 0.3, side, m)
		_wheel(tank, hull, Vector3(x, 0.64, 2.98), 0.33, side, m)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.1, 0.1), Vector3(x, 0.64 + sin(ang) * 0.36, 2.98 + cos(ang) * 0.36), m.metal)
			tooth.rotation.x = ang
		for z: float in [-1.3, 0.0, 1.3]:
			var roller := CylinderMesh.new()
			roller.top_radius = 0.1
			roller.bottom_radius = 0.1
			roller.height = TRACK_W * 0.6
			roller.radial_segments = 8
			tank.add_mesh(hull, roller, Vector3(x, 0.86, z), m.wheel, Vector3(0, 0, PI * 0.5))
		# Suspension arms behind the wheels.
		tank.add_box(hull, Vector3(0.12, 0.16, 5.0), Vector3(side * (TRACK_X - 0.42), WHEEL_Y + 0.05, 0.0), m.metal)


static func _wheel(tank: Tank, hull: Node3D, c: Vector3, r: float, side: float, m: Dictionary) -> void:
	var tyre := CylinderMesh.new()
	tyre.top_radius = r
	tyre.bottom_radius = r
	tyre.height = TRACK_W * 0.72
	tyre.radial_segments = 16
	tank.add_mesh(hull, tyre, c, m.wheel, Vector3(0, 0, PI * 0.5))
	var dish := CylinderMesh.new()
	dish.top_radius = r * 0.78
	dish.bottom_radius = r * 0.78
	dish.height = 0.05
	dish.radial_segments = 16
	tank.add_mesh(hull, dish, c + Vector3(side * TRACK_W * 0.37, 0, 0), m.metal, Vector3(0, 0, PI * 0.5))
	var hub := CylinderMesh.new()
	hub.top_radius = r * 0.3
	hub.bottom_radius = r * 0.36
	hub.height = 0.1
	hub.radial_segments = 8
	tank.add_mesh(hull, hub, c + Vector3(side * (TRACK_W * 0.37 + 0.05), 0, 0), m.hub, Vector3(0, 0, PI * 0.5))


# ---------------------------------------------------------------- skirts and track pods

static func _skirts(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		# Cross-section (x outward, y) at each station along z, front to back.
		var sec := func(top: float, bottom: float, outer: float, z: float) -> PackedVector3Array:
			var pts := PackedVector2Array([
				Vector2(1.0, bottom), Vector2(outer - 0.06, bottom), Vector2(outer + 0.06, bottom + (top - bottom) * 0.45),
				Vector2(outer - 0.14, top - 0.05), Vector2(1.0, top),
			])
			return MeshUtil.ring(pts, Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		var rings: Array = [
			sec.call(1.22, 0.86, 1.74, -3.38),
			sec.call(1.5, 0.64, 1.9, -2.95),
			sec.call(1.55, 0.62, 1.92, 2.8),
			sec.call(1.4, 0.74, 1.8, 3.26),
		]
		tank.add_mesh(hull, MeshUtil.loft(rings), Vector3.ZERO, m.camo)
		# Applique armour block on the skirt, carrying the tank number.
		var app := func(z: float) -> PackedVector3Array:
			var pts := PackedVector2Array([
				Vector2(1.7, 0.8), Vector2(1.97, 0.82), Vector2(2.04, 1.12), Vector2(1.92, 1.44), Vector2(1.7, 1.46),
			])
			return MeshUtil.ring(pts, Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([app.call(-1.55), app.call(-1.35), app.call(1.75), app.call(1.95)]), Vector3.ZERO, m.camo)
		# The number sits on the angled outer face (between (2.04,1.12) and (1.92,1.44)).
		var face_n := Vector3(side * 0.94, 0.34, 0.0).normalized()
		_decal(tank, hull, Vector3(side * 2.0, 1.27, 0.55), face_n, Vector2(0.9, 0.9), m.number, side)
		# Headlight strips across each track pod, with a dark housing above.
		tank.add_box(hull, Vector3(0.62, 0.09, 0.05), Vector3(side * TRACK_X, 1.03, -3.39), m.light)
		tank.add_box(hull, Vector3(0.7, 0.2, 0.06), Vector3(side * TRACK_X, 1.15, -3.36), m.glass)
		# Mud flap and rear light.
		tank.add_box(hull, Vector3(0.7, 0.35, 0.05), Vector3(side * TRACK_X, 0.55, 3.3), m.wheel)
		tank.add_box(hull, Vector3(0.22, 0.08, 0.05), Vector3(side * 1.62, 1.22, 3.28), m.tail)
		# Bolted plates along the skirt top, with a dark seam between them.
		for k in 4:
			var pz := -2.4 + k * 1.45
			_lbox(tank, hull, Vector3(0.62, 0.06, 1.3), Vector3(side * 1.42, 1.54, pz), m.camo)
			for b in 3:
				tank.add_box(hull, Vector3(0.06, 0.04, 0.06), Vector3(side * (1.2 + b * 0.22), 1.585, pz - 0.55), m.hub)
		# Vents on the forward pod.
		for k in 3:
			tank.add_box(hull, Vector3(0.5, 0.03, 0.08), Vector3(side * 1.42, 1.54, -2.95 + k * 0.14), m.wheel)
		# Painted edge stripe along the skirt top.
		tank.add_box(hull, Vector3(0.05, 0.06, 5.4), Vector3(side * 1.79, 1.48, -0.1), m.white)


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var sec := func(xb: float, yb: float, ys: float, xr: float, yt: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-xb, yb), Vector2(xb, yb), Vector2(xb, ys), Vector2(xr, yt), Vector2(-xr, yt), Vector2(-xb, ys),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	var rings: Array = [
		sec.call(0.62, 0.55, 0.92, 0.48, 1.02, -3.28),
		sec.call(0.96, 0.45, 1.16, 0.76, 1.3, -2.75),
		sec.call(1.02, 0.42, 1.38, 0.8, 1.62, -1.55),
		sec.call(1.02, 0.42, 1.38, 0.8, 1.62, 2.7),
		sec.call(1.0, 0.5, 1.3, 0.78, 1.48, 3.22),
	]
	tank.add_mesh(hull, MeshUtil.loft(rings), Vector3.ZERO, m.camo)
	# Glacis chevron plate in team colour with a white edge.
	var plate := func(z: float, y: float, w: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(w, y + 0.04), Vector2(-w, y + 0.04)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([plate.call(-2.62, 1.34, 0.7), plate.call(-2.2, 1.48, 0.76)]), Vector3.ZERO, m.paint)
	tank.add_mesh(hull, MeshUtil.loft([plate.call(-2.2, 1.485, 0.76), plate.call(-2.05, 1.535, 0.77)]), Vector3.ZERO, m.white)
	# Driver hatch and vision blocks.
	tank.add_box(hull, Vector3(0.62, 0.08, 0.5), Vector3(0.42, 1.65, -1.25), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.12, 0.08, 0.06), Vector3(0.24 + k * 0.18, 1.69, -1.52), m.glass)
	# Tow hooks and front light.
	for sx: float in [-0.42, 0.42]:
		tank.add_box(hull, Vector3(0.14, 0.18, 0.16), Vector3(sx, 0.62, -3.32), m.metal)
	tank.add_box(hull, Vector3(0.5, 0.06, 0.04), Vector3(0, 0.98, -3.29), m.light)
	# Engine deck: grilles, exhausts, stowage boxes.
	for k in 5:
		tank.add_box(hull, Vector3(1.3, 0.05, 0.16), Vector3(0, 1.645, 1.15 + k * 0.32), m.wheel)
	tank.add_box(hull, Vector3(1.4, 0.04, 1.6), Vector3(0, 1.625, 1.79), m.metal)
	for sx: float in [-0.62, 0.62]:
		tank.add_box(hull, Vector3(0.42, 0.26, 0.12), Vector3(sx, 1.12, 3.26), m.metal)
		tank.add_box(hull, Vector3(0.3, 0.12, 0.04), Vector3(sx, 1.12, 3.33), m.wheel)
	for sx: float in [-1.0, 1.0]:
		tank.add_box(hull, Vector3(0.5, 0.3, 0.9), Vector3(sx * 0.62, 1.72, 2.55), m.metal)
		tank.add_box(hull, Vector3(0.52, 0.04, 0.92), Vector3(sx * 0.62, 1.88, 2.55), m.wheel)
		for k in 3:
			tank.add_box(hull, Vector3(0.54, 0.05, 0.05), Vector3(sx * 0.62, 1.8, 2.2 + k * 0.35), m.hub)
	# Hull sensor mast on the right front corner.
	tank.add_box(hull, Vector3(0.18, 0.22, 0.18), Vector3(0.86, 1.72, -1.9), m.metal)
	tank.add_box(hull, Vector3(0.12, 0.06, 0.04), Vector3(0.86, 1.76, -2.0), m.light)


# ---------------------------------------------------------------- turret

static func _turret_outline(scale: float, z_shift: float, y: float) -> PackedVector3Array:
	var pts := PackedVector2Array([
		Vector2(-0.5, -1.85), Vector2(0.5, -1.85), Vector2(1.25, -1.2), Vector2(1.35, 0.6),
		Vector2(1.2, 1.45), Vector2(-1.2, 1.45), Vector2(-1.35, 0.6), Vector2(-1.25, -1.2),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift + TURRET_SHIFT))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var rings: Array = [
		_turret_outline(0.9, 0.05, 0.0),
		_turret_outline(1.0, 0.0, 0.36),
		_turret_outline(0.97, 0.03, 0.52),
		_turret_outline(0.78, 0.22, 0.84),
	]
	tank.add_mesh(turret, MeshUtil.loft(rings), Vector3.ZERO, m.camo)
	# Turret ring collar.
	var collar := CylinderMesh.new()
	collar.top_radius = 1.05
	collar.bottom_radius = 1.12
	collar.height = 0.12
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.2), m.metal)
	# Emblem on both cheeks.
	for side: float in [-1.0, 1.0]:
		_decal(tank, turret, Vector3(side * 1.335, 0.43, -0.35 + TURRET_SHIFT), Vector3(side, 0.0, -0.06).normalized(), Vector2(1.5, 0.75), m.emblem, side)
		# Painted band around the side, smoke launchers on the cheek.
		tank.add_box(turret, Vector3(0.04, 0.07, 1.4), Vector3(side * 1.33, 0.63, 0.75), m.white)
		for k in 4:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.065
			tube.bottom_radius = 0.075
			tube.height = 0.3
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, Vector3(side * (1.05 + k * 0.05), 0.72, -1.05 + k * 0.17 + TURRET_SHIFT), m.metal, Vector3(-0.9, side * 0.5, 0))
		# Small cyan running light under the nose.
		tank.add_box(turret, Vector3(0.22, 0.05, 0.04), Vector3(side * 0.62, 0.2, -1.62 + TURRET_SHIFT), m.light)
	# Commander sight: pedestal, painted head, two glowing lenses.
	var cs := Vector3(-0.52, 0.0, -0.45 + TURRET_SHIFT)
	tank.add_box(turret, Vector3(0.3, 0.26, 0.3), cs + Vector3(0, 0.96, 0), m.metal)
	tank.add_box(turret, Vector3(0.66, 0.38, 0.5), cs + Vector3(0, 1.27, 0), m.paint)
	tank.add_box(turret, Vector3(0.68, 0.05, 0.52), cs + Vector3(0, 1.48, 0), m.metal)
	for lx: float in [-0.15, 0.15]:
		tank.add_box(turret, Vector3(0.16, 0.13, 0.03), cs + Vector3(lx, 1.27, -0.26), m.light)
	# Gunner sight and a sensor block.
	tank.add_box(turret, Vector3(0.38, 0.3, 0.42), Vector3(0.62, 0.98, -0.85 + TURRET_SHIFT), m.metal)
	tank.add_box(turret, Vector3(0.24, 0.14, 0.03), Vector3(0.62, 1.0, -1.07 + TURRET_SHIFT), m.glass)
	# Hatch with handle.
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.32
	hatch.bottom_radius = 0.34
	hatch.height = 0.08
	hatch.radial_segments = 14
	tank.add_mesh(turret, hatch, Vector3(0.38, 0.88, 0.55 + TURRET_SHIFT), m.metal)
	tank.add_box(turret, Vector3(0.36, 0.05, 0.05), Vector3(0.38, 0.95, 0.55 + TURRET_SHIFT), m.hub)
	# Rear bustle stowage box with a frame.
	tank.add_box(turret, Vector3(2.0, 0.46, 0.42), Vector3(0, 0.44, 1.62 + TURRET_SHIFT), m.metal)
	tank.add_box(turret, Vector3(2.06, 0.05, 0.46), Vector3(0, 0.69, 1.62 + TURRET_SHIFT), m.paint)
	# Antennas.
	for a: Vector3 in [Vector3(-0.85, 0.84, 1.15), Vector3(0.95, 0.84, 1.25)]:
		tank.add_box(turret, Vector3(0.14, 0.1, 0.14), a + Vector3(0, 0.05, TURRET_SHIFT), m.metal)
		var rod := CylinderMesh.new()
		rod.top_radius = 0.012
		rod.bottom_radius = 0.02
		rod.height = 1.9 if a.x < 0.0 else 1.4
		rod.radial_segments = 4
		tank.add_mesh(turret, rod, a + Vector3(0, rod.height * 0.5 + 0.1, TURRET_SHIFT), m.wheel)


# ---------------------------------------------------------------- gun

static func _octagon(r: float, z: float) -> PackedVector3Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	return MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	# Mantlet: a tapered armour block around the gun root.
	var mant := func(w: float, h: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([mant.call(0.5, 0.32, 0.15), mant.call(0.46, 0.3, -0.3), mant.call(0.34, 0.24, -0.6)]), Vector3.ZERO, m.camo)
	# Barrel: sleeve, tube, fume extractor, tube, muzzle brake.
	var L := tank.data.barrel_length
	var sections := [
		[0.2, -0.55, -1.3], [0.15, -1.3, -1.95], [0.22, -1.95, -2.55], [0.15, -2.55, -(L - 0.6)],
	]
	for s in sections:
		tank.add_mesh(gun, MeshUtil.loft([_octagon(s[0], s[1]), _octagon(s[0], s[2])]), Vector3.ZERO, m.metal)
	# Chamfers on the fume extractor.
	tank.add_mesh(gun, MeshUtil.loft([_octagon(0.15, -1.85), _octagon(0.22, -1.95)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([_octagon(0.22, -2.55), _octagon(0.15, -2.65)]), Vector3.ZERO, m.metal)
	# Painted bands like the reference: blue, white, blue.
	for b in [[-2.8, -3.1, "paint"], [-3.1, -3.3, "white"], [-3.7, -3.95, "paint"]]:
		tank.add_mesh(gun, MeshUtil.loft([_octagon(0.158, b[0]), _octagon(0.158, b[1])]), Vector3.ZERO, m[b[2]])
	# Muzzle brake: chunky octagon with dark slots on each side.
	var mb0 := -(L - 0.6)
	tank.add_mesh(gun, MeshUtil.loft([_octagon(0.2, mb0), _octagon(0.27, mb0 - 0.08), _octagon(0.27, -L + 0.05), _octagon(0.22, -L)]), Vector3.ZERO, m.metal)
	for side: float in [-1.0, 1.0]:
		for k in 3:
			tank.add_box(gun, Vector3(0.04, 0.2, 0.09), Vector3(side * 0.255, 0, mb0 - 0.14 - k * 0.14), m.wheel)
	tank.add_mesh(gun, MeshUtil.loft([_octagon(0.13, -L + 0.01), _octagon(0.13, -L - 0.005)]), Vector3.ZERO, m.wheel)


# ---------------------------------------------------------------- helpers

## A box built as a loft, so it can share a merged mesh with the lofted camo parts
## (BoxMesh and loft surfaces must not be mixed in one merge group).
static func _lbox(tank: Tank, parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var h := size * 0.5
	var r := func(z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]),
			Vector3.RIGHT, Vector3.UP, pos + Vector3(0, 0, z))
	tank.add_mesh(parent, MeshUtil.loft([r.call(-h.z), r.call(h.z)]), Vector3.ZERO, mat)

static func _tex_mat(tex: Texture2D, scale: float, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	mat.roughness = rough
	mat.metallic = metal
	mat.metallic_specular = 0.5
	return mat


static func _decal_mat(tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.92, 0.92, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.roughness = 0.6
	return mat


## A flat decal quad facing `normal`, a hair off the surface. Text reads front-to-back
## along the tank on either side (flipped on the left so it is never mirrored).
static func _decal(tank: Tank, parent: Node3D, pos: Vector3, normal: Vector3, size: Vector2, mat: Material, side: float) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := tank.add_mesh(parent, q, pos + normal * 0.012, mat)
	# QuadMesh faces +Z; turn it so +Z points along the normal with +X running toward the rear on
	# the right side and toward the front on the left side, which keeps the text readable.
	var zax := normal.normalized()
	var xax := Vector3(0, 0, side * -1.0)
	xax = (xax - zax * xax.dot(zax)).normalized()
	var yax := zax.cross(xax).normalized()
	mi.basis = Basis(xax, yax, zax)
