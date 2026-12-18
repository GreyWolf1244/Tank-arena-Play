class_name MimicModel
extends RefCounted
## Mimic "Assault / Adaptive", after Daniel's tank card (2026-12-18, looks only): an angular,
## faceted hull and a long faceted turret built from grey/silver plates mixed with emerald-green
## plates, glowing lime-green hexagon honeycomb panels on the hull sides and the turret cheeks,
## lime and cyan light strips (cyan = the team light colour), a long barrel with an octagonal
## muzzle and a green glowing ring, cyan-glowing road wheels and a single antenna.
##
## Adaptability look (Daniel's ask): eight armour panels (three on each hull flank, one on each
## turret side) are their own moving parts. When the Mimic adapts they flip over round their long
## axis (pose_adapt), standing out edge-on halfway, and land in a class-shaped pose: Light swept
## back and tucked, Medium stood off, Heavy pushed far out and raised as bulk, Assault raked
## forward like blades, Support lifted high like fins. Their glowing inner faces come round as
## they do. The hex panels, the lime strips, the panels' inner strips and the muzzle ring share one
## "adapt" material that takes the class colour (set_adapt_color; Hark's picks: Light cyan /
## electric blue, Medium lime = idle, Heavy orange, Assault red, Support white-gold). The kit
## flips them back when the boost ends.
##
## Tank-local: +Y up, -Z forward, +X right, ground at y = 0 (hull roof at 1.6). The turret node
## sits at (0, 1.6, turret_offset_z).

