class_name TitanModel
extends RefCounted
## Titan "Superheavy", after Daniel's tank card (2026-12-18, looks only): the biggest, bulkiest
## hull in the game, a massive blocky slab of white / light-grey armour plates with grey panel
## seams, orange-yellow stripes and accent blocks, glowing light strips (team colour: cyan on
## blue), huge blocky track guards over very wide tracks, a tall faceted turret with orange cheek
## blocks and two antennas, and a huge octagonal gun with an orange muzzle ring round a big
## octagonal bore. On each side a huge slab wall rides along the hull as an armoured skirt; for
## Hold the Line it swings out round its front hinge (the rear end out, about 36 deg) and its
## upper half slides up, so the two walls stand like wings off the front corners, covering the
## flanks and front quarters (pose_walls, animated by the AbilityKit).
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.95). The turret node sits at
## (0, 1.95, turret_offset_z).

const TEX_PAINT := preload("res://textures/tanks/paint_titan.jpg") ## light worn plate (metal.jpg brightened)
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl.png")

const ROOF := 1.95
const TRACK_X := 1.95
const TRACK_W := 1.25
const WHEEL_R := 0.52
const WHEEL_Y := 0.56
const WHITE := Color(0.9, 0.9, 0.88)
const GREY := Color(0.42, 0.44, 0.47)
const DARK := Color(0.12, 0.125, 0.135)
const ORANGE := Color(1.0, 0.64, 0.1)
const CYAN := Color(0.3, 0.95, 1.0)
const TRACK_LOOP := [
	Vector2(-3.55, 0.05), Vector2(3.55, 0.05), Vector2(4.1, 0.32), Vector2(4.28, 0.76),
	Vector2(4.05, 1.18), Vector2(-4.0, 1.2), Vector2(-4.28, 0.78), Vector2(-4.06, 0.32),
]

