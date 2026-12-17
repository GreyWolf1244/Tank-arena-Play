class_name ScatterModel
extends RefCounted
## Scatter "Suppressor", looks after Daniel's reference card (2026-12-09): a big modern MBT in
## black, white and yellow-gold angular camo (camo_scatter.jpg), 07 on the hull side, GSL on the
## turret sides. A very fat, short octagonal shotgun barrel with yellow bands and a huge square
## bore. A long boxy turret with chamfered cheeks, a sensor block with blue lights and a whip
## antenna on the roof. Blue running-light strips on raised blocks at both front corners, six
## road wheels a side with the track open below a thick side sponson, tow shackles up front.
##
## Power Play door (Hark's design for "Hit the nail on the head"): a side door in the right of
## the turret bustle ("ScatterDoor", hinged along its top edge) swings up and a 2x2 rocket pod
## ("ScatterPod") slides out of the opening on a rail; each rocket ("ScatterRocket0..3", own
## nodes so each can hide when it launches) leaves its tube straight up. ScatterModel.pose()
## drives all of it from the kit's timeline.
##
## Tank-local: +Y up, -Z forward, +X right, ground at y = 0 (hull roof at 1.6). The turret node
## sits at (0, 1.6, turret_offset_z); its outline stays inside the armour profile Tank builds
## from turret_size (front face sloped back by 0.45 m per metre of height).

const TEX_CAMO := preload("res://textures/tanks/camo_scatter.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")

