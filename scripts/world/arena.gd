class_name Arena
extends Node3D
## The stadium arena: daylight, a concrete field with painted team markings, cover
## (blast barriers, container stacks, crate stacks, bunkers), a perimeter wall with ad
## boards, grandstands on all four sides, and a partial roof over the stands that leaves
## the field open to the sky. Built in code; the cover layout is the gameplay layout and
## stays mirrored across Z. Team 0 (+Z) is blue, team 1 (-Z) is red.

const SIZE := 240.0
const WALL_HEIGHT := 6.0
const WALL_THICK := 2.0
const ZONE_RADIUS := 12.0
const HOME_Z := 100.0 ## spawn line distance from the centre
const FLANK_X := 68.0 ## lateral lanes bots use to flank

# The layout is point-symmetric: everything on the blue half (+Z) is built in "blue frame"
# coordinates and rotated 180 degrees about the centre for red. See _build_half.
# Centre plaza: a raised deck on pillars over a solid core, with a drive-through gallery
# running all the way round underneath.
const PLAZA_HALF := 30.0
const CORE_HALF := 20.0
const DECK_UNDER := 3.6 ## clearance under every deck
const DECK_TOP := 4.4
const BAY := 10.0 ## pillar spacing along the plaza edges
# Team bastion (01 red / 02 blue), joined to the plaza by a skybridge.
const BASTION_C := Vector3(34, 0, 62)
const BASTION_HALF := Vector2(14.0, 10.0)
const SKYBRIDGE_X := Vector2(20.0, 30.0)
# Hangar block with a tunnel through it on the opposite flank (see _bridge).
const BRIDGE_HALF := Vector2(8.0, 10.0)
const BRIDGE_H := DECK_TOP
const TUNNEL_HALF_W := 5.0
const TUNNEL_H := DECK_UNDER
const HANGAR_C := Vector3(-50, 0, 48)
# Raised terraces along the side walls, in each team's half.
const TERRACE_W := 14.0
const TERRACE_Z := Vector2(40.0, 100.0)
const TERRACE_H := 3.0
# Long sniper deck down one side (each team builds the one on its right).
const DECK_C := Vector3(88, 0, 0)
const DECK_HALF := Vector2(10.0, 18.0)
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
var obstacles: Array[Rect2] = [] ## footprints of cover (kept for reference / tools)
## Every drivable ramp: {top (high edge centre, ground plane), down (unit, the way down), width,
## length, h} (tests/ramp_test.tscn drives each one).
var ramps: Array = []
var nav_map: RID
var _nav_region: RID

const TEX_GROUND := preload("res://textures/ground.jpg")
const TEX_CONCRETE := preload("res://textures/concrete.jpg")
const TEX_CONTAINER := preload("res://textures/container.jpg")
const TEX_CROWD_BLUE := preload("res://textures/crowd_blue.jpg")
const TEX_CROWD_RED := preload("res://textures/crowd_red.jpg")
const TEX_GROUND_TOP := preload("res://textures/ground_top.jpg")
const TEX_STAR := preload("res://textures/star.png")
const TEX_BANNER_BLUE := preload("res://textures/banner_blue.jpg")
const TEX_BANNER_RED := preload("res://textures/banner_red.jpg")
const TEX_SCREEN := preload("res://textures/screen.jpg")
## Sun angle. Static shadows are baked into the floor textures for this angle
## (tools/gen_textures.py reads tools/shadow_casters.json); re-run both if it changes.
const SUN_ROT := Vector3(-42, -32, 0)
const NAV_CELL := 0.5
const NAV_AGENT_RADIUS := 3.0 ## tank half-width plus a margin

var _rng := RandomNumberGenerator.new()
var _concrete_mats: Dictionary = {}
var _container_mats: Dictionary = {}
var _steel_mat: StandardMaterial3D
var _ground_mat: StandardMaterial3D
var _roof_mat: StandardMaterial3D
var _crate_mats: Array[StandardMaterial3D] = []
var _strap_mat: StandardMaterial3D
var _star_mat: StandardMaterial3D


## When false, the owner runs build_steps() itself (main.gd does, behind the loading screen).
var auto_build := true


func _ready() -> void:
	_rng.seed = 1944
	_steel_mat = MeshUtil.material(Color(0.32, 0.34, 0.37), 0.0, 0.55, 0.6)
	_roof_mat = MeshUtil.material(Color(0.58, 0.6, 0.62), 0.0, 0.6, 0.4)
	_crate_mats.append(MeshUtil.material(Color(0.33, 0.36, 0.25), 0.0, 0.8, 0.1))
	_crate_mats.append(MeshUtil.material(Color(0.36, 0.37, 0.38), 0.0, 0.7, 0.3))
	_crate_mats.append(MeshUtil.material(Color(0.45, 0.38, 0.26), 0.0, 0.85, 0.05))
	_strap_mat = MeshUtil.material(Color(0.12, 0.12, 0.13), 0.0, 0.6, 0.5)
	_star_mat = StandardMaterial3D.new()
	_star_mat.albedo_texture = TEX_STAR
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_star_mat.roughness = 0.8
	if auto_build:
		for step in build_steps():
			step[0].call()


## The arena build in order as [step, loading label] pairs, so the loading screen can draw
## between steps (main.gd runs them itself with auto_build off).
func build_steps() -> Array:
	return [
		[_build_environment, "BUILDING ARENA"], [_build_floor, "BUILDING ARENA"],
		[_build_walls, "BUILDING ARENA"], [_build_plaza, "BUILDING ARENA"],
		[_build_half.bind(1.0), "BUILDING BLUE BASE"], [_build_half.bind(-1.0), "BUILDING RED BASE"],
		[_build_stands, "FILLING THE STANDS"], [_build_roof, "FILLING THE STANDS"],
		[_build_floodlights, "SWITCHING ON FLOODLIGHTS"], [_build_scoreboard, "SWITCHING ON FLOODLIGHTS"],
		[_build_skyline, "SWITCHING ON FLOODLIGHTS"],
		[_merge_static, "OPTIMIZING"], [_build_nav, "PLOTTING BOT ROUTES"],
	]


