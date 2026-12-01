class_name Arena
extends Node3D
## The stadium arena: daylight, a concrete field with painted team markings, cover
## (blast barriers, container stacks, crate stacks, bunkers), a perimeter wall with ad
## boards, grandstands on all four sides, and a partial roof over the stands that leaves
## the field open to the sky. Built in code; the cover layout is the gameplay layout and
## stays mirrored across Z. Team 0 (+Z) is blue, team 1 (-Z) is red.

const SIZE := 180.0
const WALL_HEIGHT := 6.0
const WALL_THICK := 2.0
const ZONE_RADIUS := 12.0

# Height features (see _build_terrain).
const PLATEAU_HALF := 13.0 ## centre platform the zone sits on
const PLATEAU_H := 1.6
const DECK_X := 71.0 ## raised side decks
const DECK_HALF := Vector2(11.0, 14.0)
const DECK_H := 3.5

const BLUE := Color(0.12, 0.32, 0.78)
const RED := Color(0.78, 0.13, 0.12)
const WHITE := Color(0.88, 0.88, 0.86)
const CONCRETE := Color(0.66, 0.65, 0.62)

# Grandstands.
const STAND_INNER := SIZE * 0.5 + WALL_THICK
const STAND_ROWS := 18
const ROW_DEPTH := 1.4
const ROW_RISE := 0.8
const STAND_OUTER := STAND_INNER + STAND_ROWS * ROW_DEPTH
# Roof: covers the upper rows only; everything inside ROOF_INNER is open sky.
const ROOF_INNER := STAND_INNER + 9.0
const ROOF_BACK_H := 31.0
const ROOF_FRONT_H := 29.0

## Field footprints (x/z rects) of solid cover, used to build the bots' path grid.
var obstacles: Array[Rect2] = []
var nav: AStarGrid2D

const NAV_CELL := 2.0
const NAV_INFLATE := 2.6 ## tank half-width plus a margin

var _rng := RandomNumberGenerator.new()
var _concrete_mats: Dictionary = {}
var _container_mats: Dictionary = {}
var _steel_mat: StandardMaterial3D
var _ground_mat: ShaderMaterial
var _roof_mat: StandardMaterial3D
var _crate_mats: Array[StandardMaterial3D] = []
var _strap_mat: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 1944
	_steel_mat = MeshUtil.material(Color(0.32, 0.34, 0.37), 0.0, 0.55, 0.6)
	_roof_mat = MeshUtil.material(Color(0.58, 0.6, 0.62), 0.0, 0.6, 0.4)
	_crate_mats.append(MeshUtil.material(Color(0.33, 0.36, 0.25), 0.0, 0.8, 0.1))
	_crate_mats.append(MeshUtil.material(Color(0.36, 0.37, 0.38), 0.0, 0.7, 0.3))
	_crate_mats.append(MeshUtil.material(Color(0.45, 0.38, 0.26), 0.0, 0.85, 0.05))
	_strap_mat = MeshUtil.material(Color(0.12, 0.12, 0.13), 0.0, 0.6, 0.5)
	_build_environment()
	_build_floor()
	_build_walls()
	_build_terrain()
	_build_cover()
	_build_planters()
	_build_stands()
	_build_roof()
	_build_floodlights()
	_build_scoreboard()
	_build_skyline()
	_build_nav()


## Spawn transform for a team slot, facing the center. Team 0 spawns at +Z, team 1 at -Z.
func get_spawn(team: int, slot: int) -> Transform3D:
	var z := 72.0 if team == 0 else -72.0
	var x := (slot - 2) * 12.0
	var pos := Vector3(x, 0.2, z)
	return Transform3D(Basis.looking_at(Vector3(0, 0, -signf(z)), Vector3.UP), pos)


static func team_color_at(z: float) -> Color:
	if absf(z) < 1.0:
		return WHITE
	return BLUE if z > 0.0 else RED


# --- Environment -------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.45, 0.82)
	sky_mat.sky_horizon_color = Color(0.68, 0.78, 0.9)
	sky_mat.ground_horizon_color = Color(0.6, 0.65, 0.7)
	sky_mat.ground_bottom_color = Color(0.3, 0.32, 0.35)
	sky_mat.sun_angle_max = 20.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.78, 0.88)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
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
	mat.set_shader_parameter("half_size", SIZE * 0.5)
	mat.set_shader_parameter("zone_radius", ZONE_RADIUS)
	mi.material_override = mat
	_ground_mat = mat
	body.add_child(mi)
	add_child(body)


# --- Perimeter wall ------------------------------------------------------------------

