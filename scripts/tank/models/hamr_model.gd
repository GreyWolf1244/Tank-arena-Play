class_name HamrModel
extends RefCounted
## HAMR-9 "Striker", after Daniel's tank card: a long, heavy hull on six road wheels with
## tall faceted skirts, angular nose pods with white light bars, the 09 hull number, a big
## angular turret carrying the red winged emblem, twin missile pods and one tall antenna, and
## the signature twin hexagonal barrels on a drum that spins to the next barrel after every
## shot (Tank.spin_drum turns the "Drum" node). Charcoal with red and white stripes on both
## teams; the team shows in the lights and a team-colour band.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.72).

const TEX_CAMO := preload("res://textures/tanks/camo_hamr.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_EMBLEM := preload("res://textures/tanks/emblem_hamr.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.55
const TRACK_W := 0.85
const WHEEL_R := 0.4
const WHEEL_Y := 0.5
const TURRET_SHIFT := 0.2
const BARREL_Y := 0.32 ## barrel offset from the drum axis
const TRACK_LOOP := [
	Vector2(-2.85, 0.05), Vector2(2.9, 0.05), Vector2(3.35, 0.28), Vector2(3.55, 0.66),
	Vector2(3.35, 1.0), Vector2(-3.3, 1.02), Vector2(-3.58, 0.72), Vector2(-3.3, 0.3),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.26, 0.55, 0.35)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.92, 0.92, 0.92)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.34, 0.34, 0.34), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.86, 0.2, 0.1), 0.0, 0.5, 0.25) # HAMR red
	m.white = MeshUtil.material(Color(0.86, 0.86, 0.84), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.92, 0.96, 1.0), 2.5, 0.3, 0.0) # white light bars
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.02, 0.02, 0.02), 0.0, 0.9, 0.0)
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
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.11, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.5 + k * 1.0), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.7, -3.25), 0.32, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.66, 3.25), 0.36, side, m, TRACK_W)
		for t in 11:
			var ang := TAU * t / 11.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.1, 0.11), Vector3(x, 0.66 + sin(ang) * 0.39, 3.25 + cos(ang) * 0.39), m.metal)
			tooth.rotation.x = ang
		for k in 3:
			tank.add_box(hull, Vector3(0.14, 0.12, 0.26), Vector3(x, 1.05, -2.0 + k * 2.0), m.wheel) # return rollers
		tank.add_box(hull, Vector3(0.14, 0.18, 5.6), Vector3(side * (TRACK_X - 0.45), WHEEL_Y + 0.05, 0.0), m.metal)


