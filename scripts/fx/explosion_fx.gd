class_name ExplosionFx
extends Node3D
## The big stylised explosion (Daniel, 2026-12-17, his purple blast reference): a white-hot core,
## a heap of anime-style cloud puffs in deep purple, magenta, electric blue and lavender that
## billow up and out from a wide base, sharp pink and blue energy spikes stabbing outward, dark
## crystal debris thrown on arcs, and a ring racing along the ground.
##
## Everything is unshaded quads, prisms and boxes driven by one _process (no shaders, no
## particles, no BILLBOARD_PARTICLES). The cloud puff texture is drawn once in code. Frees itself
## when the last piece is gone. Scale 1 = a tank going up (about a 5 m cloud).
##
## ExplosionFx.spawn(parent, pos, size) is the only entry point.

const PALETTE: Array[Color] = [
	Color(0.36, 0.12, 0.62), # deep purple
	Color(0.62, 0.22, 0.95), # purple
	Color(0.95, 0.3, 0.88), # magenta
	Color(0.32, 0.55, 1.0), # electric blue
	Color(0.55, 0.78, 1.0), # pale blue
	Color(0.82, 0.62, 1.0), # lavender
]
const SPIKE_COLORS: Array[Color] = [Color(1.0, 0.42, 0.92), Color(0.45, 0.7, 1.0), Color(0.8, 0.45, 1.0)]
const DEBRIS_COLOR := Color(0.2, 0.08, 0.32)
## Tank destroyed (Daniel, 2026-12-17, his second reference): a black and charcoal smoke heap
## with red-orange fire glowing through the gaps, crimson flame streaks, grey smoke at the
## edges and black rock chunks. Missiles and rockets keep the purple ENERGY style.
const ENERGY := 0
const WRECK := 1
const WRECK_PALETTE: Array[Color] = [
	Color(0.07, 0.05, 0.07), # near black
	Color(0.12, 0.08, 0.11), # charcoal
	Color(0.2, 0.12, 0.17), # plum-black
	Color(0.22, 0.05, 0.07), # dried blood
	Color(0.32, 0.29, 0.31), # grey smoke
]
const WRECK_SPIKES: Array[Color] = [Color(1.0, 0.18, 0.12), Color(0.85, 0.08, 0.2), Color(1.0, 0.45, 0.1)]
const FIRE_COLORS: Array[Color] = [Color(1.0, 0.25, 0.08), Color(1.0, 0.5, 0.12), Color(0.95, 0.12, 0.15)]
const LIFE := 2.8

static var _puff_tex: Array[ImageTexture] = []
static var _glow_tex: GradientTexture2D
static var _quad: QuadMesh
static var _spike_mesh: Mesh
static var _shard_mesh: PrismMesh
static var _ring_mesh: TorusMesh

var size := 1.0
var style := ENERGY
var _t := 0.0
var _puffs: Array = [] ## [mi, mat, vel, r0, r1, life, base color, delay]
var _spikes: Array = [] ## [mi, mat, len, life]
var _debris: Array = [] ## [mi, vel, spin, life]
var _core: Array = [] ## [mi, mat, r, life]
var _ring: Array = [] ## [mi, mat, r]


## Drops a blast at `pos`. size 1 = tank death; 0.5 a rocket; 1.4 a guided missile.
## style: ENERGY (missiles, rockets, mines) or WRECK (a tank or the heli destroyed).
static func spawn(parent: Node, pos: Vector3, p_size := 1.0, p_style := ENERGY) -> ExplosionFx:
	if parent == null or not parent.is_inside_tree():
		return null
	var fx := ExplosionFx.new()
	fx.size = p_size
	fx.style = p_style
	parent.add_child(fx)
	fx.global_position = pos
	return fx