const TEX_PAINT := preload("res://textures/tanks/paint_mimic.jpg") ## worn silver plate (paint_titan.jpg darkened), tinted green for the green plates
const TEX_NORMAL := preload("res://textures/tanks/panel_normal.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_TRACK := preload("res://textures/tanks/track.jpg")
const TEX_NUMBERS := preload("res://textures/tanks/numbers.png")
const TEX_GSL := preload("res://textures/tanks/emblem_gsl_white.png")

const ROOF := 1.6
const TRACK_X := 1.62
const TRACK_W := 0.86
const WHEEL_R := 0.4
const WHEEL_Y := 0.45
const SILVER := Color(0.8, 0.82, 0.84)
const GREEN := Color(0.2, 0.68, 0.42)
const DARK := Color(0.1, 0.11, 0.115)
const GUNMETAL := Color(0.3, 0.32, 0.34)
const TRACK_LOOP := [
	Vector2(-3.05, 0.05), Vector2(3.05, 0.05), Vector2(3.55, 0.3), Vector2(3.7, 0.68),
	Vector2(3.48, 1.02), Vector2(-3.45, 1.04), Vector2(-3.72, 0.7), Vector2(-3.55, 0.3),
]

## Adapt colours by class (Hark's picks, 2026-12-18). Medium is the idle lime.
const CLASS_COLORS := {
	"light": Color(0.15, 0.7, 1.0),
	"medium": Color(0.38, 1.0, 0.06),
	"heavy": Color(1.0, 0.36, 0.02),
	"assault": Color(1.0, 0.06, 0.05),
	"support": Color(1.0, 0.82, 0.42),
}
const IDLE := "medium"
## Panel pose per class at the end of the flip: [out (m), back (+z m), yaw sweep (rad, + = rear
## edge out), lift (m), scale].
const SHAPES := {
	"light": [0.02, 0.4, -0.22, -0.06, 0.92],
	"medium": [0.16, 0.0, 0.0, 0.04, 1.05],
	"heavy": [0.42, 0.0, 0.0, 0.14, 1.32],
	"assault": [0.2, -0.38, 0.34, 0.06, 1.08],
	"support": [0.12, 0.0, 0.0, 0.42, 1.0],
}
## Flip panels: [parent "hull"/"turret", centre (right side), length, height, green?].
const PANELS := [
	["hull", Vector3(2.12, 1.3, -1.95), 1.6, 0.5, true],
	["hull", Vector3(2.12, 1.3, -0.15), 1.65, 0.5, false],
	["hull", Vector3(2.12, 1.3, 1.6), 1.55, 0.5, true],
	["turret", Vector3(1.47, 0.52, 0.75), 1.5, 0.56, false],
]


static func build(tank: Tank, hull: Node3D, turret: Node3D, gun: Node3D) -> Dictionary:
	var team := tank.team
	var m := {}
	m.silver = ModelKit.tex_mat(TEX_PAINT, 0.5, 0.5, 0.35)
	m.silver.albedo_color = SILVER
	m.silver.normal_enabled = true
	m.silver.normal_texture = TEX_NORMAL
	m.silver.normal_scale = 0.5
	m.green = ModelKit.tex_mat(TEX_PAINT, 0.5, 0.48, 0.3)
	m.green.albedo_color = GREEN
	m.green.normal_enabled = true
	m.green.normal_texture = TEX_NORMAL
	m.green.normal_scale = 0.5
	m.gunmetal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.6)
	m.gunmetal.albedo_color = Color(0.62, 0.64, 0.66)
	m.metal = ModelKit.tex_mat(TEX_METAL, 0.9, 0.5, 0.65)
	m.track = ModelKit.tex_mat(TEX_TRACK, 1.0, 0.85, 0.3)
	m.wheel = MeshUtil.material(Color(0.07, 0.07, 0.065), 0.0, 0.6, 0.5)
	m.hub = MeshUtil.material(Color(0.36, 0.36, 0.34), 0.0, 0.4, 0.8)
	m.dark = MeshUtil.material(DARK, 0.0, 0.6, 0.45)
	m.light = MeshUtil.material(Tank.TEAM_COLORS[team], 3.5, 0.3, 0.0)
	m.tail = MeshUtil.material(Color(1.0, 0.15, 0.1), 2.5, 0.3, 0.0)
	m.bore = MeshUtil.material(Color(0.015, 0.015, 0.015), 0.0, 0.9, 0.0)
	m.glass = MeshUtil.material(Color(0.05, 0.08, 0.1), 0.0, 0.1, 0.9)
	# The adapt colour: hex lines, lime strips, the panels' inner strips, the muzzle ring.
	var lime: Color = CLASS_COLORS[IDLE]
	m.adapt = MeshUtil.material(lime, 1.35, 0.3, 0.0)
	m.hexfill = MeshUtil.material(lime * 0.3, 0.9, 0.4, 0.1)
	m.hexfill.albedo_color = Color(0.03, 0.12, 0.05)
	m.gsl = ModelKit.decal_mat(TEX_GSL)
	m.number = ModelKit.decal_mat(TEX_NUMBERS)
	m.number.albedo_color = Color(0.12, 0.3, 0.18)
	var idx := tank.number_index % 16
	m.number.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.number.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.25, 0.0)
	tank.set_meta("mimic_mats", [m.adapt, m.hexfill])
	_running_gear(tank, hull, m)
	_hull_body(tank, hull, m)
	_turret(tank, turret, m)
	_gun(tank, gun, m)
	_panels(tank, hull, turret, m)
	set_adapt_color(tank, lime, 1.0)
	return {"body": m.silver, "trim": m.light, "accent": m.tail, "track": m.track, "paint": m.green}


static func _rect(w: float, y0: float, y1: float, z: float, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([Vector2(x0 - w, y0), Vector2(x0 + w, y0), Vector2(x0 + w, y1), Vector2(x0 - w, y1)]),
		Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## Faceted section: flat bottom, cut top corners and slightly pinched waist.
static func _cham(w: float, y0: float, y1: float, z: float, c := 0.3, x0 := 0.0) -> PackedVector3Array:
	return MeshUtil.ring(PackedVector2Array([
		Vector2(x0 - w + c * 0.3, y0), Vector2(x0 + w - c * 0.3, y0), Vector2(x0 + w, y0 + (y1 - y0) * 0.45), Vector2(x0 + w, y1 - c),
		Vector2(x0 + w - c, y1), Vector2(x0 - w + c, y1), Vector2(x0 - w, y1 - c), Vector2(x0 - w, y0 + (y1 - y0) * 0.45),
	]), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))


