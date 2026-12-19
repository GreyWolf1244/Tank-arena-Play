extends Node3D
## Dev: stills of the Ram (needs a display: Xvfb :99, --rendering-driver opengl3).
## Writes user://ram_<name>.png:
##   front / rear / side / top / prow   idle: 3/4 front, 3/4 rear, side, above, the prow close up
##   boost                    Coming through: thrusters flaring, flame cones, exhaust trail
##   blast                    Coming through mid-ram: the Explosive contact blast on an enemy
##   hud                      the driver's view boosting with one extension
## SHOTS=a,b,... picks a subset (default all).
var P: Tank
var E: Tank
var hud: Hud
var tc: TankCamera
var cam: Camera3D
var only: PackedStringArray


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var game := MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	P = _tank("ram", 0, Vector3(OS.get_environment("PX").to_float() if OS.get_environment("PX") != "" else -80.0, 0.2, OS.get_environment("PZ").to_float() if OS.get_environment("PZ") != "" else 92.0), 0.0)
	P.is_player = true
	var pc := Node.new()
	pc.name = "PlayerController"
	P.add_child(pc)
	E = _tank("vehement", 1, Vector3(-30, 0.2, 55), PI)
	if OS.get_environment("SHOTS") != "":
		only = OS.get_environment("SHOTS").split(",")
	_run()


func _tank(id: String, team: int, pos: Vector3, yaw: float) -> Tank:
	var t := Tank.new()
	t.number_index = GameConfig.PLAYER_NUMBERS.get(id, 5)
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(t)
	return t


func _want(n: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if n.begins_with(o):
			return true
	return false


func _shot(n: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://ram_%s.png" % n)
	print("shot ", n)


func _view(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(P.to_global(from), P.to_global(at), Vector3.UP)
	cam.make_current()


func _run() -> void:
	cam = Camera3D.new()
	add_child(cam)
	for i in 30:
		await get_tree().process_frame
	P.process_mode = Node.PROCESS_MODE_DISABLED
	if _want("front"):
		_view(Vector3(8, 3.6, -9), Vector3(0, 1.0, -0.5))
		await _shot("front")
	if _want("rear"):
		_view(Vector3(-8, 4.5, 11), Vector3(0, 1.2, 0))
		await _shot("rear")
	if _want("side"):
		_view(Vector3(14, 2.0, -0.5), Vector3(0, 1.0, -0.5))
		await _shot("side")
	if _want("top"):
		_view(Vector3(0.01, 17, 0), Vector3(0, 0, 0), 45.0)
		await _shot("top")
	if _want("prow"):
		_view(Vector3(3.5, 1.6, -8.5), Vector3(0, 0.6, -3.5))
		await _shot("prow")
	P.process_mode = Node.PROCESS_MODE_INHERIT
	if _want("boost"):
		P.kit.charge = 1.0
		P.intent.ability = true
		for i in 3:
			await get_tree().physics_frame
		P.intent.ability = false
		P.kit.rm_left = 30.0
		for i in 40:
			await get_tree().physics_frame
		_view(Vector3(-7, 3.0, 11.5), Vector3(0, 1.3, 1.0))
		await _shot("boost")
		_view(Vector3(8, 3.6, -9), Vector3(0, 1.0, -0.5))
		await _shot("boost_front")
	if _want("blast"):
		P.kit.rm_left = 30.0
		P.kit.rm_ext = 0
		E.global_position = P.to_global(Vector3(0, 0, -8.0))
		E.global_basis = P.global_basis * Basis(Vector3.UP, PI * 0.5)
		E._yaw = E.global_basis.get_euler().y
		for i in 5:
			await get_tree().physics_frame
		P._ram_hit(E, P.to_global(Vector3(0, 1.0, -5.6)), 11.0)
		for i in 9:
			await get_tree().physics_frame
		_view(Vector3(11, 5.5, 4.5), Vector3(0, 1.0, -3.2), 62.0)
		await _shot("blast")
	if _want("hud"):
		GameInput.touch_mode = true
		GameInput.touch_live = true
		tc = TankCamera.new()
		add_child(tc)
		tc.target = P
		hud = Hud.new()
		hud.setup(P, tc)
		add_child(hud)
		E.global_position = P.to_global(Vector3(0, 0, -60))
		P.intent.aim_point = E.get_center()
		P.intent.has_aim = true
		P.kit.rm_left = 4.2
		P.kit.rm_total = 7.0
		P.kit.rm_ext = 1
		for i in 40:
			await get_tree().physics_frame
		cam.clear_current(false)
		tc._tp_cam.make_current()
		hud._canvas.queue_redraw()
		await _shot("hud")
	get_tree().quit()
