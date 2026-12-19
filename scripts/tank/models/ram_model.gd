class_name RamModel
extends RefCounted
## Ram "Heavy / Ramming", after Daniel's tank card (2026-12-19): a long, low, wedge-shaped hull
## in deep red armour plates with white diagonal stripes, ending in a sharp dark-steel ram prow
## (a plough) at the front with amber light strips along its edges; a small, low, angular turret
## set well back with a cyan-lit visor, an amber strip on top and a short gun; two thruster blocks
## on the rear deck with cyan-glowing slats; red-rimmed road wheels on dark tracks. The team
## shows in thin light strips along the fenders.
##
## Coming through: set_boost(tank, f) turns the thruster glow up, grows a cyan flame cone out of
## each nozzle and runs an exhaust trail (CPUParticles3D, mesh particles: no billboards).
##
## Tank-local: +Y up, -Z forward, ground at y = 0 (hull roof at 1.45). The turret node sits at
## (0, 1.45, turret_offset_z).

const TEX_PAINT := preload("res://textures/tanks/paint_ram.jpg")
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")

const ROOF := 1.45
const TRACK_X := 1.55
const TRACK_W := 0.86
const WHEEL_R := 0.42
const WHEEL_Y := 0.46
const AMBER := Color(1.0, 0.68, 0.14)
const CYAN := Color(0.3, 0.92, 1.0)
const STRIPE := Color(0.9, 0.88, 0.84)
const STEEL := Color(0.2, 0.2, 0.215)
const TIP_Z := -5.05 ## prow tip
const THRUSTER_X := 0.72
const THRUSTER_Z := 3.55
const TRACK_LOOP := [
	Vector2(-3.2, 0.05), Vector2(3.7, 0.05), Vector2(4.25, 0.3), Vector2(4.38, 0.6),
	Vector2(4.15, 0.9), Vector2(-3.3, 0.92), Vector2(-3.75, 0.62), Vector2(-3.6, 0.28),
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.red = ModelKit.tex_mat(TEX_PAINT, 0.35, 0.58, 0.25)
	m.red.normal_enabled = true
	m.red.normal_texture = TEX_NORMAL
	m.red.normal_scale = 0.7
	m.steel = ModelKit.tex_mat(TEX_METAL, 0.8, 0.45, 0.7)
	m.steel.albedo_color = Color(0.42, 0.42, 0.45)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.0, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.06, 0.06, 0.06), 0.0, 0.6, 0.5)
	m.metal = MeshUtil.material(Color(0.78, 0.1, 0.08), 0.6, 0.4, 0.3) # (ModelKit.wheel's dish: the red rim)
	m.hub = MeshUtil.material(Color(0.14, 0.14, 0.15), 0.0, 0.45, 0.7)
	m.stripe = MeshUtil.material(STRIPE, 0.0, 0.6, 0.1)
	m.dark = MeshUtil.material(Color(0.1, 0.1, 0.11), 0.0, 0.6, 0.45)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.2, 0.3, 0.0)
	m.amber = MeshUtil.material(AMBER, 3.0, 0.3, 0.0)
	m.visor = MeshUtil.material(CYAN, 2.6, 0.3, 0.0)
	m.thrust = MeshUtil.material(CYAN, 1.6, 0.3, 0.0) # thruster slats: set_boost turns it up
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_prow(tank, hull, m)
	_thrusters(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	tank.set_meta("ram_thrust_mat", m.thrust)
	return {"body": m.red, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.stripe}


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## Chamfered section: flat bottom, sides leaning in to a narrower flat top (the card's faceted
## plates).
static func _cham(w: float, yb: float, yt: float, z: float, top := 0.75) -> PackedVector3Array:
	var h := yt - yb
	return MeshUtil.ring(PackedVector2Array([
		Vector2(-w, yb), Vector2(w, yb), Vector2(w, yb + h * 0.45), Vector2(w * top, yt),
		Vector2(-w * top, yt), Vector2(-w, yb + h * 0.45),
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
			var mi := tank.add_box(hull, Vector3(TRACK_W, 0.13, d.length() + 0.08), Vector3(x, mid.y - inward.y, mid.x - inward.x), m.track)
			mi.rotation.x = -atan2(d.y, d.x)
		for k in 22:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.17), Vector3(x, 0.0, -3.1 + k * 0.33), m.steel)
		for k in 6:
			ModelKit.wheel(tank, hull, Vector3(x, WHEEL_Y, -2.55 + k * 1.2), WHEEL_R, side, m, TRACK_W)
			# dark centre inside the red rim
			var inner := CylinderMesh.new()
			inner.top_radius = WHEEL_R * 0.58
			inner.bottom_radius = WHEEL_R * 0.58
			inner.height = 0.06
			inner.radial_segments = 14
			tank.add_mesh(hull, inner, Vector3(x + side * TRACK_W * 0.39, WHEEL_Y, -2.55 + k * 1.2), m.wheel, Vector3(0, 0, PI * 0.5))
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, -3.42), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.6, 4.05), 0.34, side, m, TRACK_W)


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.05, 0.4, 0.95, -3.4), _rect(1.1, 0.32, 1.05, -2.8),
		_rect(1.1, 0.32, 1.05, 4.0), _rect(1.05, 0.45, 1.05, 4.4),
	]), Vector3.ZERO, m.red)
	# Main upper hull: long and low, a flat deck that slopes down into the prow.
	tank.add_mesh(hull, MeshUtil.loft([
		_cham(1.55, 0.95, 1.05, -3.3, 0.85),
		_cham(1.85, 0.92, 1.28, -2.4, 0.8),
		_cham(2.0, 0.9, ROOF, -1.0, 0.72),
		_cham(2.0, 0.9, ROOF, 3.8, 0.72),
		_cham(1.88, 0.95, ROOF - 0.08, 4.45, 0.7),
	]), Vector3.ZERO, m.red)
	# Raised centre spine running back from the prow (the card's faceted top plates).
	tank.add_mesh(hull, MeshUtil.loft([
		_cham(0.35, 1.0, 1.08, -3.2, 0.5), _cham(0.7, 1.15, 1.42, -2.2, 0.7),
		_cham(0.85, 1.3, ROOF + 0.12, -0.9, 0.75), _cham(0.85, 1.3, ROOF + 0.12, 0.0, 0.75),
	]), Vector3.ZERO, m.red)
	for side: float in [-1.0, 1.0]:
		var sx := side * 2.0
		# Angled fender plates over the tracks, a dark skirt edge and the team strip.
		tank.add_mesh(hull, MeshUtil.loft([
			_rect(0.3, 0.72, 1.0, -3.1, side * 1.85), _rect(0.32, 0.62, 1.12, -2.3, side * 1.93),
			_rect(0.32, 0.6, 1.14, 4.1, side * 1.93), _rect(0.3, 0.7, 1.08, 4.42, side * 1.9),
		]), Vector3.ZERO, m.red)
		ModelKit.lbox(tank, hull, Vector3(0.08, 0.12, 6.4), Vector3(sx + side * 0.27, 0.62, 0.9), m.dark)
		tank.add_box(hull, Vector3(0.04, 0.05, 5.6), Vector3(sx + side * 0.27, 0.72, 0.9), m.light)
		# White diagonal stripes on the flank (three, raked back) and on the deck.
		for k in 3:
			var st := tank.add_box(hull, Vector3(0.03, 0.62, 0.2), Vector3(sx + side * 0.255, 0.88, -0.6 + k * 0.38), m.stripe)
			st.rotation.x = -0.6
		for k in 2:
			var dk := tank.add_box(hull, Vector3(0.55, 0.025, 0.2), Vector3(side * 1.25, ROOF + 0.005, 0.4 + k * 0.4), m.stripe)
			dk.rotation.y = side * 0.75
		# Deck edge plates (facet lines) and rear lights.
		tank.add_box(hull, Vector3(0.05, 0.05, 4.6), Vector3(side * 1.48, ROOF + 0.02, 1.3), m.dark)
		tank.add_box(hull, Vector3(0.3, 0.1, 0.05), Vector3(side * 1.5, 1.2, 4.47), m.tail)
	# Rear plate, engine grille.
	tank.add_box(hull, Vector3(2.6, 0.32, 0.1), Vector3(0, 0.82, 4.48), m.dark)
	for k in 4:
		tank.add_box(hull, Vector3(2.2, 0.035, 0.12), Vector3(0, ROOF + 0.02, 2.0 + k * 0.24), m.dark)
	tank.add_box(hull, Vector3(0.5, 0.08, 0.36), Vector3(0, ROOF + 0.13, -1.5), m.steel)