func _build_walls() -> void:
	var h := SIZE * 0.5
	var t := WALL_THICK
	# Collision: four long slabs.
	_collider(Vector3(0, 0, -h - t * 0.5), Vector3(SIZE + t * 2, WALL_HEIGHT, t))
	_collider(Vector3(0, 0, h + t * 0.5), Vector3(SIZE + t * 2, WALL_HEIGHT, t))
	_collider(Vector3(-h - t * 0.5, 0, 0), Vector3(t, WALL_HEIGHT, SIZE))
	_collider(Vector3(h + t * 0.5, 0, 0), Vector3(t, WALL_HEIGHT, SIZE))
	# Visual: concrete panels with an ad board band, cycling team colour / white / dark.
	var seg := 15.0
	var n := int(SIZE / seg)
	for i in n:
		var a := -h + seg * (i + 0.5)
		for side: float in [-1.0, 1.0]:
			# North/south walls run along X.
			var pz := side * (h + t * 0.5)
			_wall_panel(Vector3(a, 0, pz), Vector3(seg - 0.15, WALL_HEIGHT, t), _board_color(i, pz), Vector3(0, 0, -side))
			# East/west walls run along Z.
			var px := side * (h + t * 0.5)
			_wall_panel(Vector3(px, 0, a), Vector3(t, WALL_HEIGHT, seg - 0.15), _board_color(i, a), Vector3(-side, 0, 0))
	# Coping on top of the wall.
	for side: float in [-1.0, 1.0]:
		_visual_box(Vector3(0, WALL_HEIGHT + 0.1, side * (h + t * 0.5)), Vector3(SIZE + t * 2, 0.2, t + 0.3), _steel_mat)
		_visual_box(Vector3(side * (h + t * 0.5), WALL_HEIGHT + 0.1, 0), Vector3(t + 0.3, 0.2, SIZE), _steel_mat)


func _board_color(i: int, z: float) -> Color:
	match i % 3:
		0:
			return team_color_at(z)
		1:
			return WHITE
		_:
			return Color(0.12, 0.13, 0.17)


func _wall_panel(pos: Vector3, size: Vector3, board: Color, facing: Vector3) -> void:
	var mi := _visual_box(pos + Vector3(0, size.y * 0.5, 0), size, _concrete(CONCRETE * 0.95, WHITE, -10, -10))
	# Ad board: a thin panel proud of the inner face.
	var long := maxf(size.x, size.z)
	var board_size := Vector3(long - 1.0, 2.2, 0.08) if size.x > size.z else Vector3(0.08, 2.2, long - 1.0)
	var board_pos := pos + Vector3(0, 3.4, 0) + facing * (WALL_THICK * 0.5 + 0.05)
	var bm := MeshUtil.material(board, 0.15, 0.4, 0.1)
	_visual_box(board_pos, board_size, bm)
	if board == WHITE:
		var label := Label3D.new()
		label.text = "TANK ARENA"
		label.font_size = 160
		label.pixel_size = 0.01
		label.modulate = Color(0.1, 0.12, 0.2)
		label.outline_size = 0
		label.shaded = false
		add_child(label)
		var lp := board_pos + facing * 0.06
		label.look_at_from_position(lp, lp - facing, Vector3.UP)
	mi.name = "WallPanel"


# --- Cover -----------------------------------------------------------------------

func _build_cover() -> void:
	# [position, size, kind]. Mirrored across Z so both teams get the same map.
	# kinds: barrier, containers, crates, bunker
	var half_map: Array = [
		[Vector3(19, 0, 7), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(-19, 0, 7), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(12, 0, 21), Vector3(6, 2.2, 2), "barrier"],
		[Vector3(-12, 0, 21), Vector3(6, 2.2, 2), "barrier"],
		[Vector3(36, 0, 22), Vector3(10, 7, 14), "containers"],
		[Vector3(-36, 0, 22), Vector3(10, 7, 14), "containers"],
		[Vector3(54, 0, 36), Vector3(8, 4, 8), "crates"],
		[Vector3(-54, 0, 36), Vector3(8, 4, 8), "crates"],
		[Vector3(61.4, DECK_H, 6), Vector3(1.6, 1.6, 6), "barrier"],
		[Vector3(-61.4, DECK_H, 6), Vector3(1.6, 1.6, 6), "barrier"],
		[Vector3(24, 0, 46), Vector3(14, 2.5, 3), "barrier"],
		[Vector3(-24, 0, 46), Vector3(14, 2.5, 3), "barrier"],
		[Vector3(0, 0, 42), Vector3(6, 5, 6), "bunker"],
		[Vector3(70, 0, 60), Vector3(5, 3, 12), "containers"],
		[Vector3(-70, 0, 60), Vector3(5, 3, 12), "containers"],
	]
	for b in half_map:
		_cover(b[0], b[1], b[2])
		var mirrored: Vector3 = b[0]
		mirrored.z = -mirrored.z
		_cover(mirrored, b[1], b[2])
	# Center-line towers.
	for x: float in [-52.0, 52.0]:
		_tower(Vector3(x, 0, 0), Vector3(4, 9, 4))