## Spawn transform for a team slot, facing the center. Team 0 spawns at +Z, team 1 at -Z.
func get_spawn(team: int, slot: int) -> Transform3D:
	var z := HOME_Z if team == 0 else -HOME_Z
	var x := (slot - 2) * 11.0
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
	sky_mat.sky_top_color = Color(0.2, 0.42, 0.8)
	sky_mat.sky_horizon_color = Color(0.82, 0.8, 0.74)
	sky_mat.ground_horizon_color = Color(0.6, 0.65, 0.7)
	sky_mat.ground_bottom_color = Color(0.3, 0.32, 0.35)
	sky_mat.sun_angle_max = 20.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.62, 0.6, 0.56)
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.86
	env.glow_enabled = false
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.78, 0.88)
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ROT
	sun.light_color = Color(1.0, 0.9, 0.74)
	sun.light_energy = 1.55
	sun.shadow_enabled = false ## shadows off for low-end PCs
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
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
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TEX_GROUND
	mat.roughness = 0.95
	mat.metallic_specular = 0.25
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


# --- Layout ------------------------------------------------------------------------
# Modelled on Daniel's reference image: a raised plaza in the middle with the star emblem,
# pillars and a lit gallery underneath, wide stair ramps, a numbered team bastion (01 red,
# 02 blue) on a rocky base joined to the plaza by a railed skybridge, a hangar block with a
# tunnel, a long side deck, planters with trees, and team-coloured container yards.

## World position of a blue-frame point for team side t (+1 blue, -1 red).
static func _tw(p: Vector3, t: float) -> Vector3:
	return Vector3(p.x * t, p.y, p.z * t)


## The centre plaza: solid core, deck on pillars, lamps in the gallery underneath.
func _build_plaza() -> void:
	var core_size := Vector3(CORE_HALF * 2.0, DECK_UNDER, CORE_HALF * 2.0)
	var core := _solid(Vector3.ZERO, core_size)
	var cm := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = core_size
	cm.mesh = cb
	cm.material_override = _concrete(CONCRETE * 0.72)
	core.add_child(cm)
	_band(core, Vector3(0, -DECK_UNDER * 0.5, 0), core_size, 0.0, 0.5, Color(0.9, 0.72, 0.15))
	# Deck slab.
	var deck_size := Vector3(PLAZA_HALF * 2.0, DECK_TOP - DECK_UNDER, PLAZA_HALF * 2.0)
	var deck := _slab(Vector3(0, DECK_UNDER, 0), deck_size, Vector2(PLAZA_HALF, PLAZA_HALF))
	deck.name = "PlazaDeck"
	# Lamps: strips on the core walls and under the deck, so the gallery reads as lit.
	var lamp := MeshUtil.material(Color(1.0, 0.9, 0.66), 1.1, 0.4, 0.0)
	for i in 5:
		var a := -16.0 + i * 8.0
		for s: float in [-1.0, 1.0]:
			_visual_box(Vector3(a, 2.7, s * (CORE_HALF + 0.03)), Vector3(2.2, 0.25, 0.06), lamp)
			_visual_box(Vector3(s * (CORE_HALF + 0.03), 2.7, a), Vector3(0.06, 0.25, 2.2), lamp)
	for i in 6:
		var a2 := -20.0 + i * 8.0
		for s: float in [-1.0, 1.0]:
			_visual_box(Vector3(a2, DECK_UNDER - 0.04, s * 24.0), Vector3(1.4, 0.06, 0.4), lamp)
			_visual_box(Vector3(s * 24.0, DECK_UNDER - 0.04, a2), Vector3(0.4, 0.06, 1.4), lamp)


## One team's half, in blue-frame coordinates (+Z toward this team's base).
func _build_half(t: float) -> void:
	var col := BLUE if t > 0.0 else RED
	_plaza_edges(t, col)
	# Plaza ramps: a wide stair ramp off the team face, a narrower one off the side face.
	_ramp(_tw(Vector3(0, 0, PLAZA_HALF), t), Vector3(0, 0, t), 20.0, 16.0, DECK_TOP, col)
	_ramp(_tw(Vector3(PLAZA_HALF, 0, 5), t), Vector3(t, 0, 0), 10.0, 16.0, DECK_TOP, col)
	_bastion(t, col)
	_skybridge(t, col)
	_bridge(_tw(HANGAR_C, t), t)
	# Side deck for snipers, with ramps at both ends and a parapet on the inner edge.
	var dc := _tw(DECK_C, t)
	_platform(dc, DECK_HALF, DECK_H, CONCRETE * 0.9, WHITE)
	for sz: float in [1.0, -1.0]:
		_ramp(_tw(DECK_C + Vector3(0, 0, sz * DECK_HALF.y), t), Vector3(0, 0, sz * t), 10.0, 14.0, DECK_H, team_color_at(sz * t))
		_barrier(_tw(Vector3(DECK_C.x - DECK_HALF.x + 0.9, DECK_H, sz * 8.0), t), Vector3(1.2, 1.1, 7.0))
	_tower(_tw(Vector3(58, 0, -4), t), Vector3(8, 10, 8))
	for sx: float in [1.0, -1.0]:
		_terrace(t, sx, col)
	_tower_sign(_tw(Vector3(58, 0, -4), t), Vector3(8, 10, 8), t)

	var cover: Array = [
		# containers (team yards)
		[Vector3(-26, 0, 64), Vector3(6, 5.2, 12), "containers"],
		[Vector3(-72, 0, 30), Vector3(12, 2.6, 5), "containers"],
		[Vector3(70, 0, 98), Vector3(5, 5.2, 12), "containers"],
		[Vector3(96, 0, 52), Vector3(5, 2.6, 12), "containers"],
		[Vector3(-100, 0, 82), Vector3(5, 5.2, 12), "containers"],
		[Vector3(44, 0, 104), Vector3(12, 2.6, 5), "containers"],
		[Vector3(-113, TERRACE_H, 62), Vector3(5, 5.2, 12), "containers"],
		[Vector3(113, TERRACE_H, 82), Vector3(5, 5.2, 12), "containers"],
		[Vector3(110, TERRACE_H, 56), Vector3(4, 2.6, 4), "crates"],
		[Vector3(-50, 0, 112), Vector3(12, 2.6, 5), "containers"],
		[Vector3(-84, 0, 108), Vector3(12, 5.2, 5), "containers"],
		# military crate stacks
		[Vector3(-8, 0, 70), Vector3(4, 3, 4), "crates"],
		[Vector3(64, 0, 38), Vector3(4, 3, 4), "crates"],
		[Vector3(-64, 0, 92), Vector3(4, 3, 4), "crates"],
		[Vector3(100, 0, -22), Vector3(4, 3, 4), "crates"],
		[Vector3(18, DECK_TOP, 18), Vector3(4, 2.6, 4), "crates"],
		[Vector3(-18, DECK_TOP, 18), Vector3(4, 2.6, 4), "crates"],
		[Vector3(25, DECK_TOP, 68), Vector3(4, 2.6, 4), "crates"],
		[Vector3(-48, 0, 84), Vector3(4, 3, 4), "crates"],
		[Vector3(88, 0, 60), Vector3(4, 3, 4), "crates"],
		[Vector3(40, 0, -16), Vector3(4, 3, 4), "crates"],
		# small team barricades
		[Vector3(28, 0, 84), Vector3(4, 1.4, 1.2), "barricade"],
		[Vector3(-62, 0, 66), Vector3(1.2, 1.4, 4), "barricade"],
		[Vector3(70, 0, 50), Vector3(4, 1.4, 1.2), "barricade"],
		[Vector3(-88, 0, 92), Vector3(4, 1.4, 1.2), "barricade"],
		[Vector3(110, 0, -2), Vector3(1.2, 1.4, 4), "barricade"],
		[Vector3(-14, 0, 40), Vector3(4, 1.4, 1.2), "barricade"],
		# blast barriers
		[Vector3(0, 0, 82), Vector3(10, 2.2, 2), "barrier"],
		[Vector3(-30, 0, 38), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(42, 0, 22), Vector3(6, 2.2, 2), "barrier"],
		[Vector3(108, 0, 20), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(-88, 0, 56), Vector3(8, 2.2, 2), "barrier"],
		[Vector3(72, 0, 72), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(0, DECK_TOP, 22), Vector3(6, 1.1, 1.2), "barrier"],
		[Vector3(-36, 0, 74), Vector3(6, 4.5, 6), "bunker"],
	]
	for c in cover:
		_cover(_tw(c[0], t), c[1], c[2])
	for p in [[Vector3(-20, 0, 54), Vector2(4, 3), "pine"], [Vector3(-74, 0, 64), Vector2(4, 4), "oak"],
			[Vector3(52, 0, 20), Vector2(3.5, 3.5), "pine"], [Vector3(96, 0, 106), Vector2(4, 4), "pine"],
			[Vector3(-94, 0, 40), Vector2(4, 4), "oak"], [Vector3(-40, 0, 100), Vector2(3, 3), "oak"],
			[Vector3(66, 0, -20), Vector2(3, 3), "pine"], [Vector3(-36, 0, 18), Vector2(3, 3), "pine"]]:
		_planter(_tw(p[0], t), p[1], p[2], col)
	for b: Vector3 in [Vector3(14, 0, 64), Vector3(-40, 0, 28), Vector3(80, 0, 84), Vector3(60, 0, 84), Vector3(-70, 0, 48)]:
		_barrels(_tw(b, t))
	for r: Vector3 in [Vector3(51, 0, 53.5), Vector3(22.5, 0, 75.5), Vector3(51, 0, 74), Vector3(112, 0, 112),
			Vector3(-112, 0, 106), Vector3(17.5, 0, 66), Vector3(17.5, 0, 57), Vector3(51, 0, 70), Vector3(31, 0, 75.5)]:
		_rocks(_tw(r, t))


