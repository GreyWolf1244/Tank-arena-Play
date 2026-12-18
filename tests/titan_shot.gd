extends Node3D
## Dev: stills of the Titan (needs a display: Xvfb :99, --rendering-driver opengl3).
## Writes user://titan_<name>.png:
##   front / rear       stowed, 3/4 front and 3/4 rear
##   walls_front / walls_side / walls_top   Hold the Line, walls out
##   fold_<n>           the walls part-way out (0.25, 0.5, 0.75)
##   hud                the driver's view with the walls out, Return Fire built up, an ally covered
## SHOTS=a,b,... picks a subset (default all).
var P: Tank
var A: Tank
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
	P = _tank(OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "titan", 0, Vector3(-36, 0.2, 100), 0.0)
	P.is_player = true
	var pc := Node.new()
	pc.name = "PlayerController"
	P.add_child(pc)
	A = _tank("wasp", 0, Vector3(-27, 0.2, 104), 0.0)
	E = _tank("strongarm", 1, Vector3(-30, 0.2, 55), PI)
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
	get_viewport().get_texture().get_image().save_png("user://titan_%s.png" % n)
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
		_view(Vector3(10, 4.5, -11), Vector3(0, 1.6, 0))
		await _shot("front")
	if _want("rear"):
		_view(Vector3(-9, 5.0, 11), Vector3(0, 1.6, 0))
		await _shot("rear")
	for f: float in [0.25, 0.5, 0.75]:
		if _want("fold"):
			TitanModel.pose_walls(P, f)
			_view(Vector3(11, 5.0, -12), Vector3(0, 1.6, -0.5))
			await _shot("fold_%d" % roundi(f * 100.0))
	TitanModel.pose_walls(P, 1.0)
	if _want("walls_front"):
		_view(Vector3(9, 4.2, -15), Vector3(0, 1.7, -1.0), 55.0)
		await _shot("walls_front")
	if _want("walls_side"):
		_view(Vector3(16, 3.5, -2), Vector3(0, 1.5, -1.0), 55.0)
		await _shot("walls_side")
	if _want("walls_top"):
		_view(Vector3(0.1, 22.0, -4), Vector3(0, 0, -1.0), 50.0)
		await _shot("walls_top")
	TitanModel.pose_walls(P, 0.0)
	if _want("hud"):
		P.process_mode = Node.PROCESS_MODE_INHERIT
		GameInput.touch_mode = true # (no captured mouse here: skip the CLICK TO DEPLOY overlay)
		GameInput.touch_live = true
		A.global_position = P.global_position + Vector3(7, 0, -6)
		tc = TankCamera.new()
		add_child(tc)
		tc.target = P
		hud = Hud.new()
		hud.setup(P, tc)
		add_child(hud)
		P.intent.aim_point = E.get_center()
		P.intent.has_aim = true
		P.kit.charge = 1.0
		P.intent.ability = true
		for i in 10:
			await get_tree().physics_frame
		P.intent.ability = false
		for i in 4:
			P.kit.absorb_hit(200, E)
		for i in 70:
			await get_tree().physics_frame
		cam.clear_current(false)
		tc._tp_cam.make_current()
		hud._canvas.queue_redraw()
		await _shot("hud")
	get_tree().quit()
