class_name NewsHeli
extends Node3D
## The GSL News helicopter from Daniel's reference: angular black body with white panels and
## gold slashes, GSL NEWS on the cabin, a big 7 on the boom, a ducted fan tail, skids and a
## chin camera ball. Built from lofts and boxes; nose points -Z. About 13 m long.

const TEX_DECAL := preload("res://textures/intro/gsl_news.png")
const TEX_LOGO := preload("res://textures/intro/gsl_logo.png")
const SND_ROTOR := preload("res://audio/sfx_heli_loop.ogg")

const BLACK := Color(0.07, 0.075, 0.085)
const WHITE := Color(0.9, 0.9, 0.87)
const GOLD := Color(0.88, 0.64, 0.14)

var rotor: Node3D
var fan: Node3D
var sound: AudioStreamPlayer3D
var _black: StandardMaterial3D
var _white: StandardMaterial3D
var _gold: StandardMaterial3D
var _glass: StandardMaterial3D


func _ready() -> void:
	_black = MeshUtil.material(BLACK, 0.0, 0.42, 0.35)
	_white = MeshUtil.material(WHITE, 0.0, 0.5, 0.1)
	_gold = MeshUtil.material(GOLD, 0.0, 0.4, 0.45)
	_glass = MeshUtil.material(Color(0.05, 0.09, 0.14), 0.0, 0.08, 0.6)
	_build()
	sound = AudioStreamPlayer3D.new()
	sound.stream = SND_ROTOR
	sound.unit_size = 22.0
	sound.max_distance = 400.0
	sound.volume_db = 2.0
	add_child(sound)


func _process(delta: float) -> void:
	rotor.rotate_y(delta * 34.0)
	fan.rotate_x(delta * 60.0)


func start_sound() -> void:
	if not sound.playing:
		sound.play()


func _oct(w: float, h: float, cy: float, z: float, chamfer := 0.3) -> PackedVector3Array:
	var hw := w * 0.5
	var hh := h * 0.5
	var c := minf(hw, hh) * chamfer * 2.0
	var pts := PackedVector2Array([
		Vector2(-hw + c, hh), Vector2(hw - c, hh), Vector2(hw, hh - c), Vector2(hw, -hh + c * 0.6),
		Vector2(hw - c * 0.6, -hh), Vector2(-hw + c * 0.6, -hh), Vector2(-hw, -hh + c * 0.6), Vector2(-hw, hh - c)])
	return MeshUtil.ring(pts, Vector3.RIGHT, Vector3.UP, Vector3(0, cy, z))


func _mesh(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, pos, rot, parent)