## A flat faceted plate in the YZ plane (normal +X), thickness t, as a loft along z.
static func _plate(len: float, h: float, t: float, c: float) -> ArrayMesh:
	var sec := func(z: float, hh: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-t * 0.5, -hh), Vector2(t * 0.5, -hh), Vector2(t * 0.5, hh), Vector2(-t * 0.5, hh)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))
	var hl := len * 0.5
	return MeshUtil.loft([sec.call(-hl, h * 0.5 - c), sec.call(-hl + c, h * 0.5), sec.call(hl - c, h * 0.5), sec.call(hl, h * 0.5 - c)])


## Glowing honeycomb: seven hexagon outlines on a dark-green hex backing, laid on a face whose
## frame is `xf` (local X = the face normal, Y up the face, Z along it). r = cell radius.
static func _hex_panel(tank: Tank, parent: Node3D, xf: Transform3D, r: float, m: Dictionary) -> void:
	var back := CylinderMesh.new()
	back.top_radius = r * 3.0
	back.bottom_radius = r * 3.0
	back.height = 0.04
	back.radial_segments = 6
	var bm := tank.add_mesh(parent, back, Vector3.ZERO, m.hexfill)
	bm.transform = xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, PI / 6.0), Vector3(0.0, 0, 0))
	var frame := tank.add_mesh(parent, back.duplicate(), Vector3.ZERO, m.dark)
	frame.transform = xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, PI / 6.0).scaled(Vector3(1.08, 1.0, 1.08)), Vector3(-0.012, 0, 0))
	var centres: Array = [Vector2.ZERO]
	for i in 6:
		var a := PI / 6.0 + TAU * i / 6.0
		centres.append(Vector2(cos(a), sin(a)) * r * sqrt(3.0))
	for cc in centres:
		var c: Vector2 = cc
		for i in 6:
			var a0 := TAU * i / 6.0
			var a1 := TAU * (i + 1) / 6.0
			var p0 := c + Vector2(cos(a0), sin(a0)) * r * 0.9
			var p1 := c + Vector2(cos(a1), sin(a1)) * r * 0.9
			var d := p1 - p0
			var mid := (p0 + p1) * 0.5
			var mi := tank.add_box(parent, Vector3(0.03, 0.035, d.length() + 0.03), Vector3.ZERO, m.adapt)
			# local: x along the normal, (z, y) = the hex plane (p.x -> z, p.y -> y)
			mi.transform = xf * Transform3D(Basis(Vector3.RIGHT, -atan2(d.y, d.x)), Vector3(0.03, mid.y, mid.x))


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
		for k in 20:
			tank.add_box(hull, Vector3(TRACK_W + 0.06, 0.07, 0.16), Vector3(x, 0.0, -3.0 + k * 0.315), m.metal)
		var ring := TorusMesh.new()
		ring.inner_radius = WHEEL_R * 0.6
		ring.outer_radius = WHEEL_R * 0.72
		ring.rings = 16
		ring.ring_segments = 4
		for k in 6:
			var c := Vector3(x, WHEEL_Y, -2.7 + k * 1.08)
			ModelKit.wheel(tank, hull, c, WHEEL_R, side, m, TRACK_W)
			# the card's cyan-glowing wheel rims
			tank.add_mesh(hull, ring, c + Vector3(side * (TRACK_W * 0.37 + 0.03), 0, 0), m.light, Vector3(0, 0, PI * 0.5))
		ModelKit.wheel(tank, hull, Vector3(x, 0.68, -3.4), 0.3, side, m, TRACK_W)
		ModelKit.wheel(tank, hull, Vector3(x, 0.68, 3.42), 0.32, side, m, TRACK_W)


# ---------------------------------------------------------------- hull

