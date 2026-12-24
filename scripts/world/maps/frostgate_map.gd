class_name FrostgateMap
extends Arena
## Map #2, "Frostgate" (id "frostgate"): a frozen hydro-dam canyon, 320 x 320 m, built from the
## design spec (project notes/map_design.md section b; coordinates from work/map2/layout.py).
## Mirror-symmetric across z = 0: red spawns at -Z under the Upper Dam, blue at +Z under the
## Lower Dam; one structure set straddles z = 0 and is built once. Three lanes that play
## differently:
##   west  ICE RUN       x -160..-112: the frozen river 2 m down (slippery, grip x0.75), three
##                       slipways per half, the Icebreaker wreck at z 0, Crow's Shelf (sniper ledge)
##   centre TURBINE CROWN x -40..40: the 44 x 44 m plateau 7 m up (the zone, counted only on the
##                       deck), 4 ramps, each team's Intake Bridge overpass (01 red / 02 blue)
##   east  PENSTOCK YARD x 84..160: turbine halls, the Switchyard block with a 22 m wide
##                       drive-through tunnel, an E-W spur tunnel and a drivable roof
## The shell is the canyon (rock walls east and west, the two dams at the ends, snowy peaks
## beyond) instead of the stadium. Overcast light, no shadows: the floor is baked by
## tools/gen_frostgate.py (python3 tools/gen_textures.py --map frostgate).
## Deviations from the spec table (to keep 8 m clear at ramp feet/crests, map_test): the Intake
## Bridges sit at z -+84 (spec -+100) so the team intro's walkout from the blue gate isn't under
## one, and the two ice blocks that would sit under them moved to (-+30, -+70); Crow's
## Shelf front ramp ends at z -6 (not -2) so the two front ramps' feet don't meet; Pump Hall P1
## moved 1 m east (x 92); the ice gate pump station and gate wall W start at x -91.5; revetments
## 2 and 3 end at z -148 (not -140 / -142), else the pad at x 30 was boxed in (gaps < 6 m).

const HALF := 160.0
const ICE_Y := -2.0
const QUAY_X := -112.0
const SLIP_X := -100.0 ## slipways run from the quay (x -112) up to here
const CROWN_HALF := 22.0
const CROWN_H := 7.0
const BRIDGE_Z := 84.0 ## spec: 100; moved in 16 m so the team intro walkout clears it
const BRIDGE_TOP := 7.5
const ROOF_Y := 8.0
const HOUSING_H := 1.8 ## generator housing on the Crown deck (spec 2.5)
const ICE_GRIP := 0.75 ## drift grip on the ice (Hark's pick from the spec's 0.7-0.85)

## Spawn pads (blue frame, +Z; red is the mirror z -> -z), slot 0..4. Slot 2 (the player's) is
## the centre gate pad.
const PADS := [Vector2(-70, 148), Vector2(-40, 150), Vector2(0, 152), Vector2(30, 150), Vector2(88, 150)]

## Slipway z ranges (red half; the blue ones are mirrored).
const SLIPS := [Vector2(-144, -124), Vector2(-84, -64), Vector2(-50, -30)]

## The red half's pieces (mirrored for blue unless `single`):
## [style, cx, cz, size x, size z, y bottom, y top, single]
const PIECES := [
	# West: Ice Run
	["shelf", -153.0, -77.5, 14.0, 65.0, -2.0, 6.0, false],
	["parapet", -146.6, -77.5, 1.2, 40.0, 6.0, 7.0, false],
	["mast", -157.0, -100.0, 2.0, 2.0, 6.0, 30.0, false],
	["ridge", -140.0, -91.0, 3.0, 18.0, -2.0, -0.5, false],
	["iceblock", -140.0, -58.0, 6.0, 6.0, -2.0, 1.5, false],
	["ridge", -117.0, -112.0, 8.0, 3.0, -2.0, -0.5, false],
	["barge", -128.0, -142.0, 10.0, 20.0, -2.0, 1.0, false],
	["floe", -116.5, -104.0, 9.0, 6.0, -2.0, 1.5, false],
	["boulder", -141.0, -76.0, 8.0, 8.0, -2.0, 2.0, false],
	# West snowfield
	["pumphouse", -72.0, -40.0, 16.0, 16.0, 0.0, 8.0, false],
	["iceblock", -84.0, -20.0, 6.0, 6.0, 0.0, 3.5, false],
	["pipe", -48.0, -44.0, 16.0, 3.0, 0.0, 2.5, false],
	["berm", -80.0, -56.0, 20.0, 4.0, 0.0, 1.6, false],
	["iceblock", -30.0, -70.0, 6.0, 6.0, 0.0, 3.5, false],
	["pipe", -40.0, -30.0, 3.0, 14.0, 0.0, 2.5, false],
	["iceblock", -60.0, -26.0, 6.0, 6.0, 0.0, 3.5, false],
	["valve", -93.0, 0.0, 38.0, 24.0, 0.0, 7.0, true],
	["berm", -24.0, -50.0, 4.0, 12.0, 0.0, 1.6, false],
	["berm", 24.0, -50.0, 4.0, 12.0, 0.0, 1.6, false],
	# East snowfield
	["pylon", 46.0, -46.0, 6.0, 6.0, 0.0, 24.0, false],
	["transformer", 64.0, -50.0, 10.0, 8.0, 0.0, 5.0, false],
	["iceblock", 50.0, -30.0, 6.0, 6.0, 0.0, 3.5, false],
	["transformer", 78.0, -44.0, 16.0, 8.0, 0.0, 5.0, false],
	["spool", 56.0, -38.0, 5.0, 5.0, 0.0, 4.0, false],
	["pipe", 40.0, -36.0, 16.0, 3.0, 0.0, 2.5, false],
	["iceblock", 30.0, -70.0, 6.0, 6.0, 0.0, 3.5, false],
	["spool", 48.0, -56.0, 5.0, 5.0, 0.0, 4.0, false],
	["berm", 64.0, -60.0, 20.0, 4.0, 0.0, 1.6, false],
	# East: Penstock Yard
	["hall_P1", 92.0, -94.0, 14.0, 20.0, 0.0, 10.0, false],
	["hall_T2", 131.0, -76.0, 30.0, 28.0, 0.0, 12.0, false],
	["hall_T3", 140.0, -114.0, 40.0, 20.0, 0.0, 10.0, false],
	["transformer", 125.0, -46.0, 14.0, 8.0, 0.0, 5.0, false],
	["spool", 137.0, -40.0, 5.0, 5.0, 0.0, 4.0, false],
	["pipe", 106.0, -112.0, 3.0, 14.0, 0.0, 2.5, false],
	["spool", 102.0, -70.0, 5.0, 5.0, 0.0, 4.0, false],
	# Spawn yard: gate walls, baffles, revetments (7 m)
	["gate", -51.75, -125.5, 79.5, 3.0, 0.0, 7.0, false],
	["gate", 28.0, -125.5, 32.0, 3.0, 0.0, 7.0, false],
	["gate", 110.0, -125.5, 100.0, 3.0, 0.0, 7.0, false],
	["baffle", 0.0, -137.0, 48.0, 4.0, 0.0, 7.0, false],
	["pumpstation", -83.5, -144.0, 16.0, 12.0, 0.0, 7.0, false],
	["baffle", 52.0, -137.0, 44.0, 4.0, 0.0, 7.0, false],
	["revet", -54.0, -147.0, 2.0, 22.0, 0.0, 7.0, false],
	["revet", 14.0, -154.0, 2.0, 12.0, 0.0, 7.0, false],
	["revet", 66.0, -153.0, 2.0, 10.0, 0.0, 7.0, false],
]

