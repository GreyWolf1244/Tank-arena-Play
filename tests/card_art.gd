extends Node
## Dev: renders the Progression card cut-outs, one per tank: a studio 3/4 front view on a
## transparent background, every tank at the same metres-per-pixel so a card's group shot keeps
## their real sizes. Writes user://card_<id>.png; tools/make_card_art.py trims them into
## textures/cards/<id>.png (+ sizes.json). Run with a display (Xvfb :99):
##   godot --path . --rendering-driver opengl3 res://tests/card_art.tscn   (TANK=<id> for one)

const SIZE := Vector2i(1400, 900)
const DIST := 30.0 ## same camera distance for every tank (real relative size)
## CARD_DIST=<m>: a closer camera for bigger reference renders (collection art, README).
var dist := float(OS.get_environment("CARD_DIST")) if OS.get_environment("CARD_DIST") != "" else DIST
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var ids: Array = []
var tank: Tank
var f := 0


func _ready() -> void:
	for p in GameConfig.TANKS:
		ids.append((load(p) as TankData).key())
	if OS.get_environment("TANK") != "":
		ids = OS.get_environment("TANK").split(",") as Array
	vp = SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.76)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	for spec in [[Vector3(-50, -35, 0), 1.25, Color(1.0, 0.96, 0.9)], [Vector3(-20, 140, 0), 0.45, Color(0.7, 0.8, 1.0)], [Vector3(-25, 0, 0), 0.6, Color(0.9, 0.95, 1.0)]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = spec[0]
		l.light_energy = spec[1]
		l.light_color = spec[2]
		l.shadow_enabled = false
		world.add_child(l)
	cam = Camera3D.new()
	cam.fov = 22.0
	world.add_child(cam)
	cam.make_current()
	_stage()


func _stage() -> void:
	if tank != null:
		tank.queue_free()
		tank = null
	if ids.is_empty():
		print("CARD ART DONE")
		get_tree().quit()
		return
	var id: String = ids[0]
	var data: TankData = load("res://data/tanks/%s.tres" % id)
	tank = Tank.new()
	tank.data = data
	tank.team = 0
	tank.is_player = true
	tank.number_index = GameConfig.PLAYER_NUMBERS.get(id, 0)
	world.add_child(tank)
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	tank.collision_layer = 0
	tank.collision_mask = 0
	if tank._engine != null:
		tank._engine.stop()
		tank._engine.queue_free()
		tank._engine = null
	tank.rotation.y = PI # nose to +Z
	tank.turret.rotation.y = deg_to_rad(-10)
	# Camera: front-left 3/4, a little above, aimed at the middle of the hull.
	var dir := Vector3(-1.0, 0.4, 0.92).normalized()
	var aim := Vector3(0, 1.1, 0)
	cam.look_at_from_position(aim + dir * dist, aim, Vector3.UP)
	f = 0


func _process(_d: float) -> void:
	if tank == null:
		return
	f += 1
	if f == 8:
		var img := vp.get_texture().get_image()
		img.save_png("user://card_%s.png" % ids[0])
		print("CARD ", ids[0])
		ids.pop_front()
		_stage()
