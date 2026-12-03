class_name ModelKit
extends RefCounted
## Shared pieces for the detailed tank models (scripts/tank/models/*): materials, decals,
## lofted boxes, octagon rings and road wheels. All parts go through Tank.add_mesh so they
## merge per material and hide/ghost with the tank.

static func wheel(tank: Tank, hull: Node3D, c: Vector3, r: float, side: float, m: Dictionary, track_w: float) -> void:
	var tyre := CylinderMesh.new()
	tyre.top_radius = r
	tyre.bottom_radius = r
	tyre.height = track_w * 0.72
	tyre.radial_segments = 16
	tank.add_mesh(hull, tyre, c, m.wheel, Vector3(0, 0, PI * 0.5))
	var dish := CylinderMesh.new()
	dish.top_radius = r * 0.78
	dish.bottom_radius = r * 0.78
	dish.height = 0.05
	dish.radial_segments = 16
	tank.add_mesh(hull, dish, c + Vector3(side * track_w * 0.37, 0, 0), m.metal, Vector3(0, 0, PI * 0.5))
	var hub := CylinderMesh.new()
	hub.top_radius = r * 0.3
	hub.bottom_radius = r * 0.36
	hub.height = 0.1
	hub.radial_segments = 8
	tank.add_mesh(hull, hub, c + Vector3(side * (track_w * 0.37 + 0.05), 0, 0), m.hub, Vector3(0, 0, PI * 0.5))


static func octagon(r: float, z: float) -> PackedVector3Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	return MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, z))



## A box built as a loft, so it can share a merged mesh with the lofted camo parts
## (BoxMesh and loft surfaces must not be mixed in one merge group).
static func lbox(tank: Tank, parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var h := size * 0.5
	var r := func(z: float) -> PackedVector3Array:
		return MeshUtil.ring(PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]),
			Vector3.RIGHT, Vector3.UP, pos + Vector3(0, 0, z))
	tank.add_mesh(parent, MeshUtil.loft([r.call(-h.z), r.call(h.z)]), Vector3.ZERO, mat)

static func tex_mat(tex: Texture2D, scale: float, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	mat.roughness = rough
	mat.metallic = metal
	mat.metallic_specular = 0.5
	return mat


static func decal_mat(tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.92, 0.92, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.roughness = 0.6
	return mat


## A flat decal quad facing `normal`, a hair off the surface. Text reads front-to-back
## along the tank on either side (flipped on the left so it is never mirrored).
static func decal(tank: Tank, parent: Node3D, pos: Vector3, normal: Vector3, size: Vector2, mat: Material, side: float) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := tank.add_mesh(parent, q, pos + normal * 0.012, mat)
	# QuadMesh faces +Z; turn it so +Z points along the normal with +X running toward the rear on
	# the right side and toward the front on the left side, which keeps the text readable.
	var zax := normal.normalized()
	var xax := Vector3(0, 0, side * -1.0)
	xax = (xax - zax * xax.dot(zax)).normalized()
	var yax := zax.cross(xax).normalized()
	mi.basis = Basis(xax, yax, zax)