## Ramps (red half): [x0, x1, z0, z1, y low, y high, climb direction, single]. Each is one convex
## wedge in Arena.ramps.
const RAMPS := [
	[-9.0, 9.0, -58.0, -22.0, 0.0, 7.0, "+z", false], # Crown S (N is its mirror)
	[-58.0, -22.0, -9.0, 9.0, 0.0, 7.0, "+x", true], # Crown W
	[22.0, 58.0, -9.0, 9.0, 0.0, 7.0, "-x", true], # Crown E
	[-112.0, -100.0, -144.0, -124.0, -2.0, 0.0, "+x", false], # SL1 spawn slipway
	[-112.0, -100.0, -84.0, -64.0, -2.0, 0.0, "+x", false], # SL2 Spillway Road end
	[-112.0, -100.0, -50.0, -30.0, -2.0, 0.0, "+x", false], # SL3 front slipway
	[-160.0, -146.0, -150.0, -110.0, -2.0, 6.0, "+z", false], # Crow's Shelf rear
	[-160.0, -146.0, -45.0, -6.0, -2.0, 6.0, "-z", false], # Crow's Shelf front
	[-76.0, -40.0, -92.0, -76.0, 0.0, 7.5, "+x", false], # Intake Bridge W
	[40.0, 76.0, -92.0, -76.0, 0.0, 7.5, "-x", false], # Intake Bridge E
	[62.0, 102.0, -28.0, -12.0, 0.0, 8.0, "+x", false], # Switchyard roof
]

# Palette (spec b.3).
const C_SNOW := Color("E8EEF2")
const C_SNOW_SH := Color("B9C7D3")
const C_ICE := Color("9AD7E4")
const C_CONC := Color("9A958C")
const C_STEEL := Color("3C434B")
const C_YEL := Color("F2C230")
const C_RUST := Color("C8642D")
const C_RED := Color("E0453A")
const C_BLUE := Color("3A8FE0")
const C_SODIUM := Color("FFB347")
const C_CYAN := Color("5FE3FF")
const C_ZONE := Color("FFD23F")

var _mats := {}
var _tex := {}


func _init() -> void:
	map_id = "frostgate"
	display_name = "Frostgate"
	field_size = 320.0
	zone_center = Vector3.ZERO
	zone_radius = 14.0
	zone_height = CROWN_H
	zone_min_y = 6.0 # only tanks on the Crown deck count (Hark's call on the spec's question)
	home_z = 150.0
	min_floor = ICE_Y
	mirror_sym = true


## Frostgate's shell: overcast sky, its own floor (snow + the sunken river), the canyon walls and
## dams, the layout, distant peaks. No stands, roof, floodlights or scoreboard.
func build_steps() -> Array:
	return [[_build_environment, "CARVING THE CANYON"], [_build_floor, "CARVING THE CANYON"],
		[_build_walls, "RAISING THE DAMS"]] + layout_steps() + [
		[_build_peaks, "RAISING THE DAMS"],
		[_merge_static, "OPTIMIZING"], [_build_nav, "PLOTTING BOT ROUTES"]]


func layout_steps() -> Array:
	return [[_build_ice_run, "FREEZING THE RIVER"], [_build_crown, "BUILDING THE TURBINE CROWN"],
		[_build_bridges, "BUILDING THE TURBINE CROWN"], [_build_switchyard, "BUILDING THE PENSTOCK YARD"],
		[_build_pieces, "BUILDING THE PENSTOCK YARD"], [_build_ramps, "BUILDING THE PENSTOCK YARD"]]


## Slippery river ice: grip multiplier for a tank standing at p.
func grip_at(p: Vector3) -> float:
	return ICE_GRIP if p.x < QUAY_X and p.y < ICE_Y + 1.2 else 1.0


func get_spawn(team: int, slot: int) -> Transform3D:
	var t := 1.0 if team == 0 else -1.0
	var pad: Vector2 = PADS[clampi(slot, 0, PADS.size() - 1)]
	var pos := Vector3(pad.x, 0.2, pad.y * t)
	return Transform3D(Basis.looking_at(Vector3(0, 0, -t), Vector3.UP), pos)


# ------------------------------------------------------------------ materials