func _build() -> void:
	# Cabin: nose glass, then the body. Rings run nose (-Z) to back.
	var nose := [
		_oct(0.7, 0.7, 1.05, -4.6), _oct(1.5, 1.4, 1.15, -4.1), _oct(2.1, 2.0, 1.3, -3.2), _oct(2.35, 2.35, 1.45, -2.2),
	]
	_mesh(MeshUtil.loft(nose), _glass)
	var body := [
		_oct(2.35, 2.35, 1.45, -2.2), _oct(2.45, 2.55, 1.5, -0.6), _oct(2.35, 2.4, 1.55, 1.4), _oct(1.5, 1.5, 1.85, 2.9),
	]
	_mesh(MeshUtil.loft(body), _black)
	# White band panels and gold slashes over the black body, like the reference livery.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.04, 1.0, 1.3), Vector3(side * 1.24, 2.0, -1.6), _white, Vector3(0, 0, 0))
		_box(Vector3(0.04, 2.2, 0.32), Vector3(side * 1.245, 1.45, 0.75), _gold, Vector3(deg_to_rad(-28), 0, 0))
		_box(Vector3(0.04, 2.2, 0.5), Vector3(side * 1.245, 1.45, 1.25), _white, Vector3(deg_to_rad(-28), 0, 0))
		_box(Vector3(0.04, 0.55, 3.2), Vector3(side * 1.22, 0.62, -0.4), _white)
		# Side windows.
		_box(Vector3(0.05, 0.75, 1.1), Vector3(side * 1.23, 1.95, -0.2), _glass)
		# GSL NEWS decal on the cabin door (quad faces outward, text reads front-to-back).
		var q := QuadMesh.new()
		q.size = Vector2(2.3, 0.86)
		var dm := StandardMaterial3D.new()
		dm.albedo_texture = TEX_DECAL
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		dm.alpha_scissor_threshold = 0.4
		dm.roughness = 0.5
		_mesh(q, dm, Vector3(side * 1.255, 1.35, -0.15), Vector3(0, side * PI * 0.5, 0))
	# Engine deck and intakes on top.
	_box(Vector3(1.5, 0.75, 2.8), Vector3(0, 3.0, 0.3), _black)
	_box(Vector3(1.55, 0.12, 0.9), Vector3(0, 3.0, -1.0), _white)
	_box(Vector3(1.0, 0.5, 0.7), Vector3(0, 2.95, -1.55), _black)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.4, 0.45, 0.8), Vector3(side * 0.85, 3.0, 0.0), _gold)
	# Tail boom with the gold and white slashes and the number.
	var boom := [_oct(1.5, 1.5, 1.85, 2.9), _oct(0.9, 0.9, 2.0, 5.0), _oct(0.55, 0.6, 2.15, 8.6)]
	_mesh(MeshUtil.loft(boom), _black)
	for i in 2:
		_box(Vector3(1.0 - i * 0.25, 1.0 - i * 0.25, 0.32), Vector3(0, 1.98 + i * 0.07, 5.3 + i * 1.6), _gold if i == 0 else _white, Vector3(deg_to_rad(-30), 0, 0))
	for side: float in [-1.0, 1.0]:
		var num := Label3D.new()
		num.text = "7"
		num.font_size = 200
		num.outline_size = 0
		num.pixel_size = 0.005
		num.modulate = WHITE
		num.double_sided = false
		num.position = Vector3(side * 0.62, 2.0, 3.9)
		num.rotation.y = side * PI * 0.5
		add_child(num)
	# Ducted fan tail with a fin and the logo.
	var duct := CylinderMesh.new()
	duct.top_radius = 1.05
	duct.bottom_radius = 1.05
	duct.height = 0.42
	duct.radial_segments = 16
	_mesh(duct, _white, Vector3(0, 2.35, 9.3), Vector3(0, 0, PI * 0.5))
	var hole := CylinderMesh.new()
	hole.top_radius = 0.82
	hole.bottom_radius = 0.82
	hole.height = 0.46
	hole.radial_segments = 16
	_mesh(hole, _black, Vector3(0, 2.35, 9.3), Vector3(0, 0, PI * 0.5))
	fan = Node3D.new()
	fan.position = Vector3(0.25, 2.35, 9.3)
	add_child(fan)
	for k in 8:
		_box(Vector3(0.05, 0.75, 0.12), Vector3(0, 0.38, 0).rotated(Vector3.RIGHT, k * TAU / 8.0), _gold if k % 2 == 0 else _white, Vector3(k * TAU / 8.0, 0, 0), fan)
	_box(Vector3(0.18, 2.3, 1.1), Vector3(0, 3.6, 9.6), _black, Vector3(deg_to_rad(-22), 0, 0))
	_box(Vector3(0.2, 1.2, 0.35), Vector3(0, 3.5, 9.25), _gold, Vector3(deg_to_rad(-22), 0, 0))
	for side: float in [-1.0, 1.0]:
		var lq := QuadMesh.new()
		lq.size = Vector2(0.8, 0.8)
		var lm := StandardMaterial3D.new()
		lm.albedo_texture = TEX_LOGO
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		lm.alpha_scissor_threshold = 0.4
		_mesh(lq, lm, Vector3(side * 0.11, 3.95, 9.9), Vector3(0, side * PI * 0.5, 0))
	# Horizontal stabiliser.
	_box(Vector3(2.6, 0.08, 0.6), Vector3(0, 2.05, 7.6), _black)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.08, 0.55, 0.6), Vector3(side * 1.3, 2.25, 7.6), _gold)
	# Skids and struts.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.14, 0.12, 4.6), Vector3(side * 1.25, 0.0, -0.3), _black)
		_box(Vector3(0.14, 0.12, 0.5), Vector3(side * 1.25, 0.12, -2.75), _black, Vector3(deg_to_rad(30), 0, 0))
		for z: float in [-1.6, 1.0]:
			_box(Vector3(0.12, 0.75, 0.16), Vector3(side * 1.08, 0.35, z), _black, Vector3(0, 0, side * deg_to_rad(-22)))
	# Chin camera ball with a blue lens.
	var ball := SphereMesh.new()
	ball.radius = 0.38
	ball.height = 0.76
	_mesh(ball, _black, Vector3(0, 0.35, -3.6))
	var lens := CylinderMesh.new()
	lens.top_radius = 0.16
	lens.bottom_radius = 0.2
	lens.height = 0.2
	_mesh(lens, MeshUtil.material(Color(0.2, 0.55, 1.0), 2.5), Vector3(0, 0.35, -3.95), Vector3(PI * 0.5, 0, 0))
	# Antennas.
	for x: float in [-0.5, 0.5]:
		_box(Vector3(0.04, 1.0, 0.04), Vector3(x, 3.7, 0.9), _black)
	# Main rotor: mast, hub, five blades and a faint blur disc.
	_box(Vector3(0.3, 0.6, 0.3), Vector3(0, 3.6, -0.2), _black)
	rotor = Node3D.new()
	rotor.position = Vector3(0, 3.95, -0.2)
	add_child(rotor)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.25
	hub.bottom_radius = 0.45
	hub.height = 0.25
	_mesh(hub, _black, Vector3.ZERO, Vector3.ZERO, rotor)
	for k in 5:
		var a := k * TAU / 5.0
		_box(Vector3(0.38, 0.05, 5.6), Vector3(sin(a), 0, cos(a)) * 3.0, _black, Vector3(0, a, 0), rotor)
	var disc := CylinderMesh.new()
	disc.top_radius = 5.8
	disc.bottom_radius = 5.8
	disc.height = 0.02
	disc.radial_segments = 32
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.1, 0.1, 0.12, 0.22)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(disc, dmat, Vector3(0, 3.95, -0.2))
	# Nav lights.
	_box(Vector3(0.12, 0.12, 0.12), Vector3(1.3, 2.05, 7.6), MeshUtil.material(Color(0.2, 1, 0.3), 3.0))
	_box(Vector3(0.12, 0.12, 0.12), Vector3(-1.3, 2.05, 7.6), MeshUtil.material(Color(1, 0.15, 0.1), 3.0))