func _cover(pos: Vector3, size: Vector3, kind: String) -> void:
	match kind:
		"barrier":
			_barrier(pos, size)
		"containers":
			_containers(pos, size)
		"crates":
			_crates(pos, size)
		"bunker":
			_bunker(pos, size)


## Concrete blast barrier: a sloped-face profile, split into segments with a team stripe.
func _barrier(pos: Vector3, size: Vector3) -> void:
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var w := size.z if along_x else size.x
	var hgt := size.y
	var profile := PackedVector2Array([
		Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, hgt * 0.15),
		Vector2(w * 0.2, hgt), Vector2(-w * 0.2, hgt), Vector2(-w * 0.5, hgt * 0.15),
	])
	_register(pos, size)
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = pos
	if not along_x:
		body.rotation.y = PI * 0.5
	var full := MeshUtil.extrude_profile(profile, length)
	var col := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = full.get_faces()
	col.shape = shape
	body.add_child(col)
	var mat := _concrete(CONCRETE, team_color_at(pos.z), pos.y + hgt * 0.42, pos.y + hgt * 0.62)
	var segs := maxi(1, roundi(length / 3.0))
	var seg_len := length / segs
	var seg_mesh := MeshUtil.extrude_profile(profile, seg_len - 0.1)
	for i in segs:
		var mi := MeshInstance3D.new()
		mi.mesh = seg_mesh
		mi.material_override = mat
		mi.position.x = -length * 0.5 + seg_len * (i + 0.5)
		body.add_child(mi)
	add_child(body)


## Stacked shipping containers filling the footprint, running along the longer axis.
func _containers(pos: Vector3, size: Vector3) -> void:
	var body := _solid(pos, size)
	var along_z := size.z >= size.x
	var width := size.x if along_z else size.z
	var count := maxi(1, roundi(width / 2.5))
	var layers := maxi(1, roundi(size.y / 2.6))
	var cw := width / count
	var ch := size.y / layers
	var palette: Array[Color] = [Color(0.72, 0.16, 0.12), Color(0.15, 0.3, 0.62), Color(0.75, 0.42, 0.14),
		Color(0.2, 0.42, 0.3), Color(0.55, 0.56, 0.57), Color(0.85, 0.85, 0.82)]
	for layer in layers:
		for i in count:
			var c := palette[_rng.randi() % palette.size()]
			# Lean toward the half's team colour.
			if _rng.randf() < 0.35:
				c = team_color_at(pos.z) * 0.9
			var off := -width * 0.5 + cw * (i + 0.5)
			var local := Vector3(off, ch * (layer + 0.5) - size.y * 0.5, 0) if along_z else Vector3(0, ch * (layer + 0.5) - size.y * 0.5, off)
			var csize := Vector3(cw - 0.06, ch - 0.04, size.z) if along_z else Vector3(size.x, ch - 0.04, cw - 0.06)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = csize
			mi.mesh = bm
			mi.position = local
			mi.material_override = _container(c, Vector3(0, 0, 1) if along_z else Vector3(1, 0, 0))
			body.add_child(mi)
			# Dark door frames on both ends.
			for e: float in [-1.0, 1.0]:
				var frame := MeshInstance3D.new()
				var fm := BoxMesh.new()
				fm.size = Vector3(csize.x * 0.92, csize.y * 0.9, 0.04) if along_z else Vector3(0.04, csize.y * 0.9, csize.z * 0.92)
				frame.mesh = fm
				frame.material_override = _strap_mat
				frame.position = local + (Vector3(0, 0, e * (csize.z * 0.5 + 0.01)) if along_z else Vector3(e * (csize.x * 0.5 + 0.01), 0, 0))
				body.add_child(frame)