static func _skirts(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var sec := func(top: float, bottom: float, outer: float, z: float) -> PackedVector3Array:
			var pts := PackedVector2Array([
				Vector2(1.1, bottom), Vector2(outer - 0.06, bottom), Vector2(outer + 0.07, bottom + (top - bottom) * 0.45),
				Vector2(outer - 0.14, top - 0.05), Vector2(1.1, top),
			])
			return MeshUtil.ring(pts, Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([
			sec.call(1.4, 0.98, 1.92, -3.66),
			sec.call(1.66, 0.72, 2.1, -3.16),
			sec.call(1.7, 0.7, 2.12, 3.0),
			sec.call(1.52, 0.84, 1.98, 3.56),
		]), Vector3.ZERO, m.camo)
		# Angular nose pod over the front of each track, with a white light bar.
		var pod := func(z: float, top: float, bottom: float, inner: float, outer: float) -> PackedVector3Array:
			return MeshUtil.ring(PackedVector2Array([
				Vector2(inner, bottom), Vector2(outer, bottom), Vector2(outer + 0.05, top - 0.1), Vector2(outer - 0.1, top), Vector2(inner + 0.05, top),
			]), Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([
			pod.call(-3.82, 1.6, 1.18, 1.2, 1.95), pod.call(-3.4, 1.9, 1.05, 1.15, 2.08), pod.call(-2.3, 1.94, 1.1, 1.15, 2.08), pod.call(-1.9, 1.76, 1.3, 1.2, 2.0),
		]), Vector3.ZERO, m.camo)
		tank.add_box(hull, Vector3(0.6, 0.07, 0.05), Vector3(side * 1.62, 1.45, -3.84), m.bar)
		tank.add_box(hull, Vector3(0.16, 0.12, 0.05), Vector3(side * 1.25, 1.3, -3.83), m.light)
		tank.add_box(hull, Vector3(0.7, 0.05, 0.05), Vector3(side * 1.6, 1.3, -3.83), m.glass)
		# Red and white stripes across the pod top.
		for k in 2:
			var st := tank.add_box(hull, Vector3(0.95, 0.03, 0.22 - k * 0.1), Vector3(side * 1.6, 1.93, -3.0 + k * 0.32), m.paint if k == 0 else m.white)
			st.rotation.y = side * 0.5
		# Applique with the hull number.
		var app := func(z: float) -> PackedVector3Array:
			return MeshUtil.ring(PackedVector2Array([
				Vector2(1.9, 0.84), Vector2(2.18, 0.86), Vector2(2.25, 1.2), Vector2(2.13, 1.6), Vector2(1.9, 1.62),
			]), Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		tank.add_mesh(hull, MeshUtil.loft([app.call(-1.8), app.call(-1.6), app.call(0.4), app.call(0.6)]), Vector3.ZERO, m.camo)
		ModelKit.decal(tank, hull, Vector3(side * 2.215, 1.36, -0.6), Vector3(side * 0.94, 0.34, 0.0).normalized(), Vector2(1.15, 1.15), m.number, side)
		# Team band, rear stowage bins, mud flap, tail light.
		tank.add_box(hull, Vector3(0.05, 0.08, 6.2), Vector3(side * 1.98, 1.66, 0.0), m.team)
		ModelKit.lbox(tank, hull, Vector3(0.7, 0.36, 1.6), Vector3(side * 1.6, 1.88, 2.3), m.camo)
		tank.add_box(hull, Vector3(0.72, 0.04, 0.3), Vector3(side * 1.6, 2.07, 1.8), m.white)
		tank.add_box(hull, Vector3(0.75, 0.36, 0.05), Vector3(side * TRACK_X, 0.6, 3.6), m.wheel)
		tank.add_box(hull, Vector3(0.24, 0.09, 0.05), Vector3(side * 1.78, 1.34, 3.58), m.tail)


static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var sec := func(xb: float, yb: float, ys: float, xr: float, yt: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-xb, yb), Vector2(xb, yb), Vector2(xb, ys), Vector2(xr, yt), Vector2(-xr, yt), Vector2(-xb, ys),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.7, 0.6, 1.0, 0.55, 1.1, -3.7),
		sec.call(1.12, 0.48, 1.3, 0.9, 1.45, -3.1),
		sec.call(1.14, 0.44, 1.5, 0.95, 1.72, -1.7),
		sec.call(1.14, 0.44, 1.5, 0.95, 1.72, 3.0),
		sec.call(1.1, 0.52, 1.4, 0.9, 1.58, 3.55),
	]), Vector3.ZERO, m.camo)
	# Glacis armour block with a red chevron and a white stripe.
	ModelKit.lbox(tank, hull, Vector3(1.4, 0.16, 1.0), Vector3(0, 1.48, -2.6), m.camo)
	tank.add_box(hull, Vector3(1.42, 0.03, 0.16), Vector3(0, 1.57, -2.45), m.paint)
	tank.add_box(hull, Vector3(1.42, 0.03, 0.07), Vector3(0, 1.57, -2.25), m.white)
	tank.add_box(hull, Vector3(0.5, 0.05, 0.04), Vector3(0, 1.03, -3.72), m.bar)
	for sx: float in [-0.45, 0.45]:
		tank.add_box(hull, Vector3(0.14, 0.18, 0.16), Vector3(sx, 0.66, -3.74), m.metal)
	tank.add_box(hull, Vector3(0.56, 0.08, 0.46), Vector3(-0.5, 1.76, -1.3), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.12, 0.07, 0.05), Vector3(-0.7 + k * 0.2, 1.8, -1.56), m.glass)
	# Engine deck.
	for k in 5:
		tank.add_box(hull, Vector3(1.5, 0.05, 0.15), Vector3(0, 1.75, 1.75 + k * 0.28), m.wheel)
	tank.add_box(hull, Vector3(1.6, 0.04, 1.6), Vector3(0, 1.735, 2.3), m.metal)
	for sx: float in [-0.6, 0.6]:
		tank.add_box(hull, Vector3(0.42, 0.24, 0.12), Vector3(sx, 1.15, 3.6), m.metal)
		tank.add_box(hull, Vector3(0.3, 0.1, 0.04), Vector3(sx, 1.15, 3.67), m.wheel)