func _ready() -> void:
	_init_assets()
	var lite := Quality.level >= 3 or OS.has_feature("mobile")
	var s := size
	var wreck := style == WRECK
	var pal: Array[Color] = WRECK_PALETTE if wreck else PALETTE
	var spikes: Array[Color] = WRECK_SPIKES if wreck else SPIKE_COLORS
	# White-hot core and a bloom behind it (pink and blue, or orange and red).
	if wreck:
		_add_core(Color(1.0, 0.85, 0.55, 0.9), 2.8 * s, 0.22)
		_add_core(Color(1.0, 0.25, 0.06, 0.7), 6.0 * s, 0.45)
		_add_core(Color(0.8, 0.05, 0.08, 0.45), 9.0 * s, 0.7)
	else:
		_add_core(Color(1.0, 0.97, 1.0, 1.0), 3.6 * s, 0.3)
		_add_core(Color(1.0, 0.45, 0.95, 0.85), 6.5 * s, 0.55)
		_add_core(Color(0.5, 0.6, 1.0, 0.5), 9.0 * s, 0.75)
	# Cloud puffs: a wide low skirt, a tall billowing middle, a few high crowns.
	var n := int(clampf(30.0 * s, 9.0, 40.0) * (0.6 if lite else 1.0))
	for i in n:
		var f := float(i) / float(maxi(n - 1, 1))
		var ang := randf() * TAU
		var layer := randf()
		var dir: Vector3
		if layer < 0.35: # skirt: out along the ground
			dir = Vector3(cos(ang), randf_range(0.05, 0.25), sin(ang))
		elif layer < 0.85: # body
			dir = Vector3(cos(ang) * 0.75, randf_range(0.5, 1.0), sin(ang) * 0.75)
		else: # crown
			dir = Vector3(cos(ang) * 0.3, 1.0, sin(ang) * 0.3)
		dir = dir.normalized()
		var speed := randf_range(5.0, 11.0) * s
		var col: Color = pal[randi() % pal.size()]
		if layer >= 0.85 and randf() < 0.6:
			col = pal[0] # dark tops like the reference
		if wreck and layer < 0.35 and randf() < 0.5:
			col = pal[4] # grey smoke rolling out along the ground
		var r1 := randf_range(2.0, 3.4) * s * (1.2 if layer < 0.35 else 1.0)
		_add_puff(dir * randf_range(0.2, 0.9) * s, dir * speed, 0.35 * s, r1,
				randf_range(1.6, LIFE) * (1.15 if wreck else 1.0), col, f * 0.1)
	# Wreck: fire glowing through the smoke, additive puffs that stay low and inside the heap.
	if wreck:
		var nf := int(clampf(14.0 * s, 5.0, 18.0) * (0.6 if lite else 1.0))
		for i in nf:
			var ang := randf() * TAU
			var dir := Vector3(cos(ang) * 0.8, randf_range(0.2, 0.9), sin(ang) * 0.8).normalized()
			_add_puff(dir * randf_range(0.3, 1.0) * s, dir * randf_range(2.5, 5.5) * s, 0.3 * s,
					randf_range(0.7, 1.25) * s, randf_range(0.9, 1.7), FIRE_COLORS[i % FIRE_COLORS.size()],
					0.02 + randf() * 0.15, true)
	# Energy spikes stabbing out (upper hemisphere and the sides).
	var ns := int(clampf(12.0 * s, 5.0, 16.0) * (0.6 if lite else 1.0))
	for i in ns:
		var a := TAU * float(i) / float(ns) + randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a), randf_range(0.15, 1.3), sin(a)).normalized()
		_add_spike(dir, randf_range(6.0, 11.0) * s, randf_range(0.4, 0.65), spikes[i % spikes.size()], s)
	# Crystal debris.
	var nd := int(clampf(12.0 * s, 4.0, 16.0) * (0.5 if lite else 1.0))
	for i in nd:
		var a := randf() * TAU
		var v := Vector3(cos(a) * randf_range(4.0, 11.0), randf_range(6.0, 15.0), sin(a) * randf_range(4.0, 11.0)) * sqrt(s)
		_add_debris(v, randf_range(0.12, 0.32) * sqrt(s) * (1.5 if wreck else 1.0))
	# Ground ring.
	var rm := MeshInstance3D.new()
	rm.mesh = _ring_mesh
	var rmat := _mat(Color(0.85, 0.12, 0.08, 0.6) if wreck else Color(0.85, 0.4, 1.0, 0.8), false)
	rm.material_override = rmat
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rm)
	rm.position = Vector3(0, -0.4 * s + 0.15, 0)
	rm.scale = Vector3.ONE * 0.5
	_ring = [rm, rmat, 10.0 * s]


