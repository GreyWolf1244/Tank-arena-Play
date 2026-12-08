class_name ElectricArcs
extends Node3D
## Blue electric arcs (Enforcer: the tread clamp, Electric Charge's stun, charged rounds on the
## barrel). Jagged bolts jump between random points inside one or more local boxes and are
## re-drawn every FLICKER seconds; each bolt is a ribbon of two crossed quads per segment in one
## ArrayMesh (one draw call), additive and unshaded. Optional sparks (CPUParticles3D quads with
## BILLBOARD_ENABLED, never BILLBOARD_PARTICLES on Compatibility) and a flickering blue light.
## No shaders. Frees itself when `life` runs out (life <= 0 = until freed).

const FLICKER := 0.055
const COLOR := Color(0.45, 0.75, 1.0)

var boxes: Array[AABB] = [] ## local-space boxes the bolts live in
var bolts := 4
var segments := 6
var width := 0.05
var jitter := 0.22 ## how far a bolt's kinks wander, as a share of its length
var life := 0.0
var sparks := true
var light_energy := 1.6
var intensity := 1.0 ## 0..1 fades everything (set by the owner)

var _t := 0.0
var _flick := 0.0
var _mi: MeshInstance3D
var _mesh: ArrayMesh
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _rng := RandomNumberGenerator.new()

static var _mat: StandardMaterial3D
static var _spark_mat: StandardMaterial3D
static var _spark_tex: GradientTexture2D


func _ready() -> void:
	_rng.randomize()
	if boxes.is_empty():
		boxes.append(AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE))
	_mesh = ArrayMesh.new()
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.material_override = material()
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	if light_energy > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = COLOR
		_light.omni_range = 6.0
		_light.shadow_enabled = false
		_light.position = boxes[0].get_center()
		add_child(_light)
	if sparks:
		_sparks = CPUParticles3D.new()
		_sparks.amount = 40
		_sparks.lifetime = 0.45
		_sparks.local_coords = false
		_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_sparks.emission_box_extents = boxes[0].size * 0.5 + Vector3(0.1, 0.1, 0.1)
		_sparks.position = boxes[0].get_center()
		_sparks.direction = Vector3.UP
		_sparks.spread = 90.0
		_sparks.initial_velocity_min = 2.0
		_sparks.initial_velocity_max = 6.0
		_sparks.gravity = Vector3(0, -9.0, 0)
		_sparks.scale_amount_min = 0.14
		_sparks.scale_amount_max = 0.3
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.5, 0.8, 1.0, 1), Color(0.2, 0.45, 1.0, 0)])
		_sparks.color_ramp = g
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		_sparks.mesh = q
		_sparks.material_override = _spark_material()
		_sparks.emitting = true
		add_child(_sparks)
	_rebuild()


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Plain alpha, not additive: additive blue vanishes over the pale concrete.
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.no_depth_test = false
	return _mat


static func _spark_material() -> StandardMaterial3D:
	if _spark_mat == null:
		_spark_tex = GradientTexture2D.new()
		_spark_tex.fill = GradientTexture2D.FILL_RADIAL
		_spark_tex.fill_from = Vector2(0.5, 0.5)
		_spark_tex.fill_to = Vector2(1.0, 0.5)
		_spark_tex.width = 32
		_spark_tex.height = 32
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
		_spark_tex.gradient = g
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_spark_mat.albedo_texture = _spark_tex
		_spark_mat.vertex_color_use_as_albedo = true
		_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_spark_mat.billboard_keep_scale = true
	return _spark_mat


func _process(delta: float) -> void:
	_t += delta
	if life > 0.0 and _t >= life:
		queue_free()
		return
	_flick -= delta
	if _flick <= 0.0:
		_flick = FLICKER * _rng.randf_range(0.7, 1.4)
		_rebuild()
	if _light != null:
		_light.light_energy = light_energy * intensity * (0.5 + 0.8 * _rng.randf())
	if _sparks != null:
		_sparks.emitting = intensity > 0.2


## A fresh set of bolts.
func _rebuild() -> void:
	_mesh.clear_surfaces()
	if intensity <= 0.01 or not visible:
		return
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for b in bolts:
		if _rng.randf() > 0.85:
			continue # some flicker off
		# Bolts crawl over the outside of the boxes (inside a hull they'd be hidden).
		var box: AABB = boxes[_rng.randi() % boxes.size()].grow(0.08)
		var a := _rand_on(box)
		var z := a
		for k in 8:
			z = _rand_on(box)
			var dd := a.distance_to(z)
			if dd > 0.5 and dd < maxf(box.size.length() * 0.5, 0.8):
				break
		var pts: Array[Vector3] = [a]
		var len := a.distance_to(z)
		for s in range(1, segments):
			var p := a.lerp(z, float(s) / segments)
			p += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * len * jitter / segments * 2.0
			pts.append(p)
		pts.append(z)
		var bright := _rng.randf_range(0.6, 1.0) * intensity
		var c := Color(0.2, 0.62, 1.0, minf(bright * 1.2, 1.0))
		for i in pts.size() - 1:
			_ribbon(verts, cols, pts[i], pts[i + 1], width * (1.0 if i % 2 == 0 else 0.7), c)
		# A thin bright core.
		var core := Color(0.88, 0.95, 1.0, bright)
		for i in pts.size() - 1:
			_ribbon(verts, cols, pts[i] + (pts[i + 1] - pts[i]) * 0.0, pts[i + 1], width * 0.4, core)
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## A random point on the box's surface (any face but the bottom).
func _rand_on(box: AABB) -> Vector3:
	var p := _rand_in(box)
	var f := _rng.randi() % 5
	match f:
		0: p.x = box.position.x
		1: p.x = box.end.x
		2: p.z = box.position.z
		3: p.z = box.end.z
		_: p.y = box.end.y
	return p


func _rand_in(box: AABB) -> Vector3:
	return box.position + Vector3(_rng.randf() * box.size.x, _rng.randf() * box.size.y, _rng.randf() * box.size.z)


## Two crossed quads along a -> b, so the bolt reads from any side.
static func _ribbon(verts: PackedVector3Array, cols: PackedColorArray, a: Vector3, b: Vector3, w: float, c: Color) -> void:
	var d := (b - a).normalized()
	var ref := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := d.cross(ref).normalized() * w
	var v := d.cross(u).normalized() * w
	for o: Vector3 in [u, v]:
		verts.append_array(PackedVector3Array([a - o, a + o, b + o, a - o, b + o, b - o]))
		for k in 6:
			cols.append(c)
