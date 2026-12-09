class_name NeonSign
extends Node3D
## The neon sign on the garage's back wall (Daniel, 2026-12-08): the GSL logo traced in neon
## tubes (yellow tubes round the yellow "G", white round the white shape), "OVERMATCH" in tubes
## underneath, on a dark mounting backboard. Faked without glow or shaders: each tube is a bright
## emissive core with two flat additive halo ribbons behind it (vertex alpha fades to the edges),
## a soft additive glow sprite per colour on the board, and a small shadowless OmniLight for the
## spill on the wall. It flickers on the first time the garage opens in a session.
##
## Local space: +X right, +Y up, the sign faces +Z; origin = centre of the board's front face.

const BOARD := Vector2(8.4, 5.4)
const LOGO_H := 3.3 ## m, logo height
const LOGO_Y := 0.78 ## logo centre
const TEXT_H := 0.82
const TEXT_Y := -1.93 ## text centre

const YELLOW := Color(1.0, 0.78, 0.16)
const WHITE := Color(0.92, 0.95, 1.0)
const CYAN := Color(0.3, 0.9, 1.0)

## GSL logo outlines in reference-image pixels (files/uploads/gsl_logo_ref.webp, 1536 x 1024).
const LOGO_YELLOW := [
	[Vector2(130, 440), Vector2(515, 75), Vector2(1185, 75), Vector2(1037, 218), Vector2(585, 218), Vector2(358, 445)],
	[Vector2(130, 450), Vector2(358, 452), Vector2(487, 615), Vector2(655, 615), Vector2(512, 755), Vector2(368, 755)],
	[Vector2(560, 458), Vector2(766, 458), Vector2(668, 557), Vector2(470, 557)],
]
const LOGO_WHITE := [
	[Vector2(710, 285), Vector2(1325, 285), Vector2(1197, 432), Vector2(548, 435)],
	[Vector2(968, 480), Vector2(1207, 480), Vector2(938, 757), Vector2(790, 757), Vector2(640, 920), Vector2(400, 920), Vector2(722, 612), Vector2(822, 612)],
]
const LOGO_PX_CENTER := Vector2(727, 497)
const LOGO_PX_H := 845.0

## Stroke font for the title: per letter [advance, [polyline, ...]] in a 1-high cell, y up.
const GLYPHS := {
	"O": [0.62, [[Vector2(0.12, 0), Vector2(0.5, 0), Vector2(0.62, 0.13), Vector2(0.62, 0.87), Vector2(0.5, 1), Vector2(0.12, 1), Vector2(0, 0.87), Vector2(0, 0.13), Vector2(0.12, 0)]]],
	"V": [0.62, [[Vector2(0, 1), Vector2(0.31, 0), Vector2(0.62, 1)]]],
	"E": [0.52, [[Vector2(0.52, 1), Vector2(0, 1), Vector2(0, 0), Vector2(0.52, 0)], [Vector2(0, 0.52), Vector2(0.4, 0.52)]]],
	"R": [0.6, [[Vector2(0, 0), Vector2(0, 1), Vector2(0.48, 1), Vector2(0.6, 0.87), Vector2(0.6, 0.65), Vector2(0.48, 0.52), Vector2(0, 0.52)], [Vector2(0.3, 0.52), Vector2(0.6, 0)]]],
	"M": [0.74, [[Vector2(0, 0), Vector2(0, 1), Vector2(0.37, 0.5), Vector2(0.74, 1), Vector2(0.74, 0)]]],
	"A": [0.62, [[Vector2(0, 0), Vector2(0, 0.78), Vector2(0.2, 1), Vector2(0.42, 1), Vector2(0.62, 0.78), Vector2(0.62, 0)], [Vector2(0, 0.45), Vector2(0.62, 0.45)]]],
	"T": [0.6, [[Vector2(0, 1), Vector2(0.6, 1)], [Vector2(0.3, 1), Vector2(0.3, 0)]]],
	"C": [0.58, [[Vector2(0.58, 1), Vector2(0.12, 1), Vector2(0, 0.87), Vector2(0, 0.13), Vector2(0.12, 0), Vector2(0.58, 0)]]],
	"H": [0.6, [[Vector2(0, 0), Vector2(0, 1)], [Vector2(0.6, 0), Vector2(0.6, 1)], [Vector2(0, 0.52), Vector2(0.6, 0.52)]]],
}
const LETTER_GAP := 0.3 ## in cell heights

