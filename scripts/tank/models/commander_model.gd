class_name CommanderModel
extends RefCounted
## Commander "Heavy/Assault", after Daniel's tank card: the longest hull in the roster on seven
## road wheels, tall faceted skirts with white headlight strips on the nose pods, tow shackles,
## the 01 hull number and winged-shield emblem on the skirts, a big slab-sided turret with
## glowing vision slits, two rocket pods on the roof (the Perk's six HE rockets leave from
## them), two tall antennas, and a long, thick gun with an octagonal muzzle and orange/white
## bands. Olive woodland camo with orange and white slashes on both teams; the team shows in
## the lights and a team-colour band.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at ~1.78).

const TEX_CAMO := preload("res://textures/tanks/camo_commander.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_EMBLEM := preload("res://textures/tanks/emblem_commander.png")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")

const TRACK_X := 1.58
const TRACK_W := 0.88
const WHEEL_R := 0.4
const WHEEL_Y := 0.5
const TURRET_SHIFT := 0.2
## Rocket pod centres in turret space (AbilityKit launches the Perk rockets from here).
const POD_POS := [Vector3(-0.62, 1.32, 0.55), Vector3(0.62, 1.32, 0.55)]
const TRACK_LOOP := [
	Vector2(-3.05, 0.05), Vector2(3.1, 0.05), Vector2(3.55, 0.28), Vector2(3.76, 0.66),
	Vector2(3.55, 1.02), Vector2(-3.5, 1.04), Vector2(-3.8, 0.72), Vector2(-3.5, 0.3),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.14, 0.6, 0.3)
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.8
	m.camo.albedo_color = Color(0.92, 0.92, 0.92)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.07), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.34, 0.34, 0.33), 0.0, 0.4, 0.8)
	m.paint = MeshUtil.material(Color(0.95, 0.52, 0.1), 0.0, 0.5, 0.2) # Commander orange
	m.white = MeshUtil.material(Color(0.86, 0.86, 0.82), 0.0, 0.5, 0.1)
	m.dark = MeshUtil.material(Color(0.1, 0.1, 0.09), 0.0, 0.6, 0.4)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.bar = MeshUtil.material(Color(0.88, 0.95, 1.0), 2.8, 0.3, 0.0) # white light strips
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
			var inward := Vector2(d.y, -d.x).normalized() * 0.05
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.12, d.length() + 0.06), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		# Track guide horns along the lower run.
		for k in 16:
			tank.add_box(hull, Vector3(TRACK_W + 0.04, 0.05, 0.12), Vector3(x, 0.02, -2.9 + k * 0.39), m.metal)
		for k in 7:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.55 + k * 0.85), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.68, -3.38), 0.32, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.66, 3.36), 0.35, side, m, TRACK_W)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.1, 0.1), Vector3(x, 0.66 + sin(ang) * 0.38, 3.36 + cos(ang) * 0.38), m.metal)
			tooth.rotation.x = ang
		tank.add_box(hull, Vector3(0.12, 0.16, 5.8), Vector3(side * (TRACK_X - 0.44), WHEEL_Y + 0.05, 0.0), m.metal)


# ---------------------------------------------------------------- skirts