## Raised terrace along a side wall (sx picks which wall in blue frame), ramp at the
## centre end, broken railing on the field edge so you can shoot (or drop) off it.
func _terrace(t: float, sx: float, col: Color) -> void:
	var c := Vector3(sx * (SIZE * 0.5 - TERRACE_W * 0.5), 0, (TERRACE_Z.x + TERRACE_Z.y) * 0.5)
	var half := Vector2(TERRACE_W * 0.5, (TERRACE_Z.y - TERRACE_Z.x) * 0.5)
	_platform(_tw(c, t), half, TERRACE_H, CONCRETE * 0.88, col)
	_ramp(_tw(Vector3(c.x + sx * 1.0, 0, TERRACE_Z.x), t), Vector3(0, 0, -t), 10.0, 12.0, TERRACE_H, col)
	var ex := c.x - sx * (half.x - 0.3)
	var z := TERRACE_Z.x + 2.0
	while z + 8.0 <= TERRACE_Z.y - 1.0:
		_rail(_tw(Vector3(ex, TERRACE_H, z), t), _tw(Vector3(ex, TERRACE_H, z + 8.0), t), col)
		z += 13.0


## Pillars, painted fascia and parapets along this half's two plaza faces: the team face
## (z = +30) and the side face (x = +30). Bays a ramp or the skybridge meets stay open.
func _plaza_edges(t: float, col: Color) -> void:
	var e := PLAZA_HALF
	var yellow := Color(0.9, 0.72, 0.15)
	for k in 6:
		var a := -e + k * BAY
		_pillar(_tw(Vector3(clampf(a, -e + 1.0, e - 1.0), 0, e - 1.0), t), Vector3(2, DECK_UNDER, 2), yellow)
		var b := -e + (k + 1) * BAY
		_pillar(_tw(Vector3(e - 1.0, 0, clampf(b, -e + 1.0, e - 1.0)), t), Vector3(2, DECK_UNDER, 2), yellow)
	for k in 6:
		var c := -e + (k + 0.5) * BAY
		# Team face.
		_visual_box(_tw(Vector3(c, DECK_UNDER + 0.4, e + 0.05), t), Vector3(BAY - 0.2, 0.5, 0.08), _paint(col))
		if not (c == -5.0 or c == 5.0 or c == 25.0):
			_barrier(_tw(Vector3(c, DECK_TOP, e - 0.9), t), Vector3(BAY - 2.4, 1.1, 1.2))
		# Side face.
		var side_col := team_color_at(c * t)
		_visual_box(_tw(Vector3(e + 0.05, DECK_UNDER + 0.4, c), t), Vector3(0.08, 0.5, BAY - 0.2), _paint(side_col))
		if c != 5.0:
			_barrier(_tw(Vector3(e - 0.9, DECK_TOP, c), t), Vector3(1.2, 1.1, BAY - 2.4))


## A slab deck from y0 up to y0 + size.y, with the floor texture (its markings) on top.
func _slab(bottom_center: Vector3, size: Vector3, half: Vector2) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = bottom_center + Vector3(0, size.y * 0.5, 0)
	var colsh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	colsh.shape = box
	body.add_child(colsh)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size - Vector3(0, 0.02, 0)
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE * 0.82)
	body.add_child(mi)
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size.x, size.z)
	top.mesh = pm
	top.material_override = _ground_top(Vector3(bottom_center.x, 0, bottom_center.z), half)
	top.position = Vector3(0, size.y * 0.5 + 0.01, 0)
	body.add_child(top)
	add_child(body)
	return body


