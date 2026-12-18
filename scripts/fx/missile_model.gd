class_name MissileModel
extends Node3D
## The look every missile and rocket in the game shares (Daniel, 2026-12-17, his purple rocket
## reference): a hexagonal gunmetal-and-violet body, a faceted glossy purple nose, chunky light
## grey armour plates, glowing violet strips, swept dark purple tail fins and canards, and a
## flickering violet exhaust flame with a white-hot core.
##
## Built at unit length along -Z (nose forward) and scaled to `length`. The solid parts are built
## once, merged by material and shared by every missile, so one costs a handful of draw calls.
## The flame is additive and unshaded (no shaders, glow stays off).

const BODY := Color(0.15, 0.11, 0.21)
const GUNMETAL := Color(0.2, 0.2, 0.24)
const PLATE := Color(0.78, 0.78, 0.84)
const NOSE := Color(0.5, 0.16, 0.92)
const FIN := Color(0.27, 0.12, 0.46)
const STRIP := Color(0.78, 0.4, 1.0)
const FLAME := Color(0.55, 0.2, 1.0)
const FLAME_HOT := Color(1.0, 0.75, 1.0)

var length := 1.3
## Exhaust length relative to the body (a guided missile's is longer).
var flame_scale := 1.0
var unlit := false ## no exhaust (missiles hanging in a bomb bay)

static var _parts: Array = [] ## [mesh, material, transform]
static var _flame_mesh: Mesh
static var _flame_mat: StandardMaterial3D
static var _flame_out_mat: StandardMaterial3D
static var _core_mesh: SphereMesh
static var _core_mat: StandardMaterial3D

var _flame: MeshInstance3D
var _flame_out: MeshInstance3D
var _t := randf() * 10.0


func _ready() -> void:
	if _parts.is_empty():
		_build_shared()
	for p in _parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = p[1]
		mi.transform = p[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	scale = Vector3.ONE * length
	if unlit:
		set_process(false)
		return
	var core := MeshInstance3D.new()
	core.mesh = _core_mesh
	core.material_override = _core_mat
	core.position = Vector3(0, 0, 0.5)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	_flame = MeshInstance3D.new()
	_flame.mesh = _flame_mesh
	_flame.material_override = _flame_mat
	_flame.position = Vector3(0, 0, 0.5)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_flame_out = MeshInstance3D.new()
	_flame_out.mesh = _flame_mesh
	_flame_out.material_override = _flame_out_mat
	_flame_out.position = Vector3(0, 0, 0.48)
	_flame_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame_out)
	scale = Vector3.ONE * length


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var f := 1.0 + 0.18 * sin(_t * 47.0) + 0.12 * sin(_t * 83.0 + 1.3)
	_flame.scale = Vector3(1.0, 1.0, f * flame_scale)
	_flame_out.scale = Vector3(1.6, 1.6, (1.25 + 0.25 * sin(_t * 31.0)) * flame_scale)


