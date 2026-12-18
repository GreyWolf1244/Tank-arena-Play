extends Node3D
## Dev: screenshots of Demolisher's Missile rain intro and HUD, plus the tank (needs a display).
## Saves user://demo_shot_<n>.png at the times in TIMES (s after F).
const TIMES := [0.3, 0.8, 1.25, 1.75, 2.35, 2.8, 3.6, 4.4]
var P: Tank
var W: Tank
var hud: Hud

func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var game := MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	P = _tank("demolisher", 0, Vector3(-36, 0.2, 100), -PI * 0.5)
	P.is_player = true
	var pc := Node.new()
	pc.name = "PlayerController"
	P.add_child(pc)
	W = _tank("wasp", 1, Vector3(-36, 0.2, 60), 0.0)
	_tank("strongarm", 1, Vector3(-44, 0.2, 52), 0.0)
	_tank("vehement", 1, Vector3(-28, 0.2, 54), 0.0)
	var tc := TankCamera.new()
	add_child(tc)
	tc.target = P
	hud = Hud.new()
	hud.setup(P, tc)
	add_child(hud)
	_run()

func _tank(id: String, team: int, pos: Vector3, yaw: float) -> Tank:
	var t := Tank.new()
	t.number_index = 7
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(t)
	return t

func _shot(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://demo_shot_%d.png" % n)

func _run() -> void:
	for i in 30:
		await get_tree().process_frame
	# The tank itself, 3/4 front.
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(P.global_position + Vector3(9, 4.0, -7), P.global_position + Vector3(0, 1.4, 0), Vector3.UP)
	cam.make_current()
	for i in 5:
		await get_tree().process_frame
	await _shot(100)
	cam.look_at_from_position(P.global_position + Vector3(-6, 5.0, 9), P.global_position + Vector3(0, 1.4, 0), Vector3.UP)
	for i in 3:
		await get_tree().process_frame
	await _shot(101)
	P.kit.charge = 1.0
	P.intent.aim_point = W.get_center()
	P.intent.has_aim = true
	P.global_position = Vector3(-36, 0.2, 110)
	for i in 10:
		await get_tree().physics_frame
	P.kit.charge = 1.0
	P.intent.ability = true
	for i in 30:
		await get_tree().physics_frame
		if P.kit.rain != null:
			break
	P.intent.ability = false
	print("rain started: ", P.kit.rain != null)
	var t0 := Time.get_ticks_msec() / 1000.0
	var n := 0
	# Run the clock at 1/4 speed so the slow renderer keeps up.
	Engine.time_scale = 0.5
	while n < TIMES.size():
		await get_tree().process_frame
		var t := (Time.get_ticks_msec() / 1000.0 - t0) * Engine.time_scale
		if P.kit.rain != null and is_instance_valid(P.kit.rain):
			t = P.kit.rain._t
		elif n < TIMES.size():
			t = 99.0
		if t >= TIMES[n]:
			hud._canvas.queue_redraw()
			await _shot(n)
			n += 1
	get_tree().quit()