## Square concrete pillar with a hazard band at the foot.
func _pillar(pos: Vector3, size: Vector3, band: Color) -> void:
	var body := _solid(pos, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE * 0.88)
	body.add_child(mi)
	_band(body, Vector3(0, -size.y * 0.5, 0), size, 0.15, 0.7, band)


## The numbered team bastion: a raised block on a rocky base with a star pad on top,
## railings round the edge, a ramp up from the base and one from the outer side.
func _bastion(t: float, col: Color) -> void:
	var c := BASTION_C
	var hx := BASTION_HALF.x
	var hz := BASTION_HALF.y
	_platform(_tw(c, t), BASTION_HALF, DECK_TOP, CONCRETE * 0.92, col)
	_ramp(_tw(c + Vector3(6, 0, hz), t), Vector3(0, 0, t), 12.0, 16.0, DECK_TOP, col)
	_ramp(_tw(c + Vector3(hx, 0, 0), t), Vector3(t, 0, 0), 10.0, 16.0, DECK_TOP, col)
	var y := DECK_TOP
	var x0 := c.x - hx
	var x1 := c.x + hx
	var z0 := c.z - hz
	var z1 := c.z + hz
	_rail(_tw(Vector3(SKYBRIDGE_X.y, y, z0 + 0.3), t), _tw(Vector3(x1 - 0.3, y, z0 + 0.3), t), col)
	_rail(_tw(Vector3(x0 + 0.3, y, z0 + 0.3), t), _tw(Vector3(x0 + 0.3, y, z1 - 0.3), t), col)
	_rail(_tw(Vector3(x0 + 0.3, y, z1 - 0.3), t), _tw(Vector3(c.x + 0.0, y, z1 - 0.3), t), col)
	_rail(_tw(Vector3(c.x + 12.0, y, z1 - 0.3), t), _tw(Vector3(x1 - 0.3, y, z1 - 0.3), t), col)
	_rail(_tw(Vector3(x1 - 0.3, y, z0 + 0.3), t), _tw(Vector3(x1 - 0.3, y, c.z - 5.0), t), col)
	_rail(_tw(Vector3(x1 - 0.3, y, c.z + 5.0), t), _tw(Vector3(x1 - 0.3, y, z1 - 0.3), t), col)
	# Big painted number on the front and side faces, and a team panel with a star.
	var num := "02" if t > 0.0 else "01"
	_painted_text(_tw(Vector3(c.x + 6.0, 2.2, z0 - 0.06), t), _tw(Vector3(0, 0, -1), t), num, 520)
	# Hazard trim along the top edge, and boulders piled against the base like a cliff.
	_visual_box(_tw(Vector3(c.x, DECK_TOP - 0.2, z0 - 0.04), t), Vector3(BASTION_HALF.x * 2.0 + 0.1, 0.25, 0.06), _paint(Color(0.9, 0.72, 0.15)))
	var panel_pos := _tw(Vector3(x0 - 0.05, 2.2, c.z + 3.0), t)
	_visual_box(panel_pos, Vector3(0.08, 3.2, 10.0), _paint(col))
	_star_decal(panel_pos + _tw(Vector3(-0.06, 0, 0), t), _tw(Vector3(-1, 0, 0), t), 2.6)


## The railed skybridge from the bastion to the plaza, with a lane running under it.
func _skybridge(t: float, col: Color) -> void:
	var xa := SKYBRIDGE_X.x
	var xb := SKYBRIDGE_X.y
	var za := PLAZA_HALF
	var zb := BASTION_C.z - BASTION_HALF.y
	var cx := (xa + xb) * 0.5
	var cz := (za + zb) * 0.5
	var size := Vector3(xb - xa, DECK_TOP - DECK_UNDER, zb - za)
	var wc := _tw(Vector3(cx, DECK_UNDER, cz), t)
	_slab(wc, size, Vector2(size.x * 0.5, size.z * 0.5))
	for x: float in [xa, xb]:
		var sgn := -1.0 if x == xa else 1.0
		_visual_box(_tw(Vector3(x + sgn * 0.05, DECK_UNDER + 0.4, cz), t), Vector3(0.08, 0.5, size.z), _paint(col))
		_rail(_tw(Vector3(x - sgn * 0.3, DECK_TOP, za), t), _tw(Vector3(x - sgn * 0.3, DECK_TOP, zb), t), col)
		_pillar(_tw(Vector3(x - sgn * 0.7, 0, cz), t), Vector3(1.4, DECK_UNDER, 1.4), Color(0.9, 0.72, 0.15))
	var lamp := MeshUtil.material(Color(1.0, 0.9, 0.66), 1.1, 0.4, 0.0)
	for k in 3:
		_visual_box(_tw(Vector3(cx, DECK_UNDER - 0.04, za + 4.0 + k * 7.0), t), Vector3(1.6, 0.06, 0.5), lamp)