## Flicker once per app run (the garage is rebuilt after every match).
static var _booted := false

var _groups: Array = [] ## [core mat, inner halo mat, outer halo mat, glow sprite mat, on time]
var _light: OmniLight3D
var _t := 0.0
var _flicker := true
var _glow_tex: GradientTexture2D


func _ready() -> void:
	_flicker = not _booted and OS.get_environment("NEON_FLICKER") != "0"
	_booted = true
	_build_board()
	var k := LOGO_H / LOGO_PX_H
	var yellow: Array = []
	for poly in LOGO_YELLOW:
		yellow.append(_logo_loop(poly, k))
	var white: Array = []
	for poly in LOGO_WHITE:
		white.append(_logo_loop(poly, k))
	_tube_group(yellow, true, YELLOW, 0.05, Vector2(-0.9, LOGO_Y + 0.25), Vector2(4.6, 4.2), 0.95)
	_tube_group(white, true, WHITE, 0.05, Vector2(0.9, LOGO_Y - 0.35), Vector2(4.4, 3.6), 1.2)
	_tube_group(_title_lines("OVERMATCH"), false, CYAN, 0.04, Vector2(0, TEXT_Y), Vector2(8.6, 2.0), 1.45)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.4, 1.4)
	_light.omni_range = 8.5
	_light.omni_attenuation = 1.4
	_light.light_color = Color(1.0, 0.9, 0.7)
	_light.light_energy = 1.6
	_light.shadow_enabled = false
	add_child(_light)
	_apply(1.0 if not _flicker else 0.0, -1)


func _process(delta: float) -> void:
	if not _flicker:
		set_process(false)
		return
	_t += delta
	var all_on := true
	for i in _groups.size():
		var on_at: float = _groups[i][4]
		var lv := 0.0
		if _t >= on_at:
			lv = 1.0
		elif _t > 0.25:
			# Buzzing on: random blips that get longer toward on_at.
			var n := int(_t * 18.0) * 7 + i * 13
			var r := float((n * 1103515245 + 12345) & 0x7fffffff) / float(0x7fffffff)
			lv = 1.0 if r < clampf((_t - 0.25) / (on_at - 0.25), 0.0, 1.0) * 0.8 else 0.08
			all_on = false
		else:
			all_on = false
		_apply(lv, i)
	if all_on:
		_flicker = false


## Brightness 0..1 for one group (or all with -1); the light follows the average.
func _apply(lv: float, which: int) -> void:
	for i in _groups.size():
		if which >= 0 and i != which:
			continue
		var g: Array = _groups[i]
		var col: Color = g[5]
		(g[0] as StandardMaterial3D).emission_energy_multiplier = lerpf(0.12, 3.6, lv)
		(g[0] as StandardMaterial3D).albedo_color = col.lerp(Color(0.32, 0.33, 0.36), 1.0 - lv).lerp(Color.WHITE, 0.35 * lv)
		(g[1] as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.62 * lv)
		(g[2] as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.3 * lv)
		(g[3] as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.16 * lv)
		g[6] = lv
	var sum := 0.0
	for g in _groups:
		sum += float(g[6])
	if _light != null and not _groups.is_empty():
		_light.light_energy = 1.6 * sum / _groups.size()


# ---------------------------------------------------------------- building

