class_name Effects
extends RefCounted
## Cheap, browser-friendly visual effects: glowing flashes and floating combat text.

static var _sphere: SphereMesh


static func flash(parent: Node, pos: Vector3, color: Color, size := 1.0, life := 0.25) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 12
		_sphere.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * size * 0.3
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)


static func floating_text(parent: Node, pos: Vector3, text: String, color: Color, size := 96) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.outline_size = 18
	label.modulate = color
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0006
	parent.add_child(label)
	label.global_position = pos + Vector3(0, 1.0, 0)
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "global_position:y", label.global_position.y + 2.5, 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 1.2).set_delay(0.4)
	tw.tween_property(label, "outline_modulate:a", 0.0, 1.2).set_delay(0.4)
	tw.chain().tween_callback(label.queue_free)


# ---------------------------------------------------------------- drift: skid marks + dust
## A sliding tank leaves a dark mark under each track and kicks up dust (Tank._slide_fx). Both
## are pooled (oldest reused), unshaded, no particles or shaders, so they cost next to nothing.
const SKID_POOL := 160
const SKID_LIFE := 4.0
const DUST_POOL := 48
const DUST_LIFE := 0.7
static var _skids: Array = [] ## [MeshInstance3D, StandardMaterial3D, born]
static var _skid_i := 0
static var _dusts: Array = []
static var _dust_i := 0
static var _skid_mesh: PlaneMesh
static var _dust_mesh: SphereMesh


static func skid(parent: Node, tank: Node3D, amount: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var t := tank as Tank
	if t == null:
		return
	var v := t.velocity
	v.y = 0.0
	if v.length() < 1.0:
		return
	var dir := v.normalized()
	_start_fader(parent)
	var now := Time.get_ticks_msec() / 1000.0
	var up := t.global_basis.y
	var right := t.global_basis.x
	var half := t.data.hull_size.x * 0.38
	var len := clampf(v.length() * 0.075, 0.4, 1.6)
	for sx in [-1.0, 1.0]:
		var p: Vector3 = t.global_position + right * (sx * half) + up * 0.04 - t.global_basis.z * (t.data.hull_size.z * -0.2)
		var mark := _next_skid(parent)
		var mi: MeshInstance3D = mark[0]
		var mat: StandardMaterial3D = mark[1]
		mark[2] = now
		mat.albedo_color = Color(0.07, 0.06, 0.05, 0.5 * clampf(0.35 + amount, 0.0, 1.0))
		var z := dir
		var x := up.cross(z).normalized()
		z = x.cross(up).normalized()
		mi.global_transform = Transform3D(Basis(x * 0.55, up, z * len), p)
		mi.visible = true
	var d := _next_dust(parent)
	var dm: MeshInstance3D = d[0]
	var dmat: StandardMaterial3D = d[1]
	d[2] = now
	var side := -signf(t.lat_speed) # dust flies off the outside of the slide
	dm.global_position = t.global_position + right * (side * half) + t.global_basis.z * (t.data.hull_size.z * 0.35) + Vector3(0, 0.5, 0)
	dm.scale = Vector3.ONE * (0.8 + amount)
	dmat.albedo_color = Color(0.72, 0.66, 0.55, 0.45 * clampf(0.4 + amount, 0.0, 1.0))
	dm.visible = true
	d[3] = right * (side * (2.0 + 3.0 * amount)) + Vector3(0, 1.4, 0)


static func _next_skid(parent: Node) -> Array:
	if _skid_mesh == null:
		_skid_mesh = PlaneMesh.new()
		_skid_mesh.size = Vector2(1, 1)
	_prune(_skids)
	if _skids.size() < SKID_POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = _skid_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
		parent.add_child(mi)
		var e := [mi, mat, 0.0]
		_skids.append(e)
		return e
	_skid_i = (_skid_i + 1) % _skids.size()
	return _skids[_skid_i]


static func _next_dust(parent: Node) -> Array:
	if _dust_mesh == null:
		_dust_mesh = SphereMesh.new()
		_dust_mesh.radius = 0.5
		_dust_mesh.height = 1.0
		_dust_mesh.radial_segments = 8
		_dust_mesh.rings = 4
	_prune(_dusts)
	if _dusts.size() < DUST_POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = _dust_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = mat
		parent.add_child(mi)
		var e := [mi, mat, 0.0, Vector3.ZERO]
		_dusts.append(e)
		return e
	_dust_i = (_dust_i + 1) % _dusts.size()
	return _dusts[_dust_i]


## Drops pool entries whose node was freed (a new match, the arena rebuilt).
static func _prune(pool: Array) -> void:
	for i in range(pool.size() - 1, -1, -1):
		if not is_instance_valid(pool[i][0]):
			pool.remove_at(i)


static var _fader: Node


static func _start_fader(parent: Node) -> void:
	if is_instance_valid(_fader):
		return
	_fader = SkidFader.new()
	_fader.name = "SkidFader"
	parent.add_child(_fader)


static func fade_tick(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for e in _skids:
		if not is_instance_valid(e[0]) or not e[0].visible:
			continue
		var age: float = now - float(e[2])
		if age > SKID_LIFE:
			e[0].visible = false
		elif age > SKID_LIFE * 0.6:
			var m: StandardMaterial3D = e[1]
			m.albedo_color.a = maxf(m.albedo_color.a - delta * 0.35, 0.0)
	for e in _dusts:
		if not is_instance_valid(e[0]) or not e[0].visible:
			continue
		var age: float = now - float(e[2])
		if age > DUST_LIFE:
			e[0].visible = false
			continue
		var mi: MeshInstance3D = e[0]
		mi.global_position += (e[3] as Vector3) * delta
		e[3] = (e[3] as Vector3) * exp(-3.0 * delta)
		mi.scale += Vector3.ONE * delta * 2.2
		var m: StandardMaterial3D = e[1]
		m.albedo_color.a = maxf(m.albedo_color.a - delta * 0.6, 0.0)


class SkidFader extends Node:
	func _process(delta: float) -> void:
		Effects.fade_tick(delta)