static func _hull_body(tank: Tank, hull: Node3D, m: Dictionary) -> void:
	# Lower hull between the tracks.
	tank.add_mesh(hull, MeshUtil.loft([
		_rect(1.05, 0.55, 1.0, -3.75), _rect(1.15, 0.4, 1.1, -3.2),
		_rect(1.15, 0.4, 1.1, 3.3), _rect(1.05, 0.5, 1.1, 3.75),
	]), Vector3.ZERO, m.gunmetal)
	# Upper hull: an angular faceted wedge, silver.
	tank.add_mesh(hull, MeshUtil.loft([
		_cham(1.55, 0.92, 1.12, -3.85, 0.1),
		_cham(1.9, 0.95, 1.42, -3.25, 0.22),
		_cham(2.06, 0.98, ROOF, -2.4, 0.34),
		_cham(2.06, 0.98, ROOF, 3.05, 0.34),
		_cham(1.9, 1.0, 1.4, 3.7, 0.26),
	]), Vector3.ZERO, m.silver)
	# Emerald glacis plates in a chevron, with a gunmetal centre spine and lime slits.
	for side: float in [-1.0, 1.0]:
		var gp := tank.add_mesh(hull, _plate(1.5, 0.95, 0.08, 0.25), Vector3.ZERO, m.green)
		gp.transform = Transform3D(Basis.from_euler(Vector3(-1.02, side * 0.28, 0)) * Basis(Vector3.FORWARD, -PI * 0.5), Vector3(side * 0.95, 1.34, -3.08))
		var sl := tank.add_box(hull, Vector3(0.75, 0.06, 0.05), Vector3(side * 1.05, 1.22, -3.46), m.adapt)
		sl.rotation = Vector3(-0.95, 0, side * 0.18)
		# Cyan "eyes" on the front corners (the card's slanted cyan strips).
		var ey := tank.add_box(hull, Vector3(0.85, 0.08, 0.05), Vector3(side * 1.62, 1.36, -3.12), m.light)
		ey.rotation = Vector3(-0.75, side * 0.35, -side * 0.12)
		tank.add_box(hull, Vector3(0.3, 0.16, 0.12), Vector3(side * 0.55, 0.85, -3.82), m.dark) # tow eyes
		tank.add_box(hull, Vector3(0.28, 0.1, 0.05), Vector3(side * 1.45, 1.22, 3.72), m.tail)
	ModelKit.lbox(tank, hull, Vector3(0.5, 0.12, 2.0), Vector3(0, ROOF + 0.02, -2.0), m.gunmetal)
	for k in 3:
		tank.add_box(hull, Vector3(0.14, 0.08, 0.05), Vector3(-0.2 + k * 0.2, ROOF + 0.1, -2.95), m.glass)
	# Deck: green plates down each side, lime slits, rear grille.
	for side: float in [-1.0, 1.0]:
		var dp := tank.add_mesh(hull, _plate(2.6, 0.9, 0.08, 0.3), Vector3.ZERO, m.green)
		dp.transform = Transform3D(Basis(Vector3.FORWARD, -PI * 0.5 + side * 0.12), Vector3(side * 1.35, ROOF + 0.03, 0.3))
		tank.add_box(hull, Vector3(0.05, 0.05, 1.4), Vector3(side * 1.82, ROOF + 0.06, 0.3), m.adapt)
		tank.add_box(hull, Vector3(0.05, 0.06, 1.1), Vector3(side * 0.92, ROOF + 0.08, 2.6), m.light)
	for k in 5:
		tank.add_box(hull, Vector3(1.7, 0.05, 0.1), Vector3(0, ROOF + 0.02, 2.45 + k * 0.22), m.dark)
	# Track guards: faceted silver fenders with green front caps.
	for side: float in [-1.0, 1.0]:
		var x := side * TRACK_X
		tank.add_mesh(hull, MeshUtil.loft([
			_cham(0.5, 0.78, 1.08, -3.98, 0.12, x), _cham(0.52, 0.8, 1.22, -3.55, 0.16, x),
			_cham(0.52, 0.86, 1.24, 3.45, 0.16, x), _cham(0.48, 0.84, 1.14, 3.85, 0.12, x),
		]), Vector3.ZERO, m.silver)
		tank.add_mesh(hull, MeshUtil.loft([
			_cham(0.53, 0.98, 1.12, -4.0, 0.1, x), _cham(0.54, 1.0, 1.27, -3.6, 0.14, x), _cham(0.54, 1.0, 1.28, -2.9, 0.14, x),
		]), Vector3.ZERO, m.green)
		# Skirt: faceted plates over the top run of the track, silver and green, a dark seam.
		var sx := side * (TRACK_X + TRACK_W * 0.5 + 0.06)
		var zs := [-2.7, -1.3, 0.1, 1.5, 2.85]
		for i in zs.size():
			var pl := tank.add_mesh(hull, _plate(1.42, 0.5, 0.08, 0.14), Vector3.ZERO, m.green if i % 2 == 1 else m.silver)
			pl.transform = Transform3D(Basis(Vector3.FORWARD, side * 0.12), Vector3(sx, 0.86, zs[i]))
		tank.add_box(hull, Vector3(0.04, 0.05, 6.6), Vector3(sx + side * 0.05, 0.62, 0.1), m.dark)
		# Hex panel on the front of the skirt (the card's glowing honeycomb on the hull side).
		var nrm := Vector3(side, 0, 0)
		var hx := Transform3D(Basis(Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, side)), Vector3(sx + side * 0.06, 0.88, -2.0))
		_hex_panel(tank, hull, hx, 0.085, m)
		# Lime strip along the skirt top and a cyan strip under the hull flank.
		tank.add_box(hull, Vector3(0.04, 0.05, 1.3), Vector3(sx + side * 0.05, 1.12, 0.8), m.adapt)
		tank.add_box(hull, Vector3(0.04, 0.06, 0.9), Vector3(side * 2.08, 1.04, -0.15), m.light)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.02, 0.84, 2.85), nrm, Vector2(0.4, 0.4), m.number, side)
		ModelKit.decal(tank, hull, Vector3(sx + side * 0.02, 0.86, 0.1), nrm, Vector2(0.95, 0.3), m.gsl, side)
		# Recess behind the flip panels: dark flank plating so the flip reveals depth.
		tank.add_box(hull, Vector3(0.04, 0.46, 5.2), Vector3(side * 2.065, 1.3, -0.2), m.dark)