static func _skirts(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var sec := func(top: float, bottom: float, outer: float, z: float) -> PackedVector3Array:
			var pts := PackedVector2Array([
				Vector2(1.05, bottom), Vector2(outer - 0.08, bottom), Vector2(outer + 0.06, bottom + (top - bottom) * 0.42),
				Vector2(outer - 0.12, top - 0.04), Vector2(1.05, top),
			])
			return MeshUtil.ring(pts, Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, z))
		# Faceted skirt: a chunky nose pod, then a long, tall run to the rear.
		tank.add_mesh(hull, MeshUtil.loft([
			sec.call(1.28, 0.86, 1.86, -3.92),
			sec.call(1.66, 0.6, 2.06, -3.45),
			sec.call(1.7, 0.58, 2.08, 3.25),
			sec.call(1.52, 0.72, 1.96, 3.72),
		]), Vector3.ZERO, m.camo)
		# Nose pod face: dark housing with a white light strip (the card's glowing headlights).
		tank.add_box(hull, Vector3(0.78, 0.28, 0.06), Vector3(side * TRACK_X, 1.12, -3.92), m.dark)
		tank.add_box(hull, Vector3(0.64, 0.08, 0.05), Vector3(side * TRACK_X, 1.12, -3.95), m.bar)
		# Tow shackle under each pod.
		var ring := TorusMesh.new()
		ring.inner_radius = 0.07
		ring.outer_radius = 0.13
		ring.rings = 8
		ring.ring_segments = 6
		tank.add_mesh(hull, ring, Vector3(side * (TRACK_X - 0.2), 0.66, -3.92), m.hub, Vector3(PI * 0.5, 0, PI * 0.5))
		tank.add_box(hull, Vector3(0.16, 0.18, 0.14), Vector3(side * (TRACK_X - 0.2), 0.82, -3.88), m.metal)
		# Number and emblem on the angled outer face.
		var face_n := Vector3(side * 0.94, 0.34, 0.0).normalized()
		ModelKit.decal(tank, hull, Vector3(side * 2.04, 1.36, -1.3), face_n, Vector2(0.95, 0.95), m.number, side)
		ModelKit.decal(tank, hull, Vector3(side * 2.04, 1.36, 0.25), face_n, Vector2(1.3, 0.65), m.emblem, side)
		# Panel seams down the skirt face and bolted plates along the top.
		for k in 6:
			tank.add_box(hull, Vector3(0.04, 0.85, 0.05), Vector3(side * 2.05, 1.05, -2.9 + k * 1.2), m.dark)
		for k in 5:
			var pz := -3.0 + k * 1.4
			ModelKit.lbox(tank, hull, Vector3(0.7, 0.06, 1.25), Vector3(side * 1.55, 1.73, pz), m.camo)
			for b in 3:
				tank.add_box(hull, Vector3(0.06, 0.04, 0.06), Vector3(side * (1.3 + b * 0.25), 1.775, pz - 0.52), m.hub)
		# Team band, mud flap, tail light.
		tank.add_box(hull, Vector3(0.05, 0.08, 6.6), Vector3(side * 2.0, 1.62, -0.1), m.team)
		tank.add_box(hull, Vector3(0.76, 0.38, 0.05), Vector3(side * TRACK_X, 0.6, 3.72), m.wheel)
		tank.add_box(hull, Vector3(0.24, 0.08, 0.05), Vector3(side * 1.72, 1.4, 3.73), m.tail)


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var sec := func(xb: float, yb: float, ys: float, xr: float, yt: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-xb, yb), Vector2(xb, yb), Vector2(xb, ys), Vector2(xr, yt), Vector2(-xr, yt), Vector2(-xb, ys),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.7, 0.58, 0.96, 0.55, 1.08, -3.72),
		sec.call(1.06, 0.46, 1.24, 0.86, 1.4, -3.15),
		sec.call(1.1, 0.42, 1.5, 0.9, 1.78, -1.8),
		sec.call(1.1, 0.42, 1.5, 0.9, 1.78, 3.1),
		sec.call(1.08, 0.5, 1.4, 0.86, 1.62, 3.66),
	]), Vector3.ZERO, m.camo)
	# Glacis: orange slash with a white edge.
	var plate := func(z: float, y: float, w: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(w, y + 0.04), Vector2(-w, y + 0.04)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([plate.call(-3.0, 1.44, 0.8), plate.call(-2.55, 1.6, 0.86)]), Vector3.ZERO, m.paint)
	tank.add_mesh(hull, MeshUtil.loft([plate.call(-2.55, 1.605, 0.86), plate.call(-2.38, 1.665, 0.87)]), Vector3.ZERO, m.white)
	# Front light bar and tow points.
	tank.add_box(hull, Vector3(0.6, 0.07, 0.04), Vector3(0, 1.02, -3.74), m.bar)
	for sx: float in [-0.45, 0.45]:
		tank.add_box(hull, Vector3(0.16, 0.2, 0.18), Vector3(sx, 0.66, -3.76), m.metal)
	# Driver hatch and periscopes.
	tank.add_box(hull, Vector3(0.66, 0.08, 0.52), Vector3(0.45, 1.82, -1.45), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.12, 0.08, 0.06), Vector3(0.26 + k * 0.19, 1.86, -1.74), m.glass)
	# Engine deck: grilles, stowage bins, exhausts.
	for k in 6:
		tank.add_box(hull, Vector3(1.4, 0.05, 0.16), Vector3(0, 1.805, 1.25 + k * 0.3), m.wheel)
	tank.add_box(hull, Vector3(1.5, 0.04, 1.9), Vector3(0, 1.785, 2.0), m.metal)
	for sx: float in [-1.0, 1.0]:
		tank.add_box(hull, Vector3(0.52, 0.3, 1.0), Vector3(sx * 0.66, 1.9, 2.85), m.metal)
		tank.add_box(hull, Vector3(0.54, 0.04, 1.02), Vector3(sx * 0.66, 2.06, 2.85), m.dark)
		tank.add_box(hull, Vector3(0.44, 0.26, 0.12), Vector3(sx * 0.66, 1.2, 3.66), m.metal)
		tank.add_box(hull, Vector3(0.32, 0.12, 0.04), Vector3(sx * 0.66, 1.2, 3.73), m.wheel)