## The ram prow: a dark-steel plough wedging out to a sharp point, with the red deck sliding
## down onto it and amber strips along its edges.
static func _prow(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var sec := func(w: float, yb: float, yt: float, z: float) -> PackedVector3Array:
		# a flattened diamond: sharp sides (the blade), a low ridge on top
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-w * 0.82, yb), Vector2(w * 0.82, yb), Vector2(w, (yb + yt) * 0.5),
			Vector2(w * 0.45, yt), Vector2(-w * 0.45, yt), Vector2(-w, (yb + yt) * 0.5),
		]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	tank.add_mesh(hull, MeshUtil.loft([
		sec.call(2.08, 0.28, 1.0, -2.6),
		sec.call(1.95, 0.24, 0.98, -3.2),
		sec.call(1.2, 0.24, 0.82, -4.1),
		sec.call(0.35, 0.28, 0.58, -4.8),
		sec.call(0.05, 0.36, 0.46, TIP_Z),
	]), Vector3.ZERO, m.steel)
	# Lower lip of the plough (darker, a step below the blade).
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.9, 0.12, 0.3, -2.8), _rect(1.4, 0.14, 0.3, -3.9), _rect(0.3, 0.2, 0.34, -4.85),
	]), Vector3.ZERO, m.dark)
	for side: float in [-1.0, 1.0]:
		# Amber strips along each edge of the prow top, and a slit low on the blade.
		var a := Vector3(side * 1.55, 0.94, -3.0)
		var b := Vector3(side * 0.42, 0.66, -4.65)
		var s := tank.add_box(hull, Vector3(0.07, 0.05, a.distance_to(b)), (a + b) * 0.5, m.amber)
		s.basis = Basis.looking_at(b - a, Vector3.UP)
		var c := Vector3(side * 1.85, 0.62, -3.05)
		var d := Vector3(side * 0.95, 0.5, -4.25)
		var s2 := tank.add_box(hull, Vector3(0.05, 0.06, c.distance_to(d) * 0.7), (c + d) * 0.5, m.amber)
		s2.basis = Basis.looking_at(d - c, Vector3.UP)
		# Red cheek plates over the prow's back corners (the deck folding down onto it).
		tank.add_mesh(hull, MeshUtil.loft([
			_cham(0.4, 0.95, 1.12, -3.5, 0.7), _cham(0.42, 0.95, 1.3, -2.6, 0.7),
		]), Vector3(side * 1.45, 0, 0), m.red)
	tank.add_box(hull, Vector3(0.9, 0.06, 0.05), Vector3(0, 1.08, -3.25), m.amber)