func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		var p := "res://textures/maps/frostgate/%s.jpg" % name
		_tex[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex[name]


## A world-triplanar textured material (no shader), cached by its look.
func _fm(tex: String, col: Color, scale := 0.25, rough := 0.9, metal := 0.0, emis := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%.3f|%.2f|%.2f|%.2f" % [tex, col, scale, rough, metal, emis]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	var tx := _t(tex) if tex != "" else null
	if tx != null:
		m.albedo_texture = tx
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(scale, scale, scale)
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.3
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emis
	_mats[key] = m
	return m


func _snow() -> StandardMaterial3D:
	return _fm("snow", Color(1, 1, 1), 0.2, 0.95)


func _ice() -> StandardMaterial3D:
	return _fm("ice", Color(1, 1, 1), 0.12, 0.25, 0.0)


func _rock() -> StandardMaterial3D:
	return _fm("rock", Color(0.42, 0.45, 0.5), 0.05, 0.95)


func _conc(k := 1.0) -> StandardMaterial3D:
	return _concrete(C_CONC * k)


func _metal(col: Color) -> StandardMaterial3D:
	return _fm("metal", col, 0.25, 0.6, 0.35)


func _steel(col := C_STEEL) -> StandardMaterial3D:
	return _fm("steel", col, 0.3, 0.55, 0.45)


func _lamp(col: Color) -> StandardMaterial3D:
	return _fm("", col, 1.0, 0.4, 0.0, 2.2)


static func _team_col(z: float) -> Color:
	return C_BLUE if z > 0.0 else C_RED


static func _lamp_col(z: float) -> Color:
	return C_CYAN if z > 0.0 else C_SODIUM


# ------------------------------------------------------------------ building blocks

## A solid box (bottom at y0) with a mesh; returns the body.
func _block(cx: float, cz: float, sx: float, sz: float, y0: float, y1: float, mat: Material, collide := true) -> Node3D:
	var size := Vector3(sx, y1 - y0, sz)
	if collide:
		var body := _solid(Vector3(cx, y0, cz), size)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)
		return body
	return _visual_box(Vector3(cx, (y0 + y1) * 0.5, cz), size, mat)


## A snow cap on a roof (visual).
func _cap(cx: float, cz: float, sx: float, sz: float, y: float, over := 0.15) -> void:
	_visual_box(Vector3(cx, y + 0.12, cz), Vector3(sx + over * 2.0, 0.24, sz + over * 2.0), _snow())


## A box collider only (static, world layer), bottom at y0.
func _col_only(cx: float, cz: float, sx: float, sz: float, y0: float, y1: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.position = Vector3(cx, (y0 + y1) * 0.5, cz)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(sx, y1 - y0, sz)
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	return body


func _label(pos: Vector3, facing: Vector3, text: String, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	add_child(l)
	l.look_at_from_position(pos, pos - facing, Vector3.UP)


# ------------------------------------------------------------------ environment / floor / shell

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.46, 0.53, 0.62)
	sm.sky_horizon_color = Color(0.8, 0.84, 0.88)
	sm.ground_horizon_color = Color(0.8, 0.84, 0.88)
	sm.ground_bottom_color = Color(0.55, 0.6, 0.66)
	sm.sun_angle_max = 40.0
	sm.sun_curve = 0.6
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.78, 0.82, 0.88)
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.82
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.84, 0.89)
	env.fog_density = 0.0006
	env.fog_sky_affect = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ROT
	sun.light_color = Color(0.92, 0.95, 1.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = false
	add_child(sun)


## Snow ground (y 0) east of the quay and the frozen river (y -2) west of it. The ground slabs are
## 3 m deep so the quay face is solid; strips between the slipways fill x -112..-100.
func _build_floor() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ground_tex
	mat.roughness = 0.92
	mat.metallic_specular = 0.25
	_ground_mat = mat
	var floor_body := _col_only((SLIP_X + HALF) * 0.5, 0.0, HALF - SLIP_X, field_size, -3.0, 0.0)
	floor_body.set_meta("floor", true)
	_floor_top(Vector2(SLIP_X, HALF), Vector2(-HALF, HALF), 0.0)
	var ice := _col_only((-HALF + SLIP_X) * 0.5, 0.0, SLIP_X + HALF, field_size, -3.0, ICE_Y)
	ice.set_meta("floor", true)
	ice.add_to_group("ice")
	_floor_top(Vector2(-HALF, QUAY_X), Vector2(-HALF, HALF), ICE_Y)
	# Ground strips between the slipways (quay wall faces toward the ice).
	var zs := [-HALF]
	for s: Vector2 in SLIPS:
		zs.append(s.x)
		zs.append(s.y)
	for s: Vector2 in SLIPS:
		zs.append(-s.y)
		zs.append(-s.x)
	zs.sort()
	zs.append(HALF)
	var quay := _conc(0.8)
	for i in range(0, zs.size() - 1, 2):
		var z0: float = zs[i]
		var z1: float = zs[i + 1]
		if z1 - z0 < 0.5:
			continue
		var b := _col_only((QUAY_X + SLIP_X) * 0.5, (z0 + z1) * 0.5, SLIP_X - QUAY_X, z1 - z0, -3.0, 0.0)
		b.set_meta("floor", true)
		_floor_top(Vector2(QUAY_X, SLIP_X), Vector2(z0, z1), 0.0)
		_visual_box(Vector3(QUAY_X + 0.3, -1.0, (z0 + z1) * 0.5), Vector3(0.6, 2.0, z1 - z0), quay)
		# Bollards along the quay (decor, no collider: they sit on the edge).
		var n := int((z1 - z0) / 12.0)
		for k in n:
			var bz := z0 + (k + 0.5) * (z1 - z0) / n
			_visual_box(Vector3(QUAY_X + 1.0, 0.35, bz), Vector3(0.6, 0.7, 0.6), _steel(Color(0.2, 0.22, 0.25)))


## A flat floor quad showing the baked ground texture cropped to its rectangle.
func _floor_top(xr: Vector2, zr: Vector2, y: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(xr.y - xr.x, zr.y - zr.x)
	mi.mesh = pm
	var c := Vector3((xr.x + xr.y) * 0.5, y, (zr.x + zr.y) * 0.5)
	mi.position = c
	mi.material_override = _ground_top_full(c, Vector2(pm.size.x * 0.5, pm.size.y * 0.5))
	add_child(mi)


## Like Arena._ground_top but with the full baked floor (ground shadows included).
func _ground_top_full(center: Vector3, half: Vector2) -> StandardMaterial3D:
	var m := _ground_mat.duplicate() as StandardMaterial3D
	m.albedo_texture = ground_tex
	m.uv1_scale = Vector3(half.x * 2.0 / field_size, half.y * 2.0 / field_size, 1.0)
	m.uv1_offset = Vector3((center.x - half.x + field_size * 0.5) / field_size, (center.z - half.y + field_size * 0.5) / field_size, 0.0)
	return m


## The canyon: rock walls east and west (with snow ledges), the Upper Dam behind red and the Lower
## Dam behind blue. Colliders sit on the play line (x, z = +-160) from below the ice up high.
func _build_walls() -> void:
	var h := HALF
	_col_only(-h - 10.0, 0.0, 20.0, field_size + 60.0, -4.0, 40.0)
	_col_only(h + 10.0, 0.0, 20.0, field_size + 60.0, -4.0, 40.0)
	_col_only(0.0, -h - 12.0, field_size + 60.0, 24.0, -4.0, 50.0)
	_col_only(0.0, h + 12.0, field_size + 60.0, 24.0, -4.0, 50.0)
	var rock := _rock()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for side: float in [-1.0, 1.0]:
		var z := -h - 4.0
		while z < h + 4.0:
			var len := rng.randf_range(9.0, 18.0)
			var depth := rng.randf_range(6.0, 16.0)
			var top := rng.randf_range(20.0, 34.0)
			var inset := rng.randf_range(0.0, 2.5)
			var cx := side * (h + inset + depth * 0.5)
			var y0 := ICE_Y - 1.0 if side < 0.0 else -1.0
			# a cliff block whose face leans back as it rises (never into the field)
			var lean := rng.randf_range(2.0, 6.0)
			var prof := PackedVector2Array([Vector2(0, y0), Vector2(depth, y0), Vector2(depth, top), Vector2(lean, top), Vector2(lean * 0.35, (y0 + top) * 0.55)])
			var cliff := MeshInstance3D.new()
			cliff.mesh = MeshUtil.extrude_profile(prof, len + 0.5)
			cliff.material_override = rock
			cliff.position = Vector3(side * (h + inset), 0, z + len * 0.5)
			cliff.rotation.y = PI * 0.5 if side > 0.0 else -PI * 0.5
			add_child(cliff)
			_visual_box(Vector3(side * (h + inset + (depth + lean) * 0.5), top + 0.3, z + len * 0.5), Vector3(depth - lean + 0.4, 0.6, len + 0.9), _snow())
			# a snow ledge part way up
			if rng.randf() < 0.6:
				var ly := rng.randf_range(8.0, top - 5.0)
				_visual_box(Vector3(side * (h + inset + 0.6), ly, z + len * 0.5), Vector3(1.4, 0.5, len * 0.7), _snow())
			z += len
		# the back of the canyon rim, higher and farther out
		var rim := MeshInstance3D.new()
		rim.mesh = MeshUtil.extrude_profile(PackedVector2Array([Vector2(0, -1), Vector2(40, -1), Vector2(40, 46), Vector2(14, 40)]), field_size + 80.0)
		rim.material_override = rock
		rim.position = Vector3(side * (h + 18.0), 0, 0)
		rim.rotation.y = PI * 0.5 if side > 0.0 else -PI * 0.5
		add_child(rim)
	for t: float in [-1.0, 1.0]:
		_dam(t)


## A dam across one end: buttressed concrete face, frozen spillway slots, a crest road with team
## lamps and the dam's name.
func _dam(t: float) -> void:
	var face := HALF # the play line
	var top := 42.0
	var conc := _conc(0.95)
	var lamp := _lamp(_lamp_col(t))
	var team := _paint(_team_col(t))
	_visual_box(Vector3(0, (top - 3.0) * 0.5 - 1.5, t * (face + 13.5)), Vector3(field_size + 60.0, top + 3.0, 24.0), conc)
	var n := 18
	for i in n + 1:
		var x := -HALF - 10.0 + i * (field_size + 20.0) / n
		_visual_box(Vector3(x, top * 0.5 - 2.0, t * (face + 0.9)), Vector3(3.2, top + 4.0, 1.6), _conc(0.82))
		if i < n:
			var sx := x + (field_size + 20.0) / n * 0.5
			# frozen spillway: an icy streak down the face, a dark slot at its top
			_visual_box(Vector3(sx, top * 0.45, t * (face + 1.55)), Vector3(4.5, top * 0.9, 0.3), _ice())
			_visual_box(Vector3(sx, top - 4.0, t * (face + 1.5)), Vector3(4.5, 3.0, 0.4), _steel(Color(0.1, 0.11, 0.13)))
	# crest: road deck, parapet, team band and lamps
	_visual_box(Vector3(0, top + 0.2, t * (face + 13.5)), Vector3(field_size + 60.0, 0.4, 24.4), _conc(0.6))
	_visual_box(Vector3(0, top + 0.9, t * (face + 1.2)), Vector3(field_size + 60.0, 1.4, 0.8), conc)
	_visual_box(Vector3(0, top - 7.0, t * (face + 0.05)), Vector3(field_size + 20.0, 1.6, 0.25), team)
	for i in 24:
		var x := -HALF + 6.0 + i * (field_size - 12.0) / 23.0
		_visual_box(Vector3(x, top + 2.0, t * (face + 1.2)), Vector3(1.0, 0.6, 0.9), lamp)
	_label(Vector3(0, top - 15.0, t * (face - 0.05)), Vector3(0, 0, -t), "UPPER DAM" if t < 0.0 else "LOWER DAM", 1400, Color(0.25, 0.27, 0.3))
	# intake towers either side of the name
	for sx: float in [-1.0, 1.0]:
		var x := sx * 62.0
		_visual_box(Vector3(x, top + 6.0, t * (face + 6.0)), Vector3(10.0, 12.0, 10.0), conc)
		_cap(x, t * (face + 6.0), 10.0, 10.0, top + 12.0, 0.3)
		_visual_box(Vector3(x, top + 9.0, t * (face + 0.9)), Vector3(8.0, 1.2, 0.3), lamp)


## Distant snowy peaks beyond the canyon (no colliders).
func _build_peaks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var rock := _fm("rock", Color(0.5, 0.53, 0.58), 0.02, 0.95)
	var snow := _snow()
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(360.0, 520.0)
		var hgt := rng.randf_range(90.0, 190.0)
		var rad := rng.randf_range(90.0, 150.0)
		var p := Vector3(cos(a) * r, -5.0, sin(a) * r)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = rad
		cm.height = hgt
		cm.radial_segments = 7
		cm.rings = 1
		cone.mesh = cm
		cone.material_override = rock
		cone.position = p + Vector3(0, hgt * 0.5, 0)
		cone.rotation.y = rng.randf() * TAU
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cone)
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.0
		cc.bottom_radius = rad * 0.42 + 2.0
		cc.height = hgt * 0.42 + 1.0
		cc.radial_segments = 7
		cc.rings = 1
		cap.mesh = cc
		cap.material_override = snow
		cap.position = p + Vector3(0, hgt - cc.height * 0.5 + 0.6, 0)
		cap.rotation.y = cone.rotation.y
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cap)


