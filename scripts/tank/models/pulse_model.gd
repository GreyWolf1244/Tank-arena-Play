class_name PulseModel
extends RefCounted
## Pulse "Support/medic", after Daniel's card: a medium-heavy MBT on six road wheels, white
## with teal-green bands and dark grey panels, 12 on the flanks and the turret, a green medical
## cross with PULSE on the side skirts, blue headlights, one sensor box on the turret roof and
## a long dark gun with a muzzle brake. Two cylindrical canisters sit flush in the turret
## bustle; for the Power Play they rise out spinning with glowing green bands, then slam back
## down and send out the healing pulse (pose() below, driven by AbilityKit).
## (Hull and running gear from the Duo model, re-dressed.)
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at about 1.6).

const TEX_CAMO := preload("res://textures/tanks/camo_pulse.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_EMBLEM := preload("res://textures/tanks/emblem_pulse.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.45
const TRACK_W := 0.78
const WHEEL_R := 0.38
const WHEEL_Y := 0.46
const TRACK_LOOP := [
	Vector2(-2.7, 0.05), Vector2(2.75, 0.05), Vector2(3.2, 0.26), Vector2(3.38, 0.62),
	Vector2(3.18, 0.95), Vector2(-3.1, 0.97), Vector2(-3.42, 0.68), Vector2(-3.15, 0.28),
]

## Canisters in the turret bustle (turret-local), and the Power Play timeline in seconds.
const CAN_X := 0.56
const CAN_Z := 1.12
const CAN_R := 0.27
const CAN_H := 0.92
const ROOF_Y := 0.86 ## top cap sits flush with the roof when retracted
const RISE_H := 0.86 ## how far they climb out
const RISE_T := 0.95
const HOLD_T := 0.5
const DROP_T := 0.16
const PULSE_AT := RISE_T + HOLD_T + DROP_T ## the slam: heal and ring go out here
const SPIN_MAX := 15.0 ## rad/s at the top
const ANIM_END := PULSE_AT + 0.55
const GREEN := Color(0.12, 1.0, 0.32)
const GREEN_EMIT := Color(0.04, 1.0, 0.22) ## mostly green, so a bright glow stays green instead of clipping to white
const GLOW_IDLE := 1.0
const GLOW_PEAK := 2.4


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.17, 0.5, 0.2)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(1.0, 1.0, 1.0)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.34, 0.34, 0.34), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.05, 0.6, 0.46), 0.0, 0.5, 0.2) # Pulse teal
	m.white = MeshUtil.material(Color(0.13, 0.14, 0.15), 0.0, 0.55, 0.3) # dark grey panels
	m.snow = MeshUtil.material(Color(0.9, 0.91, 0.9), 0.0, 0.5, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.45, 0.7, 1.0), 3.0, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.02, 0.02, 0.02), 0.0, 0.9, 0.0)
	m.can = MeshUtil.material(Color(0.17, 0.18, 0.19), 0.0, 0.45, 0.6)
	m.cap = MeshUtil.material(Color(0.08, 0.085, 0.09), 0.0, 0.5, 0.5)
	m.glow = MeshUtil.material(GREEN, GLOW_IDLE, 0.3, 0.0) # own instance: pose() animates it
	m.glow.emission = GREEN_EMIT
	m.gsl = ModelKit.decal_mat(TEX_EMBLEM)
	m.gsl.albedo_color = Color(1, 1, 1)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.09, 0.09, 0.1) # dark numbers on the white hull
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)

	_running_gear(tank, hull, m)
	_sides(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_canisters(tank, turret, m)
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


## Sloped side armour over the tracks: teal and dark slashes, 12, the cross and PULSE.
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
		# Teal and dark slashes running up and back, ahead of the emblem and at the tail.
		for k in 2:
			var s := tank.add_box(hull, Vector3(0.03, 0.82, 0.34 if k == 0 else 0.16), Vector3(side * 1.935, 1.07, -0.05 + k * 0.32), m.paint if k == 0 else m.white)
			s.rotation.x = -0.55
		for k in 2:
			var s2 := tank.add_box(hull, Vector3(0.03, 0.8, 0.42 if k == 0 else 0.16), Vector3(side * 1.93, 1.07, 2.45 + k * 0.38), m.paint if k == 0 else m.white)
			s2.rotation.x = -0.55
		# Dark lower skirt panel along the bottom edge.
		tank.add_box(hull, Vector3(0.03, 0.16, 5.6), Vector3(side * 1.905, 0.74, 0.0), m.white)
		ModelKit.decal(tank, hull, Vector3(side * 1.945, 1.08, -1.25), Vector3(side * 0.96, 0.28, 0.0).normalized(), Vector2(0.95, 0.95), m.number, side)
		ModelKit.decal(tank, hull, Vector3(side * 1.935, 1.1, 1.4), Vector3(side * 0.96, 0.28, 0.0).normalized(), Vector2(1.75, 0.53), m.gsl, side)
		tank.add_box(hull, Vector3(0.05, 0.07, 5.8), Vector3(side * 1.8, 1.47, 0.0), m.team)
		# Blue headlight bar on each front corner, tow shackle, tail light.
		tank.add_box(hull, Vector3(0.72, 0.1, 0.05), Vector3(side * 1.25, 1.02, -3.48), m.bar)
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
	# Glacis: teal slash with a dark band behind it, and 12 on the nose plate.
	var g1 := tank.add_box(hull, Vector3(1.86, 0.03, 0.3), Vector3(0, 1.17, -2.95), m.paint)
	g1.rotation.x = 0.33
	var g2 := tank.add_box(hull, Vector3(1.86, 0.03, 0.12), Vector3(0, 1.27, -2.62), m.white)
	g2.rotation.x = 0.33
	# 12 on the upper glacis, reading upright from the front.
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 0.62)
	var n := Vector3(0, 0.985, -0.175).normalized()
	var nm := tank.add_mesh(hull, q, Vector3(-0.5, 1.395, -2.05) + n * 0.012, m.number)
	var xa := Vector3(-1, 0, 0)
	nm.basis = Basis(xa, n.cross(xa).normalized(), n)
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
	tank.add_box(hull, Vector3(0.62, 0.04, 0.12), Vector3(1.3, 1.79, 2.24), m.white)
	tank.add_box(hull, Vector3(0.62, 0.04, 0.12), Vector3(-1.3, 1.79, 2.24), m.white)


