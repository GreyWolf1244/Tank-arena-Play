class_name WaspModel
extends RefCounted
## Wasp, the light tank, after Daniel's infographic: a short, tall-skirted hull on five road
## wheels, big headlight pods, the 03 hull number, a compact angular turret with the wasp
## emblem, a sensor head on a mast, three antennas, and twin guns (main gun with yellow
## bands and a muzzle brake, a glowing coaxial barrel underneath). Black with yellow
## hazard camo on both teams; the team shows in the lights and a team-colour band.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.55).

const TEX_CAMO := preload("res://textures/tanks/camo_wasp.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_EMBLEM := preload("res://textures/tanks/emblem_wasp.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.22
const TRACK_W := 0.72
const WHEEL_R := 0.37
const WHEEL_Y := 0.47
const TURRET_SHIFT := 0.1
const TRACK_LOOP := [
	Vector2(-2.05, 0.05), Vector2(2.1, 0.05), Vector2(2.48, 0.26), Vector2(2.66, 0.6),
	Vector2(2.48, 0.92), Vector2(-2.4, 0.95), Vector2(-2.68, 0.68), Vector2(-2.45, 0.28),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var light_col: Color = Tank.TEAM_COLORS[team]
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.3, 0.5, 0.35)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.88, 0.88, 0.88)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.48, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.3, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.08, 0.08, 0.09), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.36, 0.36, 0.36), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.95, 0.7, 0.08), 0.0, 0.5, 0.25) # wasp yellow
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(light_col, 3.5, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.emblem = ModelKit.decal_mat(TEX_EMBLEM)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_skirts(tank, hull, m)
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
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.1, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		for k in 5:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -1.7 + k * 0.85), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.64, -2.42), 0.28, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, 2.42), 0.32, side, m, TRACK_W)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.1, 0.1), Vector3(x, 0.6 + sin(ang) * 0.35, 2.42 + cos(ang) * 0.35), m.metal)
			tooth.rotation.x = ang
		tank.add_box(hull, Vector3(0.12, 0.16, 4.0), Vector3(side * (TRACK_X - 0.38), WHEEL_Y + 0.05, 0.0), m.metal)