## Guard rail between two points on a deck (same height): a low solid barrier for physics,
## steel posts and rails with team-coloured kick panels for looks.
func _rail(a: Vector3, b: Vector3, col: Color) -> void:
	var d := b - a
	var length := Vector2(d.x, d.z).length()
	if length < 0.5:
		return
	var along_x := absf(d.x) > absf(d.z)
	var mid := (a + b) * 0.5
	var size := Vector3(length, 1.1, 0.35) if along_x else Vector3(0.35, 1.1, length)
	_solid(mid, size)
	var rail_size := Vector3(length, 0.14, 0.14) if along_x else Vector3(0.14, 0.14, length)
	_visual_box(mid + Vector3(0, 1.05, 0), rail_size, _steel_mat)
	_visual_box(mid + Vector3(0, 0.62, 0), rail_size, _steel_mat)
	var panel := Vector3(length, 0.42, 0.06) if along_x else Vector3(0.06, 0.42, length)
	_visual_box(mid + Vector3(0, 0.26, 0), panel, _paint(col))
	var n := maxi(1, int(length / 3.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		_visual_box(p + Vector3(0, 0.6, 0), Vector3(0.22, 1.2, 0.22), _steel_mat)


## Raised concrete planter (solid, hull-high cover) with grass, shrubs and a tree.
func _planter(pos: Vector3, half: Vector2, kind: String, col: Color) -> void:
	var size := Vector3(half.x * 2.0, 0.9, half.y * 2.0)
	var body := _solid(pos, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE * 0.95)
	body.add_child(mi)
	_band(body, Vector3(0, -0.45, 0), size, 0.25, 0.55, col)
	var grass := MeshUtil.material(Color(0.3, 0.42, 0.17), 0.0, 0.95, 0.0)
	var bush := MeshUtil.material(Color(0.22, 0.36, 0.14), 0.0, 0.95, 0.0)
	_visual_box(pos + Vector3(0, 0.92, 0), Vector3(size.x - 0.6, 0.05, size.z - 0.6), grass)
	for i in 4:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := _rng.randf_range(0.45, 0.8)
		sm.radius = r
		sm.height = r * 1.5
		sm.radial_segments = 8
		sm.rings = 4
		s.mesh = sm
		s.material_override = bush
		s.position = pos + Vector3(_rng.randf_range(-half.x + 0.9, half.x - 0.9), 0.9 + r * 0.5, _rng.randf_range(-half.y + 0.9, half.y - 0.9))
		add_child(s)
	_tree(pos + Vector3(0, 0.9, 0), kind)


func _tree(base: Vector3, kind: String) -> void:
	var bark := MeshUtil.material(Color(0.3, 0.22, 0.15), 0.0, 0.9, 0.0)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.2
	tm.bottom_radius = 0.3
	tm.height = 2.4
	tm.radial_segments = 6
	trunk.mesh = tm
	trunk.material_override = bark
	trunk.position = base + Vector3(0, 1.2, 0)
	add_child(trunk)
	if kind == "pine":
		var needles := MeshUtil.material(Color(0.13, 0.3, 0.16), 0.0, 0.9, 0.0)
		for i in 4:
			var cone := MeshInstance3D.new()
			var cn := CylinderMesh.new()
			cn.top_radius = 0.0
			cn.bottom_radius = 2.6 - i * 0.55
			cn.height = 2.8
			cn.radial_segments = 8
			cn.rings = 1
			cone.mesh = cn
			cone.material_override = needles
			cone.position = base + Vector3(0, 2.6 + i * 1.5, 0)
			add_child(cone)
	else:
		var leaves := MeshUtil.material(Color(0.24, 0.42, 0.16), 0.0, 0.9, 0.0)
		for i in 5:
			var blob := MeshInstance3D.new()
			var sm := SphereMesh.new()
			var r := _rng.randf_range(1.3, 2.0)
			sm.radius = r
			sm.height = r * 1.7
			sm.radial_segments = 8
			sm.rings = 5
			blob.mesh = sm
			blob.material_override = leaves
			blob.position = base + Vector3(_rng.randf_range(-1.2, 1.2), 3.6 + _rng.randf_range(0.0, 1.8), _rng.randf_range(-1.2, 1.2))
			add_child(blob)


## A cluster of oil drums with one box collider.
func _barrels(pos: Vector3) -> void:
	_solid(pos, Vector3(2.6, 1.0, 2.6))
	var mats := [MeshUtil.material(Color(0.2, 0.22, 0.22), 0.0, 0.6, 0.5), MeshUtil.material(Color(0.62, 0.14, 0.1), 0.0, 0.6, 0.4),
		MeshUtil.material(Color(0.32, 0.34, 0.22), 0.0, 0.7, 0.3)]
	var spots := [Vector2(-0.7, -0.7), Vector2(0.1, -0.8), Vector2(0.8, -0.2), Vector2(-0.6, 0.3), Vector2(0.3, 0.7), Vector2(-0.1, -0.05)]
	for i in spots.size():
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.36
		cm.bottom_radius = 0.36
		cm.height = 1.0
		cm.radial_segments = 10
		b.mesh = cm
		b.material_override = mats[i % mats.size()]
		b.position = pos + Vector3(spots[i].x, 0.5, spots[i].y)
		add_child(b)


## A pile of low-poly boulders with one rough box collider.
func _rocks(pos: Vector3) -> void:
	_solid(pos + Vector3(0, 0, 0), Vector3(5.0, 2.2, 5.0))
	var rock := _concrete(Color(0.36, 0.35, 0.34))
	for i in 6:
		var r := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var rad := _rng.randf_range(1.0, 2.0)
		sm.radius = rad
		sm.height = rad * 2.0
		sm.radial_segments = 6
		sm.rings = 3
		r.mesh = sm
		r.material_override = rock
		r.position = pos + Vector3(_rng.randf_range(-1.8, 1.8), rad * 0.45, _rng.randf_range(-1.8, 1.8))
		r.rotation = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0, TAU), _rng.randf_range(-0.4, 0.4))
		r.scale = Vector3(_rng.randf_range(1.0, 1.4), _rng.randf_range(0.7, 1.1), _rng.randf_range(1.0, 1.4))
		add_child(r)


## Big painted characters on a wall face. facing is the outward normal of the face.
func _painted_text(pos: Vector3, facing: Vector3, text: String, font_size: int) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.01
	label.modulate = Color(0.92, 0.92, 0.9, 0.9)
	label.outline_size = 0
	label.shaded = true
	add_child(label)
	label.look_at_from_position(pos, pos - facing, Vector3.UP)


