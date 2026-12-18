extends Node3D
## Dev: stills of the Mimic (needs a display: Xvfb :99, --rendering-driver opengl3).
## Writes user://mimic_<name>.png:
##   front / rear / side      idle (lime), 3/4 front, 3/4 rear, side
##   flip_<n>                 Medium flip part-way (0.35, 0.5, 0.7)
##   class_<c>                adapted to each class: panels flipped into its shape, class colour
##   hud                      the driver's view adapted Heavy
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
	P = _tank("mimic", 0, Vector3(OS.get_environment("PX").to_float() if OS.get_environment("PX") != "" else 10.0, 0.2, OS.get_environment("PZ").to_float() if OS.get_environment("PZ") != "" else 110.0), -PI * 0.5)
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
	get_viewport().get_texture().get_image().save_png("user://mimic_%s.png" % n)
	print("shot ", n)


func _view(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(P.to_global(from), P.to_global(at), Vector3.UP)
	cam.make_current()


func _pose(f: float, c: String) -> void:
	MimicModel.pose_adapt(P, f, c)
	var idle: Color = MimicModel.CLASS_COLORS["medium"]
	MimicModel.set_adapt_color(P, idle.lerp(MimicModel.CLASS_COLORS[c], f), lerpf(1.0, 1.5, f))


func _run() -> void:
	cam = Camera3D.new()
	add_child(cam)
	for i in 30:
		await get_tree().process_frame
	P.process_mode = Node.PROCESS_MODE_DISABLED
	if _want("front"):
		_view(Vector3(7, 3.4, -7.5), Vector3(0, 1.2, 0))
		await _shot("front")
	if _want("rear"):
		_view(Vector3(-8, 4.5, 10), Vector3(0, 1.3, 0))
		await _shot("rear")
	if _want("side"):
		_view(Vector3(13, 2.2, -0.5), Vector3(0, 1.2, -0.5))
		await _shot("side")
	for f: float in [0.35, 0.5, 0.7]:
		if _want("flip"):
			_pose(f, "heavy")
			_view(Vector3(7, 3.4, -7.5), Vector3(0, 1.2, 0))
			await _shot("flip_%d" % roundi(f * 100.0))
	for c in AbilityKit.ADAPT_CLASSES:
		if _want("class"):
			_pose(1.0, c)
			_view(Vector3(7, 3.4, -7.5), Vector3(0, 1.2, 0))
			await _shot("class_%s" % c)
	_pose(0.0, "medium")
	if _want("hud"):
		P.process_mode = Node.PROCESS_MODE_INHERIT
		GameInput.touch_mode = true
		GameInput.touch_live = true
		tc = TankCamera.new()
		add_child(tc)
		tc.target = P
		hud = Hud.new()
		hud.setup(P, tc)
		add_child(hud)
		P.intent.aim_point = E.get_center()
		P.intent.has_aim = true
		P.apply_hit(300, E)
		P.kit.mm_dur = 10.5
		P.kit.charge = 1.0
		P.intent.ability = true
		for i in 10:
			await get_tree().physics_frame
		P.intent.ability = false
		for i in 70:
			await get_tree().physics_frame
		cam.clear_current(false)
		tc._tp_cam.make_current()
		hud._canvas.queue_redraw()
		await _shot("hud")
	get_tree().quit()