## Walls (Hold the Line). Wall-local: hinge at the origin, the slab runs back along +Z.
const WALL_LEN := 5.7
const WALL_T := 0.5
const WALL_LOW := Vector2(0.22, 1.72) ## lower slab, y from..to
const WALL_UP_H := 1.45 ## upper slab height
const WALL_UP_RISE := 1.32 ## how far the upper slab slides up when deployed
const WALL_STOW := Vector3(2.86, 0.0, -3.05) ## hinge, stowed (x for the right side)
const WALL_OUT := Vector3(3.05, 0.0, -3.7) ## hinge, deployed
const WALL_YAW := 36.0 ## deg the rear end swings out
## Armour box in wall space (deployed): covers both slabs.
const WALL_BOX := Vector3(0.62, 2.95, 5.7)
const WALL_BOX_AT := Vector3(0.0, 1.66, 2.85)


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.white = ModelKit.tex_mat(TEX_PAINT, 0.45, 0.62, 0.05)
	m.white.albedo_color = WHITE
	m.white.normal_enabled = true
	m.white.normal_texture = TEX_NORMAL
	m.white.normal_scale = 0.55
	m.grey = ModelKit.tex_mat(TEX_PAINT, 0.7, 0.58, 0.2)
	m.grey.albedo_color = GREY
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.0, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.065), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.36, 0.36, 0.34), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(DARK, 0.0, 0.6, 0.45)
	m.orange = MeshUtil.material(ORANGE, 0.0, 0.5, 0.15) # paint: stripes and accent blocks
	m.team = MeshUtil.material(Color(0.12, 0.3, 0.78) if team == 0 else Color(0.74, 0.12, 0.09), 0.0, 0.5, 0.3)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.amber = MeshUtil.material(Color(1.0, 0.72, 0.25), 2.2, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_walls(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	return {"body": m.white, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.orange}


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## Chamfered block section: flat bottom, cut top corners (the card's faceted plates).
static func _cham(w: float, y0: float, y1: float, z: float, c := 0.3, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([
		Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1 - c), Vector2(x0 + w - c, y1),
		Vector2(x0 - w + c, y1), Vector2(x0 - w, y1 - c),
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
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.15, d.length() + 0.08), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		for k in 22:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.08, 0.18), Vector3(x, 0.0, -3.5 + k * 0.335), m.metal)
		for k in 7:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -3.15 + k * 1.05), WHEEL_R, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.78, -3.98), 0.38, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.78, 3.98), 0.42, side, m, TRACK_W)


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.25, 0.6, 1.2, -4.3), _rect(1.3, 0.42, 1.35, -3.7),
		_rect(1.3, 0.42, 1.35, 3.9), _rect(1.25, 0.55, 1.35, 4.3),
	]), Vector3.ZERO, m.grey)
	# Main upper hull: a huge chamfered slab, wedge nose.
	tank.add_mesh(hull, MeshUtil.loft([
		_cham(2.3, 1.05, 1.42, -4.42, 0.12),
		_cham(2.5, 1.1, 1.8, -3.7, 0.28),
		_cham(2.52, 1.12, ROOF, -2.65, 0.4),
		_cham(2.52, 1.12, ROOF, 3.8, 0.4),
		_cham(2.4, 1.15, 1.75, 4.35, 0.3),
	]), Vector3.ZERO, m.white)
	# Grey centre glacis panel with an orange accent block and two amber lamps under it.
	var gl := func(w: float, y: float, z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-w, y - 0.03), Vector2(w, y - 0.03), Vector2(w * 0.96, y + 0.04), Vector2(-w * 0.96, y + 0.04)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([gl.call(0.7, 1.45, -4.4), gl.call(0.95, 1.83, -3.68), gl.call(0.95, ROOF + 0.02, -2.62), gl.call(0.95, ROOF + 0.02, -1.6)]), Vector3.ZERO, m.grey)
	tank.add_mesh(hull, MeshUtil.loft([gl.call(0.42, 1.86, -3.6), gl.call(0.42, ROOF + 0.05, -2.62), gl.call(0.42, ROOF + 0.05, -2.2)]), Vector3.ZERO, m.orange)
	for sx: float in [-0.5, 0.5]:
		tank.add_box(hull, Vector3(0.36, 0.14, 0.06), Vector3(sx, 1.2, -4.36), m.amber)
		tank.add_box(hull, Vector3(0.2, 0.36, 0.2), Vector3(sx * 1.9, 0.95, -4.25), m.orange) # tow blocks
	for side: float in [-1.0, 1.0]:
		var sn := Vector3(side, 0, 0)
		# Slanted light strip on each front corner (the card's cyan "eyes").
		var ls := tank.add_box(hull, Vector3(1.05, 0.09, 0.05), Vector3(side * 1.6, 1.55, -4.03), m.light)
		ls.rotation = Vector3(-0.62, 0, -side * 0.22)
		tank.add_box(hull, Vector3(1.2, 0.36, 0.08), Vector3(side * 1.62, 1.5, -3.98), m.dark).rotation.x = -0.62
		# Huge blocky front track guards jutting ahead of the hull.
		tank.add_mesh(hull, MeshUtil.loft([
			_cham(0.72, 0.62, 1.15, -4.62, 0.16, side * TRACK_X), _cham(0.74, 0.55, 1.5, -4.2, 0.22, side * TRACK_X),
			_cham(0.74, 0.55, 1.55, -3.0, 0.22, side * TRACK_X),
		]), Vector3.ZERO, m.white)
		for k in 3:
			tank.add_box(hull, Vector3(1.5, 0.05, 0.06), Vector3(side * TRACK_X, 0.78 + k * 0.22, -4.6 + k * 0.08), m.dark)
		tank.add_box(hull, Vector3(0.36, 0.2, 0.06), Vector3(side * (TRACK_X - 0.3), 1.32, -4.47), m.orange)
		# Big glowing strip on each track guard's sloped top (the card's cyan "eyes").
		var eye := tank.add_box(hull, Vector3(1.0, 0.05, 0.16), Vector3(side * TRACK_X, 1.33, -4.03), m.light)
		eye.rotation = Vector3(-0.72, side * 0.18, 0)
		var eyeb := tank.add_box(hull, Vector3(1.16, 0.04, 0.3), Vector3(side * TRACK_X, 1.31, -4.03), m.dark)
		eyeb.rotation = Vector3(-0.72, side * 0.18, 0)
		# Rear guards.
		tank.add_mesh(hull, MeshUtil.loft([
			_cham(0.72, 0.6, 1.5, 3.2, 0.2, side * TRACK_X), _cham(0.72, 0.6, 1.5, 4.25, 0.2, side * TRACK_X),
			_cham(0.66, 0.7, 1.3, 4.55, 0.16, side * TRACK_X),
		]), Vector3.ZERO, m.grey)
		tank.add_box(hull, Vector3(0.28, 0.1, 0.05), Vector3(side * 1.75, 1.42, 4.57), m.tail)
		# Deck: raised side boxes with orange slashes and a light strip along the edge.
		ModelKit.lbox(tank, hull, Vector3(0.9, 0.3, 4.2), Vector3(side * 2.0, ROOF + 0.12, 0.9), m.white)
		for k in 2:
			var sl := tank.add_box(hull, Vector3(0.92, 0.04, 0.3), Vector3(side * 2.0, ROOF + 0.28, 1.6 + k * 0.6), m.orange)
			sl.rotation.y = side * 0.5
		tank.add_box(hull, Vector3(0.06, 0.06, 3.8), Vector3(side * 2.47, ROOF + 0.12, 0.9), m.light)
		# Hull side under the deck edge: grey seam band, orange diagonal, GSL.
		tank.add_box(hull, Vector3(0.04, 0.1, 7.2), Vector3(side * 2.53, 1.62, 0.0), m.dark)
		ModelKit.decal(tank, hull, Vector3(side * 2.53, 1.82, 2.6), sn, Vector2(1.1, 0.34), m.gsl, side)
	# Driver's hatch and vision blocks, rear grille, exhausts.
	tank.add_box(hull, Vector3(0.7, 0.12, 0.5), Vector3(0, ROOF + 0.07, -1.95), m.grey)
	for k in 3:
		tank.add_box(hull, Vector3(0.16, 0.09, 0.05), Vector3(-0.22 + k * 0.22, ROOF + 0.12, -2.22), m.glass)
	for k in 6:
		tank.add_box(hull, Vector3(2.2, 0.05, 0.12), Vector3(0, ROOF + 0.02, 2.75 + k * 0.24), m.dark)
	for sx: float in [-0.75, 0.75]:
		tank.add_box(hull, Vector3(0.55, 0.28, 0.12), Vector3(sx, 1.35, 4.36), m.metal)