static func _thrusters(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	var flames: Array = []
	var trails: Array = []
	var nozzles: Array = []
	var flame_mat := PowerPlayFx._add_mat(Color(0.2, 0.75, 1.0), 0.55)
	var core_mat := PowerPlayFx._add_mat(Color(0.75, 0.97, 1.0), 0.6)
	for side: float in [-1.0, 1.0]:
		var x := side * THRUSTER_X
		var y := ROOF + 0.3
		# Angular thruster block on the rear deck with glowing cyan slats on its back.
		tank.add_mesh(hull, MeshUtil.loft([
			_cham(0.42, ROOF - 0.02, ROOF + 0.5, THRUSTER_Z - 0.75, 0.75),
			_cham(0.46, ROOF - 0.02, ROOF + 0.62, THRUSTER_Z, 0.78),
			_cham(0.46, ROOF - 0.02, ROOF + 0.62, THRUSTER_Z + 0.55, 0.78),
		]), Vector3(x, 0, 0), m.dark)
		tank.add_box(hull, Vector3(0.62, 0.05, 0.5), Vector3(x, ROOF + 0.635, THRUSTER_Z - 0.05), m.red)
		for k in 3:
			tank.add_box(hull, Vector3(0.62, 0.08, 0.04), Vector3(x, ROOF + 0.13 + k * 0.15, THRUSTER_Z + 0.57), m.thrust)
		# Cyan slats on the top (seen from the turret-side camera too, like the card).
		for k in 3:
			tank.add_box(hull, Vector3(0.5, 0.03, 0.06), Vector3(x, ROOF + 0.665, THRUSTER_Z - 0.22 + k * 0.14), m.thrust)
		var noz := Vector3(x, y, THRUSTER_Z + 0.6)
		nozzles.append(noz)
		# Flame cone (not merged: it scales with the boost).
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.3
		cone.height = 1.0
		cone.radial_segments = 10
		cone.rings = 1
		var fl := MeshInstance3D.new()
		fl.mesh = cone
		fl.material_override = flame_mat
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.rotation.x = PI * 0.5 # tip toward +Z (backwards)
		fl.position = noz + Vector3(0, 0, 0.5)
		fl.visible = false
		hull.add_child(fl)
		var core := MeshInstance3D.new()
		var cc := cone.duplicate() as CylinderMesh
		cc.bottom_radius = 0.15
		core.mesh = cc
		core.material_override = core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.rotation.x = PI * 0.5
		core.position = noz + Vector3(0, 0, 0.3)
		core.visible = false
		hull.add_child(core)
		flames.append([fl, core])
		trails.append(_exhaust(hull, noz))
	tank.set_meta("ram_flames", flames)
	tank.set_meta("ram_trails", trails)
	tank.set_meta("ram_nozzles", nozzles)


static func _exhaust(hull: Node3D, at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 48
	p.lifetime = 0.55
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 0.15, 1)
	p.spread = 8.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 10.0
	p.gravity = Vector3(0, 0.8, 0)
	p.damping_min = 4.0
	p.damping_max = 6.0
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.32
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = curve
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var mat := PowerPlayFx._add_mat(CYAN, 0.8)
	mat.vertex_color_use_as_albedo = true
	p.material_override = mat
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(0.6, 0.95, 1.0, 0.7), Color(0.25, 0.8, 1.0, 0.4), Color(0.2, 0.45, 1.0, 0.0)])
	p.color_ramp = g
	p.position = at
	hull.add_child(p)
	return p