# ------------------------------------------------------------------ the layout

## The Icebreaker wreck across the ice lane at z 0 (single): rust hull with a white upper band,
## a raked bow stem toward red, bridge + tilted funnel toward blue.
func _build_ice_run() -> void:
	var hx := -124.5
	var rust := _metal(C_RUST)
	var white := _metal(Color(0.9, 0.92, 0.93))
	var dark := _steel(Color(0.16, 0.17, 0.19))
	_col_only(hx, 0.0, 25.0, 40.0, ICE_Y, 8.0)
	_register(Vector3(hx, 0, 0), Vector3(25, 10, 40))
	_visual_box(Vector3(hx, 1.0, 0), Vector3(25.0, 6.0, 40.0), rust)
	_visual_box(Vector3(hx, 6.0, 0), Vector3(25.0, 4.0, 40.0), white)
	_visual_box(Vector3(hx, 4.05, 0), Vector3(25.06, 0.5, 40.06), dark)
	_cap(hx, 0.0, 24.0, 39.0, 8.0, -0.3)
	# bow stem (above the deck, out of reach) and anchors
	var stem := MeshInstance3D.new()
	stem.mesh = MeshUtil.extrude_profile(PackedVector2Array([Vector2(0, 0), Vector2(7, 0), Vector2(0, 5)]), 6.0)
	stem.material_override = rust
	stem.position = Vector3(hx, 8.0, -13.0)
	stem.rotation.y = PI
	add_child(stem)
	_visual_box(Vector3(hx, 5.0, -20.1), Vector3(9.0, 1.0, 0.3), _paint(Color(0.85, 0.85, 0.82)))
	_label(Vector3(hx + 12.56, 5.9, 2.0), Vector3(1, 0, 0), "FROSTGATE-2", 520, Color(0.15, 0.16, 0.18))
	_label(Vector3(hx - 12.56, 5.9, -2.0), Vector3(-1, 0, 0), "FROSTGATE-2", 520, Color(0.15, 0.16, 0.18))
	# superstructure toward blue + funnel
	_col_only(-126.0, 4.0, 10.0, 14.0, 8.0, 17.0)
	_visual_box(Vector3(-126.0, 12.5, 4.0), Vector3(10.0, 9.0, 14.0), white)
	_visual_box(Vector3(-126.0, 15.5, 4.0), Vector3(10.1, 1.2, 14.1), _steel(Color(0.12, 0.14, 0.17)))
	_cap(-126.0, 4.0, 10.0, 14.0, 17.0)
	var fun := _visual_box(Vector3(-126.0, 20.0, 9.0), Vector3(4.0, 6.5, 4.0), rust)
	fun.rotation.x = 0.18
	var band := _visual_box(Vector3(-126.0, 21.6, 9.3), Vector3(4.1, 1.0, 4.1), dark)
	band.rotation.x = 0.18
	_visual_box(Vector3(-126.0, 18.6, -4.0), Vector3(0.4, 3.2, 0.4), dark) # radar mast
	_visual_box(Vector3(-126.0, 20.3, -4.0), Vector3(3.0, 0.3, 0.5), dark)