# ---------------------------------------------------------------- turret

static func _turret(tank: Tank, turret: Node3D, m: Dictionary) -> void:
	var ts := tank.data.turret_size
	var H := ts.y
	var hz := ts.z * 0.5
	var w := ts.x * 0.5
	# Long faceted turret: narrow wedge front, wide middle, long bustle.
	tank.add_mesh(turret, MeshUtil.loft([
		_cham(w - 0.65, 0.08, H * 0.7, -hz, 0.16),
		_cham(w - 0.2, 0.0, H, -hz + 0.9, 0.32),
		_cham(w, 0.0, H, -0.2, 0.36),
		_cham(w - 0.05, 0.0, H, hz - 0.6, 0.34),
		_cham(w - 0.3, 0.1, H - 0.1, hz, 0.28),
	]), Vector3.ZERO, m.silver)
	# Green roof plates and a raised sight block with a lime slit, single antenna at the rear.
	tank.add_mesh(turret, MeshUtil.loft([
		_cham(w - 0.55, H - 0.02, H + 0.08, -hz + 0.95, 0.08),
		_cham(w - 0.45, H - 0.02, H + 0.08, 0.6, 0.08),
	]), Vector3.ZERO, m.green)
	ModelKit.lbox(tank, turret, Vector3(0.95, 0.34, 0.8), Vector3(0.0, H + 0.24, 0.25), m.gunmetal)
	tank.add_box(turret, Vector3(0.6, 0.08, 0.04), Vector3(0.0, H + 0.3, -0.16), m.adapt)
	tank.add_box(turret, Vector3(0.55, 0.1, 0.5), Vector3(0.0, H + 0.45, 0.3), m.green)
	var ant := CylinderMesh.new()
	ant.top_radius = 0.02
	ant.bottom_radius = 0.04
	ant.height = 1.5
	ant.radial_segments = 6
	tank.add_mesh(turret, ant, Vector3(-0.85, H + 0.8, hz - 0.5), m.dark)
	tank.add_box(turret, Vector3(0.16, 0.12, 0.16), Vector3(-0.85, H + 0.06, hz - 0.5), m.gunmetal)
	for side: float in [-1.0, 1.0]:
		# Turret cheek: a raked emerald plate with the glowing honeycomb, a cyan strip under it.
		var cx := side * (w - 0.42)
		var cb := Basis(Vector3.UP, side * 0.42) # raked: the normal leans toward the front
		var cheek := tank.add_mesh(turret, _plate(1.25, H * 0.72, 0.1, 0.18), Vector3.ZERO, m.green)
		cheek.transform = Transform3D(cb, Vector3(cx + side * 0.06, H * 0.5, -hz + 0.48))
		var nx := cb * Vector3(side, 0, 0)
		var hx := Transform3D(Basis(nx, Vector3.UP, cb * Vector3(0, 0, side)), Vector3(cx + side * 0.06, H * 0.52, -hz + 0.48) + nx * 0.05)
		_hex_panel(tank, turret, hx, 0.09, m)
		tank.add_box(turret, Vector3(0.05, 0.07, 0.95), Vector3(side * (w - 0.02), H * 0.22, -0.55), m.light)
		var fs := tank.add_box(turret, Vector3(0.75, 0.07, 0.05), Vector3(side * 0.62, H * 0.72, -hz + 0.62), m.light)
		fs.rotation = Vector3(-0.5, 0, side * 0.15)
		# Side: dark recess behind the flip panel, lime slit, green bustle plate, GSL.
		tank.add_box(turret, Vector3(0.04, 0.5, 1.4), Vector3(side * (w + 0.01), H * 0.52, 0.75), m.dark)
		var bp := tank.add_mesh(turret, _plate(1.0, H * 0.7, 0.08, 0.16), Vector3.ZERO, m.green)
		bp.transform = Transform3D(Basis.IDENTITY, Vector3(side * (w - 0.02), H * 0.5, hz - 0.7))
		tank.add_box(turret, Vector3(0.05, 0.05, 0.7), Vector3(side * (w + 0.04), H * 0.85, hz - 0.7), m.adapt)
	# Rear stowage box.
	ModelKit.lbox(tank, turret, Vector3(2.0, 0.5, 0.4), Vector3(0, H * 0.5, hz + 0.15), m.gunmetal)


