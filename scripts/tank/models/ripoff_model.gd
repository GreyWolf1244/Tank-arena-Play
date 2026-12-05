class_name RipoffModel
extends RefCounted
## Ripoff "Light", after Daniel's card: a long, low, wedge-nosed hull on six road wheels,
## black with orange and white slashes, 07 and GSL on the flanks, white light bars in the
## nose, a squat turret carrying a six-barrel rotary chain gun (the "Barrels" node spins
## while it fires, see Tank._spin_barrels) and a boxy sensor head with lit lenses on top,
## plus two whip antennas. The team shows in the lights and a team-colour band.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at about 1.55).

const TEX_CAMO := preload("res://textures/tanks/camo_ripoff.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.45
const TRACK_W := 0.78
const WHEEL_R := 0.38
const WHEEL_Y := 0.46
const BARREL_R := 0.17 ## rotary barrel circle radius
const TRACK_LOOP := [
	Vector2(-2.7, 0.05), Vector2(2.75, 0.05), Vector2(3.2, 0.26), Vector2(3.38, 0.62),
	Vector2(3.18, 0.95), Vector2(-3.1, 0.97), Vector2(-3.42, 0.68), Vector2(-3.15, 0.28),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.18, 0.55, 0.35)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.92, 0.92, 0.92)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.34, 0.34, 0.34), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.93, 0.32, 0.1), 0.0, 0.5, 0.25) # Ripoff orange
	m.white = MeshUtil.material(Color(0.88, 0.88, 0.86), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.88, 0.95, 1.0), 2.8, 0.3, 0.0)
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
		Vector2(-0.6, -1.45), Vector2(0.6, -1.45), Vector2(1.15, -0.9), Vector2(1.2, 0.8),
		Vector2(1.0, 1.4), Vector2(-1.0, 1.4), Vector2(-1.2, 0.8), Vector2(-1.15, -0.9),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(0.94, 0.0, 0.0), _outline(1.0, 0.0, 0.34), _outline(0.84, 0.12, 0.66),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.0
	collar.bottom_radius = 1.08
	collar.height = 0.12
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.1), m.metal)
	for side: float in [-1.0, 1.0]:
		tank.add_box(turret, Vector3(0.04, 0.07, 1.6), Vector3(side * 1.19, 0.14, 0.1), m.team)
		var s := tank.add_box(turret, Vector3(0.03, 0.5, 0.26), Vector3(side * 1.16, 0.36, -0.55), m.paint)
		s.rotation.x = -0.5
		var w := tank.add_box(turret, Vector3(0.03, 0.5, 0.1), Vector3(side * 1.16, 0.36, -0.28), m.white)
		w.rotation.x = -0.5
	# Sensor head: a raised armoured box with two lens pods on each side, lit cyan in the team light.
	var head := Vector3(0, 0.95, 0.15)
	ModelKit.lbox(tank, turret, Vector3(1.5, 0.5, 1.15), head, m.camo)
	tank.add_box(turret, Vector3(1.52, 0.04, 0.3), head + Vector3(0, 0.27, 0.2), m.paint)
	tank.add_box(turret, Vector3(0.4, 0.3, 0.4), Vector3(0, 0.6, 0.15), m.metal)
	for sx: float in [-0.55, -0.2, 0.2, 0.55]:
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.26, 0.34), head + Vector3(sx, 0.02, -0.68), m.camo)
		var lens := CylinderMesh.new()
		lens.top_radius = 0.075
		lens.bottom_radius = 0.075
		lens.height = 0.04
		lens.radial_segments = 10
		tank.add_mesh(turret, lens, head + Vector3(sx, 0.02, -0.86), m.light, Vector3(PI * 0.5, 0, 0))
	# Two whip antennas at the back.
	for ax: float in [-0.75, 0.75]:
		var rod := CylinderMesh.new()
		rod.top_radius = 0.012
		rod.bottom_radius = 0.025
		rod.height = 2.2
		rod.radial_segments = 4
		tank.add_mesh(turret, rod, Vector3(ax, 0.66 + 1.1, 1.15), m.wheel)
		tank.add_box(turret, Vector3(0.14, 0.12, 0.14), Vector3(ax, 0.66, 1.15), m.metal)


static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	# Mantlet and the motor housing behind the barrels.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.46, 0.25), ModelKit.octagon(0.46, -0.45), ModelKit.octagon(0.36, -0.62)]), Vector3.ZERO, m.camo)
	tank.add_box(gun, Vector3(0.94, 0.05, 0.16), Vector3(0, 0.46, -0.1), m.paint)
	# The spinning cluster: six barrels round a hub, held by two clamp rings.
	var spin := Node3D.new()
	spin.name = "Barrels"
	gun.add_child(spin)
	tank.extra_parts.append(spin)
	var L := tank.data.barrel_length
	var hub := CylinderMesh.new()
	hub.top_radius = 0.3
	hub.bottom_radius = 0.3
	hub.height = 0.45
	hub.radial_segments = 8
	tank.add_mesh(spin, hub, Vector3(0, 0, -0.78), m.metal, Vector3(PI * 0.5, 0, 0))
	for k in 6:
		var a := TAU * k / 6.0
		var off := Vector3(cos(a), sin(a), 0) * BARREL_R
		var tube := CylinderMesh.new()
		tube.top_radius = 0.065
		tube.bottom_radius = 0.07
		tube.height = L - 0.9
		tube.radial_segments = 8
		tank.add_mesh(spin, tube, off + Vector3(0, 0, -(0.9 + L) * 0.5), m.metal, Vector3(PI * 0.5, 0, 0))
		var bore := CylinderMesh.new()
		bore.top_radius = 0.04
		bore.bottom_radius = 0.04
		bore.height = 0.02
		bore.radial_segments = 6
		tank.add_mesh(spin, bore, off + Vector3(0, 0, -L - 0.005), m.bore, Vector3(PI * 0.5, 0, 0))
	for z: float in [-1.5, -(L - 0.25)]:
		var ring := CylinderMesh.new()
		ring.top_radius = BARREL_R + 0.11
		ring.bottom_radius = BARREL_R + 0.11
		ring.height = 0.14
		ring.radial_segments = 12
		tank.add_mesh(spin, ring, Vector3(0, 0, z), m.wheel, Vector3(PI * 0.5, 0, 0))
	tank.add_box(spin, Vector3(0.05, 0.05, 0.7), Vector3(BARREL_R + 0.12, 0, -1.9), m.light)