## Military crates: 2x2x2 stack of strapped boxes.
func _crates(pos: Vector3, size: Vector3) -> void:
	var body := _solid(pos, size)
	var cs := size / 2.0
	for ix in 2:
		for iy in 2:
			for iz in 2:
				var local := Vector3((ix - 0.5) * cs.x, (iy - 0.5) * cs.y, (iz - 0.5) * cs.z)
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = cs - Vector3(0.08, 0.04, 0.08)
				mi.mesh = bm
				mi.material_override = _crate_mats[_rng.randi() % _crate_mats.size()]
				mi.position = local
				body.add_child(mi)
				for s: float in [-0.3, 0.3]:
					var strap := MeshInstance3D.new()
					var sm := BoxMesh.new()
					sm.size = Vector3(0.18, cs.y - 0.02, cs.z - 0.04)
					strap.mesh = sm
					strap.material_override = _strap_mat
					strap.position = local + Vector3(s * cs.x, 0, 0)
					body.add_child(strap)


## Concrete bunker with a team stripe and dark firing slits.
func _bunker(pos: Vector3, size: Vector3) -> void:
	var body := _solid(pos, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE, team_color_at(pos.z), size.y * 0.55, size.y * 0.72)
	body.add_child(mi)
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var slit := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(size.x * 0.6, 0.35, 0.05) if absf(d.z) > 0.5 else Vector3(0.05, 0.35, size.z * 0.6)
		slit.mesh = sm
		slit.material_override = _strap_mat
		slit.position = Vector3(d.x * (size.x * 0.5 + 0.01), size.y * 0.25, d.z * (size.z * 0.5 + 0.01))
		body.add_child(slit)
	# Steel lip around the roof.
	var lip := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(size.x + 0.2, 0.15, size.z + 0.2)
	lip.mesh = lm
	lip.material_override = _steel_mat
	lip.position = Vector3(0, size.y * 0.5 - 0.07, 0)
	body.add_child(lip)


## Center-line concrete tower with hazard bands.
func _tower(pos: Vector3, size: Vector3) -> void:
	var body := _solid(pos, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE * 0.92, Color(0.9, 0.72, 0.15), 6.8, 7.6)
	body.add_child(mi)
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(size.x + 0.6, 0.4, size.z + 0.6)
	cap.mesh = cm
	cap.material_override = _steel_mat
	cap.position = Vector3(0, size.y * 0.5 - 0.2, 0)
	body.add_child(cap)


## Visual-only planters with grass and bushes; tanks drive through them.
func _build_planters() -> void:
	var grass := MeshUtil.material(Color(0.28, 0.42, 0.18), 0.0, 0.95, 0.0)
	var bush := MeshUtil.material(Color(0.2, 0.34, 0.14), 0.0, 0.95, 0.0)
	var curb := _concrete(CONCRETE, WHITE, -10, -10)
	for p: Vector3 in [Vector3(22, 0, 30), Vector3(-22, 0, -30), Vector3(-22, 0, 30), Vector3(22, 0, -30)]:
		_visual_box(p + Vector3(0, 0.15, 0), Vector3(5, 0.3, 5), curb)
		_visual_box(p + Vector3(0, 0.32, 0), Vector3(4.4, 0.06, 4.4), grass)
		for i in 3:
			var s := MeshInstance3D.new()
			var sm := SphereMesh.new()
			var r := _rng.randf_range(0.5, 0.9)
			sm.radius = r
			sm.height = r * 1.6
			sm.radial_segments = 8
			sm.rings = 4
			s.mesh = sm
			s.material_override = bush
			s.position = p + Vector3(_rng.randf_range(-1.4, 1.4), 0.3 + r * 0.6, _rng.randf_range(-1.4, 1.4))
			add_child(s)


# --- Stadium -----------------------------------------------------------------------

