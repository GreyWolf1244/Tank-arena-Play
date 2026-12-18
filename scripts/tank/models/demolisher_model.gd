class_name DemolisherModel
extends RefCounted
## Demolisher "Assault" (Vulcanis Motors), after Daniel's tank card (2026-12-17): a broad,
## rounded heavy hull in worn crimson with a big cream centre glacis carrying the red flame mark,
## bulging red fender pods over the tracks with glowing orange vents, dark armoured side skirts
## with GSL in white, and a wide rounded turret: red cheeks, a cream crown and a domed cream
## commander's cupola, orange vents on the turret sides and a thick red-and-cream striped gun
## with a dark muzzle collar. The team shows in the light strips and a band on the skirts.
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.75). The turret node sits at
## (0, 1.75, turret_offset_z).

const TEX_PAINT := preload("res://textures/tanks/paint_demolisher.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")

const ROOF := 1.75
const TRACK_X := 1.62
const TRACK_W := 1.05
const WHEEL_R := 0.5
const WHEEL_Y := 0.55
const ORANGE := Color(1.0, 0.5, 0.1)
const RED := Color(0.72, 0.15, 0.11)
const CREAM := Color(0.9, 0.84, 0.72)
const TRACK_LOOP := [
	Vector2(-3.15, 0.05), Vector2(3.15, 0.05), Vector2(3.7, 0.3), Vector2(3.88, 0.72),
	Vector2(3.65, 1.12), Vector2(-3.6, 1.14), Vector2(-3.88, 0.74), Vector2(-3.66, 0.3),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.red = ModelKit.tex_mat(TEX_PAINT, 0.35, 0.62, 0.25)
	m.red.normal_enabled = true
	m.red.normal_texture = TEX_NORMAL
	m.red.normal_scale = 0.7
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.0, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.065), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.36, 0.36, 0.34), 0.0, 0.4, 0.8)
	m.cream = MeshUtil.material(CREAM, 0.0, 0.55, 0.15)
	m.paint = MeshUtil.material(RED, 0.0, 0.55, 0.2) # flat red (stripes, flame mark)
	m.dark = MeshUtil.material(Color(0.13, 0.13, 0.135), 0.0, 0.6, 0.45)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.vent = MeshUtil.material(ORANGE, 2.6, 0.3, 0.0)
	m.head = MeshUtil.material(Color(1.0, 0.86, 0.55), 2.4, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.red, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## Rounded section: flat bottom, sides rolling into the top (the card's soft, bulky hull).
static func _round(w: float, yb: float, yt: float, z: float, r := 0.32, x0 := 0.0) -> PackedVector3Array:
	var pts := PackedVector2Array([Vector2(x0 - w, yb), Vector2(x0 + w, yb)])
	for i in 4:
		var a := (PI * 0.5) * i / 3.0
		pts.append(Vector2(x0 + w - r + cos(a) * r, yt - r + sin(a) * r))
	for i in 4:
		var a := PI * 0.5 + (PI * 0.5) * i / 3.0
		pts.append(Vector2(x0 - w + r + cos(a) * r, yt - r + sin(a) * r))
	return MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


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
		for k in 19:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.17), Vector3(x, 0.0, -3.05 + k * 0.34), m.metal)
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.75 + k * 1.1), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.74, -3.55), 0.36, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.74, 3.55), 0.4, side, m, TRACK_W)


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.05, 0.55, 1.1, -3.85), _rect(1.08, 0.4, 1.25, -3.3),
		_rect(1.08, 0.4, 1.25, 3.5), _rect(1.05, 0.52, 1.25, 3.85),
	]), Vector3.ZERO, m.red)
	# Main upper hull: rounded and bulky, sloping nose.
	tank.add_mesh(hull, MeshUtil.loft([
		_round(2.0, 1.05, 1.3, -3.95, 0.18),
		_round(2.18, 1.1, 1.62, -3.25, 0.3),
		_round(2.2, 1.12, ROOF, -2.3, 0.36),
		_round(2.2, 1.12, ROOF, 3.4, 0.36),
		_round(2.08, 1.15, 1.6, 3.9, 0.3),
	]), Vector3.ZERO, m.red)
	# Cream centre glacis plate (the card's big pale front) with a red flame mark.
	var gl := func(w: float, y: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, y - 0.03), Vector2(w, y - 0.03), Vector2(w * 0.96, y + 0.03), Vector2(-w * 0.96, y + 0.03)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([gl.call(0.85, 1.33, -3.92), gl.call(1.05, 1.66, -3.2), gl.call(1.12, ROOF + 0.02, -2.25), gl.call(1.12, ROOF + 0.02, -1.0)]), Vector3.ZERO, m.cream)
	var gn := Vector3(0, 0.93, -0.36).normalized()
	for k in 2:
		var fl := tank.add_box(hull, Vector3(0.16, 0.02, 0.62 - k * 0.14), Vector3(-0.08 + k * 0.18, 1.56 + k * 0.03, -3.45 - k * 0.04), m.paint)
		fl.basis = Basis.looking_at(gn.cross(Vector3.RIGHT), gn) * Basis(Vector3.UP, 0.5 - k * 0.2)
	for side: float in [-1.0, 1.0]:
		var sx := side * 2.21
		# Dark armoured side skirt with GSL, team band and the three orange bars.
		ModelKit.lbox(tank, hull, Vector3(0.14, 0.78, 5.6), Vector3(sx, 0.9, 0.15), m.dark)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.075, 0.98, -0.5), Vector3(side, 0, 0), Vector2(1.6, 0.5), m.gsl, side)
		tank.add_box(hull, Vector3(0.04, 0.06, 5.2), Vector3(sx + side * 0.075, 0.6, 0.15), m.team)
		for k in 3:
			tank.add_box(hull, Vector3(0.04, 0.22, 0.09), Vector3(sx + side * 0.075, 0.98, 0.55 + k * 0.15), m.vent)
		# Bulging fender pods at the front corners with orange vents.
		tank.add_mesh(hull, MeshUtil.loft([
			_round(0.42, 1.2, 1.7, -3.7, 0.2, side * 1.75), _round(0.48, 1.15, 1.95, -3.1, 0.26, side * 1.75),
			_round(0.48, 1.15, 1.95, -2.1, 0.26, side * 1.75), _round(0.4, 1.2, 1.78, -1.6, 0.2, side * 1.75),
		]), Vector3.ZERO, m.red)
		for k in 4:
			tank.add_box(hull, Vector3(0.6, 0.05, 0.04), Vector3(side * 1.75, 1.42 + k * 0.1, -3.42 + k * 0.08), m.vent)
		tank.add_box(hull, Vector3(0.7, 0.42, 0.04), Vector3(side * 1.75, 1.58, -3.38), m.dark)
		# Headlight slit under the pod, low orange intake on the nose.
		tank.add_box(hull, Vector3(0.62, 0.12, 0.05), Vector3(side * 1.25, 1.22, -3.97), m.head)
		tank.add_box(hull, Vector3(0.38, 0.05, 0.04), Vector3(side * 0.55, 0.95, -3.9), m.vent)
		tank.add_box(hull, Vector3(0.38, 0.05, 0.04), Vector3(side * 0.55, 1.05, -3.9), m.vent)
		# Rear fender pods with vents, tail lights, exhaust.
		tank.add_mesh(hull, MeshUtil.loft([
			_round(0.4, 1.2, 1.8, 2.3, 0.2, side * 1.75), _round(0.44, 1.15, 1.92, 2.8, 0.24, side * 1.75),
			_round(0.44, 1.15, 1.92, 3.65, 0.24, side * 1.75), _round(0.38, 1.2, 1.7, 3.95, 0.18, side * 1.75),
		]), Vector3.ZERO, m.red)
		for k in 4:
			tank.add_box(hull, Vector3(0.04, 0.32, 0.08), Vector3(side * 2.2, 1.55, 2.8 + k * 0.17), m.vent)
		tank.add_box(hull, Vector3(0.26, 0.1, 0.05), Vector3(side * 1.6, 1.5, 3.98), m.tail)
		tank.add_box(hull, Vector3(0.5, 0.24, 0.1), Vector3(side * 0.6, 1.25, 3.88), m.metal)
		# Team light strips along the deck edge.
		tank.add_box(hull, Vector3(0.05, 0.05, 3.6), Vector3(side * 2.0, ROOF - 0.02, 0.45), m.light)
	# Driver's hatch and vision blocks on the cream plate, rear grille.
	tank.add_box(hull, Vector3(0.6, 0.1, 0.42), Vector3(0, ROOF + 0.06, -1.65), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.14, 0.08, 0.04), Vector3(-0.2 + k * 0.2, ROOF + 0.1, -1.88), m.glass)
	for k in 5:
		tank.add_box(hull, Vector3(1.8, 0.04, 0.1), Vector3(0, ROOF + 0.02, 2.6 + k * 0.22), m.dark)