## White star decal on a wall face.
func _star_decal(pos: Vector3, facing: Vector3, size: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	q.material_override = _star_mat
	add_child(q)
	q.look_at_from_position(pos, pos - facing, Vector3.UP)


# --- Cover pieces ------------------------------------------------------------------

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
		"barricade":
			_barricade(pos, size)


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
	var mat := _concrete(CONCRETE)
	var stripe := _paint(team_color_at(pos.z))
	var segs := maxi(1, roundi(length / 3.0))
	var seg_len := length / segs
	var seg_mesh := MeshUtil.extrude_profile(profile, seg_len - 0.1)
	for i in segs:
		var mi := MeshInstance3D.new()
		mi.mesh = seg_mesh
		mi.material_override = mat
		mi.position.x = -length * 0.5 + seg_len * (i + 0.5)
		body.add_child(mi)
	# Team stripe: a slice of the profile, a hair proud of the faces.
	var y0 := hgt * 0.42
	var y1 := hgt * 0.62
	var hw := func(y: float) -> float:
		if y <= hgt * 0.15:
			return w * 0.5
		return lerpf(w * 0.5, w * 0.2, (y - hgt * 0.15) / (hgt * 0.85))
	var e := 0.03
	var band_prof := PackedVector2Array([
		Vector2(-hw.call(y0) - e, y0), Vector2(hw.call(y0) + e, y0),
		Vector2(hw.call(y1) + e, y1), Vector2(-hw.call(y1) - e, y1),
	])
	var band := MeshInstance3D.new()
	band.mesh = MeshUtil.extrude_profile(band_prof, length + 0.02)
	band.material_override = stripe
	body.add_child(band)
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
	mi.material_override = _concrete(CONCRETE)
	body.add_child(mi)
	_band(body, Vector3(0, -size.y * 0.5, 0), size, size.y * 0.55, size.y * 0.72, team_color_at(pos.z))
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


## Small plastic-look team barricade (red or blue by half) with a white stripe.
func _barricade(pos: Vector3, size: Vector3) -> void:
	var body := _solid(pos, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _paint(team_color_at(pos.z))
	body.add_child(mi)
	_band(body, Vector3(0, -size.y * 0.5, 0), size, size.y * 0.55, size.y * 0.72, WHITE)


## Team signboards on a tower's two faces that look down the lanes, plus a rail on top.
func _tower_sign(pos: Vector3, size: Vector3, t: float) -> void:
	var col := BLUE if t > 0.0 else RED
	for d: Vector3 in [Vector3(0, 0, t), Vector3(-t, 0, 0)]:
		var face := pos + Vector3(d.x * (size.x * 0.5 + 0.06), 8.0, d.z * (size.z * 0.5 + 0.06))
		var board := Vector3(0.1, 2.6, size.z - 1.0) if absf(d.x) > 0.5 else Vector3(size.x - 1.0, 2.6, 0.1)
		_visual_box(face, board, _paint(col))
		_star_decal(face + d * 0.07 + Vector3(0, 0, 0), d, 2.0)
	var top := pos.y + size.y
	var h := size * 0.5
	for e in [[Vector3(-h.x, top, -h.z), Vector3(h.x, top, -h.z)], [Vector3(-h.x, top, h.z), Vector3(h.x, top, h.z)]]:
		_visual_box(Vector3(pos.x, top + 0.6, pos.z + e[0].z), Vector3(size.x, 0.12, 0.12), _steel_mat)


## Center-line concrete tower with hazard bands.
func _tower(pos: Vector3, size: Vector3) -> void:
	var body := _solid(pos, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE * 0.92)
	body.add_child(mi)
	_band(body, Vector3(0, -size.y * 0.5, 0), size, 6.8, 7.6, Color(0.9, 0.72, 0.15))
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(size.x + 0.6, 0.4, size.z + 0.6)
	cap.mesh = cm
	cap.material_override = _steel_mat
	cap.position = Vector3(0, size.y * 0.5 - 0.2, 0)
	body.add_child(cap)


# --- Stadium -----------------------------------------------------------------------

## Grandstands: a ring of stepped rows around the field, merged into one mesh, with the
## crowd drawn by a shader. No collision; shells that fly over the wall simply leave.
func _build_stands() -> void:
	# Each row shows a riser (crowd texture) and a tread (seat colour). Hidden faces are skipped.
	# Blue fans on the +Z half, red on the -Z half.
	for team in 2:
		var tz := 1.0 if team == 0 else -1.0
		var risers := SurfaceTool.new()
		risers.begin(Mesh.PRIMITIVE_TRIANGLES)
		var treads := SurfaceTool.new()
		treads.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in STAND_ROWS:
			var inner := STAND_INNER + row * ROW_DEPTH
			var top := WALL_HEIGHT + (row + 1) * ROW_RISE
			var outer := inner + ROW_DEPTH
			var v0 := float(row % 8) / 8.0
			var v1 := v0 + 1.0 / 8.0
			# End stand of this team (runs along X) and its half of the two side stands.
			_quad(risers, Vector3(-outer, top, tz * inner), Vector3(outer, top, tz * inner),
				Vector3(outer, top - ROW_RISE, tz * inner), Vector3(-outer, top - ROW_RISE, tz * inner),
				Vector3(0, 0, -tz), Vector2(-outer / 96.0, v0), Vector2(outer / 96.0, v1))
			_quad(treads, Vector3(-outer, top, tz * outer), Vector3(outer, top, tz * outer),
				Vector3(outer, top, tz * inner), Vector3(-outer, top, tz * inner),
				Vector3.UP, Vector2.ZERO, Vector2.ONE)
			for sx: float in [-1.0, 1.0]:
				_quad(risers, Vector3(sx * inner, top, 0), Vector3(sx * inner, top, tz * outer),
					Vector3(sx * inner, top - ROW_RISE, tz * outer), Vector3(sx * inner, top - ROW_RISE, 0),
					Vector3(-sx, 0, 0), Vector2(0, v0), Vector2(tz * outer / 96.0, v1))
				_quad(treads, Vector3(sx * outer, top, 0), Vector3(sx * outer, top, tz * outer),
					Vector3(sx * inner, top, tz * outer), Vector3(sx * inner, top, 0),
					Vector3.UP, Vector2.ZERO, Vector2.ONE)
		var crowd := StandardMaterial3D.new()
		crowd.albedo_texture = TEX_CROWD_BLUE if team == 0 else TEX_CROWD_RED
		crowd.roughness = 0.85
		crowd.cull_mode = BaseMaterial3D.CULL_DISABLED
		var rm := MeshInstance3D.new()
		rm.name = "Crowd%d" % team
		rm.mesh = risers.commit()
		rm.material_override = crowd
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rm)
		var tm := MeshInstance3D.new()
		tm.name = "Seats%d" % team
		tm.mesh = treads.commit()
		var seat := MeshUtil.material((BLUE if team == 0 else RED) * 0.42, 0.0, 0.85, 0.0)
		seat.cull_mode = BaseMaterial3D.CULL_DISABLED
		tm.material_override = seat
		tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tm)

	# Back facade up to the roof, with a team band.
	var facade := _concrete(CONCRETE * 0.9, Color(0.2, 0.22, 0.28), 24.0, 26.0)
	var o := STAND_OUTER + 1.0
	for side: float in [-1.0, 1.0]:
		_visual_box(Vector3(0, ROOF_BACK_H * 0.5, side * o), Vector3(o * 2.0 + 2.0, ROOF_BACK_H, 2.0), facade)
		_visual_box(Vector3(side * o, ROOF_BACK_H * 0.5, 0), Vector3(2.0, ROOF_BACK_H, o * 2.0 + 2.0), facade)
		_visual_box(Vector3(0, 25.0, side * (o - 1.05)), Vector3(o * 2.0, 2.0, 0.06), _paint(Color(0.2, 0.22, 0.28)))
		_visual_box(Vector3(side * (o - 1.05), 25.0, 0), Vector3(0.06, 2.0, o * 2.0), _paint(Color(0.2, 0.22, 0.28)))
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
		var a2 := -SIZE * 0.4 + i * SIZE * 0.8 / 6.0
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


