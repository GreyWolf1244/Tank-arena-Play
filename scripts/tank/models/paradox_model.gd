class_name ParadoxModel
extends RefCounted
## Paradox "Temporal" (Mythic), looks after Daniel's card (2026-12-15): a sleek, angular medium
## tank in white/light-grey and purple armour plates on dark grey tracks. Cyan light strips
## everywhere: slanted headlights in the two big front fender blocks, bands on the long barrel and
## its blocky muzzle, rings on the "time drums". A big cyan-ringed circular time drum on each hull
## side over the rear half of the tracks, and a bigger drum ring across the rear of the turret.
## An hourglass emblem on each turret side, small yellow accents (turret and glacis lines, the
## sight mark), an antenna and two short roof spikes. Number 11 on the rear of the side skirts
## (Hark's pick: nobody else wears it as a player number, and it reads like a pause sign).
##
## The drums carry the Rewind look: ParadoxModel.set_charge() brightens the drum rings while a
## timestamp is set (meta "paradox_glow": the ring material, shared by every ring on this tank).
##
## Tank-local: +Y up, -Z forward, +X right, ground at y = 0 (hull roof at 1.55). The turret node
## sits at (0, 1.55, turret_offset_z).

const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl_white.png")
const TEX_HOURGLASS := preload("res://textures/tanks/emblem_hourglass.png")

const ROOF := 1.55
const TRACK_X := 1.56
const TRACK_W := 0.8
const WHEEL_R := 0.38
const WHEEL_Y := 0.42
const WHITE := Color(0.84, 0.85, 0.88)
const PURPLE := Color(0.2, 0.12, 0.44)
const CYAN := Color(0.25, 0.95, 1.0)
const YELLOW := Color(0.98, 0.76, 0.14)
const RING_E := 2.6 ## drum ring emission, idle
const RING_E_SET := 5.5 ## while a timestamp is set
const TRACK_LOOP := [
	Vector2(-3.3, 0.05), Vector2(3.25, 0.05), Vector2(3.62, 0.28), Vector2(3.74, 0.58),
	Vector2(3.55, 0.88), Vector2(-3.5, 0.9), Vector2(-3.84, 0.6), Vector2(-3.64, 0.28),
]
const HULL_DRUM := Vector3(2.02, 0.98, 1.15) ## |x| of the drum's inner face, y, z of its centre
const HULL_DRUM_R := 0.78
const TURRET_DRUM := Vector3(0.0, 0.84, 1.85) ## turret space
const TURRET_DRUM_R := 0.74


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.white = MeshUtil.material(WHITE, 0.0, 0.5, 0.12)
	m.white.normal_enabled = true
	m.white.normal_texture = TEX_NORMAL
	m.white.normal_scale = 0.6
	m.white.uv1_triplanar = true
	m.white.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.purple = MeshUtil.material(PURPLE, 0.0, 0.78, 0.0)
	m.purple.metallic_specular = 0.25 # the sky's specular turned flat purple roofs lavender
	m.purple.normal_enabled = true
	m.purple.normal_texture = TEX_NORMAL
	m.purple.normal_scale = 0.6
	m.purple.uv1_triplanar = true
	m.purple.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.grey = MeshUtil.material(Color(0.5, 0.51, 0.55), 0.0, 0.5, 0.3) # light-grey inserts
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.metal.albedo_color = Color(0.36, 0.36, 0.4)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.2, 0.85, 0.3)
	m.track.albedo_color = Color(0.62, 0.62, 0.66)
	m.wheel = MeshUtil.material(Color(0.1, 0.1, 0.11), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.3, 0.3, 0.33), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(Color(0.13, 0.13, 0.15), 0.0, 0.5, 0.4) # dark grey
	m.char = MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.55, 0.4)
	m.yellow = MeshUtil.material(YELLOW, 0.6, 0.4, 0.1)
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.cyan = MeshUtil.material(CYAN, 3.0, 0.2, 0.0) # light strips (always emissive: own material)
	m.ring = MeshUtil.material(CYAN, RING_E, 0.2, 0.0) # drum rings (brighten with a timestamp)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.03, 0.04, 0.07), 0.0, 0.08, 0.9)
	m.bore = MeshUtil.material(Color(0.012, 0.012, 0.012), 0.0, 0.9, 0.0)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.22, 0.14, 0.45)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.gsl.albedo_color = Color(1, 1, 1)
	m.hourglass = ModelKit.decal_mat(TEX_HOURGLASS)
	m.hourglass.albedo_color = Color(0.2, 0.12, 0.42)
	tank.set_meta("paradox_glow", m.ring)

	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.white, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.purple}