# ---------------------------------------------------------------- walls (Hold the Line)

## Two wall wings, each its own moving part (extra_parts): a lower slab that doubles as the side
## skirt and an upper slab that slides up out of it.
static func _walls(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var walls: Array = []
	for side: float in [-1.0, 1.0]:
		var w := Node3D.new()
		w.name = "Wall" + ("R" if side > 0.0 else "L")
		hull.add_child(w)
		tank.extra_parts.append(w)
		var up := Node3D.new()
		up.name = "Up"
		w.add_child(up)
		tank.extra_parts.append(up)
		var o := side * 0.02 # outer face offset
		# Lower slab: white with chamfered ends, dark rim, an orange diagonal and a light strip.
		var lo := WALL_LOW
		tank.add_mesh(w, MeshUtil.loft([
			_cham(WALL_T * 0.5, lo.x + 0.1, lo.y - 0.05, 0.0, 0.08),
			_cham(WALL_T * 0.5, lo.x, lo.y, 0.25, 0.1),
			_cham(WALL_T * 0.5, lo.x, lo.y, WALL_LEN - 0.25, 0.1),
			_cham(WALL_T * 0.5, lo.x + 0.1, lo.y - 0.05, WALL_LEN, 0.08),
		]), Vector3.ZERO, m.white)
		tank.add_box(w, Vector3(WALL_T + 0.06, 0.12, WALL_LEN - 0.1), Vector3(0, lo.x + 0.05, WALL_LEN * 0.5), m.grey)
		for k in 2:
			var st := tank.add_box(w, Vector3(0.04, 0.26, 1.5), Vector3(side * (WALL_T * 0.5 + 0.02), 0.95 - k * 0.05, 2.4 + k * 0.5), m.orange)
			st.rotation.x = 0.55
		tank.add_box(w, Vector3(0.04, 0.07, 1.6), Vector3(side * (WALL_T * 0.5 + 0.025), 0.48, 1.4), m.light)
		tank.add_box(w, Vector3(0.05, 0.06, WALL_LEN - 0.6), Vector3(side * (WALL_T * 0.5 + 0.02), lo.y - 0.14, WALL_LEN * 0.5), m.team)
		# Front end cap: a thick grey post with an orange block (the hinge side).
		ModelKit.lbox(tank, w, Vector3(WALL_T + 0.18, lo.y - lo.x + 0.1, 0.4), Vector3(0, (lo.x + lo.y) * 0.5, 0.1), m.grey)
		tank.add_box(w, Vector3(WALL_T + 0.22, 0.3, 0.44), Vector3(0, lo.y - 0.35, 0.1), m.orange)
		# Upper slab (slides up): white, a tall vertical light strip in a dark frame near the rear
		# end, orange slash, chamfered top corners.
		var uy := lo.y - WALL_UP_H + 0.05 # stowed: tucked down inside the lower slab's height
		var ut := WALL_T * 0.8
		tank.add_mesh(up, MeshUtil.loft([
			_cham(ut * 0.5, uy, uy + WALL_UP_H - 0.1, 0.18, 0.1),
			_cham(ut * 0.5, uy, uy + WALL_UP_H, 0.5, 0.12),
			_cham(ut * 0.5, uy, uy + WALL_UP_H, WALL_LEN - 0.5, 0.12),
			_cham(ut * 0.5, uy, uy + WALL_UP_H - 0.1, WALL_LEN - 0.18, 0.1),
		]), Vector3.ZERO, m.white)
		tank.add_box(up, Vector3(0.05, WALL_UP_H - 0.35, 0.38), Vector3(side * (ut * 0.5 + 0.01), uy + WALL_UP_H * 0.5, WALL_LEN - 0.9), m.dark)
		tank.add_box(up, Vector3(0.05, WALL_UP_H - 0.6, 0.14), Vector3(side * (ut * 0.5 + 0.03), uy + WALL_UP_H * 0.5, WALL_LEN - 0.9), m.light)
		tank.add_box(up, Vector3(0.05, WALL_UP_H - 0.35, 0.38), Vector3(side * (ut * 0.5 + 0.01), uy + WALL_UP_H * 0.5, 0.95), m.dark)
		tank.add_box(up, Vector3(0.05, WALL_UP_H - 0.6, 0.14), Vector3(side * (ut * 0.5 + 0.03), uy + WALL_UP_H * 0.5, 0.95), m.light)
		var us := tank.add_box(up, Vector3(0.04, 0.3, 1.9), Vector3(side * (ut * 0.5 + 0.02), uy + WALL_UP_H * 0.55, 2.9), m.orange)
		us.rotation.x = 0.5
		tank.add_box(up, Vector3(ut + 0.04, 0.1, WALL_LEN - 0.5), Vector3(0, uy + WALL_UP_H - 0.02, WALL_LEN * 0.5), m.grey)
		# Orange corner caps on the top ends, a grey edge post at the rear end.
		for zz: float in [0.45, WALL_LEN - 0.45]:
			ModelKit.lbox(tank, up, Vector3(ut + 0.06, 0.32, 0.55), Vector3(0, uy + WALL_UP_H - 0.12, zz), m.orange)
		ModelKit.lbox(tank, up, Vector3(ut + 0.1, WALL_UP_H - 0.3, 0.3), Vector3(0, uy + (WALL_UP_H - 0.3) * 0.5, WALL_LEN - 0.12), m.grey)
		# Inner face: grey bracing so the back of the wall reads from the driver's seat.
		for k in 4:
			tank.add_box(up, Vector3(0.08, WALL_UP_H - 0.2, 0.14), Vector3(-side * (ut * 0.5 + 0.03), uy + WALL_UP_H * 0.5, 0.8 + k * 1.35), m.grey)
		# Armour (absorbs whatever lands on it), off until the wall is out.
		var a := ArmorZone.new()
		a.name = "Armor_wall"
		a.zone_name = "wall"
		a.thickness = 9999.0
		a.absorbs = true
		a.tank = tank
		a.collision_layer = 0
		a.collision_mask = 0
		a.monitoring = false
		a.monitorable = false
		a.position = WALL_BOX_AT
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = WALL_BOX
		cs.shape = bs
		a.add_child(cs)
		w.add_child(a)
		tank.armor_rids.append(a.get_rid())
		# Physical blocker on the tank's own body (a CharacterBody3D only collides with its direct
		# CollisionShape3D children), posed with the wall, off until the wall is out.
		var body := CollisionShape3D.new()
		body.name = "WallBody" + ("R" if side > 0.0 else "L")
		var bb := BoxShape3D.new()
		bb.size = Vector3(0.45, 2.3, WALL_LEN - 0.3)
		body.shape = bb
		body.disabled = true
		tank.add_child(body)
		walls.append({"node": w, "up": up, "side": side, "zone": a, "body": body})
	tank.set_meta("titan_walls", walls)
	pose_walls(tank, 0.0)


## Walls from stowed (0: lower slab flush along the hull side as a skirt, upper slab tucked
## down) to deployed (1: swung out round the front hinge, rear end out WALL_YAW, upper slab up).
## First half swings, second half raises. The armour and the physical blocker come on past 0.55.
static func pose_walls(tank: Tank, t: float) -> void:
	var walls: Array = tank.get_meta("titan_walls", [])
	var f := clampf(t, 0.0, 1.0)
	var swing := clampf(f / 0.6, 0.0, 1.0)
	swing = swing * swing * (3.0 - 2.0 * swing)
	var rise := clampf((f - 0.4) / 0.6, 0.0, 1.0)
	rise = rise * rise * (3.0 - 2.0 * rise)
	var solid := f >= 0.55
	for e in walls:
		var w: Node3D = e.node
		if not is_instance_valid(w):
			continue
		var side: float = e.side
		var at := Vector3(side * lerpf(WALL_STOW.x, WALL_OUT.x, swing), 0.0, lerpf(WALL_STOW.z, WALL_OUT.z, swing))
		w.transform = Transform3D(Basis(Vector3.UP, side * deg_to_rad(WALL_YAW) * swing), at)
		(e.up as Node3D).position = Vector3(0, WALL_UP_RISE * rise, 0)
		var z: ArmorZone = e.zone
		z.collision_layer = Tank.LAYER_ARMOR if solid else 0
		var body: CollisionShape3D = e.body
		body.transform = w.transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.45, WALL_LEN * 0.5))
		body.disabled = not (f >= 0.98)