## Tall team banner with a star, hanging under the roof front.
func _banner(pos: Vector3, color: Color, facing: Vector3) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.5, 13.5)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = TEX_BANNER_BLUE if color == BLUE else TEX_BANNER_RED
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	add_child(q)
	q.look_at_from_position(pos, pos - facing, Vector3.UP)
	var bar := Vector3(5.0, 0.25, 0.25) if absf(facing.z) > 0.5 else Vector3(0.25, 0.25, 5.0)
	_visual_box(pos + Vector3(0, 6.9, 0), bar, _steel_mat)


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
	var screen := StandardMaterial3D.new()
	screen.albedo_texture = TEX_SCREEN
	screen.emission_enabled = true
	screen.emission_texture = TEX_SCREEN
	screen.emission_energy_multiplier = 0.6
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sq := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(35, 13)
	sq.mesh = sqm
	sq.material_override = screen
	sq.position = Vector3(0, y, z + 0.08)
	add_child(sq)
	for leg: float in [-14.0, 14.0]:
		_visual_box(Vector3(leg, (y - 8.0 + ROOF_BACK_H) * 0.5, z - 0.6), Vector3(1.0, y - 8.0 - ROOF_BACK_H + 1.0, 1.0), _steel_mat)


## A distant skyline so the open roof frames something.
func _build_skyline() -> void:
	var mat := MeshUtil.material(Color(0.4, 0.46, 0.54), 0.0, 0.8, 0.2)
	var leaves := MeshUtil.material(Color(0.2, 0.32, 0.17), 0.0, 0.95, 0.0)
	for i in 90:
		var ta := TAU * i / 90.0
		var tr := _rng.randf_range(185.0, 215.0)
		var blob := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var rad := _rng.randf_range(7.0, 11.0)
		sm.radius = rad
		sm.height = rad * 2.2
		sm.radial_segments = 8
		sm.rings = 4
		blob.mesh = sm
		blob.material_override = leaves
		blob.position = Vector3(cos(ta) * tr, rad * 0.9, sin(ta) * tr)
		add_child(blob)
	for i in 40:
		var ang := TAU * i / 40.0 + _rng.randf_range(-0.05, 0.05)
		var r := _rng.randf_range(420.0, 520.0)
		var hgt := _rng.randf_range(30.0, 110.0)
		var w := _rng.randf_range(14.0, 30.0)
		var p := Vector3(cos(ang) * r, hgt * 0.5, sin(ang) * r)
		var mi := _visual_box(p, Vector3(w, hgt, w), mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A bridge block running along Z with a tunnel through it along X, a ramp up from the
## base side and one down toward mid field.
func _bridge(c: Vector3, sz: float) -> void:
	var half := BRIDGE_HALF
	var tun := TUNNEL_HALF_W
	var stripe := team_color_at(sz)
	# Two solid walls either side of the tunnel, and the roof slab over it.
	for side: float in [-1.0, 1.0]:
		var wz := c.z + side * (tun + (half.y - tun) * 0.5)
		var wsize := Vector3(half.x * 2.0, BRIDGE_H, half.y - tun)
		var body := _solid(Vector3(c.x, 0, wz), wsize)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = wsize
		mi.mesh = bm
		mi.material_override = _concrete(CONCRETE * 0.9)
		body.add_child(mi)
		_band(body, Vector3(0, -BRIDGE_H * 0.5, 0), wsize, 1.4, 2.0, stripe)
	var roof := Vector3(half.x * 2.0, BRIDGE_H - TUNNEL_H, tun * 2.0)
	var rb := StaticBody3D.new()
	rb.collision_layer = Tank.LAYER_WORLD
	rb.position = Vector3(c.x, TUNNEL_H + roof.y * 0.5, c.z)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = roof
	col.shape = box
	rb.add_child(col)
	var rmi := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = roof
	rmi.mesh = rmesh
	rmi.material_override = _concrete(CONCRETE * 0.85)
	rb.add_child(rmi)
	add_child(rb)
	# Tunnel mouth frames in the team colour, and a dark ceiling.
	for sx: float in [-1.0, 1.0]:
		_visual_box(Vector3(c.x + sx * (half.x + 0.05), TUNNEL_H + 0.25, c.z), Vector3(0.12, 0.5, tun * 2.0 + 0.4), _paint(stripe))
	_visual_box(Vector3(c.x, TUNNEL_H - 0.02, c.z), Vector3(half.x * 2.0, 0.04, tun * 2.0), _strap_mat)
	# Deck surface.
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(half.x * 2.0, half.y * 2.0)
	top.mesh = pm
	top.material_override = _ground_top(c, half)
	top.position = Vector3(c.x, BRIDGE_H + 0.01, c.z)
	add_child(top)
	# Ramps: up from the base side, down toward the middle.
	_ramp(Vector3(c.x, 0, c.z + sz * half.y), Vector3(0, 0, sz), 12.0, 16.0, BRIDGE_H, stripe)
	_ramp(Vector3(c.x, 0, c.z - sz * half.y), Vector3(0, 0, -sz), 12.0, 14.0, BRIDGE_H, stripe)
	# Low parapet along the centre-facing edge of the deck.
	var px := c.x - signf(c.x) * (half.x - 0.8)
	_barrier(Vector3(px, BRIDGE_H, c.z), Vector3(1.4, 1.3, half.y * 1.2))


## A raised slab with a walkable top showing the floor markings, a painted band and trim.
func _platform(center: Vector3, half: Vector2, h: float, base: Color, band: Color) -> void:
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
	mi.material_override = _concrete(base)
	body.add_child(mi)
	_band(body, Vector3(0, -h * 0.5, 0), size, h * 0.45, h * 0.7, band)
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size.x, size.z)
	top.mesh = pm
	top.material_override = _ground_top(center, half)
	top.position = Vector3(0, h * 0.5 + 0.01, 0)
	body.add_child(top)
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
	ramps.append({"top": top_edge, "down": down.normalized(), "width": width, "length": length, "h": h})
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
	mi.material_override = _concrete(CONCRETE * 0.85)
	body.add_child(mi)
	# Stair ribs across the surface, like the stepped ramps in the reference.
	var slope := atan2(h, length)
	var rib_mat := _concrete(CONCRETE * 0.55)
	var n := int(length / 0.9)
	for i in range(1, n):
		var zz := i * length / n
		var rib := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(width - 1.1, 0.07, 0.28)
		rib.mesh = rb
		rib.material_override = rib_mat
		rib.position = Vector3(0, h * (1.0 - zz / length) + 0.02, zz)
		rib.rotation.x = slope
		body.add_child(rib)
	# Side curbs in the team colour: solid, so nobody drives up a ramp from the side.
	var curb := PackedVector2Array([Vector2(0, 0), Vector2(length, 0), Vector2(length, 0.6), Vector2(0, h + 0.6)])
	var curb_mesh := MeshUtil.extrude_profile(curb, 0.5)
	for sx: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.mesh = curb_mesh
		rail.material_override = _paint(stripe)
		rail.position.x = sx * (width * 0.5 - 0.25)
		body.add_child(rail)
		var rc := CollisionShape3D.new()
		var rs := ConvexPolygonShape3D.new()
		rs.points = curb_mesh.get_faces()
		rc.shape = rs
		rc.position.x = rail.position.x
		body.add_child(rc)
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
	mi.material_override = _concrete(Color(0.5, 0.48, 0.42))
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