static func _skirts(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var sec := func(top: float, bottom: float, outer: float, z: float) -> PackedVector3Array:
			var pts := PackedVector2Array([
				Vector2(0.88, bottom), Vector2(outer - 0.05, bottom), Vector2(outer + 0.06, bottom + (top - bottom) * 0.5),
				Vector2(outer - 0.12, top - 0.04), Vector2(0.88, top),
			])
			return MeshUtil.ring(pts, Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([
			sec.call(1.28, 0.88, 1.5, -2.82),
			sec.call(1.5, 0.68, 1.68, -2.38),
			sec.call(1.52, 0.66, 1.7, 2.2),
			sec.call(1.36, 0.78, 1.58, 2.68),
		]), Vector3.ZERO, m.camo)
		# Applique slab with the hull number.
		var app := func(z: float) -> PackedVector3Array:
			return MeshUtil.ring(PackedVector2Array([
				Vector2(1.5, 0.82), Vector2(1.76, 0.84), Vector2(1.82, 1.12), Vector2(1.72, 1.44), Vector2(1.5, 1.46),
			]), Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([app.call(-1.1), app.call(-0.92), app.call(1.35), app.call(1.5)]), Vector3.ZERO, m.camo)
		ModelKit.decal(tank, hull, Vector3(side * 1.79, 1.27, 0.15), Vector3(side * 0.94, 0.34, 0.0).normalized(), Vector2(0.95, 0.95), m.number, side)
		# Big headlight pods on the nose of each skirt.
		ModelKit.lbox(tank, hull, Vector3(0.62, 0.26, 0.4), Vector3(side * TRACK_X, 1.36, -2.62), m.camo)
		tank.add_box(hull, Vector3(0.5, 0.12, 0.04), Vector3(side * TRACK_X, 1.36, -2.83), m.light)
		tank.add_box(hull, Vector3(0.58, 0.04, 0.05), Vector3(side * TRACK_X, 1.24, -2.82), m.glass)
		# Grilles on the skirt top, team band, mud flap, tail light.
		for k in 4:
			tank.add_box(hull, Vector3(0.48, 0.03, 0.09), Vector3(side * 1.25, 1.53, -1.9 + k * 0.16), m.wheel)
		tank.add_box(hull, Vector3(0.05, 0.07, 4.4), Vector3(side * 1.57, 1.49, 0.0), m.team)
		tank.add_box(hull, Vector3(0.62, 0.32, 0.05), Vector3(side * TRACK_X, 0.55, 2.72), m.wheel)
		tank.add_box(hull, Vector3(0.2, 0.08, 0.05), Vector3(side * 1.42, 1.2, 2.7), m.tail)


static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var sec := func(xb: float, yb: float, ys: float, xr: float, yt: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-xb, yb), Vector2(xb, yb), Vector2(xb, ys), Vector2(xr, yt), Vector2(-xr, yt), Vector2(-xb, ys),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.55, 0.56, 0.95, 0.4, 1.05, -2.74),
		sec.call(0.86, 0.46, 1.18, 0.66, 1.3, -2.28),
		sec.call(0.9, 0.42, 1.34, 0.7, 1.56, -1.2),
		sec.call(0.9, 0.42, 1.34, 0.7, 1.56, 2.2),
		sec.call(0.88, 0.5, 1.26, 0.68, 1.42, 2.66),
	]), Vector3.ZERO, m.camo)
	# Raised centre wedge on the glacis.
	var wedge := func(w: float, y: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(w * 0.6, y + 0.1), Vector2(-w * 0.6, y + 0.1)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([wedge.call(0.3, 1.1, -2.5), wedge.call(0.42, 1.44, -1.5)]), Vector3.ZERO, m.camo)
	tank.add_box(hull, Vector3(0.36, 0.05, 0.04), Vector3(0, 1.0, -2.76), m.light)
	for sx: float in [-0.36, 0.36]:
		tank.add_box(hull, Vector3(0.12, 0.16, 0.14), Vector3(sx, 0.62, -2.78), m.metal)
	# Driver hatch, periscopes.
	tank.add_box(hull, Vector3(0.5, 0.07, 0.42), Vector3(-0.38, 1.59, -1.0), m.metal)
	for k in 2:
		tank.add_box(hull, Vector3(0.12, 0.07, 0.05), Vector3(-0.48 + k * 0.2, 1.63, -1.24), m.glass)
	# Engine deck: louvres, exhaust, rear boxes.
	for k in 4:
		tank.add_box(hull, Vector3(1.1, 0.05, 0.14), Vector3(0, 1.58, 1.15 + k * 0.28), m.wheel)
	tank.add_box(hull, Vector3(1.2, 0.04, 1.3), Vector3(0, 1.565, 1.57), m.metal)
	for sx: float in [-0.5, 0.5]:
		tank.add_box(hull, Vector3(0.36, 0.22, 0.12), Vector3(sx, 1.08, 2.7), m.metal)
		tank.add_box(hull, Vector3(0.26, 0.1, 0.04), Vector3(sx, 1.08, 2.77), m.wheel)