## Grandstands: a ring of stepped rows around the field, merged into one mesh, with the
## crowd drawn by a shader. No collision; shells that fly over the wall simply leave.
func _build_stands() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in STAND_ROWS:
		var inner := STAND_INNER + row * ROW_DEPTH
		var top := WALL_HEIGHT + (row + 1) * ROW_RISE
		var span := (inner + ROW_DEPTH) * 2.0
		for side: float in [-1.0, 1.0]:
			_add_box(st, Vector3(0, top * 0.5, side * (inner + ROW_DEPTH * 0.5)), Vector3(span, top, ROW_DEPTH))
			_add_box(st, Vector3(side * (inner + ROW_DEPTH * 0.5), top * 0.5, 0), Vector3(ROW_DEPTH, top, span))
	var mi := MeshInstance3D.new()
	mi.name = "Grandstands"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crowd.gdshader")
	mat.set_shader_parameter("inner", STAND_INNER)
	mat.set_shader_parameter("depth", ROW_DEPTH)
	mat.set_shader_parameter("rise", ROW_RISE)
	mat.set_shader_parameter("base_h", WALL_HEIGHT)
	mi.material_override = mat
	add_child(mi)

	# Back facade up to the roof, with a team band.
	var facade := _concrete(CONCRETE * 0.9, Color(0.2, 0.22, 0.28), 24.0, 26.0)
	var o := STAND_OUTER + 1.0
	for side: float in [-1.0, 1.0]:
		_visual_box(Vector3(0, ROOF_BACK_H * 0.5, side * o), Vector3(o * 2.0 + 2.0, ROOF_BACK_H, 2.0), facade)
		_visual_box(Vector3(side * o, ROOF_BACK_H * 0.5, 0), Vector3(2.0, ROOF_BACK_H, o * 2.0 + 2.0), facade)
	# Railing along the front of the stands, just above the wall.
	for side: float in [-1.0, 1.0]:
		_visual_box(Vector3(0, WALL_HEIGHT + 1.6, side * (STAND_INNER + 0.1)), Vector3(SIZE + 4.0, 0.08, 0.08), _steel_mat)
		_visual_box(Vector3(side * (STAND_INNER + 0.1), WALL_HEIGHT + 1.6, 0), Vector3(0.08, 0.08, SIZE + 4.0), _steel_mat)


## Cantilevered roof over the upper stands on all four sides; the field stays open.
func _build_roof() -> void:
	var o := STAND_OUTER + 1.0
	var depth := o - ROOF_INNER + 1.0
	var mid := (o + ROOF_INNER) * 0.5
	var drop := ROOF_BACK_H - ROOF_FRONT_H
	var tilt := atan2(drop, depth)
	for side: float in [-1.0, 1.0]:
		# North/south roofs (run along X).
		var r1 := _visual_box(Vector3(0, (ROOF_BACK_H + ROOF_FRONT_H) * 0.5, side * mid), Vector3(o * 2.0 + 2.0, 0.6, depth), _roof_mat)
		r1.rotation.x = -side * tilt
		var r2 := _visual_box(Vector3(side * mid, (ROOF_BACK_H + ROOF_FRONT_H) * 0.5, 0), Vector3(depth, 0.6, o * 2.0 + 2.0), _roof_mat)
		r2.rotation.z = side * tilt
		# Front fascia.
		_visual_box(Vector3(0, ROOF_FRONT_H - 0.6, side * ROOF_INNER), Vector3(ROOF_INNER * 2.0, 1.4, 0.4), _steel_mat)
		_visual_box(Vector3(side * ROOF_INNER, ROOF_FRONT_H - 0.6, 0), Vector3(0.4, 1.4, ROOF_INNER * 2.0), _steel_mat)
	# Trusses: a mast at the back and a sloping tie down to the front edge, every 15 m.
	var step := 15.0
	var n := int((o * 2.0) / step)
	for i in n + 1:
		var a := -o + i * step
		for side: float in [-1.0, 1.0]:
			_truss(Vector3(a, 0, side * o), Vector3(0, 0, -side))
			_truss(Vector3(side * o, 0, a), Vector3(-side, 0, 0))
	# Team banners hanging under the roof front.
	for i in 7:
		var a2 := -72.0 + i * 24.0
		for side: float in [-1.0, 1.0]:
			_banner(Vector3(a2, ROOF_FRONT_H - 6.0, side * (ROOF_INNER + 0.4)), team_color_at(side), Vector3(0, 0, -side))
			_banner(Vector3(side * (ROOF_INNER + 0.4), ROOF_FRONT_H - 6.0, a2), team_color_at(a2), Vector3(-side, 0, 0))


func _truss(base: Vector3, inward: Vector3) -> void:
	var mast_h := ROOF_BACK_H + 7.0
	_visual_box(base + Vector3(0, mast_h * 0.5, 0), Vector3(0.7, mast_h, 0.7), _steel_mat)
	var top := base + Vector3(0, mast_h, 0)
	var tip := base + inward * (STAND_OUTER + 1.0 - ROOF_INNER) + Vector3(0, ROOF_FRONT_H + 0.3, 0)
	var mid := (top + tip) * 0.5
	var len := top.distance_to(tip)
	var tie := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.35, len)
	tie.mesh = bm
	tie.material_override = _steel_mat
	add_child(tie)
	tie.look_at_from_position(mid, tip, Vector3.UP)


