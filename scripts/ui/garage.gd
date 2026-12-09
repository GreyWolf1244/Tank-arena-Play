class_name Garage
extends Node3D
## The 3D garage behind the main menu: a lit hangar with the selected tank on a turntable pad
## and a camera that slowly circles it. Everything is built in code from boxes and the
## game's existing baked textures (no custom shaders, no real-time shadows).

const ROOM_W := 34.0   ## x
const ROOM_D := 34.0   ## z
const ROOM_H := 11.0
const PAD_R := 5.6
const CYAN := Color(0.3, 0.9, 1.0)

const TEX_CONCRETE := preload("res://textures/concrete.jpg")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_CONTAINER := preload("res://textures/container.jpg")
const TEX_SCREEN := preload("res://textures/screen.jpg")
const TEX_BANNER := preload("res://textures/banner_blue.jpg")

## Camera orbit: radius, height and look-at height; it drifts a little in and out and up and down.
const ORBIT_SPEED := 0.075 ## rad/s
const ORBIT_R := 14.0
const ORBIT_H := 3.9
const LOOK_H := 1.1

var tank: Tank
var camera: Camera3D
var _t := 0.0
var _angle := 0.6
var _pad: Node3D
var _hazard_tex: ImageTexture
var quote_bubble: QuoteBubble
var _tier_ring_mat: StandardMaterial3D ## thin inner pad ring, tinted to the tank's tier
var hold_camera := false ## tests: keep the camera where they put it
var neon_sign: NeonSign
const SIGN_POS := Vector3(-11.95, 6.65, -16.3) ## board front face, back wall left of the door


func _ready() -> void:
	_build_environment()
	_build_room()
	_build_props()
	_build_pad()
	_build_sign()
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 200.0
	add_child(camera)
	camera.make_current()
	if OS.get_environment("GARAGE_ANGLE") != "":
		_angle = float(OS.get_environment("GARAGE_ANGLE"))
	_update_camera(0.0)
	quote_bubble = QuoteBubble.new()
	quote_bubble.name = "QuoteBubble"
	quote_bubble.garage = self
	add_child(quote_bubble)


func _process(delta: float) -> void:
	if hold_camera:
		return
	_t += delta
	_angle += ORBIT_SPEED * delta
	_update_camera(delta)


func _update_camera(_delta: float) -> void:
	if camera == null:
		return
	var r := ORBIT_R + sin(_t * 0.13) * 1.3
	var h := ORBIT_H + sin(_t * 0.21) * 0.7
	var pos := Vector3(sin(_angle) * r, h, cos(_angle) * r)
	camera.global_position = pos
	camera.look_at(Vector3(0, LOOK_H, 0), Vector3.UP)


## Swaps the tank on the pad. The tank is built exactly as in a match but frozen (no physics,
## no ability kit, no engine sound) so it's just a model.
func show_tank(data: TankData, number: int) -> void:
	if tank != null:
		tank.queue_free()
	tank = Tank.new()
	tank.data = data
	tank.team = 0
	tank.number_index = number
	tank.is_player = true
	add_child(tank)
	tank.global_position = Vector3(0, 0.22, 0)
	tank.rotation.y = deg_to_rad(-25.0)
	tank.turret.rotation.y = deg_to_rad(8.0)
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	tank.remove_from_group("tanks")
	if tank._engine != null:
		tank._engine.stop()
		tank._engine.queue_free()
		tank._engine = null
	tank.scale = Vector3.ONE * 0.94
	if quote_bubble != null:
		quote_bubble.set_quote(data.quote)
	if _tier_ring_mat != null:
		var tc := Tiers.color(data.tier)
		_tier_ring_mat.albedo_color = tc
		# Kept dim: brighter emission washes orange to yellow and violet to pink on screen.
		_tier_ring_mat.emission = tc.darkened(0.25)
		_tier_ring_mat.emission_energy_multiplier = 0.85
	var tw := create_tween()
	tw.tween_property(tank, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- building

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# A soft key light from above, plus a spot on the tank and two coloured fills.
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-62), deg_to_rad(30), 0)
	sun.light_energy = 0.55
	sun.light_color = Color(0.95, 0.96, 1.0)
	add_child(sun)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, ROOM_H - 1.0, 0)
	spot.rotation = Vector3(-PI * 0.5, 0, 0)
	spot.spot_range = 16.0
	spot.spot_angle = 34.0
	spot.light_energy = 5.0
	spot.light_color = Color(1.0, 0.97, 0.9)
	add_child(spot)
	for side: float in [-1.0, 1.0]:
		var o := OmniLight3D.new()
		o.position = Vector3(side * 10.0, 4.0, side * -6.0)
		o.omni_range = 18.0
		o.light_energy = 1.4
		o.light_color = CYAN.lerp(Color.WHITE, 0.4) if side < 0 else Color(1.0, 0.75, 0.45)
		add_child(o)