func _logo_loop(poly: Array, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p: Vector2 in poly:
		pts.append(Vector2((p.x - LOGO_PX_CENTER.x) * k, (LOGO_PX_CENTER.y - p.y) * k + LOGO_Y))
	# Inset so neighbouring shapes' tubes keep a gap, like the gaps between the logo's pieces.
	return _inset(pts, 0.07)


func _title_lines(text: String) -> Array:
	var width := 0.0
	for ch in text:
		width += float(GLYPHS[ch][0]) + LETTER_GAP
	width -= LETTER_GAP
	var x := -width * 0.5
	var out: Array = []
	for ch in text:
		var gl: Array = GLYPHS[ch]
		for line in gl[1]:
			var pts := PackedVector2Array()
			for p: Vector2 in line:
				pts.append(Vector2((x + p.x) * TEXT_H, TEXT_Y + (p.y - 0.5) * TEXT_H))
			out.append(pts)
		x += float(gl[0]) + LETTER_GAP
	return out


func _build_board() -> void:
	var board := StandardMaterial3D.new()
	board.albedo_color = Color(0.045, 0.05, 0.065)
	board.roughness = 0.42
	board.metallic = 0.55
	_box(Vector3(0, 0, -0.06), Vector3(BOARD.x, BOARD.y, 0.12), board)
	var rim := MeshUtil.material(Color(0.2, 0.22, 0.25), 0.0, 0.4, 0.8)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0, s * (BOARD.y * 0.5 - 0.04), 0.0), Vector3(BOARD.x, 0.08, 0.05), rim)
		_box(Vector3(s * (BOARD.x * 0.5 - 0.04), 0, 0.0), Vector3(0.08, BOARD.y, 0.05), rim)
	# Standoff bolts in the corners, two brackets to the wall above.
	var bolt := MeshUtil.material(Color(0.55, 0.57, 0.6), 0.0, 0.35, 0.9)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var c := CylinderMesh.new()
			c.top_radius = 0.07
			c.bottom_radius = 0.07
			c.height = 0.06
			c.radial_segments = 10
			var mi := _mesh(c, Vector3(sx * (BOARD.x * 0.5 - 0.25), sy * (BOARD.y * 0.5 - 0.25), 0.02), bolt)
			mi.rotation.x = PI * 0.5
		_box(Vector3(sx * BOARD.x * 0.32, BOARD.y * 0.5 + 0.18, -0.2), Vector3(0.12, 0.36, 0.5), rim)
	# Thin dark tube holders and a cable run down to the transformer box at the bottom right.
	_box(Vector3(BOARD.x * 0.5 - 0.6, -BOARD.y * 0.5 + 0.28, 0.06), Vector3(0.6, 0.3, 0.14), rim)


## One colour of tubes: core tubes + two halo ribbons + a glow sprite. Returns nothing.
func _tube_group(lines: Array, closed: bool, col: Color, radius: float, glow_c: Vector2, glow_size: Vector2, on_at: float) -> void:
	var core := StandardMaterial3D.new()
	core.albedo_color = col
	core.emission_enabled = true
	core.emission = col.lerp(Color.WHITE, 0.25)
	core.emission_energy_multiplier = 3.6
	core.roughness = 0.2
	core.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inner := _halo_mat(col)
	var outer := _halo_mat(col)
	var st_core := SurfaceTool.new()
	st_core.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_in := SurfaceTool.new()
	st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_out := SurfaceTool.new()
	st_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pts: PackedVector2Array in lines:
		_tube(st_core, pts, closed, radius, radius + 0.035)
		_ribbon(st_in, pts, closed, radius * 4.4, radius * 0.4, 1.6)
		_ribbon(st_out, pts, closed, radius * 9.0, radius * 0.2, 1.25)
		# Electrode caps where an open tube ends.
		if not closed:
			for e in [pts[0], pts[pts.size() - 1]]:
				var sm := SphereMesh.new()
				sm.radius = radius * 1.15
				sm.height = radius * 2.3
				sm.radial_segments = 8
				sm.rings = 4
				_mesh(sm, Vector3(e.x, e.y, radius + 0.035), core)
	st_core.generate_normals()
	_mesh(st_core.commit(), Vector3.ZERO, core)
	var mi := _mesh(st_out.commit(), Vector3.ZERO, outer)
	mi.sorting_offset = -0.2
	_mesh(st_in.commit(), Vector3.ZERO, inner)
	# Soft glow on the board behind the tubes.
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.38))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 128
		_glow_tex.height = 128
	var glow := _halo_mat(col)
	glow.vertex_color_use_as_albedo = false
	glow.albedo_texture = _glow_tex
	var q := QuadMesh.new()
	q.size = glow_size
	_mesh(q, Vector3(glow_c.x, glow_c.y, 0.004), glow)
	_groups.append([core, inner, outer, glow, on_at, col, 1.0])