func _banner(pos: Vector3, color: Color, facing: Vector3) -> void:
	var size := Vector3(3.0, 9.0, 0.05) if absf(facing.z) > 0.5 else Vector3(0.05, 9.0, 3.0)
	_visual_box(pos, size, MeshUtil.material(color, 0.0, 0.8, 0.0))
	var band := Vector3(size.x, 0.6, size.z + 0.02) if absf(facing.z) > 0.5 else Vector3(size.x + 0.02, 0.6, size.z)
	_visual_box(pos + Vector3(0, 3.0, 0), band, MeshUtil.material(WHITE, 0.0, 0.8, 0.0))


func _build_floodlights() -> void:
	var lamp := MeshUtil.material(Color(1.0, 0.97, 0.88), 2.5, 0.3, 0.0)
	var c := STAND_OUTER - 4.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var base := Vector3(sx * c, 0, sz * c)
			_visual_box(base + Vector3(0, 23, 0), Vector3(1.2, 46, 1.2), _steel_mat)
			var head := Node3D.new()
			head.position = base + Vector3(0, 47, 0)
			add_child(head)
			head.look_at(Vector3(0, 0, 0), Vector3.UP)
			var frame := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(8.0, 5.0, 0.4)
			frame.mesh = fm
			frame.material_override = _steel_mat
			head.add_child(frame)
			for ix in 4:
				for iy in 3:
					var l := MeshInstance3D.new()
					var lm := BoxMesh.new()
					lm.size = Vector3(1.5, 1.2, 0.1)
					l.mesh = lm
					l.material_override = lamp
					l.position = Vector3(-2.85 + ix * 1.9, -1.45 + iy * 1.45, -0.25)
					head.add_child(l)


## Big screen above the red end's roof.
func _build_scoreboard() -> void:
	var z := -(ROOF_INNER + 4.0)
	var y := ROOF_BACK_H + 9.0
	_visual_box(Vector3(0, y, z - 0.6), Vector3(38, 16, 1.2), _steel_mat)
	var screen := MeshUtil.material(Color(0.04, 0.05, 0.08), 0.0, 0.3, 0.2)
	_visual_box(Vector3(0, y, z + 0.05), Vector3(35, 13, 0.1), screen)
	_visual_box(Vector3(-10.5, y - 1.5, z + 0.12), Vector3(12, 6, 0.05), MeshUtil.material(BLUE, 1.6))
	_visual_box(Vector3(10.5, y - 1.5, z + 0.12), Vector3(12, 6, 0.05), MeshUtil.material(RED, 1.6))
	for leg: float in [-14.0, 14.0]:
		_visual_box(Vector3(leg, (y - 8.0 + ROOF_BACK_H) * 0.5, z - 0.6), Vector3(1.0, y - 8.0 - ROOF_BACK_H + 1.0, 1.0), _steel_mat)
	var title := Label3D.new()
	title.text = "TANK ARENA"
	title.font_size = 420
	title.pixel_size = 0.01
	title.modulate = Color(1, 1, 1)
	title.shaded = false
	title.position = Vector3(0, y + 4.2, z + 0.15)
	add_child(title)
	var score := Label3D.new()
	score.text = "BLUE  0 - 0  RED"
	score.font_size = 300
	score.pixel_size = 0.01
	score.modulate = Color(1, 1, 1)
	score.shaded = false
	score.position = Vector3(0, y - 1.5, z + 0.18)
	add_child(score)