static func _outline(scale: float, z_shift: float, y: float) -> PackedVector3Array:
	var pts := PackedVector2Array([
		Vector2(-0.55, -1.95), Vector2(0.55, -1.95), Vector2(1.35, -1.25), Vector2(1.45, 0.6),
		Vector2(1.3, 1.75), Vector2(-1.3, 1.75), Vector2(-1.45, 0.6), Vector2(-1.35, -1.25),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	tank.add_mesh(turret, MeshUtil.loft([
		_outline(0.94, 0.0, 0.0), _outline(1.0, 0.0, 0.42), _outline(0.86, 0.1, 0.84),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.2
	collar.bottom_radius = 1.28
	collar.height = 0.12
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.1), m.metal)
	for side: float in [-1.0, 1.0]:
		tank.add_box(turret, Vector3(0.04, 0.07, 2.2), Vector3(side * 1.44, 0.16, 0.2), m.team)
		var s := tank.add_box(turret, Vector3(0.03, 0.6, 0.3), Vector3(side * 1.43, 0.44, -0.1), m.paint)
		s.rotation.x = -0.5
		var w := tank.add_box(turret, Vector3(0.03, 0.6, 0.12), Vector3(side * 1.43, 0.44, 0.17), m.white)
		w.rotation.x = -0.5
		ModelKit.decal(tank, turret, Vector3(side * 1.3, 0.6, -0.78), Vector3(side * 0.91, 0.41, 0.0).normalized(), Vector2(0.42, 0.42), m.number, side)
		# Dark side stowage boxes and smoke dischargers.
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.42, 1.0), Vector3(side * 1.52, 0.42, 0.95), m.camo)
		tank.add_box(turret, Vector3(0.32, 0.06, 1.02), Vector3(side * 1.52, 0.65, 0.95), m.white)
		for k in 3:
			tank.add_box(turret, Vector3(0.14, 0.14, 0.2), Vector3(side * 1.22, 0.95, -1.05 + k * 0.22), m.metal)
	# Dark roof panel up front and the one sensor box with two blue lenses.
	tank.add_box(turret, Vector3(1.6, 0.03, 0.9), Vector3(0, 0.855, -0.95), m.white)
	var sp := Vector3(-0.62, 1.03, -0.45)
	ModelKit.lbox(tank, turret, Vector3(0.62, 0.34, 0.46), sp, m.camo)
	tank.add_box(turret, Vector3(0.64, 0.08, 0.48), sp + Vector3(0, 0.2, 0), m.white)
	for lx: float in [-0.15, 0.15]:
		tank.add_box(turret, Vector3(0.14, 0.12, 0.04), sp + Vector3(lx, 0.02, -0.24), m.bar)
	tank.add_box(turret, Vector3(0.1, 0.18, 0.1), sp + Vector3(0, -0.24, 0), m.metal)
	# Loader's hatch on the right.
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.3
	hatch.bottom_radius = 0.32
	hatch.height = 0.08
	hatch.radial_segments = 12
	tank.add_mesh(turret, hatch, Vector3(0.6, 0.88, -0.35), m.metal)
	# One whip antenna at the back left.
	var rod := CylinderMesh.new()
	rod.top_radius = 0.012
	rod.bottom_radius = 0.025
	rod.height = 2.4
	rod.radial_segments = 4
	tank.add_mesh(turret, rod, Vector3(-1.08, 0.84 + 1.2, 1.3), m.wheel)
	tank.add_box(turret, Vector3(0.14, 0.12, 0.14), Vector3(-1.08, 0.84, 1.3), m.metal)


## The two healing canisters, each its own moving node (Tank merges it like the gun). They
## start retracted: the body hides inside the bustle, the glowing top sits flush in a dark well.
static func _canisters(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var nodes: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var well := CylinderMesh.new()
		well.top_radius = CAN_R + 0.09
		well.bottom_radius = CAN_R + 0.12
		well.height = 0.05
		well.radial_segments = 16
		tank.add_mesh(turret, well, Vector3(side * CAN_X, ROOF_Y - 0.035, CAN_Z), m.cap)
		var c := Node3D.new()
		c.name = "Canister" + ("L" if side < 0.0 else "R")
		turret.add_child(c)
		c.position = Vector3(side * CAN_X, ROOF_Y - CAN_H * 0.5, CAN_Z)
		tank.extra_parts.append(c)
		nodes.append(c)
		var body := CylinderMesh.new()
		body.top_radius = CAN_R
		body.bottom_radius = CAN_R
		body.height = CAN_H
		body.radial_segments = 16
		tank.add_mesh(c, body, Vector3.ZERO, m.can)
		for y: float in [CAN_H * 0.5 - 0.06, -CAN_H * 0.5 + 0.06]:
			var cap := CylinderMesh.new()
			cap.top_radius = CAN_R + 0.03 if y > 0.0 else CAN_R + 0.02
			cap.bottom_radius = CAN_R + 0.03
			cap.height = 0.12
			cap.radial_segments = 16
			tank.add_mesh(c, cap, Vector3(0, y, 0), m.cap)
		# Green rings above and below the window, and six vertical glowing slits that show the spin.
		for y: float in [CAN_H * 0.5 - 0.15, -CAN_H * 0.5 + 0.17]:
			var ring := CylinderMesh.new()
			ring.top_radius = CAN_R + 0.012
			ring.bottom_radius = CAN_R + 0.012
			ring.height = 0.04
			ring.radial_segments = 16
			ring.cap_top = false
			ring.cap_bottom = false
			tank.add_mesh(c, ring, Vector3(0, y, 0), m.glow)
		for k in 6:
			var a := TAU * k / 6.0
			var slit := tank.add_box(c, Vector3(0.075, CAN_H * 0.5, 0.03), Vector3(sin(a) * (CAN_R + 0.005), 0.0, cos(a) * (CAN_R + 0.005)), m.glow)
			slit.rotation.y = a
		# Dark ribs between the slits.
		for k in 6:
			var a := TAU * (k + 0.5) / 6.0
			var rib := tank.add_box(c, Vector3(0.05, CAN_H * 0.62, 0.05), Vector3(sin(a) * (CAN_R + 0.01), 0.0, cos(a) * (CAN_R + 0.01)), m.cap)
			rib.rotation.y = a
		# The top: a glowing green disc under a dark cross-bar, so the spin reads from above too.
		var top := CylinderMesh.new()
		top.top_radius = CAN_R - 0.06
		top.bottom_radius = CAN_R - 0.06
		top.height = 0.03
		top.radial_segments = 16
		tank.add_mesh(c, top, Vector3(0, CAN_H * 0.5 + 0.005, 0), m.glow)
		tank.add_box(c, Vector3(CAN_R * 1.7, 0.05, 0.08), Vector3(0, CAN_H * 0.5 + 0.03, 0), m.cap)
		tank.add_box(c, Vector3(0.12, 0.07, 0.12), Vector3(0, CAN_H * 0.5 + 0.05, 0), m.can)
	tank.set_meta("pulse_canisters", nodes)
	tank.set_meta("pulse_glow", m.glow)


## Poses the canisters at `t` seconds into the Power Play (t < 0 = retracted and idle):
##   0..RISE_T        climb out, spin speeding up, glow building
##   ..+HOLD_T        hover at the top at full spin, glow at its peak
##   ..PULSE_AT       slam back down
##   ..ANIM_END       little bounce, spin winds down, glow fades back to idle
static func pose(tank: Tank, t: float) -> void:
	var nodes: Array = tank.get_meta("pulse_canisters", [])
	var glow: StandardMaterial3D = tank.get_meta("pulse_glow", null)
	if nodes.is_empty():
		return
	var h := 0.0
	var ang := 0.0
	var g := GLOW_IDLE
	if t >= 0.0 and t < ANIM_END:
		var rise_ang := 0.5 * SPIN_MAX * RISE_T
		if t < RISE_T:
			var u := t / RISE_T
			h = RISE_H * (1.0 - pow(1.0 - u, 3.0))
			ang = 0.5 * SPIN_MAX / RISE_T * t * t
			g = lerpf(GLOW_IDLE, GLOW_PEAK, u)
		elif t < RISE_T + HOLD_T:
			var v := t - RISE_T
			h = RISE_H + 0.04 * sin(v * 18.0)
			ang = rise_ang + SPIN_MAX * v
			g = GLOW_PEAK * (0.9 + 0.1 * sin(v * 40.0))
		elif t < PULSE_AT:
			var w := (t - RISE_T - HOLD_T) / DROP_T
			h = (RISE_H + 0.04 * sin(HOLD_T * 18.0)) * (1.0 - w * w)
			ang = rise_ang + SPIN_MAX * (t - RISE_T)
			g = GLOW_PEAK
		else:
			var z := t - PULSE_AT
			var wind := ANIM_END - PULSE_AT
			h = 0.05 * sin(minf(z / 0.18, 1.0) * PI) # a little bounce out of the slam
			ang = rise_ang + SPIN_MAX * (HOLD_T + DROP_T) + SPIN_MAX * (z - 0.5 * z * z / wind)
			g = lerpf(GLOW_PEAK * 1.6, GLOW_IDLE, clampf(z / wind, 0.0, 1.0))
	for i in nodes.size():
		var c := nodes[i] as Node3D
		if not is_instance_valid(c):
			continue
		c.position.y = ROOF_Y - CAN_H * 0.5 + h
		c.rotation.y = ang * (1.0 if i == 0 else -1.0)
	if glow != null and not is_equal_approx(glow.emission_energy_multiplier, g):
		glow.emission_energy_multiplier = g


## Dead tanks go dark; respawned ones light back up.
static func set_lit(tank: Tank, on: bool) -> void:
	var glow: StandardMaterial3D = tank.get_meta("pulse_glow", null)
	if glow == null:
		return
	glow.emission_enabled = on
	glow.albedo_color = GREEN if on else Color(0.1, 0.16, 0.12)
	pose(tank, -1.0)


static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.5, 0.3), ModelKit.octagon(0.5, -0.45), ModelKit.octagon(0.34, -0.7)]), Vector3.ZERO, m.camo)
	tank.add_box(gun, Vector3(1.02, 0.05, 0.16), Vector3(0, 0.47, -0.05), m.paint)
	var L := tank.data.barrel_length
	var tube := CylinderMesh.new()
	tube.top_radius = 0.15
	tube.bottom_radius = 0.19
	tube.height = L - 0.9
	tube.radial_segments = 12
	tank.add_mesh(gun, tube, Vector3(0, 0, -(0.6 + L - 0.3) * 0.5), m.metal, Vector3(PI * 0.5, 0, 0))
	# Dark thermal sleeve sections with one thin teal band.
	var bands := [[-1.3, 0.6, m.wheel], [-2.25, 0.08, m.paint], [-3.0, 0.7, m.wheel]]
	for b in bands:
		var sl := CylinderMesh.new()
		sl.top_radius = 0.205
		sl.bottom_radius = 0.205
		sl.height = b[1]
		sl.radial_segments = 12
		tank.add_mesh(gun, sl, Vector3(0, 0, b[0]), b[2], Vector3(PI * 0.5, 0, 0))
	# Muzzle brake: a fat block with side ports.
	var brake := CylinderMesh.new()
	brake.top_radius = 0.29
	brake.bottom_radius = 0.29
	brake.height = 0.56
	brake.radial_segments = 8
	tank.add_mesh(gun, brake, Vector3(0, 0, -L + 0.25), m.wheel, Vector3(PI * 0.5, 0, 0))
	var bore := CylinderMesh.new()
	bore.top_radius = 0.13
	bore.bottom_radius = 0.13
	bore.height = 0.02
	bore.radial_segments = 10
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.04), m.bore, Vector3(PI * 0.5, 0, 0))
	for side: float in [-1.0, 1.0]:
		for k in 2:
			tank.add_box(gun, Vector3(0.12, 0.2, 0.12), Vector3(side * 0.28, 0, -L + 0.12 + k * 0.24), m.bore)