func _halo_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.disable_receive_shadows = true
	return m


## Miter direction and length at point i (unit normal of the bisector, scale to keep width).
func _miter(pts: PackedVector2Array, i: int, closed: bool) -> Array:
	var n := pts.size()
	var has_prev := closed or i > 0
	var has_next := closed or i < n - 1
	var d_in := (pts[i] - pts[(i - 1 + n) % n]).normalized() if has_prev else Vector2.ZERO
	var d_out := (pts[(i + 1) % n] - pts[i]).normalized() if has_next else Vector2.ZERO
	if not has_prev:
		d_in = d_out
	if not has_next:
		d_out = d_in
	var n_in := Vector2(-d_in.y, d_in.x)
	var n_out := Vector2(-d_out.y, d_out.x)
	var m := (n_in + n_out)
	if m.length() < 0.001:
		m = n_in
	m = m.normalized()
	var s := 1.0 / maxf(m.dot(n_in), 0.4)
	return [m, s, (d_in + d_out).normalized()]


## Flat additive ribbon in the board plane: bright down the middle, alpha 0 at the edges.
func _ribbon(st: SurfaceTool, pts: PackedVector2Array, closed: bool, width: float, z: float, max_miter: float) -> void:
	var n := pts.size()
	var rows: Array = []
	for i in n:
		var mt := _miter(pts, i, closed)
		var off: Vector2 = mt[0] * width * 0.5 * minf(float(mt[1]), max_miter)
		rows.append([pts[i] + off, pts[i], pts[i] - off])
	if closed:
		rows.append(rows[0])
	var cols := [Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for k in 2:
			_tri(st, [a[k], b[k], b[k + 1]], [cols[k], cols[k], cols[k + 1]], z)
			_tri(st, [a[k], b[k + 1], a[k + 1]], [cols[k], cols[k + 1], cols[k + 1]], z)


func _tri(st: SurfaceTool, p: Array, c: Array, z: float) -> void:
	for j in 3:
		st.set_color(c[j])
		st.set_normal(Vector3(0, 0, 1))
		var v: Vector2 = p[j]
		st.add_vertex(Vector3(v.x, v.y, z))


## Round glass tube along the polyline with mitered bends, standing `z` off the board.
func _tube(st: SurfaceTool, pts: PackedVector2Array, closed: bool, r: float, z: float) -> void:
	const SEG := 8
	var n := pts.size()
	var rings: Array = []
	for i in n:
		var mt := _miter(pts, i, closed)
		var side: Vector2 = mt[0]
		var s: float = mt[1]
		var ring := []
		for k in SEG:
			var a := TAU * k / SEG
			var o2 := side * cos(a) * r * s
			ring.append(Vector3(pts[i].x + o2.x, pts[i].y + o2.y, z + sin(a) * r))
		rings.append(ring)
	if closed:
		rings.append(rings[0])
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in SEG:
			var k2 := (k + 1) % SEG
			st.add_vertex(a[k])
			st.add_vertex(b[k])
			st.add_vertex(b[k2])
			st.add_vertex(a[k])
			st.add_vertex(b[k2])
			st.add_vertex(a[k2])


## Moves every vertex of a closed polygon inward by d (either winding).
func _inset(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var area := 0.0
	var n := pts.size()
	for i in n:
		area += pts[i].cross(pts[(i + 1) % n])
	var sgn := 1.0 if area > 0.0 else -1.0 # CCW (y up): inward = left of each edge
	var out := PackedVector2Array()
	for i in n:
		var e1 := (pts[i] - pts[(i - 1 + n) % n]).normalized()
		var e2 := (pts[(i + 1) % n] - pts[i]).normalized()
		var n1 := Vector2(-e1.y, e1.x) * sgn
		var n2 := Vector2(-e2.y, e2.x) * sgn
		var m := (n1 + n2).normalized()
		out.append(pts[i] + m * d / maxf(m.dot(n1), 0.3))
	return out


func _box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mesh(bm, pos, mat)


func _mesh(mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
	return mi
