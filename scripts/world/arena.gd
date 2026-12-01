class_name Arena
extends Node3D
## The grey-box arena: lighting, floor, outer walls, cover, center zone and spawn points.
## Built in code for now; it can become a hand-made scene once the layout is settled.

const SIZE := 180.0
const WALL_HEIGHT := 6.0
const ZONE_RADIUS := 12.0
const NEON: Array[Color] = [Color(0.2, 0.9, 1.0), Color(1.0, 0.25, 0.8), Color(1.0, 0.8, 0.2), Color(0.5, 0.4, 1.0)]

var _block_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _neon_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	_block_mat = MeshUtil.material(Color(0.13, 0.14, 0.22), 0.0, 0.6, 0.3)
	_wall_mat = MeshUtil.material(Color(0.08, 0.09, 0.15), 0.0, 0.7, 0.2)
	for c in NEON:
		_neon_mats.append(MeshUtil.material(c, 3.0))
	_build_environment()
	_build_floor()
	_build_walls()
	_build_cover()
	_build_zone()


## Spawn transform for a team slot, facing the center. Team 0 spawns at +Z, team 1 at -Z.
func get_spawn(team: int, slot: int) -> Transform3D:
	var z := 72.0 if team == 0 else -72.0
	var x := (slot - 2) * 12.0
	var pos := Vector3(x, 0.2, z)
	return Transform3D(Basis.looking_at(Vector3(0, 0, -signf(z)), Vector3.UP), pos)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.12)
	sky_mat.sky_horizon_color = Color(0.45, 0.2, 0.55)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.05)
	sky_mat.ground_horizon_color = Color(0.3, 0.15, 0.4)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.35, 0.2, 0.5)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.85)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _build_floor() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, 1.0, SIZE)
	col.shape = box
	col.position = Vector3(0, -0.5, 0)
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader")
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)


func _build_walls() -> void:
	var h := SIZE * 0.5
	var t := 2.0
	_block(Vector3(0, 0, -h - t * 0.5), Vector3(SIZE + t * 2, WALL_HEIGHT, t), 0, _wall_mat)
	_block(Vector3(0, 0, h + t * 0.5), Vector3(SIZE + t * 2, WALL_HEIGHT, t), 1, _wall_mat)
	_block(Vector3(-h - t * 0.5, 0, 0), Vector3(t, WALL_HEIGHT, SIZE), 3, _wall_mat)
	_block(Vector3(h + t * 0.5, 0, 0), Vector3(t, WALL_HEIGHT, SIZE), 3, _wall_mat)


func _build_cover() -> void:
	# [position, size, neon index]. Mirrored across Z so both teams get the same map.
	var half_map: Array = [
		[Vector3(16, 0, 6), Vector3(2, 2.2, 8), 2],
		[Vector3(-16, 0, 6), Vector3(2, 2.2, 8), 2],
		[Vector3(0, 0, 18), Vector3(12, 2.2, 2), 2],
		[Vector3(36, 0, 22), Vector3(10, 7, 14), 0],
		[Vector3(-36, 0, 22), Vector3(10, 7, 14), 1],
		[Vector3(62, 0, 32), Vector3(8, 4, 8), 3],
		[Vector3(-62, 0, 32), Vector3(8, 4, 8), 3],
		[Vector3(24, 0, 46), Vector3(14, 2.5, 3), 0],
		[Vector3(-24, 0, 46), Vector3(14, 2.5, 3), 1],
		[Vector3(0, 0, 42), Vector3(6, 5, 6), 3],
		[Vector3(70, 0, 60), Vector3(5, 3, 12), 2],
		[Vector3(-70, 0, 60), Vector3(5, 3, 12), 2],
	]
	for b in half_map:
		_block(b[0], b[1], b[2], _block_mat)
		var mirrored: Vector3 = b[0]
		mirrored.z = -mirrored.z
		_block(mirrored, b[1], b[2], _block_mat)
	# Center-line pillars.
	for x: float in [-52.0, 52.0]:
		_block(Vector3(x, 0, 0), Vector3(4, 9, 4), 1, _block_mat)


func _build_zone() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = ZONE_RADIUS - 0.35
	torus.outer_radius = ZONE_RADIUS
	torus.rings = 48
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1, 0.15, 1)
	ring.position = Vector3(0, 0.05, 0)
	ring.material_override = MeshUtil.material(Color(1.0, 0.95, 0.7), 3.5)
	add_child(ring)
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ZONE_RADIUS - 0.4
	cyl.bottom_radius = ZONE_RADIUS - 0.4
	cyl.height = 0.04
	cyl.radial_segments = 48
	pad.mesh = cyl
	pad.position = Vector3(0, 0.02, 0)
	var pad_mat := MeshUtil.material(Color(1.0, 0.9, 0.6, 0.08), 0.6)
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pad.material_override = pad_mat
	add_child(pad)


## A solid block sitting on the floor, with glowing trim along its top edges.
func _block(pos: Vector3, size: Vector3, neon: int, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = pos + Vector3(0, size.y * 0.5, 0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var trim := _neon_mats[neon % _neon_mats.size()]
	var top := size.y * 0.5
	for sx: float in [-1.0, 1.0]:
		_trim(body, Vector3(0.12, 0.12, size.z + 0.1), Vector3(sx * size.x * 0.5, top, 0), trim)
	for sz: float in [-1.0, 1.0]:
		_trim(body, Vector3(size.x + 0.1, 0.12, 0.12), Vector3(0, top, sz * size.z * 0.5), trim)
	# A low glowing band so cover reads at a distance.
	for sz: float in [-1.0, 1.0]:
		_trim(body, Vector3(size.x * 0.6, 0.08, 0.04), Vector3(0, -top + 0.6, sz * (size.z * 0.5 + 0.01)), trim)
	add_child(body)


func _trim(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