func _build_room() -> void:
	var floor_mat := _tex_mat(TEX_CONCRETE, Color(0.42, 0.43, 0.45), 0.25, 0.85)
	_box(Vector3(0, -0.05, 0), Vector3(ROOM_W, 0.1, ROOM_D), floor_mat)
	# Painted floor grid.
	var line := _flat(Color(0.2, 0.21, 0.23))
	for i in range(-3, 4):
		_box(Vector3(i * 5.0, 0.005, 0), Vector3(0.08, 0.01, ROOM_D), line)
		_box(Vector3(0, 0.005, i * 5.0), Vector3(ROOM_W, 0.01, 0.08), line)

	var wall := _tex_mat(TEX_METAL, Color(0.36, 0.4, 0.46), 0.18, 0.6, 0.5)
	var rib := _flat(Color(0.16, 0.18, 0.21), 0.5, 0.6)
	var hw := ROOM_W * 0.5
	var hd := ROOM_D * 0.5
	# Four walls, each with vertical ribs and a light strip near the top.
	var strip := _glow(Color(0.85, 0.95, 1.0), 2.5)
	for k in 4:
		var along_x := k < 2
		var s := -1.0 if k % 2 == 0 else 1.0
		var pos := Vector3(0, ROOM_H * 0.5, s * hd) if along_x else Vector3(s * hw, ROOM_H * 0.5, 0)
		var size := Vector3(ROOM_W, ROOM_H, 0.3) if along_x else Vector3(0.3, ROOM_H, ROOM_D)
		_box(pos, size, wall)
		var inward := Vector3(0, 0, -s) if along_x else Vector3(-s, 0, 0)
		var span := ROOM_W if along_x else ROOM_D
		for i in range(1, 8):
			var off := -span * 0.5 + i * span / 8.0
			var rp := (Vector3(off, ROOM_H * 0.5, 0) if along_x else Vector3(0, ROOM_H * 0.5, off)) + Vector3(pos.x, 0, pos.z) + inward * 0.3
			_box(rp, Vector3(0.5, ROOM_H, 0.35) if along_x else Vector3(0.35, ROOM_H, 0.5), rib)
		var sp := Vector3(pos.x, ROOM_H - 1.4, pos.z) + inward * 0.25
		_box(sp, Vector3(span - 2.0, 0.18, 0.12) if along_x else Vector3(0.12, 0.18, span - 2.0), strip)
		# Kick plate with hazard stripes along the bottom.
		var kp := Vector3(pos.x, 0.45, pos.z) + inward * 0.2
		_box(kp, Vector3(span, 0.9, 0.1) if along_x else Vector3(0.1, 0.9, span), _hazard_mat(span))

	# Ceiling with beams and light panels.
	_box(Vector3(0, ROOM_H, 0), Vector3(ROOM_W, 0.3, ROOM_D), _flat(Color(0.1, 0.11, 0.13)))
	var beam := _flat(Color(0.22, 0.24, 0.27), 0.5, 0.6)
	var panel := _glow(Color(0.9, 0.95, 1.0), 2.0)
	for i in range(-2, 3):
		_box(Vector3(i * 6.5, ROOM_H - 0.5, 0), Vector3(0.6, 0.7, ROOM_D), beam)
		if i != 2:
			_box(Vector3(i * 6.5 + 3.25, ROOM_H - 0.2, -8.0), Vector3(2.4, 0.08, 1.2), panel)
			_box(Vector3(i * 6.5 + 3.25, ROOM_H - 0.2, 8.0), Vector3(2.4, 0.08, 1.2), panel)

	# Big hangar door on the back wall (-Z) with hazard frame and a status light.
	var door := _tex_mat(TEX_CONTAINER, Color(0.5, 0.53, 0.56), 0.35, 0.6, 0.4)
	_box(Vector3(0, 3.6, -hd + 0.3), Vector3(14.0, 7.2, 0.25), door)
	_box(Vector3(0, 7.45, -hd + 0.35), Vector3(14.8, 0.5, 0.3), _hazard_mat(14.8))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 7.25, 3.6, -hd + 0.35), Vector3(0.5, 7.2, 0.3), _flat(Color(0.95, 0.75, 0.1), 0.4, 0.2))
	_box(Vector3(0, 8.1, -hd + 0.4), Vector3(1.6, 0.3, 0.2), _glow(CYAN, 3.0))

	# Screen on the right wall and a team banner on the left one.
	var screen := StandardMaterial3D.new()
	screen.albedo_texture = TEX_SCREEN
	screen.emission_enabled = true
	screen.emission_texture = TEX_SCREEN
	screen.emission_energy_multiplier = 0.7
	_quad(Vector3(hw - 0.4, 5.0, 3.0), Vector2(9.0, 5.0), screen, Vector3(-1, 0, 0))
	var banner := StandardMaterial3D.new()
	banner.albedo_texture = TEX_BANNER
	banner.roughness = 0.85
	banner.cull_mode = BaseMaterial3D.CULL_DISABLED
	_quad(Vector3(-hw + 0.45, 5.5, -4.0), Vector2(3.0, 9.0), banner, Vector3(1, 0, 0))
	_quad(Vector3(-hw + 0.45, 5.5, 6.0), Vector2(3.0, 9.0), banner, Vector3(1, 0, 0))