## A distant skyline so the open roof frames something.
func _build_skyline() -> void:
	var mat := MeshUtil.material(Color(0.42, 0.48, 0.58), 0.0, 0.8, 0.2)
	for i in 40:
		var ang := TAU * i / 40.0 + _rng.randf_range(-0.05, 0.05)
		var r := _rng.randf_range(260.0, 340.0)
		var hgt := _rng.randf_range(25.0, 90.0)
		var w := _rng.randf_range(14.0, 30.0)
		var p := Vector3(cos(ang) * r, hgt * 0.5, sin(ang) * r)
		var mi := _visual_box(p, Vector3(w, hgt, w), mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Terrain: platforms, ramps and berms ---------------------------------------
# Like the reference: a raised centre platform holding the zone with ramps up from each
# base, a raised deck down each side for snipers, and low berms for hull-down fights.

func _build_terrain() -> void:
	var side_mat := _concrete(CONCRETE * 0.92, WHITE, PLATEAU_H * 0.45, PLATEAU_H * 0.7)
	_platform(Vector3.ZERO, Vector2(PLATEAU_HALF, PLATEAU_HALF), PLATEAU_H, side_mat)
	for sz: float in [1.0, -1.0]:
		_ramp(Vector3(0, 0, sz * PLATEAU_HALF), Vector3(0, 0, sz), 12.0, 10.0, PLATEAU_H, team_color_at(sz))
		# Cliff edges the bots must not try to drive up.
		_cliff(Rect2(-PLATEAU_HALF, sz * PLATEAU_HALF - 0.5, PLATEAU_HALF - 6.0, 1.0))
		_cliff(Rect2(6.0, sz * PLATEAU_HALF - 0.5, PLATEAU_HALF - 6.0, 1.0))
		for sx: float in [-1.0, 1.0]:
			_cliff(Rect2(sx * 6.0 - 0.5, minf(sz * PLATEAU_HALF, sz * (PLATEAU_HALF + 10.0)), 1.0, 10.0))
	for sx: float in [-1.0, 1.0]:
		_cliff(Rect2(sx * PLATEAU_HALF - 0.5, -PLATEAU_HALF, 1.0, PLATEAU_HALF * 2.0))

	# Side decks.
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * DECK_X, 0, 0)
		var deck_mat := _concrete(CONCRETE * 0.9, WHITE, DECK_H * 0.55, DECK_H * 0.72)
		_platform(c, DECK_HALF, DECK_H, deck_mat)
		var inner := sx * (DECK_X - DECK_HALF.x)
		var outer := sx * (DECK_X + DECK_HALF.x)
		_cliff(Rect2(inner - 0.5, -DECK_HALF.y, 1.0, DECK_HALF.y * 2.0))
		_cliff(Rect2(outer - 0.5, -DECK_HALF.y, 1.0, DECK_HALF.y * 2.0))
		for sz: float in [1.0, -1.0]:
			_ramp(Vector3(c.x, 0, sz * DECK_HALF.y), Vector3(0, 0, sz), 12.0, 16.0, DECK_H, team_color_at(sz))
			var ez := sz * DECK_HALF.y - 0.5
			_cliff(Rect2(c.x - DECK_HALF.x, ez, DECK_HALF.x - 6.0, 1.0))
			_cliff(Rect2(c.x + 6.0, ez, DECK_HALF.x - 6.0, 1.0))
			for rx: float in [-6.0, 6.0]:
				_cliff(Rect2(c.x + rx - 0.5, minf(sz * DECK_HALF.y, sz * (DECK_HALF.y + 16.0)), 1.0, 16.0))

	# Low berms: drive over them, or park behind the crest so only the turret shows.
	for sz: float in [1.0, -1.0]:
		_berm(Vector3(0, 0, sz * 32.0), 18.0, 10.0, 1.3)
		for sx: float in [-1.0, 1.0]:
			_berm(Vector3(sx * 46.0, 0, sz * 50.0), 12.0, 9.0, 1.2)


## A raised slab with walkable top; its top reuses the floor shader so markings carry over.
func _platform(center: Vector3, half: Vector2, h: float, mat: Material) -> void:
	var size := Vector3(half.x * 2.0, h, half.y * 2.0)
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = center + Vector3(0, h * 0.5, 0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size - Vector3(0, 0.02, 0)
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size.x, size.z)
	top.mesh = pm
	top.material_override = _ground_mat
	top.position = Vector3(0, h * 0.5 + 0.005, 0)
	body.add_child(top)
	# Steel edge trim.
	for sz: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(size.x + 0.1, 0.12, 0.12)
		e.mesh = em
		e.material_override = _steel_mat
		e.position = Vector3(0, h * 0.5, sz * half.y)
		body.add_child(e)
	add_child(body)


## A wedge ramp. top_edge is the high edge (on the ground plane); down is the way down.
func _ramp(top_edge: Vector3, down: Vector3, width: float, length: float, h: float, stripe: Color) -> void:
	var profile := PackedVector2Array([Vector2(0, 0), Vector2(length, 0), Vector2(0, h)])
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = top_edge
	body.rotation.y = atan2(down.x, down.z)
	var mesh := MeshUtil.extrude_profile(profile, width)
	var col := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = mesh.get_faces()
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _concrete(CONCRETE * 0.85, stripe, -10, -10)
	body.add_child(mi)
	# Painted side rails in the team colour.
	for sx: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.mesh = MeshUtil.extrude_profile(PackedVector2Array([Vector2(0, 0.02), Vector2(length, 0.02), Vector2(0, h + 0.02)]), 0.5)
		rail.material_override = MeshUtil.material(stripe, 0.0, 0.7, 0.0)
		rail.position.x = sx * (width * 0.5 - 0.25)
		rail.position.y = 0.01
		body.add_child(rail)
	add_child(body)