static func _outline(scale: float, z_shift: float, y: float) -> PackedVector3Array:
	var pts := PackedVector2Array([
		Vector2(-0.75, -1.75), Vector2(0.75, -1.75), Vector2(1.38, -1.2), Vector2(1.46, 0.8),
		Vector2(1.26, 1.7), Vector2(-1.26, 1.7), Vector2(-1.46, 0.8), Vector2(-1.38, -1.2),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift + TURRET_SHIFT))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(0.9, 0.05, 0.0), _outline(1.0, 0.0, 0.4), _outline(0.99, 0.02, 0.64), _outline(0.82, 0.15, 0.98),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.12
	collar.bottom_radius = 1.2
	collar.height = 0.14
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.2), m.metal)
	for side: float in [-1.0, 1.0]:
		ModelKit.decal(tank, turret, Vector3(side * 1.462, 0.52, 0.15 + TURRET_SHIFT), Vector3(side, 0.0, -0.03).normalized(), Vector2(1.3, 0.65), m.emblem, side)
		tank.add_box(turret, Vector3(0.04, 0.08, 1.6), Vector3(side * 1.45, 0.16, 0.2 + TURRET_SHIFT), m.team)
		# Diagonal red/white slash on the cheek.
		var s1 := tank.add_box(turret, Vector3(0.03, 0.62, 0.22), Vector3(side * 1.4, 0.5, -0.95 + TURRET_SHIFT), m.paint)
		s1.rotation.x = 0.5
		var s2 := tank.add_box(turret, Vector3(0.03, 0.62, 0.08), Vector3(side * 1.4, 0.5, -0.72 + TURRET_SHIFT), m.white)
		s2.rotation.x = 0.5
		tank.add_box(turret, Vector3(0.22, 0.4, 0.9), Vector3(side * 1.42, 0.5, 1.15 + TURRET_SHIFT), m.metal)
		# Missile pod: armoured box with three lit tube caps facing forward.
		var pod := Vector3(side * 0.62, 1.22, 0.85 + TURRET_SHIFT)
		ModelKit.lbox(tank, turret, Vector3(0.78, 0.52, 1.3), pod, m.camo)
		tank.add_box(turret, Vector3(0.8, 0.05, 0.3), pod + Vector3(0, 0.27, -0.3), m.paint)
		for k in 3:
			var cap := CylinderMesh.new()
			cap.top_radius = 0.09
			cap.bottom_radius = 0.09
			cap.height = 0.04
			cap.radial_segments = 8
			tank.add_mesh(turret, cap, pod + Vector3(-0.22 + k * 0.22, 0.0, -0.66), m.light, Vector3(PI * 0.5, 0, 0))
		tank.add_box(turret, Vector3(0.2, 0.3, 0.2), pod + Vector3(0, -0.38, 0.2), m.metal)
	# Commander sight and the tall antenna.
	var sight := Vector3(-0.15, 1.0, -0.4 + TURRET_SHIFT)
	tank.add_box(turret, Vector3(0.44, 0.26, 0.4), sight + Vector3(0, 0.13, 0), m.wheel)
	tank.add_box(turret, Vector3(0.3, 0.1, 0.03), sight + Vector3(0, 0.15, -0.21), m.light)
	tank.add_box(turret, Vector3(0.14, 0.12, 0.14), Vector3(0.5, 1.03, 1.6 + TURRET_SHIFT), m.metal)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.012
	rod.bottom_radius = 0.025
	rod.height = 2.6
	rod.radial_segments = 4
	tank.add_mesh(turret, rod, Vector3(0.5, 1.03 + 1.36, 1.6 + TURRET_SHIFT), m.wheel)
	tank.add_box(turret, Vector3(2.2, 0.42, 0.36), Vector3(0, 0.5, 1.88 + TURRET_SHIFT), m.metal)


static func _hex(r: float, z: float, cy: float) -> PackedVector3Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0
		pts.append(Vector2(cos(a) * r, sin(a) * r + cy))
	return MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	# Fixed housing the drum turns in.
	var mant := func(w: float, h: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w + 0.08, 0), Vector2(w, h), Vector2(-w, h), Vector2(-w - 0.08, 0)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([mant.call(0.66, 0.66, 0.3), mant.call(0.66, 0.66, -0.35), mant.call(0.56, 0.58, -0.6)]), Vector3.ZERO, m.camo)
	tank.add_box(gun, Vector3(1.36, 0.05, 0.2), Vector3(0, 0.67, -0.1), m.paint)

	# The rotating drum: two hexagonal barrels plus their shroud. Its node is registered with
	# the tank so its parts merge and hide with the rest.
	var drum := Node3D.new()
	drum.name = "Drum"
	gun.add_child(drum)
	tank.extra_parts.append(drum)
	var L := tank.data.barrel_length
	tank.add_mesh(drum, MeshUtil.loft([ModelKit.octagon(0.6, -0.6), ModelKit.octagon(0.6, -1.15), ModelKit.octagon(0.5, -1.3)]), Vector3.ZERO, m.metal)
	for cy: float in [BARREL_Y, -BARREL_Y]:
		tank.add_mesh(drum, MeshUtil.loft([_hex(0.26, -1.2, cy), _hex(0.26, -(L - 0.55), cy)]), Vector3.ZERO, m.camo)
		tank.add_mesh(drum, MeshUtil.loft([_hex(0.3, -(L - 0.55), cy), _hex(0.3, -L, cy)]), Vector3.ZERO, m.metal)
		tank.add_mesh(drum, MeshUtil.loft([_hex(0.17, -L - 0.005, cy), _hex(0.17, -L + 0.01, cy)]), Vector3.ZERO, m.bore)
		for z: float in [-1.6, -2.1]:
			tank.add_mesh(drum, MeshUtil.loft([_hex(0.275, z, cy), _hex(0.275, z - 0.12, cy)]), Vector3.ZERO, m.wheel)
		for k in 3:
			tank.add_box(drum, Vector3(0.06, 0.05, 0.12), Vector3(0.29, cy, -(L - 0.2) + k * 0.16), m.wheel)
	# Clamp plates between the barrels and a glowing ready strip.
	for z: float in [-1.4, -2.4]:
		tank.add_box(drum, Vector3(0.24, 0.42, 0.16), Vector3(0, 0, z), m.metal)
	tank.add_box(drum, Vector3(0.04, 0.06, 0.9), Vector3(0.24, 0.0, -1.9), m.light)