# ---------------------------------------------------------------- gun

static func _gun(tank: Tank, gun: Node3D, m: Dictionary) -> void:
	var L := tank.data.barrel_length
	# Faceted mantlet, silver with a green collar.
	tank.add_mesh(gun, MeshUtil.loft([_cham(0.62, -0.45, 0.45, 0.25, 0.2), _cham(0.62, -0.45, 0.45, -0.45, 0.2), _cham(0.48, -0.36, 0.36, -0.8, 0.16)]), Vector3.ZERO, m.silver)
	# Long tube: gunmetal sleeve, green middle band with lime slits, silver jacket, gunmetal tip.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.3, -0.8), ModelKit.octagon(0.28, -1.9)]), Vector3.ZERO, m.gunmetal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.32, -1.9), ModelKit.octagon(0.31, -2.9)]), Vector3.ZERO, m.green)
	for sx: float in [-1.0, 1.0]:
		tank.add_box(gun, Vector3(0.04, 0.06, 0.6), Vector3(sx * 0.31, 0.0, -2.4), m.adapt)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.22, -2.9), ModelKit.octagon(0.2, -L + 0.9)]), Vector3.ZERO, m.silver)
	tank.add_box(gun, Vector3(0.05, 0.05, 0.5), Vector3(0, 0.21, -3.6), m.light)
	# Octagonal muzzle block, green glowing ring at the mouth, octagonal bore.
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.24, -L + 0.9), ModelKit.octagon(0.36, -L + 0.78), ModelKit.octagon(0.36, -L + 0.14)]), Vector3.ZERO, m.gunmetal)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.38, -L + 0.14), ModelKit.octagon(0.38, -L)]), Vector3.ZERO, m.adapt)
	tank.add_mesh(gun, MeshUtil.loft([ModelKit.octagon(0.27, -L - 0.005), ModelKit.octagon(0.27, -L + 0.02)]), Vector3.ZERO, m.bore)


# ---------------------------------------------------------------- flip panels (Adaptability)