# ---------------------------------------------------------------- turret

static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	var hz := ts.z * 0.5
	var w := ts.x * 0.5
	# Small, low, angular turret: a pointed front, sloped faces.
	var sec := func(ww: float, y0: float, y1: float, z: float) -> PackedVector3Array:
		return _cham(ww, y0, y1, z, 0.7)
	tank.add_mesh(turret, MeshUtil.loft([
		sec.call(w * 0.45, 0.05, H * 0.6, -hz),
		sec.call(w * 0.95, 0.0, H, -hz + 0.8),
		sec.call(w, 0.0, H, 0.3),
		sec.call(w * 0.92, 0.0, H, hz - 0.3),
		sec.call(w * 0.75, 0.05, H * 0.85, hz),
	]), Vector3.ZERO, m.red)
	# Top plate with the amber light block, and a white stripe.
	tank.add_mesh(turret, MeshUtil.loft([
		_cham(w * 0.5, H - 0.02, H + 0.14, -0.5, 0.8), _cham(w * 0.6, H - 0.02, H + 0.18, 0.2, 0.8),
		_cham(w * 0.55, H - 0.02, H + 0.14, 0.9, 0.8),
	]), Vector3.ZERO, m.red)
	tank.add_box(turret, Vector3(0.5, 0.2, 0.44), Vector3(0, H + 0.28, 0.25), m.dark)
	tank.add_box(turret, Vector3(0.42, 0.06, 0.1), Vector3(0, H + 0.28, 0.02), m.amber)
	var st := tank.add_box(turret, Vector3(0.18, 0.02, 0.9), Vector3(0.55, H + 0.005, 0.6), m.stripe)
	st.rotation.y = 0.5
	for side: float in [-1.0, 1.0]:
		# Cyan visor slit across the front cheeks, dark side boxes, team strip.
		var a := Vector3(side * w * 0.42, H * 0.55, -hz + 0.12)
		var b := Vector3(side * w * 0.9, H * 0.62, -hz + 0.85)
		var v := tank.add_box(turret, Vector3(0.06, 0.12, a.distance_to(b)), (a + b) * 0.5, m.visor)
		v.basis = Basis.looking_at(b - a, Vector3.UP)
		ModelKit.lbox(tank, turret, Vector3(0.22, H * 0.55, 1.0), Vector3(side * (w + 0.06), H * 0.42, 0.55), m.dark)
		tank.add_box(turret, Vector3(0.04, 0.04, 1.8), Vector3(side * (w - 0.02), 0.12, 0.2), m.light)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	tank.add_mesh(gun, MeshUtil.loft([_cham(0.42, -0.3, 0.3, 0.25, 0.75), _cham(0.42, -0.3, 0.3, -0.35, 0.75), _cham(0.32, -0.22, 0.22, -0.6, 0.75)]), Vector3.ZERO, m.dark)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.17, -0.6), ModelKit.octagon(0.15, -L + 0.5)]), Vector3.ZERO, m.steel)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.19, -L + 0.5), ModelKit.octagon(0.21, -L + 0.45), ModelKit.octagon(0.21, -L + 0.05), ModelKit.octagon(0.18, -L)]), Vector3.ZERO, m.dark)
	var bore := CylinderMesh.new()
	bore.top_radius = 0.12
	bore.bottom_radius = 0.12
	bore.height = 0.02
	bore.radial_segments = 12
	tank.add_mesh(gun, bore, Vector3(0, 0, -L - 0.01), m.bore, Vector3(PI * 0.5, 0, 0))