## The Turbine Crown: 44 x 44 m plateau 7 m up with the zone ring baked on its deck, a low
## generator housing across the middle, the Crown Spire mast with a yellow beacon, four corner
## pylons with hazard bands.
func _build_crown() -> void:
	_platform(Vector3.ZERO, Vector2(CROWN_HALF, CROWN_HALF), CROWN_H, C_CONC * 0.9, C_YEL)
	var y := CROWN_H
	# Generator housing: 1.8 m (spec 2.5; lowered so tanks on the deck see each other's turrets
	# over it - the spec's own fix for Crown turtling, and bots fought there too little)
	var hh := HOUSING_H
	var housing := _block(0, 0, 20.0, 6.0, y, y + hh, _steel(Color(0.42, 0.46, 0.5)))
	_band(housing, Vector3(0, -hh * 0.5, 0), Vector3(20, hh, 6), hh - 0.7, hh - 0.35, C_YEL)
	for sx: float in [-6.0, 0.0, 6.0]:
		_visual_box(Vector3(sx, y + hh + 0.15, 0), Vector3(3.0, 0.3, 4.0), _steel(Color(0.2, 0.22, 0.25)))
	# Spire: four legs and bracing, solid thin core for shots
	_col_only(0, 0, 1.5, 1.5, y + hh, 34.0)
	var steel := _steel(Color(0.28, 0.3, 0.33))
	for c: Vector2 in [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
		_visual_box(Vector3(c.x, (y + hh + 34.0) * 0.5, c.y), Vector3(0.25, 34.0 - y - hh, 0.25), steel)
	var k := y + 4.0
	while k < 33.0:
		_visual_box(Vector3(0, k, 0), Vector3(1.6, 0.18, 1.6), steel)
		k += 2.6
	_visual_box(Vector3(0, 34.6, 0), Vector3(1.2, 1.2, 1.2), _lamp(C_ZONE))
	_visual_box(Vector3(0, 26.0, 0), Vector3(1.9, 0.5, 1.9), _lamp(C_ZONE))
	for sx: float in [-19.0, 19.0]:
		for sz: float in [-19.0, 19.0]:
			var p := _block(sx, sz, 4.0, 4.0, y, y + 6.0, _conc(0.85))
			for b in 3:
				_band(p, Vector3(0, -3.0, 0), Vector3(4, 6, 4), 0.6 + b * 1.8, 1.4 + b * 1.8, C_YEL if b % 2 == 0 else Color(0.1, 0.1, 0.11))
			_cap(sx, sz, 4.0, 4.0, y + 6.0)
			_visual_box(Vector3(sx, y + 6.5, sz), Vector3(0.8, 0.5, 0.8), _lamp(_lamp_col(sz)))


## Each team's Intake Bridge overpass (deck y 6.5..7.5 at z -+100, x -40..40), pillars, a low rail
## on the spawn-side edge, and the giant team numerals (01 red / 02 blue) on both fascias.
func _build_bridges() -> void:
	for t: float in [-1.0, 1.0]:
		var z := t * BRIDGE_Z
		var deck := _slab(Vector3(0, BRIDGE_TOP - 1.0, z), Vector3(80.0, 1.0, 16.0), Vector2(40.0, 8.0))
		deck.get_child(1).material_override = _conc(0.78)
		var top := deck.get_child(2) as MeshInstance3D
		top.material_override = _ground_top_full(Vector3(0, 0, z), Vector2(40.0, 8.0))
		for sz: float in [-1.0, 1.0]:
			_visual_box(Vector3(0, BRIDGE_TOP - 0.5, z + sz * 8.04), Vector3(80.0, 1.0, 0.1), _paint(_team_col(t)))
			_visual_box(Vector3(0, BRIDGE_TOP - 1.07, z + sz * 7.0), Vector3(80.0, 0.12, 0.4), _lamp(_lamp_col(t)))
			_label(Vector3(0, BRIDGE_TOP - 0.5, z + sz * 8.12), Vector3(0, 0, sz), "01" if t < 0.0 else "02", 260, Color(0.95, 0.95, 0.92))
		for px: float in [-20.0, 20.0]:
			var p := _block(px, z, 3.0, 3.0, 0.0, BRIDGE_TOP - 1.0, _conc(0.82))
			_band(p, Vector3(0, -(BRIDGE_TOP - 1.0) * 0.5, 0), Vector3(3, BRIDGE_TOP - 1.0, 3), 0.2, 0.9, C_YEL)
		# rails on the spawn-side edge (deck z edge toward the own spawn)
		var ez := z + t * 7.6
		for rx: float in [-21.0, 21.0]:
			_rail(Vector3(rx - 9.0, BRIDGE_TOP, ez), Vector3(rx + 9.0, BRIDGE_TOP, ez), _team_col(t))


## The Switchyard (x 102..160, z -30..30): walls, the 22 m N-S drive-through tunnel and the E-W
## spur under a drivable roof at y 8, yellow-striped portals, strip lights inside, roof coils and
## parapets.
func _build_switchyard() -> void:
	var conc := _conc(0.88)
	var y := ROOF_Y
	for t: float in [-1.0, 1.0]:
		_block(110.0, t * 20.5, 16.0, 19.0, 0.0, y, conc)
		var coil := _block(150.0, t * 16.0, 6.0, 6.0, y, y + 4.0, _steel(Color(0.36, 0.39, 0.42)))
		for k in 4:
			_visual_box(Vector3(150.0, y + 0.6 + k * 0.95, t * 16.0), Vector3(6.4, 0.35, 6.4), _steel(Color(0.2, 0.22, 0.24)))
		_visual_box(Vector3(150.0, y + 4.4, t * 16.0), Vector3(1.0, 0.8, 1.0), _lamp(_lamp_col(t)))
		_block(129.0, t * 29.5, 18.0, 1.0, y, y + 1.0, _paint(C_YEL))
		# portal: hazard stripes on the slab front and pillars' faces
		for k in 11:
			var x := 118.0 + 1.0 + k * 2.0
			_visual_box(Vector3(x, 7.35, t * 30.05), Vector3(1.0, 1.3, 0.1), _paint(C_YEL if k % 2 == 0 else Color(0.1, 0.1, 0.11)))
		_label(Vector3(129.0, 9.6, t * 30.2), Vector3(0, 0, t), "SWITCHYARD", 220, Color(0.95, 0.95, 0.9))
	_block(150.0, 0.0, 20.0, 60.0, 0.0, y, conc)
	# roofs (slabs over the tunnels) - tanks drive on top, under them at ground level
	_block(110.0, 0.0, 16.0, 22.0, 6.7, y, _conc(0.8))
	_block(129.0, 0.0, 22.0, 60.0, 6.7, y, _conc(0.8))
	_floor_cap(Vector2(102.0, 160.0), Vector2(-30.0, 30.0), y)
	# tunnel strip lights and dark ceiling
	for z in range(-26, 27, 8):
		_visual_box(Vector3(122.5, 6.55, float(z)), Vector3(0.4, 0.12, 4.0), _lamp(Color(0.85, 0.95, 1.0)))
		_visual_box(Vector3(135.5, 6.55, float(z)), Vector3(0.4, 0.12, 4.0), _lamp(Color(0.85, 0.95, 1.0)))
	_visual_box(Vector3(129.0, 6.6, 0), Vector3(21.8, 0.05, 59.8), _steel(Color(0.18, 0.2, 0.22)))
	_visual_box(Vector3(110.0, 6.6, 0), Vector3(15.8, 0.05, 21.8), _steel(Color(0.18, 0.2, 0.22)))
	for x in [104.0, 116.0]:
		_visual_box(Vector3(x, 6.55, 0), Vector3(3.0, 0.12, 0.4), _lamp(Color(0.85, 0.95, 1.0)))
	for k in 6:
		_visual_box(Vector3(102.05, 7.35, -10.0 + k * 4.0), Vector3(0.1, 1.3, 2.0), _paint(C_YEL if k % 2 == 0 else Color(0.1, 0.1, 0.11)))
	_label(Vector3(150.0, 5.0, -30.15), Vector3(0, 0, -1), "T1", 900, Color(0.95, 0.95, 0.92))
	_label(Vector3(150.0, 5.0, 30.15), Vector3(0, 0, 1), "T1", 900, Color(0.95, 0.95, 0.92))


## A snow-topped roof surface (visual), for drivable roofs.
func _floor_cap(xr: Vector2, zr: Vector2, y: float) -> void:
	_visual_box(Vector3((xr.x + xr.y) * 0.5, y + 0.02, (zr.x + zr.y) * 0.5), Vector3(xr.y - xr.x, 0.04, zr.y - zr.x), _snow())


func _build_pieces() -> void:
	for p in PIECES:
		_piece(p, -1.0)
		if not p[7]:
			_piece(p, 1.0)
	# the overhead penstock pipe across each Portal Plaza (decor, on two legs)
	for t: float in [-1.0, 1.0]:
		var pipe := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.0
		cm.bottom_radius = 2.0
		cm.height = 64.0
		cm.radial_segments = 12
		cm.rings = 1
		pipe.mesh = cm
		pipe.material_override = _steel(Color(0.32, 0.35, 0.38))
		pipe.position = Vector3(128.0, 12.0, t * 58.0)
		pipe.rotation.z = PI * 0.5
		add_child(pipe)
		for fx in [100.0, 116.0, 146.0, 158.0]:
			var fl := MeshInstance3D.new()
			var fm := CylinderMesh.new()
			fm.top_radius = 2.35
			fm.bottom_radius = 2.35
			fm.height = 0.7
			fm.radial_segments = 12
			fm.rings = 1
			fl.mesh = fm
			fl.material_override = _metal(C_RUST)
			fl.position = Vector3(fx, 12.0, t * 58.0)
			fl.rotation.z = PI * 0.5
			add_child(fl)
		_visual_box(Vector3(128.0, 13.95, t * 58.0), Vector3(63.0, 0.25, 1.3), _snow())
		for lx in [99.0, 157.0]:
			_block(lx, t * 58.0, 1.2, 1.2, 0.0, 10.0, _steel())


func _piece(p: Array, t: float) -> void:
	var style: String = p[0]
	var cx: float = p[1]
	var cz: float = p[2] * (1.0 if t < 0.0 else -1.0)
	if p[7]:
		cz = p[2]
	var sx: float = p[3]
	var sz: float = p[4]
	var y0: float = p[5]
	var y1: float = p[6]
	var team := _team_col(cz)
	match style:
		"shelf":
			var b := _block(cx, cz, sx, sz, y0, y1, _rock())
			_floor_cap(Vector2(cx - sx * 0.5, cx + sx * 0.5), Vector2(cz - sz * 0.5, cz + sz * 0.5), y1)
			_band(b, Vector3(0, -(y1 - y0) * 0.5, 0), Vector3(sx, y1 - y0, sz), y1 - y0 - 0.8, y1 - y0 - 0.3, C_YEL)
		"parapet":
			_block(cx, cz, sx, sz, y0, y1, _conc(0.8))
			_cap(cx, cz, sx, sz, y1, 0.05)
		"mast":
			_block(cx, cz, sx, sz, y0, y0 + 2.0, _conc(0.8))
			_col_only(cx, cz, 0.8, 0.8, y0 + 2.0, y1)
			var st := _steel(Color(0.25, 0.27, 0.3))
			_visual_box(Vector3(cx, (y0 + y1) * 0.5 + 1.0, cz), Vector3(0.5, y1 - y0 - 2.0, 0.5), st)
			for k in 4:
				_visual_box(Vector3(cx, y0 + 6.0 + k * 5.5, cz), Vector3(2.4, 0.2, 0.2), st)
			_visual_box(Vector3(cx, y1 + 0.4, cz), Vector3(0.9, 0.9, 0.9), _lamp(C_RED if cz < 0.0 else C_CYAN))
		"ridge", "floe":
			_block(cx, cz, sx, sz, y0, y1, _ice())
			_cap(cx, cz, sx * 0.7, sz * 0.7, y1, 0.0)
		"iceblock":
			var b3 := _solid(Vector3(cx, y0, cz), Vector3(sx, y1 - y0, sz))
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(sx * 0.93, y1 - y0, sz * 0.93)
			mi.mesh = bm
			mi.material_override = _ice()
			mi.rotation.y = 0.12 if int(absf(cx + cz)) % 2 == 0 else -0.1
			b3.add_child(mi)
			_cap(cx, cz, sx * 0.6, sz * 0.6, y1, 0.0)
		"barge":
			_block(cx, cz, sx, sz, y0, y1, _steel(Color(0.22, 0.25, 0.28)))
			_visual_box(Vector3(cx, y1 - 0.6, cz), Vector3(sx + 0.1, 0.5, sz + 0.1), _metal(C_RUST))
			_cap(cx, cz, sx - 1.0, sz - 1.0, y1, 0.0)
			_visual_box(Vector3(cx, y1 + 0.9, cz + signf(cz) * 6.0), Vector3(4.0, 1.6, 3.0), _metal(C_RUST * 0.8))
		"boulder":
			_col_only(cx, cz, sx, sz, y0, y1)
			_register(Vector3(cx, y0, cz), Vector3(sx, y1 - y0, sz))
			for k in 3:
				var r := MeshInstance3D.new()
				var sm := SphereMesh.new()
				var rad := 3.6 - k * 0.7
				sm.radius = rad
				sm.height = rad * 1.6
				sm.radial_segments = 7
				sm.rings = 3
				r.mesh = sm
				r.material_override = _rock()
				r.position = Vector3(cx + (k - 1) * 1.4, y0 + rad * 0.55, cz + (k - 1) * -1.1)
				r.rotation.y = k * 1.3
				add_child(r)
			_cap(cx, cz, 4.0, 4.0, y1 - 0.2, 0.0)
		"pumphouse":
			var b4 := _block(cx, cz, sx, sz, y0, y1, _conc(0.92))
			_band(b4, Vector3(0, -y1 * 0.5, 0), Vector3(sx, y1, sz), 5.6, 6.4, team)
			_cap(cx, cz, sx, sz, y1, 0.3)
			_visual_box(Vector3(cx, 2.6, cz - signf(cz) * (sz * 0.5 + 0.03)), Vector3(7.0, 5.0, 0.1), _metal(Color(0.5, 0.53, 0.56)))
			_label(Vector3(cx, 7.2, cz + signf(cz) * -(sz * 0.5 + 0.06)), Vector3(0, 0, -signf(cz)), "PUMPHOUSE", 200, Color(0.2, 0.2, 0.22))
			_visual_box(Vector3(cx + 4.0, y1 + 1.6, cz), Vector3(1.2, 3.2, 1.2), _steel())
		"valve":
			var b5 := _block(cx, cz, sx, sz, y0, y1, _conc(0.9))
			_cap(cx, cz, sx, sz, y1, 0.3)
			for e: float in [-1.0, 1.0]:
				_visual_box(Vector3(cx, 5.6, e * (sz * 0.5 + 0.05)), Vector3(sx, 0.8, 0.1), _paint(_team_col(e)))
				for k in 5:
					_visual_box(Vector3(cx - sx * 0.4 + k * sx * 0.2, 6.6, e * (sz * 0.5 + 0.2)), Vector3(1.0, 0.4, 0.4), _lamp(_lamp_col(e)))
				_label(Vector3(cx, 3.5, e * (sz * 0.5 + 0.08)), Vector3(0, 0, e), "VALVE HOUSE", 300, Color(0.2, 0.2, 0.22))
			for k in 3:
				var w := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 1.2
				tm.outer_radius = 1.6
				tm.rings = 10
				tm.ring_segments = 6
				w.mesh = tm
				w.material_override = _paint(Color(0.75, 0.2, 0.15))
				w.position = Vector3(cx - 10.0 + k * 10.0, y1 + 1.6, 0)
				w.rotation.x = PI * 0.5
				add_child(w)
				_visual_box(Vector3(cx - 10.0 + k * 10.0, y1 + 0.7, 0), Vector3(0.4, 1.4, 0.4), _steel())
			b5.name = "ValveHouse"
		"pipe":
			_col_only(cx, cz, sx, sz, y0, y1)
			_register(Vector3(cx, y0, cz), Vector3(sx, y1 - y0, sz))
			var along_x := sx > sz
			var length := sx if along_x else sz
			var st2 := _steel(Color(0.3, 0.33, 0.36))
			var n := maxi(2, int(length / 5.0))
			for k in n + 1:
				var a := -length * 0.5 + k * length / n
				var pp := Vector3(cx + (a if along_x else 0.0), y1 * 0.5, cz + (0.0 if along_x else a))
				_visual_box(pp, Vector3(0.3, y1, sz) if along_x else Vector3(sx, y1, 0.3), st2)
			for k in 2:
				var c := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.55
				cm.bottom_radius = 0.55
				cm.height = length
				cm.radial_segments = 8
				cm.rings = 1
				c.mesh = cm
				c.material_override = _metal(Color(0.85, 0.86, 0.84) if k == 0 else C_RUST)
				var off := (k - 0.5) * 1.3
				c.position = Vector3(cx + (0.0 if along_x else off), y1 - 0.8 + k * 0.1, cz + (off if along_x else 0.0))
				c.rotation = Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
				add_child(c)
		"berm":
			var along := sx >= sz
			var width := sx if along else sz
			var depth := sz if along else sx
			var d := depth * 0.5
			var prof := PackedVector2Array([Vector2(-d, 0), Vector2(d, 0), Vector2(d * 0.35, y1), Vector2(-d * 0.35, y1)])
			var body := StaticBody3D.new()
			body.collision_layer = Tank.LAYER_WORLD
			body.position = Vector3(cx, y0, cz)
			if not along:
				body.rotation.y = PI * 0.5
			var mesh := MeshUtil.extrude_profile(prof, width)
			var col := CollisionShape3D.new()
			var shape := ConvexPolygonShape3D.new()
			shape.points = mesh.get_faces()
			col.shape = shape
			body.add_child(col)
			var mi2 := MeshInstance3D.new()
			mi2.mesh = mesh
			mi2.material_override = _snow()
			body.add_child(mi2)
			add_child(body)
			_register(Vector3(cx, y0, cz), Vector3(sx, y1, sz))
		"pylon":
			_col_only(cx, cz, sx, sz, y0, y1)
			_register(Vector3(cx, y0, cz), Vector3(sx, y1, sz))
			_visual_box(Vector3(cx, 0.6, cz), Vector3(sx, 1.2, sz), _conc(0.8))
			var st3 := _steel(Color(0.24, 0.26, 0.29))
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var leg := _visual_box(Vector3(cx + c.x * 2.0, y1 * 0.5, cz + c.y * 2.0), Vector3(0.45, y1, 0.45), st3)
				leg.rotation = Vector3(c.y * 0.035, 0, -c.x * 0.035)
			var k2 := 3.0
			while k2 < y1:
				var w2 := lerpf(5.4, 2.6, k2 / y1)
				_visual_box(Vector3(cx, k2, cz), Vector3(w2, 0.2, w2), st3)
				k2 += 3.0
			for arm in [14.0, 20.0]:
				_visual_box(Vector3(cx, arm, cz), Vector3(14.0, 0.4, 0.5), st3)
			_visual_box(Vector3(cx, y1 + 0.5, cz), Vector3(0.9, 0.9, 0.9), _lamp(_lamp_col(cz)))
			_visual_box(Vector3(cx - 6.8, 20.0, cz), Vector3(0.7, 0.7, 0.7), _lamp(_lamp_col(cz)))
			_visual_box(Vector3(cx + 6.8, 20.0, cz), Vector3(0.7, 0.7, 0.7), _lamp(_lamp_col(cz)))
		"transformer":
			var b6 := _block(cx, cz, sx, sz, y0, y1, _steel(Color(0.36, 0.4, 0.42)))
			_band(b6, Vector3(0, -y1 * 0.5, 0), Vector3(sx, y1, sz), 0.0, 0.5, C_YEL)
			var nf := int(sx / 1.2)
			for k in nf:
				_visual_box(Vector3(cx - sx * 0.5 + 0.6 + k * 1.2, y1 * 0.5, cz - signf(cz) * (sz * 0.5 + 0.2)), Vector3(0.15, y1 * 0.8, 0.4), _steel(Color(0.22, 0.24, 0.27)))
			for k in 3:
				_visual_box(Vector3(cx - sx * 0.3 + k * sx * 0.3, y1 + 0.8, cz), Vector3(0.5, 1.6, 0.5), _paint(Color(0.55, 0.35, 0.2)))
			_cap(cx, cz, sx, sz, y1, 0.05)
		"spool":
			_col_only(cx, cz, sx, sz, y0, y1)
			_register(Vector3(cx, y0, cz), Vector3(sx, y1, sz))
			var sp := MeshInstance3D.new()
			var sc := CylinderMesh.new()
			sc.top_radius = y1 * 0.5
			sc.bottom_radius = y1 * 0.5
			sc.height = sx * 0.9
			sc.radial_segments = 8
			sc.rings = 1
			sp.mesh = sc
			sp.material_override = _paint(Color(0.55, 0.4, 0.25))
			sp.position = Vector3(cx, y1 * 0.5, cz)
			sp.rotation.z = PI * 0.5
			add_child(sp)
			var core := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = y1 * 0.36
			cc.bottom_radius = y1 * 0.36
			cc.height = sx * 0.75
			cc.radial_segments = 8
			cc.rings = 1
			core.mesh = cc
			core.material_override = _paint(Color(0.12, 0.12, 0.13))
			core.position = sp.position
			core.rotation.z = PI * 0.5
			add_child(core)
			_visual_box(Vector3(cx, y1 + 0.05, cz), Vector3(sx * 0.5, 0.1, 1.2), _snow())
		"hall_P1", "hall_T2", "hall_T3":
			var b7 := _block(cx, cz, sx, sz, y0, y1, _metal(Color(0.62, 0.66, 0.7)))
			_band(b7, Vector3(0, -y1 * 0.5, 0), Vector3(sx, y1, sz), 0.0, 1.2, C_CONC * 0.7)
			_band(b7, Vector3(0, -y1 * 0.5, 0), Vector3(sx, y1, sz), y1 - 1.6, y1 - 1.0, team)
			_cap(cx, cz, sx, sz, y1, 0.4)
			var nm: String = style.substr(5)
			for f: Vector3 in [Vector3(-1, 0, 0), Vector3(0, 0, -signf(cz)), Vector3(0, 0, signf(cz))]:
				var fp := Vector3(cx + f.x * (sx * 0.5 + 0.08), y1 * 0.55, cz + f.z * (sz * 0.5 + 0.08))
				_label(fp, f, nm, 1100 if sx > 20.0 else 800, Color(0.95, 0.95, 0.92))
				var door := Vector3(4.0, 5.0, 0.1) if f.x == 0.0 else Vector3(0.1, 5.0, 4.0)
				_visual_box(Vector3(fp.x, 2.5, fp.z) + f * 0.0, door, _steel(Color(0.3, 0.32, 0.35)))
			for k in 3:
				_visual_box(Vector3(cx - sx * 0.3 + k * sx * 0.3, y1 + 1.0, cz), Vector3(1.6, 2.0, 1.6), _steel(Color(0.3, 0.32, 0.35)))
		"gate", "baffle", "revet", "pumpstation":
			var b8 := _block(cx, cz, sx, sz, y0, y1, _conc(0.9))
			_band(b8, Vector3(0, -y1 * 0.5, 0), Vector3(sx, y1, sz), 4.6, 5.6, team)
			_band(b8, Vector3(0, -y1 * 0.5, 0), Vector3(sx, y1, sz), 0.0, 0.5, C_YEL)
			_cap(cx, cz, sx, sz, y1, 0.1)
			var long := maxf(sx, sz)
			var nl := maxi(1, int(long / 12.0))
			for k in nl:
				var a := -long * 0.5 + (k + 0.5) * long / nl
				var lp := Vector3(cx + (a if sx >= sz else 0.0), y1 + 0.35, cz + (0.0 if sx >= sz else a))
				_visual_box(lp, Vector3(0.8, 0.5, 0.8), _lamp(_lamp_col(cz)))
			if style == "pumpstation":
				_label(Vector3(cx, 3.0, cz - signf(cz) * (sz * 0.5 + 0.08)), Vector3(0, 0, -signf(cz)), "ICE GATE", 300, Color(0.95, 0.95, 0.92))
			if style == "baffle" and absf(cx) < 1.0:
				_label(Vector3(cx, 3.0, cz - signf(cz) * (sz * 0.5 + 0.08)), Vector3(0, 0, -signf(cz)), "UPPER INTAKE" if cz < 0.0 else "LOWER INTAKE", 300, Color(0.95, 0.95, 0.92))


## Every ramp as one convex wedge (Arena._ramp): registered in `ramps`.
func _build_ramps() -> void:
	for r in RAMPS:
		_ramp_box(r, false)
		if not r[7]:
			_ramp_box(r, true)


func _ramp_box(r: Array, mirror: bool) -> void:
	var x0: float = r[0]
	var x1: float = r[1]
	var z0: float = r[2]
	var z1: float = r[3]
	var yl: float = r[4]
	var yh: float = r[5]
	var d: String = r[6]
	if mirror:
		var a := -z1
		z1 = -z0
		z0 = a
		d = {"+z": "-z", "-z": "+z"}.get(d, d)
	var top: Vector3
	var down: Vector3
	var width: float
	var length: float
	match d:
		"+x":
			top = Vector3(x1, yl, (z0 + z1) * 0.5)
			down = Vector3(-1, 0, 0)
			width = z1 - z0
			length = x1 - x0
		"-x":
			top = Vector3(x0, yl, (z0 + z1) * 0.5)
			down = Vector3(1, 0, 0)
			width = z1 - z0
			length = x1 - x0
		"+z":
			top = Vector3((x0 + x1) * 0.5, yl, z1)
			down = Vector3(0, 0, -1)
			width = x1 - x0
			length = z1 - z0
		_:
			top = Vector3((x0 + x1) * 0.5, yl, z0)
			down = Vector3(0, 0, 1)
			width = x1 - x0
			length = z1 - z0
	var stripe := C_YEL
	if absf(top.z) > 1.0 and absf(top.x) < 60.0:
		stripe = _team_col(top.z)
	_ramp(top, down, width, length, yh - yl, stripe)


# ------------------------------------------------------------------ bots and cinematics

## High ground, tunnels and key ground spots, both halves (world positions).
func hotspots() -> Array:
	var out := [
		{"name": "switchyard_tunnel", "pos": Vector3(129, 0, 0), "kind": "tunnel"},
		{"name": "switchyard_spur", "pos": Vector3(110, 0, 0), "kind": "tunnel"},
		{"name": "valve_gap_w", "pos": Vector3(-66, 0, 0), "kind": "ground"},
	]
	for t: float in [1.0, -1.0]:
		var nm := "blue" if t > 0.0 else "red"
		out.append({"name": "crown_corner_w_" + nm, "pos": Vector3(-15, CROWN_H, 15 * t), "kind": "high"})
		out.append({"name": "crown_corner_e_" + nm, "pos": Vector3(15, CROWN_H, 15 * t), "kind": "high"})
		out.append({"name": "crows_shelf_" + nm, "pos": Vector3(-152, 6.0, 72 * t), "kind": "high"})
		out.append({"name": "bridge_deck_" + nm, "pos": Vector3(-8, BRIDGE_TOP, BRIDGE_Z * t), "kind": "high"})
		out.append({"name": "underpass_" + nm, "pos": Vector3(0, 0, BRIDGE_Z * t), "kind": "tunnel"})
		out.append({"name": "switchyard_roof_" + nm, "pos": Vector3(128, ROOF_Y, 15 * t), "kind": "high"})
		out.append({"name": "icebreaker_bow_" + nm, "pos": Vector3(-130, ICE_Y, 30 * t), "kind": "ground"})
		out.append({"name": "ice_mid_" + nm, "pos": Vector3(-128, ICE_Y, 80 * t), "kind": "ground"})
		out.append({"name": "sl2_top_" + nm, "pos": Vector3(-94, 0, 74 * t), "kind": "ground"})
		out.append({"name": "pumphouse_" + nm, "pos": Vector3(-60, 0, 52 * t), "kind": "ground"})
		out.append({"name": "valve_gap_" + nm, "pos": Vector3(-66, 0, 16 * t), "kind": "ground"})
		out.append({"name": "pylon_" + nm, "pos": Vector3(46, 0, 62 * t), "kind": "ground"})
		out.append({"name": "portal_plaza_" + nm, "pos": Vector3(118, 0, 40 * t), "kind": "ground"})
		out.append({"name": "needle_alley_" + nm, "pos": Vector3(153, 0, 75 * t), "kind": "ground"})
		out.append({"name": "coil_street_" + nm, "pos": Vector3(110, 0, 97 * t), "kind": "ground"})
	return out


## Bot lanes (blue frame; mirror map: red uses them with z negated, x unchanged). Left = the Ice
## Run (+ west snowfield), centre = the Crown, right = the Penstock Yard. "via" routes: up onto
## Crow's Shelf for a spell, or down the ice; the Switchyard roof, the N-S tunnel, or the spur.
func lanes() -> Array:
	return [
		{"name": "left", "x": -124.0, "kind": "flank", "share": 0.35, "via": [
			[Vector3(-106, 0, 134), Vector3(-124, ICE_Y, 136), Vector3(-153, ICE_Y, 156), [Vector3(-153, 6.0, 80), 14.0], Vector3(-153, 6.0, 50), Vector3(-153, ICE_Y, 2)],
			[Vector3(-106, 0, 134), Vector3(-126, ICE_Y, 116), [Vector3(-140, ICE_Y, 66), 8.0], Vector3(-148, ICE_Y, 26)],
			[Vector3(-96, 0, 74), [Vector3(-84, 0, 26), 8.0], Vector3(-104, 0, 40), Vector3(-120, ICE_Y, 34)]]},
		{"name": "centre", "x": 0.0, "kind": "centre", "share": 0.3},
		{"name": "right", "x": 112.0, "kind": "flank", "share": 0.35, "via": [
			[Vector3(56, 0, 20), Vector3(98, ROOF_Y, 20), [Vector3(126, ROOF_Y, 8), 14.0], Vector3(98, ROOF_Y, -20), Vector3(58, 0, -20)],
			[Vector3(106, 0, 60), Vector3(129, 0, 40), [Vector3(129, 0, 14), 12.0], Vector3(129, 0, -40)],
			[Vector3(84, 0, 40), Vector3(90, 0, 4), [Vector3(110, 0, 0), 8.0], Vector3(129, 0, -10), Vector3(120, 0, -44)]]},
	]


## Tunnel interiors (world) bots may hold as cover: [centre, half x, half z].
func tunnels() -> Array:
	return [[Vector3(129, 0, 0), 8.5, 27.0], [Vector3(110, 0, 0), 8.0, 8.0]]


func camera_spots() -> Dictionary:
	return {
		"intro_k": 1.0, # keeps the jets shot (and its hand-over to the flyover) inside the canyon
		"intro_battle": Vector3(70, 0, 0),
		# Match intro flyover (spec b.14), mirrored to start over the Lower Dam where the jets
		# shot leaves the camera: [spec time s, camera position, look at]
		"intro_fly": [
			[0.0, Vector3(0, 55, 205), Vector3(0, 10, 60)],
			[3.0, Vector3(-128, 14, 120), Vector3(-128, 4, 0)],
			[6.0, Vector3(-106, 13, 34), Vector3(-124, 8, 0)],
			[7.2, Vector3(-88, 18, 6), Vector3(-30, 8, -6)],
			[8.5, Vector3(-60, 22, -28), Vector3(0, 8, 0)],
			[11.0, Vector3(40, 26, -40), Vector3(0, 8, 0)],
			[13.5, Vector3(110, 12, -50), Vector3(129, 3, -30)],
			[15.0, Vector3(129, 3.4, -36), Vector3(129, 3.4, 40)],
			[16.6, Vector3(129, 3.8, 33), Vector3(128, 8, 70)],
			[17.4, Vector3(124, 14, 40), Vector3(90, 6, 20)],
			[18.4, Vector3(116, 24, 38), Vector3(70, 2, 0)],
			[20.0, Vector3(108, 30, 34), Vector3(70, 2, 0)],
		],
		"team_gate_z": 134.6, # team intro: the walkout portal in the blue centre-gate baffle
		# team intro: tank 2 jumps off Crow's Shelf rear ramp onto the shelf [x, top z, top h, run,
		# camera side]: base on the ice (-2), so top 6 over a 30 m run keeps the real slope
		"team_ramp": [-153.0, 110.0, 6.0, 30.0, -1.0],
		"team_star": [0.0, 12.5, 8.0], # finale on the Crown deck, clear of the housing [x, z, r]
		# end cinematic: ramp behind the blue Intake Bridge (deck z 76..92, pillars x -+20); the
		# team flies through the underpass, the camera waits south of the deck clear of the pillars
		"end_lip": Vector3(0, 0, 112),
		"end_cam": Vector3(-8.0, 2.6, -42.0),
		"boot_lip": Vector3(0, 0, 84),
		"boot_lip2": Vector3(0, 0, -84),
		# stills for tests/map_shots.tscn: [name, camera, look at, fov] / [name, "top"]
		"shots": [
			["frostgate_overview", Vector3(-230, 170, -230), Vector3(0, 0, 0), 50.0],
			["frostgate_overview_blue", Vector3(230, 170, 230), Vector3(0, 0, 0), 50.0],
			["frostgate_ice", Vector3(-117, 7.0, -78), Vector3(-138, 1.0, 10), 62.0],
			["frostgate_crown", Vector3(-42, 26, 58), Vector3(0, 6.0, 0), 58.0],
			["frostgate_yard", Vector3(92, 18, -64), Vector3(132, 4.0, -10), 62.0],
			["frostgate_tunnel", Vector3(134, 3.0, -38), Vector3(129, 3.0, 20), 64.0],
			["frostgate_spawn", Vector3(-20, 14, -110), Vector3(10, 2.0, -150), 62.0],
			["frostgate_topdown", "top"],
		],
	}