func _build_props() -> void:
	var crate_a := _tex_mat(TEX_CONTAINER, Color(0.33, 0.37, 0.26), 0.45, 0.75, 0.2)
	var crate_b := _tex_mat(TEX_CONTAINER, Color(0.2, 0.32, 0.55), 0.45, 0.7, 0.3)
	var barrel := _flat(Color(0.62, 0.14, 0.1), 0.6, 0.4)
	var dark := _flat(Color(0.14, 0.15, 0.17), 0.5, 0.6)
	var hw := ROOM_W * 0.5
	var hd := ROOM_D * 0.5
	# Crate stacks in the corners.
	_box(Vector3(-hw + 2.2, 1.0, -hd + 2.5), Vector3(3.0, 2.0, 2.4), crate_a)
	_box(Vector3(-hw + 2.0, 2.9, -hd + 2.6), Vector3(2.4, 1.8, 2.0), crate_b)
	_box(Vector3(-hw + 5.2, 0.8, -hd + 2.0), Vector3(2.2, 1.6, 1.8), crate_b)
	_box(Vector3(hw - 2.4, 1.0, hd - 2.6), Vector3(3.2, 2.0, 2.6), crate_b)
	_box(Vector3(hw - 2.2, 2.9, hd - 2.4), Vector3(2.4, 1.8, 2.0), crate_a)
	# Barrels.
	for p: Vector3 in [Vector3(hw - 2.0, 0, -hd + 2.0), Vector3(hw - 3.3, 0, -hd + 1.8), Vector3(hw - 2.6, 0, -hd + 3.2),
			Vector3(-hw + 2.0, 0, hd - 2.0), Vector3(-hw + 3.2, 0, hd - 2.4)]:
		_cyl(p + Vector3(0, 0.75, 0), 0.6, 1.5, barrel)
		_cyl(p + Vector3(0, 1.0, 0), 0.63, 0.08, dark)
	# Tool rack along the front wall (+Z): shelves with boxes.
	var shelf := _flat(Color(0.3, 0.32, 0.35), 0.5, 0.7)
	for x: float in [-6.0, 6.0]:
		for y: float in [0.9, 2.1, 3.3]:
			_box(Vector3(x, y, hd - 1.0), Vector3(6.0, 0.08, 1.2), shelf)
		for s: float in [-1.0, 1.0]:
			_box(Vector3(x + s * 2.95, 1.9, hd - 1.0), Vector3(0.1, 3.8, 1.2), dark)
		for i in 5:
			_box(Vector3(x - 2.2 + i * 1.1, 1.25 + (i % 3) * 1.2, hd - 1.0), Vector3(0.8, 0.6, 0.8), crate_a if i % 2 == 0 else crate_b)
	# Workbench and a shell rack on the side walls.
	_box(Vector3(hw - 1.2, 0.9, -5.0), Vector3(1.6, 0.1, 5.0), shelf)
	_box(Vector3(hw - 1.2, 0.45, -5.0), Vector3(1.4, 0.9, 4.6), dark)
	var brass := _flat(Color(0.75, 0.6, 0.3), 0.3, 0.8)
	for i in 8:
		_cyl(Vector3(-hw + 1.2, 0.7, 0.5 + i * 0.55), 0.18, 1.4, brass)


