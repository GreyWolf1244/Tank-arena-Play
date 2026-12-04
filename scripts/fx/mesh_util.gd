class_name MeshUtil
extends RefCounted
## Small helpers for the placeholder low-poly models.


## Extrudes a side profile (points as Vector2(z, y), convex, in order) across X into a flat-shaded mesh.
static func extrude_profile(profile: PackedVector2Array, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := width * 0.5
	var n := profile.size()
	var centroid := Vector2.ZERO
	for p in profile:
		centroid += p
	centroid /= float(n)
	# Side caps (fan triangulation, profile is convex).
	for side: float in [-1.0, 1.0]:
		for i in range(1, n - 1):
			_tri(st, Vector3(side, 0.0, 0.0), [
				Vector3(side * hx, profile[0].y, profile[0].x),
				Vector3(side * hx, profile[i].y, profile[i].x),
				Vector3(side * hx, profile[i + 1].y, profile[i + 1].x)])
	# Faces along each profile edge.
	for i in n:
		var a := profile[i]
		var b := profile[(i + 1) % n]
		var d := b - a
		var n2 := Vector2(-d.y, d.x).normalized()
		if n2.dot((a + b) * 0.5 - centroid) < 0.0:
			n2 = -n2
		var nrm := Vector3(0.0, n2.y, n2.x)
		var v: Array[Vector3] = [
			Vector3(-hx, a.y, a.x), Vector3(hx, a.y, a.x),
			Vector3(hx, b.y, b.x), Vector3(-hx, b.y, b.x),
		]
		_tri(st, nrm, [v[0], v[1], v[2]])
		_tri(st, nrm, [v[0], v[2], v[3]])
	return st.commit()


## Lofts a flat-shaded solid through rings of points (each ring the same point count, in the
## same order). Ring i connects to ring i+1; the first and last rings are capped. Faces wind
## outward from the solid's centre, so it suits convex-ish shapes (hulls, turrets, barrels).
## UVs and tangents are filled so it merges with BoxMesh parts.
static func loft(rings: Array, cap_start := true, cap_end := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	var count := 0
	for r: PackedVector3Array in rings:
		for p in r:
			center += p
			count += 1
	center /= float(maxi(count, 1))
	for i in rings.size() - 1:
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[i + 1]
		var n := a.size()
		for k in n:
			var p0 := a[k]
			var p1 := a[(k + 1) % n]
			var p2 := b[(k + 1) % n]
			var p3 := b[k]
			_face(st, [p0, p1, p2], center)
			_face(st, [p0, p2, p3], center)
	if cap_start:
		_cap(st, rings[0], center)
	if cap_end:
		_cap(st, rings[rings.size() - 1], center)
	st.generate_tangents()
	return st.commit()


static func _cap(st: SurfaceTool, ring: PackedVector3Array, center: Vector3) -> void:
	var c := Vector3.ZERO
	for p in ring:
		c += p
	c /= float(ring.size())
	for k in ring.size():
		_face(st, [c, ring[k], ring[(k + 1) % ring.size()]], center)


static func _face(st: SurfaceTool, v: Array, center: Vector3) -> void:
	var n: Vector3 = (v[1] - v[0]).cross(v[2] - v[0])
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var mid: Vector3 = (v[0] + v[1] + v[2]) / 3.0
	# Godot front faces are clockwise seen from outside: cross(b-a, c-a) points inward.
	var order := [0, 2, 1]
	if n.dot(mid - center) < 0.0:
		n = -n
		order = [0, 1, 2]
	for idx: int in order:
		var p: Vector3 = v[idx]
		st.set_normal(n)
		st.set_uv(Vector2(p.x + p.z, p.y) if absf(n.y) < 0.7 else Vector2(p.x, p.z))
		st.add_vertex(p)


## Ring of points in a plane: pts are 2D (a, b) mapped onto axes (ax, bx) at offset `at`.
static func ring(pts: PackedVector2Array, ax: Vector3, bx: Vector3, at: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in pts:
		out.append(at + ax * p.x + bx * p.y)
	return out


## Adds a triangle wound so its front face (clockwise in Godot) faces along n.
static func _tri(st: SurfaceTool, n: Vector3, v: Array) -> void:
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for idx: int in order:
		st.set_normal(n)
		st.add_vertex(v[idx])


static func material(color: Color, emission := 0.0, roughness := 0.45, metallic := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


## Format bits that must match for meshes to share one merged surface.
const MERGE_FORMAT_MASK := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR


## Merges MeshInstance3D nodes into one per material (and shadow setting and vertex format),
## so the renderer issues one draw call per group. `root` is the node the merged meshes are
## added to; transforms are taken relative to it. Returns the new MeshInstance3Ds.
##
## Plain-colour materials (no texture, no emission, opaque; not listed in `keep`) are folded
## into ONE vertex-coloured mesh per root, so a tank's wheels, hubs, stripes, glass and so on
## cost a single draw call instead of one each. `keep` lists materials that change at runtime
## (e.g. a tank's paint that darkens on death) and must stay separate.
static func merge_meshes(root: Node3D, list: Array, keep: Array = []) -> Array[MeshInstance3D]:
	var groups := {}
	var flat: Array = []
	for mi: MeshInstance3D in list:
		if mi.mesh == null or mi.material_override == null:
			continue
		if _is_flat(mi.material_override) and not keep.has(mi.material_override) and _has_normals(mi.mesh):
			flat.append(mi)
			continue
		var key := [mi.material_override, mi.cast_shadow, _format_sig(mi.mesh)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	var out: Array[MeshInstance3D] = []
	for key in groups:
		var items: Array = groups[key]
		if items.size() < 2:
			out.append(items[0])
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi: MeshInstance3D in items:
			var xf: Transform3D = inv * mi.global_transform if root.is_inside_tree() else _local_to(root, mi)
			for surf in mi.mesh.get_surface_count():
				st.append_from(mi.mesh, surf, xf)
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		merged.material_override = key[0]
		merged.cast_shadow = key[1]
		merged.name = "Merged"
		for mi: MeshInstance3D in items:
			mi.get_parent().remove_child(mi)
			mi.queue_free()
		root.add_child(merged)
		out.append(merged)
	if flat.size() >= 2:
		out.append(_merge_flat(root, flat, inv))
	elif flat.size() == 1:
		out.append(flat[0])
	return out


static var _flat_mat: StandardMaterial3D

## The one material every flat-colour merged mesh uses (colour comes from the vertices).
static func flat_material() -> StandardMaterial3D:
	if _flat_mat == null:
		_flat_mat = StandardMaterial3D.new()
		_flat_mat.vertex_color_use_as_albedo = true
		_flat_mat.roughness = 0.6
		_flat_mat.metallic = 0.3
		_flat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flat_mat


static func _is_flat(m: Material) -> bool:
	var s := m as StandardMaterial3D
	if s == null or s.get_class() != "StandardMaterial3D":
		return false
	return s.albedo_texture == null and not s.emission_enabled and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and s.albedo_color.a >= 0.999 and not s.normal_enabled and not s.vertex_color_use_as_albedo \
		and s.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL


static func _has_normals(mesh: Mesh) -> bool:
	if mesh.get_surface_count() == 0 or (mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES):
		return false
	var arr := mesh.surface_get_arrays(0)
	return arr[Mesh.ARRAY_NORMAL] != null and arr[Mesh.ARRAY_NORMAL].size() > 0


static func _merge_flat(root: Node3D, items: Array, inv: Transform3D) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for mi: MeshInstance3D in items:
		var xf: Transform3D = inv * mi.global_transform if root.is_inside_tree() else _local_to(root, mi)
		var nb := xf.basis.inverse().transposed()
		var col: Color = (mi.material_override as StandardMaterial3D).albedo_color
		for surf in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(surf)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var base := verts.size()
			for i in v.size():
				verts.append(xf * v[i])
				norms.append((nb * n[i]).normalized())
				cols.append(col)
			var ii = arr[Mesh.ARRAY_INDEX]
			if ii != null and ii.size() > 0:
				for k in ii:
					idx.append(base + k)
			else:
				for k in v.size():
					idx.append(base + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var merged := MeshInstance3D.new()
	merged.mesh = am
	merged.material_override = flat_material()
	merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	merged.name = "MergedFlat"
	for mi: MeshInstance3D in items:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	root.add_child(merged)
	return merged


## Replaces materials that are identical in every saved property with one shared instance,
## so merge_meshes can put their meshes in one group. Only for static scenery.
static func dedupe_materials(list: Array) -> void:
	var seen := {}
	for mi: MeshInstance3D in list:
		var m := mi.material_override
		if m == null:
			continue
		var key := _mat_key(m)
		if seen.has(key):
			mi.material_override = seen[key]
		else:
			seen[key] = m


static func _mat_key(m: Material) -> String:
	var parts := PackedStringArray([m.get_class()])
	for p in m.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.name != "resource_name" and p.name != "resource_path":
			var v = m.get(p.name)
			parts.append(str(v.get_instance_id()) if v is Object else str(v))
	return "|".join(parts)


## Transform of `n` relative to its ancestor `root`, for nodes not yet in the tree.
static func _local_to(root: Node3D, n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent() as Node3D
	while p != null and p != root:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


## Which vertex attributes a mesh's first surface carries, as a short string.
static func _format_sig(mesh: Mesh) -> String:
	var arr := mesh.surface_get_arrays(0)
	var sig := ""
	# Indexed and non-indexed surfaces don't append into one SurfaceTool cleanly.
	for idx: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		sig += "1" if arr[idx] != null and arr[idx].size() > 0 else "0"
	return sig
