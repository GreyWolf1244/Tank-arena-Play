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
			for p: Vector2 in [profile[0], profile[i], profile[i + 1]]:
				st.set_normal(Vector3(side, 0.0, 0.0))
				st.add_vertex(Vector3(side * hx, p.y, p.x))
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
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.add_vertex(v[idx])
	return st.commit()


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