## Bakes a 3D navigation mesh from the arena's colliders, so bots know about ramps, decks,
## the bridge tops and the tunnels underneath them.
func _build_nav() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = NAV_CELL
	nm.cell_height = 0.2
	nm.agent_radius = NAV_AGENT_RADIUS
	nm.agent_height = 3.0
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 30.0
	nm.region_min_size = 8.0
	nm.edge_max_error = 1.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Tank.LAYER_WORLD
	var h := SIZE * 0.5
	nm.filter_baking_aabb = AABB(Vector3(-h, -1.0, -h), Vector3(SIZE, 14.0, SIZE))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_map = get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(nav_map, NAV_CELL)
	NavigationServer3D.map_set_cell_height(nav_map, 0.2)
	_nav_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_nav_region, nav_map)
	NavigationServer3D.region_set_navigation_mesh(_nav_region, nm)
	NavigationServer3D.map_force_update(nav_map)


func _exit_tree() -> void:
	if _nav_region.is_valid():
		NavigationServer3D.free_rid(_nav_region)
		_nav_region = RID()


## Path across the arena as points the bot steers between (heights flattened to 0; the
## bot steers on the ground plane and the ramps carry it up).
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var raw := NavigationServer3D.map_get_path(nav_map, from, _on_surface(to), true)
	var out := PackedVector3Array()
	for i in raw.size():
		if i == 0:
			continue
		var p := raw[i]
		# Split long straight legs so the bot keeps correcting its line.
		var prev := raw[i - 1]
		var legs := int(Vector2(p.x - prev.x, p.z - prev.z).length() / 12.0)
		for k in range(1, legs + 1):
			var q := prev.lerp(p, float(k) / float(legs + 1))
			out.append(Vector3(q.x, 0.0, q.z))
		out.append(Vector3(p.x, 0.0, p.z))
	return out


func is_walkable(p: Vector3) -> bool:
	if nav_map == RID():
		return true
	var c := NavigationServer3D.map_get_closest_point(nav_map, p)
	return Vector2(c.x - p.x, c.z - p.z).length() < 1.0


## Drops a point onto the highest surface under it (a goal on a platform is on its top).
func _on_surface(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 12.0, p.z), Vector3(p.x, -1.0, p.z), Tank.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3(p.x, 0.0, p.z)


## Merges every static mesh in the arena into one mesh per material, so the browser draws
## a few dozen objects instead of thousands. Run once after everything is built.
func _merge_static() -> void:
	var all: Array = []
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D:
			all.append(n)
	MeshUtil.dedupe_materials(all)
	MeshUtil.merge_meshes(self, all)


# --- Helpers -----------------------------------------------------------------------

## Plain textured concrete (baked texture, world-space mapping, no custom shader).
## The stripe arguments are kept for call sites; stripes are real geometry (see _band).
func _concrete(base: Color, _stripe := WHITE, _smin := -10.0, _smax := -10.0) -> StandardMaterial3D:
	var key := "%s" % base
	if _concrete_mats.has(key):
		return _concrete_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = TEX_CONCRETE
	m.albedo_color = base
	m.roughness = 0.95
	m.metallic_specular = 0.25
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.22, 0.22, 0.22)
	_concrete_mats[key] = m
	return m


func _container(color: Color, _axis := Vector3.ZERO) -> StandardMaterial3D:
	var key := "%s" % color
	if _container_mats.has(key):
		return _container_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = TEX_CONTAINER
	m.albedo_color = color
	m.roughness = 0.65
	m.metallic = 0.35
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.39, 0.39, 0.39)
	_container_mats[key] = m
	return m


func _paint(color: Color) -> StandardMaterial3D:
	var key := "paint%s" % color
	if _concrete_mats.has(key):
		return _concrete_mats[key]
	var m := MeshUtil.material(color, 0.0, 0.75, 0.0)
	m.metallic_specular = 0.3
	_concrete_mats[key] = m
	return m


## A painted band wrapped around a box-shaped piece, from y0 to y1 above its base.
func _band(parent: Node3D, base_local: Vector3, size: Vector3, y0: float, y1: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x + 0.06, y1 - y0, size.z + 0.06)
	mi.mesh = bm
	mi.material_override = _paint(color)
	mi.position = base_local + Vector3(0, (y0 + y1) * 0.5, 0)
	parent.add_child(mi)


## Floor texture cropped to a rectangle of the field, for the tops of platforms.
func _ground_top(center: Vector3, half: Vector2) -> StandardMaterial3D:
	var m := _ground_mat.duplicate() as StandardMaterial3D
	m.albedo_texture = TEX_GROUND_TOP
	m.uv1_scale = Vector3(half.x * 2.0 / SIZE, half.y * 2.0 / SIZE, 1.0)
	m.uv1_offset = Vector3((center.x - half.x + SIZE * 0.5) / SIZE, (center.z - half.y + SIZE * 0.5) / SIZE, 0.0)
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


## One quad a-b-c-d (clockwise seen from the front) with UVs spanning uv0..uv1.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv0: Vector2, uv1: Vector2) -> void:
	var uvs := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	var pts := [a, b, c, d]
	for idx: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uvs[idx])
		st.add_vertex(pts[idx])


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