const ROOF := 1.6
## Where on the camo tile the tank sits (picked so the flanks get the card's black/white mix and
## not a big gold patch).
static var CAMO_OFFSET := Vector3(0.6, 0.4, 0.25)
const TRACK_X := 1.62
const TRACK_W := 0.82
const WHEEL_R := 0.42
const WHEEL_Y := 0.46
const GOLD := Color(0.9, 0.62, 0.08)
const BLUE := Color(0.22, 0.6, 1.0)
const TRACK_LOOP := [
	Vector2(-3.35, 0.05), Vector2(3.3, 0.05), Vector2(3.7, 0.28), Vector2(3.84, 0.6),
	Vector2(3.62, 0.92), Vector2(-3.56, 0.94), Vector2(-3.92, 0.62), Vector2(-3.7, 0.28),
]
## The rocket door, turret space: hinge line (top edge) and the pod's closed / open spots.
const DOOR_SIDE := 1.0 ## right side of the turret
const DOOR_Z := 1.45 ## centre of the door along the turret
const DOOR_LEN := 1.1
const DOOR_TOP := 0.97
const DOOR_BOTTOM := 0.2
const DOOR_OPEN_ANGLE := 2.6 ## rad, swung up and over (~150 deg) so the rockets clear it
const POD_IN := Vector3(0.86, 0.0, DOOR_Z)
const POD_OUT := Vector3(2.08, 0.16, DOOR_Z)
const POD_TOP := 0.6 ## tube mouths, pod space
const TUBES := [Vector2(-0.15, -0.24), Vector2(0.15, -0.24), Vector2(-0.15, 0.24), Vector2(0.15, 0.24)] ## (x, z), pod space


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.camo = ModelKit.tex_mat(TEX_CAMO, 0.13, 0.74, 0.0) # matt: specular washed the black blue
	m.camo.uv1_offset = CAMO_OFFSET
	m.camo.normal_enabled = true
	m.camo.normal_texture = TEX_NORMAL
	m.camo.normal_scale = 0.9
	m.camo.albedo_color = Color(0.98, 0.98, 0.98) # neutral: a warm tint turned the white cream next to the gold
	m.camo.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.4, 0.4, 0.43)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.045, 0.045, 0.05), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.28, 0.28, 0.3), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.05, 0.05, 0.058), 0.0, 0.5, 0.45)
	m.char = MeshUtil.material(Color(0.12, 0.12, 0.13), 0.0, 0.55, 0.4)
	m.paint = MeshUtil.material(GOLD, 0.0, 0.5, 0.2) # yellow-gold bands and trims
	m.white = MeshUtil.material(Color(0.82, 0.82, 0.8), 0.0, 0.6, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.blue = MeshUtil.material(BLUE, 2.6, 0.2, 0.0) # running lights, sensor eyes
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.03, 0.04, 0.07), 0.0, 0.08, 0.9)
	m.bore = MeshUtil.material(Color(0.012, 0.012, 0.012), 0.0, 0.9, 0.0)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.95, 0.95, 0.97)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.gsl.albedo_color = Color(1, 1, 1)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_door(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.camo, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.paint}


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## A chamfered rectangle ring (the octagonal look of the card's gun and mantlet).
static func _chamfer(w: float, h: float, c: float, z: float, y0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([
		Vector2(-w + c, y0 - h), Vector2(w - c, y0 - h), Vector2(w, y0 - h + c), Vector2(w, y0 + h - c),
		Vector2(w - c, y0 + h), Vector2(-w + c, y0 + h), Vector2(-w, y0 + h - c), Vector2(-w, y0 - h + c),
	]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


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
		for k in 21:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.17), Vector3(x, 0.0, -3.2 + k * 0.32), m.char)
		for k in 9:
			tank.add_box(hull, Vector3(TRACK_W + 0.04, 0.05, 0.14), Vector3(x, 0.98, -3.1 + k * 0.78), m.char)
		# Six big road wheels, idler up front, drive sprocket at the rear, return rollers.
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.6 + k * 1.04), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.62, -3.62), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, 3.54), 0.32, side, m, TRACK_W)
		for t in 11:
			var ang := TAU * t / 11.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.09, 0.09), Vector3(x, 0.6 + sin(ang) * 0.34, 3.54 + cos(ang) * 0.34), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks; the lower front plate rakes back under the nose.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.16, 0.62, 1.0, -3.95), _rect(1.2, 0.42, 1.0, -3.5),
		_rect(1.2, 0.42, 1.0, 3.5), _rect(1.16, 0.52, 1.0, 3.84),
	]), Vector3.ZERO, m.camo)
	# Upper hull: wide and boxy, a long glacis, a flat deck and chamfered top corners.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c), Vector2(w - c * 1.4, yt),
			Vector2(-(w - c * 1.4), yt), Vector2(-w, yt - c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.98, 0.94, 1.1, -4.02, 0.05),
		sec.call(2.08, 0.94, 1.22, -3.76, 0.07),
		sec.call(2.1, 0.94, 1.46, -2.95, 0.09),
		sec.call(2.1, 0.94, ROOF, -2.3, 0.1),
		sec.call(2.1, 0.94, ROOF, 3.62, 0.1),
		sec.call(2.05, 0.96, 1.44, 3.92, 0.08),
	]), Vector3.ZERO, m.camo)
	# Raised armour plates either side of the driver on the glacis.
	for side: float in [-1.0, 1.0]:
		tank.add_mesh(hull, MeshUtil.loft([
			sec.call(0.46, 1.1, 1.18, -3.72, 0.04), sec.call(0.46, 1.38, 1.5, -2.9, 0.05), sec.call(0.46, 1.54, ROOF + 0.06, -2.38, 0.05),
		]), Vector3(side * 0.92, 0, 0), m.camo)
	for side: float in [-1.0, 1.0]:
		var sx := side * 2.1
		# Thick side sponson armour over the track (the card's big "07" panel): one long angled
		# plate with a dark lower lip and a white panel insert near the front.
		_side_plate(tank, hull, sx, side, [Vector2(-3.0, 1.02), Vector2(3.3, 1.02), Vector2(3.3, 1.5), Vector2(-2.6, 1.5)], m.camo, 0.1)
		tank.add_box(hull, Vector3(0.18, 0.08, 6.3), Vector3(sx + side * 0.06, 1.0, 0.15), m.dark)
		_side_plate(tank, hull, sx + side * 0.1, side, [Vector2(-2.5, 1.08), Vector2(-1.6, 1.08), Vector2(-1.6, 1.44), Vector2(-2.3, 1.44)], m.white, 0.02)
		for k in 6:
			tank.add_box(hull, Vector3(0.04, 0.05, 0.05), Vector3(sx + side * 0.115, 1.38, -2.2 + k * 1.04), m.hub)
		# Team band along the sponson top, team light strip on the rear flank.
		tank.add_box(hull, Vector3(0.05, 0.05, 6.4), Vector3(sx + side * 0.1, 1.53, 0.2), m.team)
		tank.add_box(hull, Vector3(0.04, 0.045, 0.9), Vector3(sx + side * 0.11, 1.12, 2.8), m.light)
		# 07 on the hull side, a little behind the middle (the card), white on a black panel.
		_side_plate(tank, hull, sx + side * 0.1, side, [Vector2(0.4, 1.04), Vector2(1.3, 1.04), Vector2(1.3, 1.48), Vector2(0.48, 1.48)], m.dark, 0.012)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.105, 1.24, 0.85), Vector3(side, 0, 0), Vector2(0.56, 0.56), m.number, side)
		# Front corner blocks on the fenders with two blue running-light strips each (the card).
		var hx := side * 1.6
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.48, 0.98, 1.3, -3.2, hx), _rect(0.48, 0.98, 1.3, -3.85, hx), _rect(0.44, 1.0, 1.24, -3.98, hx),
		]), Vector3.ZERO, m.camo)
		tank.add_box(hull, Vector3(0.66, 0.06, 0.04), Vector3(hx, 1.17, -3.99), m.blue)
		tank.add_box(hull, Vector3(0.66, 0.06, 0.04), Vector3(hx, 1.07, -3.99), m.blue)
		tank.add_box(hull, Vector3(0.72, 0.2, 0.03), Vector3(hx, 1.12, -3.975), m.dark)
		# Low front corners over the idlers.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.42, 0.42, 0.92, -3.7, side * TRACK_X), _rect(0.42, 0.44, 0.92, -3.92, side * TRACK_X), _rect(0.36, 0.56, 0.88, -4.0, side * TRACK_X),
		]), Vector3.ZERO, m.dark)
		# Tow shackles on the lower front plate: a bracket and a D-ring hanging off it.
		var tx := side * 0.78
		tank.add_box(hull, Vector3(0.2, 0.16, 0.12), Vector3(tx, 0.78, -3.99), m.metal)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.075
		ring.outer_radius = 0.13
		ring.rings = 14
		ring.ring_segments = 6
		tank.add_mesh(hull, ring, Vector3(tx, 0.62, -4.06), m.hub, Vector3(0, 0, PI * 0.5))
		tank.add_box(hull, Vector3(0.24, 0.04, 0.04), Vector3(tx, 0.74, -4.07), m.hub)
		# Stowage boxes on the rear deck, tail lights, mud flaps, grab rails.
		ModelKit.lbox(tank, hull, Vector3(0.36, 0.22, 1.0), Vector3(side * 1.84, ROOF + 0.11, 3.15), m.camo)
		tank.add_box(hull, Vector3(0.24, 0.08, 0.05), Vector3(side * 1.8, 1.3, 3.93), m.tail)
		tank.add_box(hull, Vector3(0.8, 0.34, 0.05), Vector3(side * TRACK_X, 0.62, 3.9), m.wheel)
		tank.add_box(hull, Vector3(0.05, 0.05, 1.0), Vector3(side * 1.95, ROOF + 0.03, -1.7), m.metal)
	# Gold trim along the glacis lip, driver's hatch and periscopes.
	tank.add_box(hull, Vector3(1.1, 0.05, 0.08), Vector3(0, 1.3, -3.25), m.paint)
	tank.add_box(hull, Vector3(0.8, 0.07, 0.56), Vector3(0, ROOF + 0.03, -2.0), m.metal)
	for k in 3:
		tank.add_box(hull, Vector3(0.16, 0.08, 0.05), Vector3(-0.22 + k * 0.22, ROOF + 0.08, -2.3), m.glass)
	# Engine deck: grilles; rear plate with exhausts and a tow pintle.
	for k in 6:
		tank.add_box(hull, Vector3(2.1, 0.03, 0.09), Vector3(0, ROOF + 0.015, 2.95 + k * 0.12), m.wheel)
	for sx2: float in [-0.7, 0.7]:
		tank.add_box(hull, Vector3(0.6, 0.22, 0.1), Vector3(sx2, 1.25, 3.94), m.metal)
		tank.add_box(hull, Vector3(0.44, 0.1, 0.04), Vector3(sx2, 1.25, 4.0), m.wheel)
	tank.add_box(hull, Vector3(0.3, 0.14, 0.14), Vector3(0, 0.82, 3.92), m.metal)


