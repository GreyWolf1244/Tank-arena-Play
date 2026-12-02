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
static func merge_meshes(root: Node3D, list: Array) -> Array[MeshInstance3D]:
	var groups := {}
	for mi: MeshInstance3D in list:
		if mi.mesh == null or mi.material_override == null:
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
	return out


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
	for idx: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		sig += "1" if arr[idx] != null and arr[idx].size() > 0 else "0"
	return sig