func _process(delta: float) -> void:
	_t += delta
	var alive := false
	for c in _core:
		var k: float = clampf(_t / c[3], 0.0, 1.0)
		if k < 1.0:
			alive = true
		c[0].scale = Vector3.ONE * c[2] * (0.35 + 0.65 * (1.0 - pow(1.0 - k, 3.0)))
		c[1].albedo_color.a = c[4] * (1.0 - k)
		c[0].visible = k < 1.0
	for p in _puffs:
		var lt: float = _t - p[7]
		if lt < 0.0:
			alive = true
			continue
		var k: float = clampf(lt / p[5], 0.0, 1.0)
		var mi: MeshInstance3D = p[0]
		if k >= 1.0:
			mi.visible = false
			continue
		alive = true
		mi.visible = true
		var v: Vector3 = p[2]
		mi.position += v * delta
		p[2] = v * exp(-3.2 * delta) + Vector3(0, 1.6 * size, 0) * delta # drag, then a slow rise
		var grow: float = 1.0 - pow(1.0 - minf(k * 4.0, 1.0), 3.0)
		var r: float = lerpf(p[3], p[4], grow)
		mi.scale = Vector3.ONE * r
		# Hot white-pink at birth, the puff's own colour, then a darker smoky tone as it fades.
		var base: Color = p[6]
		var col: Color
		if p[8]: # fire: hot yellow-white, its own red-orange, dying to dark red
			if k < 0.15:
				col = Color(1, 0.92, 0.6).lerp(base, k / 0.15)
			else:
				col = base.lerp(Color(0.35, 0.02, 0.02), (k - 0.15) / 0.85)
			col.a = 0.85 * (1.0 - k)
			p[1].albedo_color = col
			continue
		if style == WRECK: # smoke born glowing orange-red, then goes black
			if k < 0.04:
				col = Color(1.0, 0.55, 0.2).lerp(Color(0.75, 0.1, 0.06), k / 0.04)
			elif k < 0.16:
				col = Color(0.75, 0.1, 0.06).lerp(base, (k - 0.04) / 0.12)
			else:
				col = base.lerp(base.lerp(Color(0.2, 0.19, 0.21), 0.15), (k - 0.16) / 0.84)
		elif k < 0.12:
			col = Color(1, 0.92, 1).lerp(base.lightened(0.35), k / 0.12)
		elif k < 0.5:
			col = base.lightened(0.35).lerp(base, (k - 0.12) / 0.38)
		else:
			col = base.lerp(base.darkened(0.45), (k - 0.5) / 0.5)
		col.a = 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		p[1].albedo_color = col
	for sp in _spikes:
		var k: float = clampf(_t / sp[3], 0.0, 1.0)
		var mi: MeshInstance3D = sp[0]
		if k >= 1.0:
			mi.visible = false
			continue
		alive = true
		var out: float = 1.0 - pow(1.0 - minf(k * 4.0, 1.0), 2.0)
		var thin: float = 1.0 - k * 0.7
		mi.scale = Vector3(thin * sp[4], sp[2] * out, thin * sp[4])
		sp[1].albedo_color.a = 0.95 * (1.0 - k * k)
	for d in _debris:
		var k: float = clampf(_t / d[3], 0.0, 1.0)
		var mi: MeshInstance3D = d[0]
		if k >= 1.0 or mi.position.y < -1.5 * size:
			mi.visible = false
			continue
		alive = true
		var v: Vector3 = d[1]
		v.y -= 22.0 * delta
		d[1] = v
		mi.position += v * delta
		mi.rotate(d[2].normalized(), d[2].length() * delta)
		if k > 0.75:
			mi.scale = Vector3.ONE * (1.0 - (k - 0.75) / 0.25)
	if not _ring.is_empty():
		var k := clampf(_t / 0.6, 0.0, 1.0)
		var rm: MeshInstance3D = _ring[0]
		rm.scale = Vector3(1, 0.2, 1) * lerpf(0.5, _ring[2], 1.0 - pow(1.0 - k, 2.0))
		_ring[1].albedo_color.a = 0.8 * (1.0 - k)
		rm.visible = k < 1.0
		if k < 1.0:
			alive = true
	if not alive or _t > LIFE + 0.5:
		queue_free()


# ---------------------------------------------------------------- pieces