# ---------------------------------------------------------------- turret

## Long boxy turret outline at height y (turret space): a flat gun face, short chamfered cheeks,
## long straight flanks and a chamfered bustle. The front follows the armour slope; the top
## edges bevel in.
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var bev := 0.12 * clampf((y - 0.8) / (ts.y - 0.8), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.02 - inset - bev
	var zf := -hz + 0.45 * y + 0.05 + inset + bev * 0.6
	var zr := hz - 0.05 - inset - bev * 0.5
	var face := 0.95 - bev
	var pts := PackedVector2Array([
		Vector2(-face, zf), Vector2(face, zf), Vector2(w, zf + 0.62),
		Vector2(w, zr - 0.25), Vector2(w - 0.25, zr), Vector2(-w + 0.25, zr), Vector2(-w, zr - 0.25),
		Vector2(-w, zf + 0.62),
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
	var collar := _cyl(1.3, 0.1, 24)
	collar.bottom_radius = 1.36
	tank.add_mesh(turret, collar, Vector3(0, 0.02, -0.1), m.metal)
	# Mantlet well behind the octagonal gun shield.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(0.7, 0.08, 1.02, -hz + 0.34), _rect(0.7, 0.08, 1.02, -hz + 0.2), _rect(0.64, 0.12, 0.98, -hz + 0.14),
	]), Vector3.ZERO, m.dark)
	var sx := ts.x * 0.5 - 0.02
	for side: float in [-1.0, 1.0]:
		var x := side * sx
		# Add-on armour panel on each flank with GSL over it (the card). The right side's rear
		# panel is the rocket door, so the panel stops short of it there.
		_side_plate(tank, turret, x, side, [Vector2(-1.35, 0.12), Vector2(0.62, 0.12), Vector2(0.62, 0.9), Vector2(-1.15, 0.9)], m.camo, 0.06)
		_side_plate(tank, turret, x + side * 0.06, side, [Vector2(-1.35, 0.12), Vector2(0.62, 0.12), Vector2(0.62, 0.17), Vector2(-1.3, 0.17)], m.paint, 0.02)
		ModelKit.decal(tank, turret, Vector3(x + side * 0.065, 0.55, -0.4), Vector3(side, 0, 0), Vector2(1.5, 0.47), m.gsl, side)
		if side < 0.0:
			# Left bustle: stowage bin (the right one is the door).
			ModelKit.lbox(tank, turret, Vector3(0.28, 0.5, 1.2), Vector3(x - 0.13, 0.5, 1.45), m.camo)
			tank.add_box(turret, Vector3(0.3, 0.05, 1.22), Vector3(x - 0.13, 0.77, 1.45), m.paint)
		# Smoke dischargers on the cheeks.
		ModelKit.lbox(tank, turret, Vector3(0.3, 0.2, 0.46), Vector3(side * 1.16, H + 0.05, -1.3), m.dark)
		for k in 4:
			var tube := _cyl(0.05, 0.26, 8)
			tube.bottom_radius = 0.06
			tank.add_mesh(turret, tube, Vector3(side * (1.1 + (k % 2) * 0.11), H + 0.09 + (k / 2) * 0.09, -1.55), m.metal, Vector3(-1.2, side * 0.25, 0))
		# Blue light strip low on the cheeks, team strip at the rear.
		tank.add_box(turret, Vector3(0.04, 0.045, 0.45), Vector3(x + side * 0.07, 0.95, -1.15), m.blue)
		tank.add_box(turret, Vector3(0.04, 0.04, 0.9), Vector3(side * (sx - 0.15), 0.06, hz - 0.02), m.light)
	# Sensor block on the roof (the card): a dark base with two boxed heads, glass and blue eyes.
	ModelKit.lbox(tank, turret, Vector3(0.95, 0.22, 0.6), Vector3(0.05, H + 0.11, 0.35), m.dark)
	for hx: float in [-0.26, 0.32]:
		ModelKit.lbox(tank, turret, Vector3(0.36, 0.32, 0.46), Vector3(hx, H + 0.38, 0.3), m.char)
		tank.add_box(turret, Vector3(0.3, 0.16, 0.03), Vector3(hx, H + 0.4, 0.06), m.glass)
		tank.add_box(turret, Vector3(0.08, 0.07, 0.03), Vector3(hx - 0.08, H + 0.42, 0.045), m.blue)
		tank.add_box(turret, Vector3(0.08, 0.07, 0.03), Vector3(hx + 0.08, H + 0.42, 0.045), m.blue)
		ModelKit.lbox(tank, turret, Vector3(0.38, 0.04, 0.48), Vector3(hx, H + 0.56, 0.3), m.camo)
	# Gunner's sight front right, hatches, antenna on the rear left, bustle rail.
	ModelKit.lbox(tank, turret, Vector3(0.44, 0.3, 0.56), Vector3(0.75, H + 0.15, -1.0), m.camo)
	tank.add_box(turret, Vector3(0.34, 0.17, 0.03), Vector3(0.75, H + 0.16, -1.29), m.glass)
	var hatch := _cyl(0.3, 0.07, 14)
	hatch.bottom_radius = 0.32
	tank.add_mesh(turret, hatch, Vector3(-0.55, H + 0.035, -0.45), m.metal)
	tank.add_mesh(turret, hatch, Vector3(0.62, H + 0.035, 1.25), m.metal)
	tank.add_box(turret, Vector3(0.14, 0.1, 0.14), Vector3(-1.05, H + 0.05, 1.9), m.metal)
	tank.add_box(turret, Vector3(0.1, 0.2, 0.1), Vector3(-1.05, H + 0.18, 1.9), m.paint)
	var rod := _cyl(0.012, 2.4, 4)
	rod.bottom_radius = 0.026
	tank.add_mesh(turret, rod, Vector3(-1.05, H + 1.48, 1.9), m.wheel)
	tank.add_mesh(turret, _cyl(0.03, 0.16, 6), Vector3(-1.05, H + 2.72, 1.9), m.dark)
	tank.add_box(turret, Vector3(2.4, 0.06, 0.06), Vector3(0, H - 0.1, hz + 0.22), m.metal)
	for k in 4:
		tank.add_box(turret, Vector3(0.06, H - 0.35, 0.06), Vector3(-1.05 + k * 0.7, H * 0.5, hz + 0.22), m.metal)
	# Gold roof-edge trims and a white panel across the roof front (the card's banding).
	for side: float in [-1.0, 1.0]:
		tank.add_box(turret, Vector3(0.06, 0.04, 2.6), Vector3(side * (sx - 0.14), H + 0.02, 0.6), m.paint)
	tank.add_box(turret, Vector3(1.6, 0.03, 0.5), Vector3(0, H + 0.015, -1.45), m.white)