## Eight armour panels, each its own moving part (extra_parts): outer face silver or green with a
## dark inner layer carrying a glowing adapt-colour strip that shows once the panel has flipped.
static func _panels(tank: Tank, hull: Node3D, turret: Node3D, m: Dictionary) -> void:
	var list: Array = []
	for p in PANELS:
		for side: float in [-1.0, 1.0]:
			var parent: Node3D = hull if p[0] == "hull" else turret
			var c: Vector3 = p[1]
			var len: float = p[2]
			var h: float = p[3]
			var pivot := Node3D.new()
			pivot.name = "Flip%d%s" % [list.size(), "R" if side > 0.0 else "L"]
			parent.add_child(pivot)
			tank.extra_parts.append(pivot)
			var at := Vector3(side * c.x, c.y, c.z)
			# Pivot-local: +X = outward (flips with the panel), panel centred on the origin.
			tank.add_mesh(pivot, _plate(len, h, 0.09, 0.14), Vector3(side * 0.03, 0, 0), m.green if p[4] else m.silver)
			tank.add_mesh(pivot, _plate(len - 0.12, h - 0.08, 0.05, 0.12), Vector3(-side * 0.04, 0, 0), m.dark)
			tank.add_box(pivot, Vector3(0.03, 0.06, len * 0.7), Vector3(-side * 0.075, h * 0.18, 0), m.adapt)
			tank.add_box(pivot, Vector3(0.03, 0.04, len * 0.45), Vector3(-side * 0.075, -h * 0.2, -len * 0.1), m.adapt)
			tank.add_box(pivot, Vector3(0.03, 0.04, len * 0.6), Vector3(side * 0.08, -h * 0.28, len * 0.05), m.gunmetal)
			list.append({"node": pivot, "side": side, "at": at, "turret": p[0] == "turret", "i": list.size()})
	tank.set_meta("mimic_panels", list)
	pose_adapt(tank, 0.0, IDLE)


## Panels from stowed (f = 0) to fully flipped into the `shape` class pose (f = 1). Each panel
## rotates PI round its long (z) axis, standing out edge-on halfway (pushed out so it clears the
## hull), while it slides to the class offsets. Panels are staggered a little front to back.
static func pose_adapt(tank: Tank, f: float, shape: String) -> void:
	var list: Array = tank.get_meta("mimic_panels", [])
	var s: Array = SHAPES.get(shape, SHAPES[IDLE])
	var n := maxi(list.size(), 1)
	for e in list:
		if not is_instance_valid(e.node): # (untyped first: a freed node can't go in a typed var on web)
			continue
		var nd: Node3D = e.node
		var side: float = e.side
		var i: int = e.i
		var lag := float(i / 2) / float(n / 2) * 0.25 # front panels lead
		var g := clampf((f - lag * 0.5) / (1.0 - lag * 0.5), 0.0, 1.0)
		var ease := g * g * (3.0 - 2.0 * g)
		var out: float = s[0] * ease + sin(PI * ease) * 0.32
		var lift: float = s[3] * ease + sin(PI * ease) * 0.05
		var back: float = s[1] * ease
		var yaw: float = s[2] * ease
		var sc: float = lerpf(1.0, s[4], ease)
		if e.turret:
			out *= 0.8
			lift *= 0.7
		var at: Vector3 = e.at
		var b := Basis(Vector3.UP, side * yaw) * Basis(Vector3.BACK, -side * PI * ease)
		nd.transform = Transform3D(b.scaled_local(Vector3(1.0, sc, sc)), at + Vector3(side * out, lift, back))


## Recolours the adapt material (hex lines, lime strips, panel strips, muzzle ring) and the hex
## backing. `energy` scales the glow (1 = idle).
static func set_adapt_color(tank: Tank, col: Color, energy := 1.0) -> void:
	var mats: Array = tank.get_meta("mimic_mats", [])
	if mats.size() < 2:
		return
	var a: StandardMaterial3D = mats[0]
	var hf: StandardMaterial3D = mats[1]
	a.albedo_color = col
	a.emission = col
	a.emission_energy_multiplier = 1.35 * energy
	hf.emission = col * 0.35
	hf.emission_energy_multiplier = 0.9 * energy


## Wreck: the adapt glow goes out.
static func set_dead(tank: Tank) -> void:
	var mats: Array = tank.get_meta("mimic_mats", [])
	if mats.size() < 2:
		return
	for mm in mats:
		var s: StandardMaterial3D = mm
		s.emission_energy_multiplier = 0.0
		s.albedo_color = Color(0.12, 0.12, 0.13)