## The walls' armour is up (shells landing on it are absorbed).
static func walls_solid(tank: Tank) -> bool:
	for e in tank.get_meta("titan_walls", []):
		if is_instance_valid(e.zone) and (e.zone as ArmorZone).collision_layer != 0:
			return true
	return false


## Where the walls are, in world space (tests, fx): the centre of each deployed slab.
static func wall_centers(tank: Tank) -> Array:
	var out: Array = []
	for e in tank.get_meta("titan_walls", []):
		var w: Node3D = e.node
		if is_instance_valid(w):
			out.append(w.global_transform * WALL_BOX_AT)
	return out


# ---------------------------------------------------------------- turret

static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	var hz := ts.z * 0.5
	var w := ts.x * 0.5
	# Tall faceted turret: front face raked back, chamfered top edges, a long bustle.
	tank.add_mesh(turret, MeshUtil.loft([
		_cham(w - 0.45, 0.05, H * 0.72, -hz, 0.22),
		_cham(w - 0.1, 0.0, H, -hz + 0.85, 0.42),
		_cham(w, 0.0, H, -0.3, 0.45),
		_cham(w, 0.0, H, hz - 0.7, 0.45),
		_cham(w - 0.25, 0.1, H - 0.12, hz, 0.35),
	]), Vector3.ZERO, m.white)
	# Grey roof plate and an orange crown block.
	tank.add_mesh(turret, MeshUtil.loft([
		_cham(w - 0.65, H - 0.02, H + 0.12, -hz + 0.95, 0.1),
		_cham(w - 0.65, H - 0.02, H + 0.12, hz - 0.8, 0.1),
	]), Vector3.ZERO, m.grey)
	ModelKit.lbox(tank, turret, Vector3(1.1, 0.16, 0.9), Vector3(0, H + 0.18, -0.5), m.orange)
	# Light slot across the turret face above the mantlet.
	var ts2 := tank.add_box(turret, Vector3(1.3, 0.09, 0.05), Vector3(0, H * 0.82, -hz + 0.35), m.light)
	ts2.rotation.x = -0.5
	# Commander's sight block with a light slot, two antennas at the back.
	ModelKit.lbox(tank, turret, Vector3(0.9, 0.42, 0.7), Vector3(-0.75, H + 0.3, 0.6), m.grey)
	tank.add_box(turret, Vector3(0.6, 0.1, 0.04), Vector3(-0.75, H + 0.36, 0.24), m.light)
	for sx: float in [-0.55, -0.25]:
		var ant := CylinderMesh.new()
		ant.top_radius = 0.025
		ant.bottom_radius = 0.045
		ant.height = 1.7
		ant.radial_segments = 6
		tank.add_mesh(turret, ant, Vector3(sx + 1.3, H + 0.95, hz - 0.55), m.dark)
		tank.add_box(turret, Vector3(0.18, 0.14, 0.18), Vector3(sx + 1.3, H + 0.1, hz - 0.55), m.grey)
	for side: float in [-1.0, 1.0]:
		var sn := Vector3(side, 0, 0)
		# Orange cheek armour blocks on the front corners, grey side packs, light strip.
		tank.add_mesh(turret, MeshUtil.loft([
			_cham(0.38, 0.12, H * 0.8, -hz + 0.1, 0.15, side * (w - 0.55)),
			_cham(0.42, 0.08, H * 0.92, -hz + 0.9, 0.18, side * (w - 0.35)),
			_cham(0.42, 0.08, H * 0.92, -hz + 1.5, 0.18, side * (w - 0.35)),
		]), Vector3.ZERO, m.orange)
		ModelKit.lbox(tank, turret, Vector3(0.34, H * 0.62, 1.7), Vector3(side * (w + 0.12), H * 0.45, 0.55), m.grey)
		for k in 3:
			tank.add_box(turret, Vector3(0.05, H * 0.5, 0.05), Vector3(side * (w + 0.3), H * 0.45, -0.1 + k * 0.6), m.dark)
		tank.add_box(turret, Vector3(0.05, 0.08, 1.2), Vector3(side * (w + 0.3), H * 0.8, 0.55), m.light)
		var fs := tank.add_box(turret, Vector3(0.9, 0.08, 0.05), Vector3(side * (w - 0.6), H * 0.66, -hz + 0.42), m.light)
		fs.rotation = Vector3(-0.45, 0, side * 0.12)
		ModelKit.decal(tank, turret, Vector3(side * (w - 0.01), H * 0.4, hz - 0.85), sn, Vector2(0.9, 0.28), m.gsl, side)
		for kk in 2:
			var tsl := tank.add_box(turret, Vector3(0.04, 0.24, 0.9), Vector3(side * (w + 0.005), H * 0.62 - kk * 0.32, 1.6 + kk * 0.1), m.orange)
			tsl.rotation.x = 0.6
	# Rear stowage rack.
	tank.add_box(turret, Vector3(2.6, 0.08, 0.08), Vector3(0, H * 0.75, hz + 0.25), m.metal)
	for k in 4:
		tank.add_box(turret, Vector3(0.07, 0.6, 0.07), Vector3(-1.1 + k * 0.73, H * 0.5, hz + 0.25), m.metal)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Heavy grey mantlet block with an orange band.
	tank.add_mesh(gun, MeshUtil.loft([_cham(0.82, -0.62, 0.62, 0.25, 0.25), _cham(0.82, -0.62, 0.62, -0.6, 0.25), _cham(0.66, -0.5, 0.5, -0.95, 0.2)]), Vector3.ZERO, m.grey)
	tank.add_box(gun, Vector3(1.7, 0.16, 0.2), Vector3(0, 0.3, -0.55), m.orange)
	# Big octagonal tube: grey sleeve, white middle with a light strip, grey to the muzzle.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.5, -0.95), ModelKit.octagon(0.46, -1.9)]), Vector3.ZERO, m.grey)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.4, -1.9), ModelKit.octagon(0.38, -L + 1.3)]), Vector3.ZERO, m.white)
	tank.add_box(gun, Vector3(0.05, 0.08, 0.9), Vector3(0.39, 0.0, -2.6), m.light)
	tank.add_box(gun, Vector3(0.05, 0.08, 0.9), Vector3(-0.39, 0.0, -2.6), m.light)
	# Huge octagonal muzzle block, orange ring at the mouth, big octagonal bore.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.42, -L + 1.3), ModelKit.octagon(0.62, -L + 1.15), ModelKit.octagon(0.62, -L + 0.3)]), Vector3.ZERO, m.grey)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.66, -L + 0.3), ModelKit.octagon(0.66, -L)]), Vector3.ZERO, m.orange)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.4, -L - 0.005), ModelKit.octagon(0.4, -L + 0.02)]), Vector3.ZERO, m.bore)