# ---------------------------------------------------------------- turret

static func _turret_outline(scale: float, z_shift: float, y: float) -> PackedVector3Array:
	# Slab-sided, wide and long, with a blunt angled face.
	var pts := PackedVector2Array([
		Vector2(-0.75, -2.0), Vector2(0.75, -2.0), Vector2(1.42, -1.35), Vector2(1.5, 0.7),
		Vector2(1.34, 1.6), Vector2(-1.34, 1.6), Vector2(-1.5, 0.7), Vector2(-1.42, -1.35),
	])
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x * scale, y, p.y * scale + z_shift + TURRET_SHIFT))
	return out


static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	tank.add_mesh(turret, MeshUtil.loft([
		_turret_outline(0.9, 0.05, 0.0),
		_turret_outline(1.0, 0.0, 0.4),
		_turret_outline(0.98, 0.02, 0.62),
		_turret_outline(0.84, 0.16, 0.96),
	]), Vector3.ZERO, m.camo)
	var collar := CylinderMesh.new()
	collar.top_radius = 1.15
	collar.bottom_radius = 1.22
	collar.height = 0.12
	collar.radial_segments = 20
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.2), m.metal)
	for side: float in [-1.0, 1.0]:
		# Applique cheek block with a glowing vision slit (the card's white light strip).
		tank.add_box(turret, Vector3(0.36, 0.42, 1.3), Vector3(side * 1.36, 0.5, -0.55 + TURRET_SHIFT), m.camo)
		tank.add_box(turret, Vector3(0.05, 0.07, 0.6), Vector3(side * 1.55, 0.6, -0.75 + TURRET_SHIFT), m.bar)
		# Orange and white slashes on the turret side, smoke launchers on the cheek.
		tank.add_box(turret, Vector3(0.04, 0.12, 1.2), Vector3(side * 1.5, 0.55, 0.75 + TURRET_SHIFT), m.paint)
		tank.add_box(turret, Vector3(0.04, 0.06, 1.2), Vector3(side * 1.5, 0.42, 0.75 + TURRET_SHIFT), m.white)
		tank.add_box(turret, Vector3(0.04, 0.08, 1.7), Vector3(side * 1.52, 0.16, 0.2 + TURRET_SHIFT), m.team)
		for k in 3:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.07
			tube.bottom_radius = 0.08
			tube.height = 0.32
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, Vector3(side * (1.0 + k * 0.06), 0.92, -1.25 + k * 0.18 + TURRET_SHIFT), m.metal, Vector3(-0.9, side * 0.5, 0))
	# Rocket pods (Perk: six HE rockets): armoured boxes on the roof, three tubes each, with
	# a white lens on the front like the card's twin roof boxes.
	for p: Vector3 in POD_POS:
		var c := p + Vector3(0, 0, TURRET_SHIFT)
		tank.add_box(turret, Vector3(0.62, 0.5, 0.95), c, m.camo)
		tank.add_box(turret, Vector3(0.66, 0.06, 0.98), c + Vector3(0, 0.27, 0), m.metal)
		tank.add_box(turret, Vector3(0.52, 0.12, 0.04), c + Vector3(0, 0.14, -0.48), m.bar)
		for k in 3:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.075
			tube.bottom_radius = 0.075
			tube.height = 0.05
			tube.radial_segments = 8
			tank.add_mesh(turret, tube, c + Vector3(-0.17 + k * 0.17, -0.08, -0.48), m.bore, Vector3(PI * 0.5, 0, 0))
		tank.add_box(turret, Vector3(0.2, 0.3, 0.3), c + Vector3(0, -0.36, 0.1), m.metal) # mount
	# Commander's cupola and hatch, aft of the pods.
	var hatch := CylinderMesh.new()
	hatch.top_radius = 0.34
	hatch.bottom_radius = 0.38
	hatch.height = 0.16
	hatch.radial_segments = 14
	tank.add_mesh(turret, hatch, Vector3(0.0, 1.03, 1.35 + TURRET_SHIFT), m.metal)
	# Gunner sight on the right front.
	tank.add_box(turret, Vector3(0.36, 0.28, 0.4), Vector3(0.75, 1.08, -1.1 + TURRET_SHIFT), m.metal)
	tank.add_box(turret, Vector3(0.22, 0.12, 0.03), Vector3(0.75, 1.1, -1.31 + TURRET_SHIFT), m.glass)
	# Rear bustle box.
	tank.add_box(turret, Vector3(2.3, 0.5, 0.45), Vector3(0, 0.5, 1.78 + TURRET_SHIFT), m.metal)
	tank.add_box(turret, Vector3(2.34, 0.05, 0.48), Vector3(0, 0.77, 1.78 + TURRET_SHIFT), m.dark)
	# Two tall antennas.
	for a: Vector3 in [Vector3(-1.0, 0.96, 1.25), Vector3(1.0, 0.96, 1.35)]:
		tank.add_box(turret, Vector3(0.14, 0.1, 0.14), a + Vector3(0, 0.05, TURRET_SHIFT), m.metal)
		var rod := CylinderMesh.new()
		rod.top_radius = 0.012
		rod.bottom_radius = 0.022
		rod.height = 2.3 if a.x < 0.0 else 1.8
		rod.radial_segments = 4
		tank.add_mesh(turret, rod, a + Vector3(0, rod.height * 0.5 + 0.1, TURRET_SHIFT), m.wheel)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var mant := func(w: float, h: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(gun, MeshUtil.loft([mant.call(0.6, 0.36, 0.2), mant.call(0.55, 0.34, -0.3), mant.call(0.4, 0.27, -0.65)]), Vector3.ZERO, m.camo)
	var L := tank.data.barrel_length
	# Thick sleeve, long tube, fume extractor, tube to the muzzle.
	for s in [[0.27, -0.6, -1.5], [0.2, -1.5, -2.2], [0.27, -2.2, -2.9], [0.2, -2.9, -(L - 0.75)]]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(s[0], s[1]), ModelKit.octagon(s[0], s[2])]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.2, -2.1), ModelKit.octagon(0.27, -2.2)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.27, -2.9), ModelKit.octagon(0.2, -3.0)]), Vector3.ZERO, m.metal)
	# Bands like the card: orange, white, orange near the muzzle.
	for b in [[-3.3, -3.6, "paint"], [-3.6, -3.78, "white"], [-3.78, -4.05, "paint"]]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.208, b[0]), ModelKit.octagon(0.208, b[1])]), Vector3.ZERO, m[b[2]])
	# Big octagonal muzzle with a dark bore.
	var mb0 := -(L - 0.75)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.22, mb0), ModelKit.octagon(0.33, mb0 - 0.1), ModelKit.octagon(0.33, -L + 0.06), ModelKit.octagon(0.29, -L)]), Vector3.ZERO, m.metal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.17, -L + 0.01), ModelKit.octagon(0.17, -L - 0.005)]), Vector3.ZERO, m.bore)