# ---------------------------------------------------------------- turret

static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	var hz := ts.z * 0.5
	var w := ts.x * 0.5
	# Wide rounded turret: red body, front face leaning back.
	var sec := func(ww: float, y0: float, y1: float, z: float) -> PackedVector3Array:
		return _round(ww, y0, y1, z, 0.42)
	tank.add_mesh(turret, MeshUtil.loft([
		sec.call(w - 0.35, 0.05, H * 0.75, -hz),
		sec.call(w - 0.05, 0.0, H, -hz + 0.75),
		sec.call(w, 0.0, H, -0.2),
		sec.call(w, 0.0, H, hz - 0.6),
		sec.call(w - 0.2, 0.08, H - 0.1, hz),
	]), Vector3.ZERO, m.red)
	# Cream crown over the front half (the card's pale top) and a red flame mark on each cheek.
	tank.add_mesh(turret, MeshUtil.loft([
		_round(w - 0.55, H * 0.68, H * 0.78, -hz + 0.06, 0.12),
		_round(w - 0.3, H - 0.1, H + 0.04, -hz + 0.8, 0.25),
		_round(w - 0.3, H - 0.1, H + 0.04, 0.6, 0.25),
	]), Vector3.ZERO, m.cream)
	var cup := CylinderMesh.new()
	cup.top_radius = 0.5
	cup.bottom_radius = 0.62
	cup.height = 0.3
	cup.radial_segments = 18
	tank.add_mesh(turret, cup, Vector3(0.0, H + 0.17, 0.75), m.cream)
	var dome := SphereMesh.new()
	dome.radius = 0.5
	dome.height = 0.45
	dome.radial_segments = 18
	dome.rings = 6
	tank.add_mesh(turret, dome, Vector3(0.0, H + 0.33, 0.75), m.cream)
	for k in 5:
		var a := TAU * k / 5.0
		tank.add_box(turret, Vector3(0.12, 0.07, 0.05), Vector3(sin(a) * 0.55, H + 0.24, 0.75 + cos(a) * 0.55), m.glass)
	var per := CylinderMesh.new()
	per.top_radius = 0.1
	per.bottom_radius = 0.12
	per.height = 0.22
	tank.add_mesh(turret, per, Vector3(-0.95, H + 0.11, -0.9), m.dark)
	for side: float in [-1.0, 1.0]:
		var sn := Vector3(side, 0, 0)
		# Orange vents and a dark louvre box on each side, toward the rear.
		ModelKit.lbox(tank, turret, Vector3(0.32, 0.6, 1.2), Vector3(side * (w + 0.02), H * 0.5, 0.9), m.dark)
		for k in 4:
			tank.add_box(turret, Vector3(0.05, 0.36, 0.08), Vector3(side * (w + 0.19), H * 0.5, 0.5 + k * 0.26), m.vent)
		# Flame mark on the cheek.
		var fl := tank.add_box(turret, Vector3(0.03, 0.5, 0.22), Vector3(side * (w - 0.02), H * 0.6, -0.6), m.cream)
		fl.rotation.x = 0.45
		var fl2 := tank.add_box(turret, Vector3(0.03, 0.36, 0.14), Vector3(side * (w - 0.015), H * 0.55, -0.35), m.cream)
		fl2.rotation.x = 0.35
		ModelKit.decal(tank, turret, Vector3(side * (w - 0.02), H * 0.42, 0.0), sn, Vector2(0.9, 0.28), m.gsl, side)
		tank.add_box(turret, Vector3(0.04, 0.05, 2.6), Vector3(side * (w - 0.04), 0.15, 0.2), m.light)
	# Rear bustle rack.
	tank.add_box(turret, Vector3(2.4, 0.08, 0.08), Vector3(0, H * 0.75, hz + 0.25), m.metal)
	for k in 4:
		tank.add_box(turret, Vector3(0.07, 0.6, 0.07), Vector3(-1.05 + k * 0.7, H * 0.5, hz + 0.25), m.metal)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Dark mantlet block.
	tank.add_mesh(gun, MeshUtil.loft([_round(0.7, -0.55, 0.55, 0.2, 0.22), _round(0.7, -0.55, 0.55, -0.55, 0.22), _round(0.55, -0.42, 0.42, -0.85, 0.18)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.36, -0.85), ModelKit.octagon(0.32, -1.2)]), Vector3.ZERO, m.metal)
	# Thick tube in red-and-cream bands.
	var z := -1.2
	var seg := (L - 1.2 - 0.75) / 6.0
	for i in 6:
		var mat: Material = m.paint if i % 2 == 0 else m.cream
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.27, z), ModelKit.octagon(0.26, z - seg)]), Vector3.ZERO, mat)
		z -= seg
	# Heavy dark muzzle collar and bore.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.27, z), ModelKit.octagon(0.36, z - 0.08), ModelKit.octagon(0.36, -L + 0.06), ModelKit.octagon(0.33, -L)]), Vector3.ZERO, m.dark)
	var bore := CylinderMesh.new()
	bore.top_radius = 0.24
	bore.bottom_radius = 0.24
	bore.height = 0.02
	bore.radial_segments = 16
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))