## A low earth-and-concrete mound running along X.
func _berm(center: Vector3, width: float, depth: float, h: float) -> void:
	var d := depth * 0.5
	var t := 1.5
	var profile := PackedVector2Array([Vector2(-d, 0), Vector2(d, 0), Vector2(t, h), Vector2(-t, h)])
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = center
	var mesh := MeshUtil.extrude_profile(profile, width)
	var col := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = mesh.get_faces()
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _concrete(Color(0.5, 0.48, 0.42), WHITE, -10, -10)
	body.add_child(mi)
	add_child(body)


## Marks a strip the bots' path grid treats as solid (a drop they can't climb).
func _cliff(r: Rect2) -> void:
	obstacles.append(r.abs())


# --- Navigation for bots --------------------------------------------------------

func _register(pos: Vector3, size: Vector3) -> void:
	if absf(pos.x) > SIZE * 0.5 or absf(pos.z) > SIZE * 0.5:
		return # perimeter wall; the grid's edge handles it
	obstacles.append(Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z))


func _build_nav() -> void:
	nav = AStarGrid2D.new()
	var n := int(SIZE / NAV_CELL)
	nav.region = Rect2i(0, 0, n, n)
	nav.cell_size = Vector2(NAV_CELL, NAV_CELL)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for x in n:
		for y in n:
			var c := _cell_center(Vector2i(x, y))
			var blocked := SIZE * 0.5 - maxf(absf(c.x), absf(c.y)) < 3.0
			if not blocked:
				for r in obstacles:
					if r.grow(NAV_INFLATE).has_point(c):
						blocked = true
						break
			nav.set_point_solid(Vector2i(x, y), blocked)


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * NAV_CELL - SIZE * 0.5, (cell.y + 0.5) * NAV_CELL - SIZE * 0.5)


func _world_cell(p: Vector3) -> Vector2i:
	var n := int(SIZE / NAV_CELL) - 1
	return Vector2i(clampi(int((p.x + SIZE * 0.5) / NAV_CELL), 0, n), clampi(int((p.z + SIZE * 0.5) / NAV_CELL), 0, n))


## Nearest walkable cell to a point (searches outward in rings).
func _free_cell(p: Vector3) -> Vector2i:
	var c := _world_cell(p)
	if not nav.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var t := c + Vector2i(dx, dy)
				if nav.is_in_boundsv(t) and not nav.is_point_solid(t):
					return t
	return c


## Path across the field, as ground points, avoiding cover.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var ids := nav.get_id_path(_free_cell(from), _free_cell(to), true)
	var out := PackedVector3Array()
	# Keep every other point; the bot steers smoothly between them.
	for i in ids.size():
		if i == ids.size() - 1 or i % 2 == 1:
			var c := _cell_center(ids[i])
			out.append(Vector3(c.x, 0.0, c.y))
	return out


func is_walkable(p: Vector3) -> bool:
	return not nav.is_point_solid(_world_cell(p))


# --- Helpers -----------------------------------------------------------------------

func _concrete(base: Color, stripe: Color, smin: float, smax: float) -> ShaderMaterial:
	var key := "%s|%s|%.2f|%.2f" % [base, stripe, smin, smax]
	if _concrete_mats.has(key):
		return _concrete_mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/concrete.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("stripe_color", stripe)
	m.set_shader_parameter("stripe_min", smin)
	m.set_shader_parameter("stripe_max", smax)
	_concrete_mats[key] = m
	return m


func _container(color: Color, axis: Vector3) -> ShaderMaterial:
	var key := "%s|%s" % [color, axis]
	if _container_mats.has(key):
		return _container_mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/container.gdshader")
	m.set_shader_parameter("paint", color)
	m.set_shader_parameter("axis", axis)
	_container_mats[key] = m
	return m


## A static body with a box collider sitting on the floor at pos (bottom centre).
func _solid(pos: Vector3, size: Vector3) -> StaticBody3D:
	_register(pos, size)
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = pos + Vector3(0, size.y * 0.5, 0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	add_child(body)
	return body


func _collider(pos: Vector3, size: Vector3) -> void:
	_solid(pos, size)


func _visual_box(center: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	add_child(mi)
	return mi


static func _add_box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := c + n * h
		var uu := u * h
		var vv := v * h
		var p := [o - uu - vv, o + uu - vv, o + uu + vv, o - uu + vv]
		# Wind so the face points along n (Godot front faces are clockwise).
		var order := [0, 2, 1, 0, 3, 2] if u.cross(v).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
		for idx: int in order:
			st.set_normal(n)
			st.add_vertex(p[idx])