## The rocket door on the right of the bustle: a dark opening plate flush on the flank (only seen
## when the door swings up), the door itself on a hinge node, and the rocket pod on its slide.
static func _door(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var sx := tank.data.turret_size.x * 0.5 - 0.02
	var x := DOOR_SIDE * sx
	var z0 := DOOR_Z - DOOR_LEN * 0.5
	var z1 := DOOR_Z + DOOR_LEN * 0.5
	_side_plate(tank, turret, x, DOOR_SIDE, [Vector2(z0, DOOR_BOTTOM), Vector2(z1, DOOR_BOTTOM), Vector2(z1, DOOR_TOP), Vector2(z0, DOOR_TOP)], m.bore, 0.012)
	# Frame round the opening.
	tank.add_box(turret, Vector3(0.05, 0.06, DOOR_LEN + 0.12), Vector3(x + 0.03, DOOR_BOTTOM - 0.03, DOOR_Z), m.dark)
	tank.add_box(turret, Vector3(0.05, 0.06, DOOR_LEN + 0.12), Vector3(x + 0.03, DOOR_TOP + 0.03, DOOR_Z), m.metal)
	for zz: float in [z0 - 0.03, z1 + 0.03]:
		tank.add_box(turret, Vector3(0.05, DOOR_TOP - DOOR_BOTTOM + 0.12, 0.06), Vector3(x + 0.03, (DOOR_TOP + DOOR_BOTTOM) * 0.5, zz), m.dark)
	var door := Node3D.new()
	door.name = "ScatterDoor"
	turret.add_child(door)
	door.position = Vector3(x + 0.05, DOOR_TOP, DOOR_Z)
	tank.extra_parts.append(door)
	var dh := DOOR_TOP - DOOR_BOTTOM
	ModelKit.lbox(tank, door, Vector3(0.07, dh, DOOR_LEN), Vector3(0.035, -dh * 0.5, 0), m.camo)
	tank.add_box(door, Vector3(0.02, 0.08, DOOR_LEN - 0.1), Vector3(0.08, -dh + 0.08, 0), m.paint) # yellow warning edge
	tank.add_box(door, Vector3(0.02, 0.05, DOOR_LEN - 0.3), Vector3(0.08, -dh + 0.2, 0), m.dark)
	for hz2: float in [-0.35, 0.35]:
		tank.add_box(door, Vector3(0.05, 0.08, 0.14), Vector3(0.06, -0.04, hz2), m.metal) # hinges
	tank.add_mesh(door, _cyl(0.035, DOOR_LEN, 8), Vector3(0.02, 0.0, 0), m.metal, Vector3(PI * 0.5, 0, 0))
	# The pod: a dark box with four tubes on top and a slide arm reaching back into the turret.
	var pod := Node3D.new()
	pod.name = "ScatterPod"
	turret.add_child(pod)
	pod.position = POD_IN
	tank.extra_parts.append(pod)
	ModelKit.lbox(tank, pod, Vector3(0.58, POD_TOP, 0.96), Vector3(0, POD_TOP * 0.5, 0), m.dark)
	ModelKit.lbox(tank, pod, Vector3(0.62, 0.06, 1.0), Vector3(0, POD_TOP - 0.03, 0), m.paint)
	ModelKit.lbox(tank, pod, Vector3(0.9, 0.16, 0.3), Vector3(-0.7, 0.12, 0), m.metal) # slide arm
	for tb: Vector2 in TUBES:
		var tube := _cyl(0.11, 0.08, 10)
		tank.add_mesh(pod, tube, Vector3(tb.x, POD_TOP + 0.02, tb.y), m.char)
		tank.add_mesh(pod, _cyl(0.085, 0.02, 10), Vector3(tb.x, POD_TOP + 0.065, tb.y), m.bore)
	tank.add_box(pod, Vector3(0.03, 0.05, 0.8), Vector3(0.3, 0.2, 0), m.blue)
	var rockets: Array = []
	var r_body := MeshUtil.material(MissileModel.BODY, 0.0, 0.35, 0.6)
	var r_nose := MeshUtil.material(MissileModel.NOSE, 0.9, 0.2, 0.5)
	for i in TUBES.size():
		var tb: Vector2 = TUBES[i]
		var r := Node3D.new()
		r.name = "ScatterRocket%d" % i
		pod.add_child(r)
		r.position = Vector3(tb.x, POD_TOP, tb.y)
		tank.extra_parts.append(r)
		tank.add_mesh(r, _cyl(0.075, 0.36, 6), Vector3(0, 0.1, 0), r_body)
		var nose := _cyl(0.0, 0.2, 6)
		nose.bottom_radius = 0.075
		tank.add_mesh(r, nose, Vector3(0, 0.38, 0), r_nose)
		rockets.append(r)
	tank.set_meta("scatter_door", [door, pod, rockets])


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Octagonal gun shield in the mantlet.
	tank.add_mesh(gun, MeshUtil.loft([
		_chamfer(0.66, 0.4, 0.16, 0.18), _chamfer(0.66, 0.4, 0.16, -0.42), _chamfer(0.54, 0.34, 0.14, -0.62),
	]), Vector3.ZERO, m.camo)
	tank.add_box(gun, Vector3(0.16, 0.13, 0.2), Vector3(0.44, 0.22, -0.52), m.dark) # coax port
	# From the turret out (the card): a thick black sleeve, a yellow band, the black tube, a fat
	# yellow sleeve, then the huge black octagonal muzzle with its square bore.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.42, -0.6), ModelKit.octagon(0.42, -1.45), ModelKit.octagon(0.38, -1.52)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.44, -1.5), ModelKit.octagon(0.44, -1.82)]), Vector3.ZERO, m.paint)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.36, -1.8), ModelKit.octagon(0.35, -2.75)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.4, -2.72), ModelKit.octagon(0.46, -2.82), ModelKit.octagon(0.46, -3.4), ModelKit.octagon(0.42, -3.48)]), Vector3.ZERO, m.paint)
	for bz: float in [-2.95, -3.25]:
		tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.47, bz), ModelKit.octagon(0.47, bz - 0.04)]), Vector3.ZERO, m.char)
	tank.add_mesh(gun, MeshUtil.loft([
		ModelKit.octagon(0.42, -3.46), ModelKit.octagon(0.52, -3.56), ModelKit.octagon(0.52, -L + 0.08), ModelKit.octagon(0.49, -L),
	]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.53, -3.9), ModelKit.octagon(0.53, -3.96)]), Vector3.ZERO, m.char)
	# The big bore: an octagonal black well a little inside the mouth, and a dark lip.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.34, -L - 0.005), ModelKit.octagon(0.34, -L + 0.7)]), Vector3.ZERO, m.bore)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.5, -L - 0.01), ModelKit.octagon(0.37, -L - 0.01), ModelKit.octagon(0.34, -L + 0.06)]), Vector3.ZERO, m.metal)
	# Bolt heads round the muzzle.
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		tank.add_box(gun, Vector3(0.05, 0.05, 0.05), Vector3(cos(a) * 0.53, sin(a) * 0.53, -L + 0.3), m.hub)