## Drum rings bright while a timestamp is set (`on`), back to idle when it's spent or gone.
static func set_charge(tank: Tank, on: bool) -> void:
	var mat: StandardMaterial3D = tank.get_meta("paradox_glow", null)
	if mat != null:
		mat.emission_energy_multiplier = RING_E_SET if on else RING_E


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## A solid between two side planes x0 .. x1 through the (z, y) outline `pts` (convex).
static func _xloft(tank: Tank, parent: Node3D, x0: float, x1: float, pts: Array, mat: Material) -> void:
	var ring := func(xx: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p: Vector2 in pts:
			out.append(Vector3(xx, p.y, p.x))
		return out
	tank.add_mesh(parent, MeshUtil.loft([ring.call(x0), ring.call(x1)]), Vector3.ZERO, mat)


static func _cyl(r: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _torus(r: float, thick: float, seg := 28) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = seg
	t.ring_segments = 6
	return t


## An n-gon ring in the YZ plane at x (for the drums: their axis runs along X).
static func _xgon(r: float, x: float, cy: float, cz: float, n := 16) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		var a := TAU * (i + 0.5) / n
		out.append(Vector3(x, cy + sin(a) * r, cz + cos(a) * r))
	return out


## A square-ish gun section ring at z (the blocky muzzle).
static func _sq(w: float, h: float, c: float, z: float) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([
		Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c),
		Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c),
	]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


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
		# Blocky links on the ground run (the card's chunky dark track).
		for k in 22:
			tank.add_box(hull, Vector3(TRACK_W + 0.05, 0.07, 0.16), Vector3(x, 0.0, -3.2 + k * 0.305), m.char)
		for k in 7:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.7 + k * 0.9), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, -3.55), 0.28, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.58, 3.45), 0.3, side, m, TRACK_W)
		for t in 10:
			var ang := TAU * t / 10.0
			var tooth := tank.add_box(hull, Vector3(TRACK_W * 0.5, 0.08, 0.08), Vector3(x, 0.58 + sin(ang) * 0.32, 3.45 + cos(ang) * 0.32), m.metal)
			tooth.rotation.x = ang


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.12, 0.6, 0.98, -3.9), _rect(1.16, 0.4, 0.98, -3.45),
		_rect(1.16, 0.4, 0.98, 3.4), _rect(1.12, 0.5, 0.98, 3.76),
	]), Vector3.ZERO, m.dark)
	# Central upper hull: long low glacis, flat deck, chamfered top edges.
	var sec := func(w: float, yb: float, yt: float, z: float, c: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w, yb), Vector2(w, yb), Vector2(w, yt - c), Vector2(w - c * 1.6, yt),
			Vector2(-(w - c * 1.6), yt), Vector2(-w, yt - c),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(1.05, 0.92, 1.0, -3.92, 0.03),
		sec.call(1.1, 0.92, 1.12, -3.7, 0.05),
		sec.call(1.12, 0.92, ROOF - 0.04, -2.0, 0.08),
		sec.call(1.12, 0.92, ROOF, -1.6, 0.1),
		sec.call(1.12, 0.92, ROOF, 3.5, 0.1),
		sec.call(1.08, 0.94, 1.36, 3.8, 0.08),
	]), Vector3.ZERO, m.white)
	# Purple centre plate on the glacis (the card's purple stripe down the nose) with a yellow lip.
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(0.62, 1.0, 1.06, -3.86, 0.02), sec.call(0.66, 1.4, 1.47, -2.3, 0.03), sec.call(0.62, 1.5, 1.58, -1.75, 0.03),
	]), Vector3(0, 0.02, 0), m.purple)
	tank.add_box(hull, Vector3(0.5, 0.04, 0.06), Vector3(0, 1.1, -3.62), m.yellow)
	for side: float in [-1.0, 1.0]:
		var fx := side * 1.56 # over the track
		# The big angular front fender blocks: a pointed white pod over each track, sloped face with
		# a slanted cyan headlight slit in a dark visor, a dark lip below (the card's front).
		_xloft(tank, hull, fx - 0.48, fx + 0.48, [
			Vector2(-3.98, 0.92), Vector2(-4.06, 1.08), Vector2(-3.72, 1.42), Vector2(-2.7, 1.62),
			Vector2(-1.4, 1.62), Vector2(-1.2, 0.92),
		], m.white)
		# Purple upper cheek plate on the fender.
		_xloft(tank, hull, fx - 0.44, fx + 0.44, [
			Vector2(-3.4, 1.53), Vector2(-2.72, 1.66), Vector2(-1.6, 1.66), Vector2(-1.75, 1.5),
		], m.purple)
		# Headlight visor and slit on the sloped face.
		var vis := tank.add_box(hull, Vector3(0.82, 0.2, 0.05), Vector3(fx, 1.2, -3.93), m.char)
		vis.rotation.x = -0.55
		var lt := tank.add_box(hull, Vector3(0.62, 0.075, 0.03), Vector3(fx + side * 0.04, 1.2, -3.965), m.cyan)
		lt.rotation = Vector3(-0.55, 0, side * -0.18)
		tank.add_box(hull, Vector3(0.9, 0.08, 0.16), Vector3(fx, 0.92, -3.94), m.dark)
		# Side skirts: a long white armour plate over the track, a purple panel in the middle, a
		# dark lower lip, and an arch cut round the time drum.
		var sx := side * 2.0
		var xin := sx - side * 0.12
		_xloft(tank, hull, xin, sx + side * 0.02, [
			Vector2(-1.25, 0.92), Vector2(0.25, 0.92), Vector2(0.25, 1.62), Vector2(-1.25, 1.62),
		], m.white)
		_xloft(tank, hull, xin, sx + side * 0.03, [
			Vector2(-1.05, 1.0), Vector2(0.15, 1.0), Vector2(0.15, 1.42), Vector2(-0.85, 1.42),
		], m.purple)
		_xloft(tank, hull, xin, sx + side * 0.02, [
			Vector2(2.05, 0.92), Vector2(3.55, 0.92), Vector2(3.72, 1.3), Vector2(3.55, 1.55), Vector2(2.05, 1.6),
		], m.white)
		_xloft(tank, hull, xin, sx + side * 0.03, [
			Vector2(2.3, 1.0), Vector2(3.4, 1.0), Vector2(3.5, 1.26), Vector2(2.3, 1.34),
		], m.purple)
		# Arch over the drum (white), with a purple cap.
		_xloft(tank, hull, xin, sx + side * 0.04, [
			Vector2(0.15, 1.62), Vector2(0.3, 1.78), Vector2(2.0, 1.78), Vector2(2.15, 1.6), Vector2(1.15, 1.68),
		], m.white)
		tank.add_box(hull, Vector3(0.14, 0.06, 6.8), Vector3(sx + side * 0.0, 0.9, 0.0), m.dark)
		# Yellow accent dash and the team band along the skirt top.
		tank.add_box(hull, Vector3(0.03, 0.04, 0.42), Vector3(sx + side * 0.04, 1.5, -0.4), m.yellow)
		tank.add_box(hull, Vector3(0.05, 0.04, 1.4), Vector3(sx + side * 0.03, 1.6, 2.8), m.team)
		tank.add_box(hull, Vector3(0.04, 0.045, 0.7), Vector3(sx + side * 0.04, 1.14, -0.8), m.light)
		# Number 11 on the rear skirt panel.
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.035, 1.17, 2.85), Vector3(side, 0, 0), Vector2(0.44, 0.44), m.number, side)
		_hull_drum(tank, hull, m, side)
		# Rear: tail lights, mud flaps.
		tank.add_box(hull, Vector3(0.24, 0.08, 0.05), Vector3(side * 1.75, 1.3, 3.82), m.tail)
		tank.add_box(hull, Vector3(0.78, 0.32, 0.05), Vector3(side * TRACK_X, 0.6, 3.82), m.wheel)
	# Driver's hatch with periscopes, dark engine grilles on a purple engine deck, rear plate.
	tank.add_box(hull, Vector3(0.7, 0.06, 0.5), Vector3(0, ROOF + 0.01, -1.85), m.dark)
	for k in 3:
		tank.add_box(hull, Vector3(0.14, 0.07, 0.05), Vector3(-0.2 + k * 0.2, ROOF + 0.06, -2.1), m.glass)
	ModelKit.lbox(tank, hull, Vector3(2.0, 0.04, 1.3), Vector3(0, ROOF + 0.02, 2.95), m.purple)
	for k in 5:
		tank.add_box(hull, Vector3(1.6, 0.03, 0.08), Vector3(0, ROOF + 0.05, 2.5 + k * 0.2), m.char)
	for sx2: float in [-0.6, 0.6]:
		tank.add_box(hull, Vector3(0.5, 0.18, 0.08), Vector3(sx2, 1.2, 3.84), m.metal)
	tank.add_box(hull, Vector3(1.2, 0.05, 0.04), Vector3(0, 1.42, 3.83), m.cyan)