static func _build_shared() -> void:
	var root := Node3D.new()
	var body := MeshUtil.material(BODY, 0.0, 0.35, 0.6)
	var gun := MeshUtil.material(GUNMETAL, 0.0, 0.4, 0.6)
	var plate := MeshUtil.material(PLATE, 0.0, 0.5, 0.2)
	var nose := MeshUtil.material(NOSE, 0.9, 0.2, 0.5)
	var fin := MeshUtil.material(FIN, 0.25, 0.4, 0.4)
	var strip := MeshUtil.material(STRIP, 1.6)
	var list: Array = []
	# Hull sections, tail to nose.
	list.append(_hex(root, 0.062, 0.07, 0.08, 0.465, gun)) # nozzle
	list.append(_hex(root, 0.094, 0.094, 0.17, 0.34, gun)) # tail block
	list.append(_hex(root, 0.088, 0.088, 0.45, 0.03, body)) # main body
	list.append(_hex(root, 0.099, 0.099, 0.07, -0.16, gun)) # front collar
	list.append(_hex(root, 0.1, 0.1, 0.06, 0.2, plate)) # rear collar band
	# Nose: a long faceted cone, a darker tip ring behind it.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.095
	cone.height = 0.34
	cone.radial_segments = 6
	cone.rings = 1
	list.append(_mi(root, cone, Vector3(0, 0, -0.365), Vector3(-PI * 0.5, 0, 0), nose))
	# Armour plates around the body, two rows, offset like the reference.
	for row in 2:
		for k in 3:
			var a := TAU * k / 3.0 + (0.0 if row == 0 else PI / 3.0) + PI / 6.0
			var bm := BoxMesh.new()
			bm.size = Vector3(0.085, 0.03, 0.12)
			var pos := Vector3(cos(a), sin(a), 0) * 0.092 + Vector3(0, 0, -0.07 if row == 0 else 0.11)
			list.append(_mi(root, bm, pos, Vector3(0, 0, a - PI * 0.5), plate))
	# Glowing violet strips between the plates.
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2.0
		var sm := BoxMesh.new()
		sm.size = Vector3(0.022, 0.012, 0.1)
		list.append(_mi(root, sm, Vector3(cos(a), sin(a), 0) * 0.093 + Vector3(0, 0, 0.02), Vector3(0, 0, a - PI * 0.5), strip))
		var sm2 := BoxMesh.new()
		sm2.size = Vector3(0.018, 0.012, 0.05)
		list.append(_mi(root, sm2, Vector3(cos(a + PI / 3.0), sin(a + PI / 3.0), 0) * 0.1 + Vector3(0, 0, 0.3), Vector3(0, 0, a + PI / 3.0 - PI * 0.5), strip))
	# Swept tail fins and small canards, in an X.
	var tail := MeshUtil.extrude_profile(PackedVector2Array([
		Vector2(0.2, 0.07), Vector2(0.43, 0.07), Vector2(0.5, 0.25), Vector2(0.41, 0.26)]), 0.016)
	var canard := MeshUtil.extrude_profile(PackedVector2Array([
		Vector2(-0.13, 0.08), Vector2(0.0, 0.08), Vector2(0.03, 0.155), Vector2(-0.04, 0.16)]), 0.013)
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * k
		list.append(_mi(root, tail, Vector3.ZERO, Vector3(0, 0, a - PI * 0.5), fin))
		list.append(_mi(root, canard, Vector3.ZERO, Vector3(0, 0, a - PI * 0.5), fin))
		# A violet edge on each tail fin's tip.
		var e := BoxMesh.new()
		e.size = Vector3(0.02, 0.012, 0.09)
		list.append(_mi(root, e, Basis(Vector3.BACK, a - PI * 0.5) * Vector3(0, 0.255, 0.455), Vector3(0, 0, a - PI * 0.5), strip))
	for mi in MeshUtil.merge_meshes(root, list):
		_parts.append([mi.mesh, mi.material_override, mi.transform])
	root.free()
	# Exhaust.
	var fm := CylinderMesh.new()
	fm.top_radius = 0.0
	fm.bottom_radius = 0.065
	fm.height = 0.7
	fm.radial_segments = 8
	fm.rings = 1
	var arr := fm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size(): # base at the origin, tip trailing back along +Z
		var v := verts[i]
		verts[i] = Vector3(v.x, v.z, -v.y + 0.35)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_flame_mesh = am
	_flame_mat = _add(FLAME, 0.8)
	_flame_out_mat = _add(Color(0.85, 0.2, 0.75), 0.3)
	_core_mesh = SphereMesh.new()
	_core_mesh.radius = 0.06
	_core_mesh.height = 0.12
	_core_mesh.radial_segments = 8
	_core_mesh.rings = 4
	_core_mat = _add(FLAME_HOT, 1.0)


static func _hex(root: Node3D, r_front: float, r_back: float, h: float, z: float, mat: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_back # +Y maps to +Z (back)
	c.bottom_radius = r_front
	c.height = h
	c.radial_segments = 6
	c.rings = 1
	return _mi(root, c, Vector3(0, 0, z), Vector3(PI * 0.5, 0, 0), mat)


static func _mi(root: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)
	return mi


static func _add(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, a)
	return m