# ---------------------------------------------------------------- Power Play door

## Poses the rocket door: `door` 0 shut .. 1 swung up, `pod` 0 inside .. 1 slid out, `shown` how
## many rockets still sit in their tubes (the first launched leaves tube 0).
static func pose(tank: Tank, door: float, pod: float, shown: int) -> void:
	var n: Array = tank.get_meta("scatter_door", [])
	if n.size() < 3 or not is_instance_valid(n[0]):
		return
	var d := clampf(door, 0.0, 1.0)
	d = d * d * (3.0 - 2.0 * d)
	(n[0] as Node3D).rotation = Vector3(0, 0, DOOR_SIDE * d * DOOR_OPEN_ANGLE)
	var p := clampf(pod, 0.0, 1.0)
	p = p * p * (3.0 - 2.0 * p)
	(n[1] as Node3D).position = POD_IN.lerp(POD_OUT, p)
	var rs: Array = n[2]
	for i in rs.size():
		if is_instance_valid(rs[i]):
			(rs[i] as Node3D).visible = i >= rs.size() - shown


## World position of rocket `i`'s tube mouth (where it launches from).
static func tube_mouth(tank: Tank, i: int) -> Vector3:
	var n: Array = tank.get_meta("scatter_door", [])
	if n.size() < 3 or not is_instance_valid(n[1]):
		return tank.turret.global_position + Vector3(0, 1.5, 0)
	var tb: Vector2 = TUBES[i % TUBES.size()]
	return (n[1] as Node3D).global_transform * Vector3(tb.x, POD_TOP + 0.2, tb.y)