## The big time drum on a hull side (axis along X): a dark housing ring, a cyan glowing ring on its
## outer face, a dark inner disc with a grey hub and spokes, a thin second cyan ring inside.
static func _hull_drum(tank: Tank, hull: Node3D, m: Dictionary, side: float) -> void:
	var x0 := side * (HULL_DRUM.x - 0.1)
	var x1 := side * (HULL_DRUM.x + 0.2)
	var cy := HULL_DRUM.y
	var cz := HULL_DRUM.z
	var r := HULL_DRUM_R
	tank.add_mesh(hull, MeshUtil.loft([_xgon(r, x0, cy, cz, 20), _xgon(r, x1, cy, cz, 20), _xgon(r - 0.08, x1 + side * 0.04, cy, cz, 20)]), Vector3.ZERO, m.dark)
	var face := x1 + side * 0.045
	tank.add_mesh(hull, _torus(r - 0.16, 0.05, 32), Vector3(face, cy, cz), m.ring, Vector3(0, 0, PI * 0.5))
	tank.add_mesh(hull, MeshUtil.loft([_xgon(r - 0.24, face - side * 0.02, cy, cz, 20), _xgon(r - 0.24, face + side * 0.01, cy, cz, 20)]), Vector3.ZERO, m.char)
	tank.add_mesh(hull, _torus(r - 0.42, 0.02, 24), Vector3(face + side * 0.015, cy, cz), m.ring, Vector3(0, 0, PI * 0.5))
	tank.add_mesh(hull, _cyl(0.14, 0.12, 12), Vector3(face + side * 0.03, cy, cz), m.grey, Vector3(0, 0, PI * 0.5))
	for k in 6:
		var a := TAU * k / 6.0
		var sp := tank.add_box(hull, Vector3(0.03, 0.05, 0.3), Vector3(face + side * 0.02, cy + sin(a) * 0.3, cz + cos(a) * 0.3), m.dark)
		sp.rotation.x = -a
	# White collar round the drum where it meets the skirt (top half).
	tank.add_mesh(hull, MeshUtil.loft([_xgon(r + 0.06, x0, cy, cz, 20), _xgon(r + 0.06, x0 + side * 0.16, cy, cz, 20)]), Vector3.ZERO, m.grey)