# ---------------------------------------------------------------- Coming through

## Thruster flare `f` (0 idle .. 1 full boost): glow, flame cones, exhaust trail. A wreck
## (`alive` false) goes dark.
static func set_boost(tank: Tank, f: float, alive := true) -> void:
	var tm = tank.get_meta("ram_thrust_mat", null)
	if tm == null:
		return
	var mat: StandardMaterial3D = tm
	if not alive:
		mat.emission_energy_multiplier = 0.0
		mat.albedo_color = Color(0.1, 0.1, 0.11)
		f = 0.0
	else:
		mat.albedo_color = CYAN
		mat.emission_energy_multiplier = lerpf(1.6, 6.0, f)
	var t := Time.get_ticks_msec() / 1000.0
	for pair in tank.get_meta("ram_flames", []):
		for i in 2:
			var fl = pair[i]
			if not is_instance_valid(fl):
				continue
			var n := fl as MeshInstance3D
			n.visible = f > 0.02
			if n.visible:
				var flick := 1.0 + 0.12 * sin(t * 47.0 + i * 1.7)
				var length := (1.9 if i == 0 else 1.1) * f * flick
				n.scale = Vector3(f, length, f) # (cone height runs along local y)
				n.position.z = THRUSTER_Z + 0.6 + length * 0.5
	for p in tank.get_meta("ram_trails", []):
		if is_instance_valid(p):
			(p as CPUParticles3D).emitting = f > 0.3


## World positions of the thruster nozzles (PowerPlayFx).
static func nozzles(tank: Tank) -> Array:
	var out: Array = []
	for p in tank.get_meta("ram_nozzles", []):
		out.append(tank.to_global(p))
	return out
