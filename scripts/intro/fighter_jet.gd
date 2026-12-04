class_name FighterJet
extends Node3D
## A low-poly fighter for the intro flyover: delta wings, twin canted tails, a dark canopy, a
## glowing nozzle and a smoke trail in its colour (gold, white or black). Nose points -Z.

var smoke: CPUParticles3D
var smoke_color := Color.WHITE


func setup(color: Color) -> FighterJet:
	smoke_color = color
	return self


func _ready() -> void:
	var body := MeshUtil.material(Color(0.2, 0.22, 0.25), 0.0, 0.4, 0.55)
	var trim := MeshUtil.material(smoke_color.lerp(Color(0.5, 0.5, 0.5), 0.15), 0.0, 0.45, 0.3)
	var glass := MeshUtil.material(Color(0.12, 0.1, 0.05), 0.0, 0.05, 0.8)
	var rings := []
	for p in [[-7.6, 0.05, 0.05, 0.0], [-6.2, 0.55, 0.5, 0.0], [-3.5, 1.0, 0.9, 0.05], [0.0, 1.5, 1.05, 0.0], [4.5, 1.7, 1.0, -0.05], [7.0, 1.3, 0.85, 0.0]]:
		var w: float = p[1] * 0.5
		var h: float = p[2] * 0.5
		var pts := PackedVector2Array([Vector2(-w * 0.6, h), Vector2(w * 0.6, h), Vector2(w, 0), Vector2(w * 0.6, -h), Vector2(-w * 0.6, -h), Vector2(-w, 0)])
		rings.append(MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, p[3], p[0])))
	_add(MeshUtil.loft(rings), body)
	# Canopy.
	var canopy := []
	for p in [[-5.0, 0.05, 0.3], [-3.6, 0.7, 0.85], [-1.6, 0.6, 0.75], [0.2, 0.05, 0.45]]:
		var w: float = p[1] * 0.5
		var pts := PackedVector2Array([Vector2(-w, 0.0), Vector2(-w * 0.6, p[2] * 0.6), Vector2(0, p[2]), Vector2(w * 0.6, p[2] * 0.6), Vector2(w, 0.0)])
		canopy.append(MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, 0.35, p[0])))
	_add(MeshUtil.loft(canopy), glass)
	# Delta wings (a thin diamond section, root to tip) and tailplanes.
	for side: float in [-1.0, 1.0]:
		_add(MeshUtil.loft([_foil(side * 0.7, -2.5, 4.8, 0.22), _foil(side * 6.2, 3.6, 5.0, 0.06)]), body)
		_add(MeshUtil.loft([_foil(side * 0.6, 4.6, 7.0, 0.12), _foil(side * 2.9, 6.3, 7.2, 0.04)]), body)
		# Coloured stripe along each wing's leading edge.
		var stripe := MeshUtil.loft([_foil(side * 1.5, -0.6, 0.4, 0.24), _foil(side * 5.6, 3.2, 3.8, 0.08)])
		var mi := _add(stripe, trim)
		mi.position.y = 0.012
		# Canted twin fins.
		var fin := MeshUtil.loft([_vfoil(0.0, 3.6, 6.9, 0.14), _vfoil(2.4, 5.8, 7.0, 0.05)])
		var f := _add(fin, trim)
		f.position = Vector3(side * 0.6, 0.35, 0)
		f.rotation.z = side * deg_to_rad(-18)
	# Nozzle glow.
	var noz := CylinderMesh.new()
	noz.top_radius = 0.42
	noz.bottom_radius = 0.5
	noz.height = 0.5
	var nm := _add(noz, MeshUtil.material(Color(1.0, 0.55, 0.2), 3.0))
	nm.position = Vector3(0, 0, 7.2)
	nm.rotation.x = PI * 0.5
	_build_smoke()


## A wing section at span x: a diamond from z0 to z1 with thickness th, in the XZ plane.
func _foil(x: float, z0: float, z1: float, th: float) -> PackedVector3Array:
	var m := (z0 + z1) * 0.5
	return PackedVector3Array([Vector3(x, 0, z0), Vector3(x, th * 0.5, m), Vector3(x, 0, z1), Vector3(x, -th * 0.5, m)])


## A fin section at height y.
func _vfoil(y: float, z0: float, z1: float, th: float) -> PackedVector3Array:
	var m := (z0 + z1) * 0.5
	return PackedVector3Array([Vector3(0, y, z0), Vector3(th * 0.5, y, m), Vector3(0, y, z1), Vector3(-th * 0.5, y, m)])


func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	return mi


func _build_smoke() -> void:
	smoke = CPUParticles3D.new()
	smoke.amount = 900
	smoke.lifetime = 4.5
	smoke.local_coords = false
	smoke.position = Vector3(0, 0, 7.6)
	smoke.direction = Vector3(0, 0, 1)
	smoke.spread = 8.0
	smoke.initial_velocity_min = 3.0
	smoke.initial_velocity_max = 6.0
	smoke.gravity = Vector3(0, -0.4, 0)
	smoke.damping_min = 1.0
	smoke.damping_max = 2.0
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.35
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(0.15, 0.55))
	curve.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = curve
	smoke.scale_amount_min = 5.0
	smoke.scale_amount_max = 6.0
	var ramp := Gradient.new()
	var c := smoke_color
	ramp.set_color(0, Color(c.r, c.g, c.b, 0.95))
	ramp.set_color(1, Color(c.r, c.g, c.b, 0.0))
	ramp.add_point(0.6, Color(c.r, c.g, c.b, 0.55))
	smoke.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _puff_texture()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	smoke.mesh = q
	add_child(smoke)


static var _puff: ImageTexture


## A soft round puff, made once.
static func _puff_texture() -> ImageTexture:
	if _puff != null:
		return _puff
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	_puff = ImageTexture.create_from_image(img)
	return _puff