# ---------------------------------------------------------------- turret

## Angular turret outline at height y (turret space): a pointed-ish nose with a flat gun face,
## long sides that taper in at the rear, top edges bevelled. Stays inside the armour profile
## (front face sloped back 0.45 m per metre of height).
static func _outline(ts: Vector3, y: float, inset := 0.0) -> PackedVector3Array:
	var hz := ts.z * 0.5
	var bev := 0.14 * clampf((y - 0.6) / (ts.y - 0.6), 0.0, 1.0)
	var w := ts.x * 0.5 - 0.04 - inset - bev
	var zf := -hz + 0.45 * y + 0.06 + inset + bev * 0.5
	var zr := hz - 0.45 - inset - bev * 0.4
	var face := 0.62 - bev * 0.5
	var pts := PackedVector2Array([
		Vector2(-face, zf), Vector2(face, zf), Vector2(w, zf + 0.85),
		Vector2(w, zr - 0.3), Vector2(w - 0.35, zr), Vector2(-w + 0.35, zr), Vector2(-w, zr - 0.3),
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
	# Lower turret band in purple, upper body white.
	tank.add_mesh(turret, MeshUtil.loft([_outline(ts, 0.0, 0.1), _outline(ts, 0.08), _outline(ts, 0.42)]), Vector3.ZERO, m.purple)
	tank.add_mesh(turret, MeshUtil.loft([_outline(ts, 0.42), _outline(ts, 0.6), _outline(ts, H)]), Vector3.ZERO, m.white)
	var collar := _cyl(1.2, 0.1, 24)
	collar.bottom_radius = 1.26
	tank.add_mesh(turret, collar, Vector3(0, 0.02, 0.0), m.dark)
	# Purple angled cheek plates on the front corners (the card's purple wedge by the mantlet).
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var x0 := side * 0.66
		var x1 := side * (ts.x * 0.5 - 0.02)
		pts.append(Vector3(x0, 0.43, -hz + 0.28))
		pts.append(Vector3(x1, 0.43, -hz + 0.28 + 0.85))
		pts.append(Vector3(x1, H - 0.08, -hz + 0.7 + 0.85))
		pts.append(Vector3(x0, H - 0.04, -hz + 0.5))
		var pts2 := PackedVector3Array()
		for p in pts:
			pts2.append(p + Vector3(0, 0, 0) + (Vector3(side, 0, -0.5).normalized() * 0.06))
		tank.add_mesh(turret, MeshUtil.loft([pts, pts2]), Vector3.ZERO, m.purple)
	# Mantlet block behind the gun.
	tank.add_mesh(turret, MeshUtil.loft([
		_rect(0.5, 0.1, 0.82, -hz + 0.45), _rect(0.5, 0.1, 0.82, -hz + 0.25), _rect(0.44, 0.14, 0.78, -hz + 0.18),
	]), Vector3.ZERO, m.dark)
	var sx := ts.x * 0.5 - 0.04
	for side: float in [-1.0, 1.0]:
		var x := side * sx
		# Hourglass emblem on the white flank, a yellow dash under it and a long yellow line.
		ModelKit.decal(tank, turret, Vector3(x + side * 0.012, 0.66, 0.1), Vector3(side, 0, 0), Vector2(0.42, 0.42), m.hourglass, side)
		tank.add_box(turret, Vector3(0.03, 0.035, 1.1), Vector3(x + side * 0.01, 0.48, -0.15), m.yellow)
		tank.add_box(turret, Vector3(0.03, 0.035, 0.3), Vector3(x + side * 0.01, 0.8, -0.95), m.yellow)
		# Cyan strip low on the rear flank, team strip on the rear.
		tank.add_box(turret, Vector3(0.03, 0.045, 0.55), Vector3(x + side * 0.01, 0.3, 0.75), m.cyan)
		tank.add_box(turret, Vector3(0.04, 0.04, 0.5), Vector3(side * (sx - 0.35), 0.06, hz - 0.5), m.light)
		# Short roof spikes up front and smoke boxes.
		ModelKit.lbox(tank, turret, Vector3(0.24, 0.16, 0.42), Vector3(side * 0.95, H + 0.06, -0.95), m.purple)
		var spike := _cyl(0.0, 0.34, 6)
		spike.bottom_radius = 0.05
		tank.add_mesh(turret, spike, Vector3(side * 0.95, H + 0.3, -0.95), m.dark)
	# Gunner's sight on the roof front: dark block with glass, a yellow "1" mark beside it.
	ModelKit.lbox(tank, turret, Vector3(0.62, 0.26, 0.5), Vector3(0.0, H + 0.13, -0.9), m.white)
	tank.add_box(turret, Vector3(0.48, 0.14, 0.03), Vector3(0.0, H + 0.15, -1.16), m.glass)
	tank.add_box(turret, Vector3(0.1, 0.05, 0.03), Vector3(-0.12, H + 0.16, -1.18), m.cyan)
	tank.add_box(turret, Vector3(0.1, 0.05, 0.03), Vector3(0.12, H + 0.16, -1.18), m.cyan)
	tank.add_box(turret, Vector3(0.05, 0.2, 0.03), Vector3(0.42, H - 0.12, -1.23), m.yellow)
	tank.add_box(turret, Vector3(0.05, 0.05, 0.03), Vector3(0.5, H - 0.07, -1.24), m.yellow)
	tank.add_box(turret, Vector3(0.05, 0.05, 0.03), Vector3(0.5, H - 0.17, -1.24), m.yellow)
	# Hatches on the roof.
	var hatch := _cyl(0.26, 0.06, 14)
	hatch.bottom_radius = 0.28
	tank.add_mesh(turret, hatch, Vector3(-0.5, H + 0.03, -0.1), m.grey)
	tank.add_mesh(turret, hatch, Vector3(0.5, H + 0.03, 0.2), m.grey)
	_turret_drum(tank, turret, m)
	# Antenna on the rear right, by the drum.
	tank.add_box(turret, Vector3(0.12, 0.1, 0.12), Vector3(0.95, H + 0.05, 1.05), m.dark)
	var rod := _cyl(0.012, 2.2, 4)
	rod.bottom_radius = 0.025
	tank.add_mesh(turret, rod, Vector3(0.95, H + 1.15, 1.05), m.char)


## The turret's rear drum: a big disc across the back (axis along X) in a dark frame, a cyan
## ring on each face and a grey core, rising above the roof like the card's rear ring.
static func _turret_drum(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var c := TURRET_DRUM
	var r := TURRET_DRUM_R
	var hw := 0.44
	# Cradle under the drum, tied into the turret rear.
	ModelKit.lbox(tank, turret, Vector3(1.5, 0.4, 0.9), Vector3(0, 0.22, c.z - 0.2), m.purple)
	tank.add_mesh(turret, MeshUtil.loft([_xgon(r, -hw, c.y, c.z, 24), _xgon(r, hw, c.y, c.z, 24)]), Vector3.ZERO, m.dark)
	for side: float in [-1.0, 1.0]:
		var fx := side * (hw + 0.005)
		tank.add_mesh(turret, MeshUtil.loft([_xgon(r + 0.04, fx, c.y, c.z, 24), _xgon(r + 0.04, fx + side * 0.06, c.y, c.z, 24)]), Vector3.ZERO, m.white)
		var face := fx + side * 0.065
		tank.add_mesh(turret, _torus(r - 0.14, 0.045, 32), Vector3(face, c.y, c.z), m.ring, Vector3(0, 0, PI * 0.5))
		tank.add_mesh(turret, MeshUtil.loft([_xgon(r - 0.22, face - side * 0.01, c.y, c.z, 20), _xgon(r - 0.22, face + side * 0.015, c.y, c.z, 20)]), Vector3.ZERO, m.char)
		tank.add_mesh(turret, _cyl(0.2, 0.1, 12), Vector3(face + side * 0.02, c.y, c.z), m.grey, Vector3(0, 0, PI * 0.5))
		tank.add_mesh(turret, _torus(0.34, 0.018, 24), Vector3(face + side * 0.02, c.y, c.z), m.ring, Vector3(0, 0, PI * 0.5))
	# Segment ribs round the drum's tread and a cyan band over its top.
	for k in 12:
		var a := TAU * k / 12.0
		var rib := tank.add_box(turret, Vector3(hw * 2.0 - 0.1, 0.05, 0.12), Vector3(0, c.y + sin(a) * (r + 0.01), c.z + cos(a) * (r + 0.01)), m.char)
		rib.rotation.x = -a + PI * 0.5
	var band := tank.add_box(turret, Vector3(0.9, 0.03, 0.16), Vector3(0, c.y + r + 0.03, c.z), m.cyan)
	band.rotation.x = 0.0


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Chamfered gun shield.
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.42, 0.3, 0.1, 0.2), _sq(0.42, 0.3, 0.1, -0.4), _sq(0.34, 0.25, 0.08, -0.6)]), Vector3.ZERO, m.white)
	tank.add_box(gun, Vector3(0.12, 0.1, 0.16), Vector3(0.3, 0.16, -0.5), m.dark) # coax
	# From the shield out (the card): a dark sleeve, a white collar with a cyan band, the long dark
	# tube, a white mid sleeve with a cyan band, then the blocky white muzzle with cyan slits.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.21, -0.55), ModelKit.octagon(0.21, -1.0)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.24, 0.24, 0.07, -0.95), _sq(0.24, 0.24, 0.07, -1.75)]), Vector3.ZERO, m.white)
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.248, 0.248, 0.07, -1.25), _sq(0.248, 0.248, 0.07, -1.45)]), Vector3.ZERO, m.cyan)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.15, -1.7), ModelKit.octagon(0.14, -L + 0.9)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.2, 0.2, 0.06, -2.9), _sq(0.2, 0.2, 0.06, -3.55)]), Vector3.ZERO, m.white)
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.207, 0.207, 0.06, -3.13), _sq(0.207, 0.207, 0.06, -3.32)]), Vector3.ZERO, m.cyan)
	# Blocky muzzle.
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.24, 0.22, 0.06, -L + 0.95), _sq(0.27, 0.25, 0.06, -L + 0.85), _sq(0.27, 0.25, 0.06, -L + 0.05), _sq(0.25, 0.23, 0.06, -L)]), Vector3.ZERO, m.white)
	for side: float in [-1.0, 1.0]:
		tank.add_box(gun, Vector3(0.02, 0.09, 0.4), Vector3(side * 0.275, 0.0, -L + 0.45), m.cyan)
	tank.add_box(gun, Vector3(0.3, 0.02, 0.4), Vector3(0, 0.255, -L + 0.45), m.cyan)
	tank.add_mesh(gun, MeshUtil.loft([_sq(0.13, 0.13, 0.03, -L - 0.005), _sq(0.13, 0.13, 0.03, -L + 0.5)]), Vector3.ZERO, m.bore)
	tank.add_box(gun, Vector3(0.56, 0.05, 0.06), Vector3(0, 0.0, -L + 0.75), m.dark)