static func _outline(scale: float, z_shift: float, y: float) -> PackedVector3Array:
	var pts := PackedVector2Array([
		Vector2(-0.45, -1.4), Vector2(0.45, -1.4), Vector2(1.02, -0.95), Vector2(1.1, 0.5),
		Vector2(0.95, 1.2), Vector2(-0.95, 1.2), Vector2(-1.1, 0.5), Vector2(-1.02, -0.95),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift + TURRET_SHIFT))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(0.88, 0.05, 0.0), _outline(1.0, 0.0, 0.32), _outline(0.98, 0.02, 0.48), _outline(0.76, 0.2, 0.78),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 0.86
	collar.bottom_radius = 0.92
	collar.height = 0.12
	collar.radial_segments = 18
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.1), m.metal)
	for side: float in [-1.0, 1.0]:
		ModelKit.decal(tank, turret, Vector3(side * 1.085, 0.42, -0.25 + TURRET_SHIFT), Vector3(side, 0.0, -0.05).normalized(), Vector2(1.1, 0.55), m.emblem, side)
		tank.add_box(turret, Vector3(0.04, 0.07, 1.2), Vector3(side * 1.08, 0.12, 0.35 + TURRET_SHIFT), m.team)
		# Side stowage and a cheek vent.
		tank.add_box(turret, Vector3(0.18, 0.3, 0.7), Vector3(side * 1.05, 0.42, 0.85 + TURRET_SHIFT), m.metal)
		for k in 3:
			tank.add_box(turret, Vector3(0.03, 0.05, 0.3), Vector3(side * 0.98, 0.58 - k * 0.09, -0.85 + TURRET_SHIFT), m.wheel)
	# Sensor head on a short mast: yellow housing, two glowing lenses.
	var sh := Vector3(0.05, 0.0, -0.25 + TURRET_SHIFT)
	tank.add_box(turret, Vector3(0.16, 0.32, 0.16), sh + Vector3(0, 0.92, 0.0), m.metal)
	tank.add_box(turret, Vector3(0.7, 0.34, 0.46), sh + Vector3(0, 1.22, 0.0), m.wheel)
	tank.add_box(turret, Vector3(0.72, 0.06, 0.48), sh + Vector3(0, 1.41, 0.0), m.paint)
	tank.add_box(turret, Vector3(0.12, 0.3, 0.48), sh + Vector3(0.36, 1.22, 0.0), m.paint)
	for lx: float in [-0.16, 0.1]:
		tank.add_box(turret, Vector3(0.14, 0.12, 0.03), sh + Vector3(lx, 1.23, -0.245), m.light)
	# Hatch, three antennas.
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.26
	hatch.bottom_radius = 0.28
	hatch.height = 0.07
	hatch.radial_segments = 12
	tank.add_mesh(turret, hatch, Vector3(-0.42, 0.82, 0.45 + TURRET_SHIFT), m.metal)
	for a: Vector3 in [Vector3(-0.7, 0.8, 0.85), Vector3(0.45, 0.8, 0.95), Vector3(0.75, 0.8, 0.7)]:
		tank.add_box(turret, Vector3(0.12, 0.1, 0.12), a + Vector3(0, 0.04, TURRET_SHIFT), m.metal)
		var rod := CylinderMesh.new()
		rod.top_radius = 0.012
		rod.bottom_radius = 0.022
		rod.height = 1.7 if a.x > 0.6 else (2.1 if a.x > 0.0 else 1.2)
		rod.radial_segments = 4
		tank.add_mesh(turret, rod, a + Vector3(0, rod.height * 0.5 + 0.08, TURRET_SHIFT), m.wheel)
	tank.add_box(turret, Vector3(1.7, 0.36, 0.32), Vector3(0, 0.42, 1.38 + TURRET_SHIFT), m.metal)


static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var mant := func(w: float, h: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, -h - 0.12), Vector2(w, -h - 0.12), Vector2(w, h), Vector2(-w, h)]),
			Vector3.RIGHT, Vector3.UP, Vector3(-0.08, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([mant.call(0.46, 0.26, 0.15), mant.call(0.4, 0.24, -0.3), mant.call(0.3, 0.2, -0.5)]), Vector3.ZERO, m.camo)
	var L := tank.data.barrel_length
	for s in [[0.16, -0.45, -1.05], [0.12, -1.05, -(L - 0.45)]]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(s[0], s[1]), ModelKit.octagon(s[0], s[2])]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.16, -1.05), ModelKit.octagon(0.12, -1.15)]), Vector3.ZERO, m.metal)
	for b in [[-2.0, -2.25], [-2.4, -2.55]]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.128, b[0]), ModelKit.octagon(0.128, b[1])]), Vector3.ZERO, m.paint)
	var mb0 := -(L - 0.45)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.16, mb0), ModelKit.octagon(0.21, mb0 - 0.06), ModelKit.octagon(0.21, -L + 0.04), ModelKit.octagon(0.18, -L)]), Vector3.ZERO, m.metal)
	for side: float in [-1.0, 1.0]:
		for k in 2:
			tank.add_box(gun, Vector3(0.04, 0.16, 0.09), Vector3(side * 0.2, 0, mb0 - 0.14 - k * 0.14), m.wheel)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.1, -L + 0.01), ModelKit.octagon(0.1, -L - 0.005)]), Vector3.ZERO, m.wheel)
	# Coaxial energy barrel under the main gun, with glowing strips.
	var cx := Vector3(-0.3, -0.28, 0)
	var coax := func(r: float, z: float) -> PackedVector3Array:
		var ring := ModelKit.octagon(r, z)
		for i in ring.size():
			ring[i] += cx
		return ring
	tank.add_mesh(gun, MeshUtil.loft([coax.call(0.09, -0.4), coax.call(0.09, -2.2)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([coax.call(0.11, -2.2), coax.call(0.11, -2.45)]), Vector3.ZERO, m.wheel)
	for z: float in [-0.9, -1.35, -1.8]:
		tank.add_box(gun, Vector3(0.03, 0.04, 0.3), cx + Vector3(-0.09, 0.0, z), m.light)