## The turntable: a raised disc with a glowing ring and hazard markings around it.
func _build_pad() -> void:
	_pad = Node3D.new()
	add_child(_pad)
	var disc := CylinderMesh.new()
	disc.top_radius = PAD_R
	disc.bottom_radius = PAD_R
	disc.height = 0.22
	disc.radial_segments = 48
	_mesh(_pad, disc, Vector3(0, 0.11, 0), _tex_mat(TEX_METAL, Color(0.8, 0.83, 0.88), 0.3, 0.8, 0.0))
	var ring := TorusMesh.new()
	ring.inner_radius = PAD_R - 0.02
	ring.outer_radius = PAD_R + 0.14
	ring.rings = 48
	ring.ring_segments = 6
	_mesh(_pad, ring, Vector3(0, 0.22, 0), _glow(CYAN, 3.0))
	var inner := TorusMesh.new()
	inner.inner_radius = 3.2
	inner.outer_radius = 3.28
	inner.rings = 48
	inner.ring_segments = 4
	_tier_ring_mat = _glow(CYAN, 1.2)
	_mesh(_pad, inner, Vector3(0, 0.225, 0), _tier_ring_mat)
	# Hazard chevrons on the floor at the four sides.
	for k in 4:
		var a := k * PI * 0.5
		var p := Vector3(sin(a), 0, cos(a)) * (PAD_R + 1.3)
		var mi := _box(p + Vector3(0, 0.012, 0), Vector3(2.6, 0.02, 0.5), _hazard_mat(2.6))
		mi.rotation.y = a


## Neon GSL / OVERMATCH sign on the back wall, left of the hangar door, where the default camera
## sees it above the tank (scripts/ui/neon_sign.gd).
func _build_sign() -> void:
	neon_sign = NeonSign.new()
	neon_sign.name = "NeonSign"
	add_child(neon_sign)
	neon_sign.position = SIGN_POS


# ---------------------------------------------------------------- helpers

func _box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mesh(self, bm, pos, mat)


func _cyl(pos: Vector3, r: float, h: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 14
	cm.rings = 1
	return _mesh(self, cm, pos, mat)


func _quad(pos: Vector3, size: Vector2, mat: Material, facing: Vector3) -> void:
	var qm := QuadMesh.new()
	qm.size = size
	var mi := _mesh(self, qm, Vector3.ZERO, mat)
	mi.look_at_from_position(pos, pos - facing, Vector3.UP)


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


func _flat(c: Color, rough := 0.7, metal := 0.2) -> StandardMaterial3D:
	return MeshUtil.material(c, 0.0, rough, metal)


func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


func _tex_mat(tex: Texture2D, tint: Color, scale: float, rough: float, metal := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m


## Yellow/black diagonal stripes, as a tiny generated texture repeated along `length` metres.
func _hazard_mat(_length: float) -> StandardMaterial3D:
	if _hazard_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for y in 64:
			for x in 64:
				var on := ((x + y) / 16) % 2 == 0
				img.set_pixel(x, y, Color(0.95, 0.75, 0.1) if on else Color(0.08, 0.08, 0.08))
		img.generate_mipmaps()
		_hazard_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _hazard_tex
	m.roughness = 0.6
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.1
	m.texture_repeat = true
	return m