func _add_core(col: Color, r: float, life: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	var m := _mat(col, true, _glow_tex)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = Vector3(0, 0.5 * size, 0)
	_core.append([mi, m, r, life, col.a])


func _add_puff(pos: Vector3, vel: Vector3, r0: float, r1: float, life: float, col: Color, delay: float, fire := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	var m := _mat(col, fire, _puff_tex[randi() % _puff_tex.size()])
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.render_priority = 3 if fire else 1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = delay <= 0.0
	add_child(mi)
	mi.position = pos
	mi.scale = Vector3.ONE * r0
	_puffs.append([mi, m, vel, r0, r1, life, col, delay, fire])


func _add_spike(dir: Vector3, length: float, life: float, col: Color, width := 1.0) -> void:
	var pivot := MeshInstance3D.new()
	pivot.mesh = _spike_mesh
	var m := _mat(Color(col.r, col.g, col.b, 0.95), false)
	m.render_priority = 2
	pivot.material_override = m
	pivot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pivot)
	pivot.position = Vector3(0, 0.4 * size, 0)
	# The prism points along +Y from its base; turn +Y onto dir.
	var up := Vector3.UP
	var axis := up.cross(dir)
	if axis.length() > 0.001:
		pivot.basis = Basis(axis.normalized(), up.angle_to(dir))
	pivot.scale = Vector3(1, 0.01, 1)
	_spikes.append([pivot, m, length, life, width])


func _add_debris(vel: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _shard_mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.06, 0.04, 0.05).lerp(Color(0.4, 0.05, 0.06), randf() * 0.35) if style == WRECK \
			else DEBRIS_COLOR.lerp(Color(0.45, 0.2, 0.7), randf() * 0.4)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = Vector3(randf_range(-0.4, 0.4), 0.5, randf_range(-0.4, 0.4)) * size
	mi.scale = Vector3.ONE
	mi.basis = Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)).scaled(Vector3.ONE * r)
	_debris.append([mi, vel, Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), randf_range(1.1, 1.8)])


static func _mat(col: Color, additive: bool, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	if tex != null:
		m.albedo_texture = tex
	return m


static func _init_assets() -> void:
	if _quad != null:
		return
	_quad = QuadMesh.new()
	_quad.size = Vector2(2, 2)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0
	cyl.bottom_radius = 0.42
	cyl.height = 1.0
	cyl.radial_segments = 4
	cyl.rings = 1
	# Base at the pivot, tip along +Y.
	var arr := cyl.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].y += 0.5
	arr[Mesh.ARRAY_VERTEX] = verts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_spike_mesh = am
	_shard_mesh = PrismMesh.new()
	_shard_mesh.size = Vector3(1.0, 1.6, 0.7)
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.94
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 4
	_glow_tex = GradientTexture2D.new()
	_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	_glow_tex.fill_from = Vector2(0.5, 0.5)
	_glow_tex.fill_to = Vector2(1.0, 0.5)
	_glow_tex.width = 64
	_glow_tex.height = 64
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	_glow_tex.gradient = g
	for v in 3:
		_puff_tex.append(_make_puff(v))



## A cartoon cloud puff: a lumpy blob of overlapping circles, lit from the top left with a hard
## step (anime cel look) and a darker underside, soft 1.5 px edge. Greyscale; colour comes from
## the material.
static func _make_puff(seed_v: int) -> ImageTexture:
	const N := 96
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + seed_v * 104729
	var blobs: Array = [[Vector2(48, 50), 30.0]]
	for i in 7:
		var a := rng.randf() * TAU
		var d := rng.randf_range(14.0, 24.0)
		blobs.append([Vector2(48, 50) + Vector2(cos(a), sin(a)) * d, rng.randf_range(12.0, 19.0)])
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var light := Vector2(-0.6, -0.8).normalized()
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5)
			var best := -1e9
			var best_n := Vector2.ZERO
			for b in blobs:
				var c: Vector2 = b[0]
				var r: float = b[1]
				var sd := r - p.distance_to(c) # >0 inside
				if sd > best:
					best = sd
					best_n = (p - c) / r
			if best < -1.5:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			var alpha := clampf((best + 1.5) / 3.0, 0.0, 1.0)
			# Cel shading: lit rim toward the light, mid body, dark underside.
			var lit := best_n.dot(light) # -1..1 across each lump
			var shade := 0.78
			if lit > 0.35:
				shade = 1.0
			elif lit < -0.45:
				shade = 0.55
			# Lump borders read as darker creases.
			if best < 2.5:
				shade *= 0.88
			var cy := float(y) / N
			shade *= lerpf(1.05, 0.82, cy)
			img.set_pixel(x, y, Color(shade, shade, shade, alpha))
	return ImageTexture.create_from_image(img)
