extends Node3D
## Dev: Relentless renders in the arena light. SHOTS=views,chaingun,emp (default all).
## Writes user://relentless_<name>.png: three_quarter (front-left, like Daniel's card), side, top,
## front, rear (views); chaingun (the RWS turned onto a target and firing, tracers in the air);
## emp (EMP Heaven going off: shockwave ring and arcs on the enemies caught in it).
## Run with a display: --rendering-driver opengl3 --resolution 1280x720.

var cam := Camera3D.new()
var g: Tank
var foes: Array[Tank] = []
var queue: Array = [] ## [name, cam pos, look, frames to wait, setup Callable or null]
var wait := 0
var cur: Array = []
var base := Vector3(-20, 0, 100)


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	g = Tank.new()
	g.data = load("res://data/tanks/relentless_tank.tres")
	g.team = 0
	g.number_index = GameConfig.PLAYER_NUMBERS["relentless_tank"]
	g.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	add_child(g)
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := g.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,chaingun,emp").split(",")
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 10.5 - right * 8.0 + Vector3(0, 3.3, 0), c + Vector3(0, 1.3, 0) + fwd * 1.6, 8, null])
		queue.append(["side", c - right * 15.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0) + fwd * 1.5, 4, null])
		queue.append(["top", c + Vector3(0, 18.0, 0) + fwd * 1.5 + right * 0.01, c + fwd * 1.5, 4, null])
		queue.append(["front", c + fwd * 11.0 + Vector3(0, 2.2, 0), c + Vector3(0, 1.4, 0), 4, null])
		queue.append(["rear", c - fwd * 10.0 + right * 6.0 + Vector3(0, 3.5, 0), c + Vector3(0, 1.3, 0), 4, null])
		queue.append(["roof", c + fwd * 3.0 - right * 3.5 + Vector3(0, 4.6, 0), c + Vector3(0, 2.7, 0) + fwd * 0.2, 4, null])
	if "chaingun" in which:
		queue.append(["chaingun", c - fwd * 2.8 - right * 4.2 + Vector3(0, 4.3, 0), c + fwd * 7.0 + right * 2.0 + Vector3(0, 2.7, 0), 26, _chaingun])
	if "emp" in which:
		queue.append(["emp", c - fwd * 18.0 - right * 26.0 + Vector3(0, 15.0, 0), c + fwd * 3.0, 6, _emp])
	_next()


func _foe(pos: Vector3, id: String) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = 1
	t.number_index = 4
	t.respawn_delay = 0.0
	t.invulnerable = true
	t.transform = Transform3D(Basis(Vector3.UP, PI * 0.3), pos)
	add_child(t)
	foes.append(t)
	return t


func _chaingun() -> void:
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	var t := _foe(base + fwd * 26.0 + right * 9.0, "strongarm")
	g.kit._aps_start(t)


func _emp() -> void:
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	_foe(base + fwd * 14.0 + right * 8.0, "ghost")
	_foe(base + fwd * 18.0 - right * 10.0, "wasp")
	await get_tree().physics_frame
	g.kit.charge = 1.0
	g.kit._activate()


func _next() -> void:
	if queue.is_empty():
		print("RELENTLESS SHOTS DONE")
		get_tree().quit()
		return
	cur = queue.pop_front()
	cam.look_at_from_position(cur[1], cur[2], Vector3.UP)
	wait = cur[3]
	if cur[4] != null:
		(cur[4] as Callable).call()


func _process(_d: float) -> void:
	if cur.is_empty():
		return
	g.global_position = base
	if cur[0] in ["chaingun", "emp"]:
		get_viewport().get_texture().get_image().save_png("user://relentless_%s_f%02d.png" % [cur[0], wait])
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://relentless_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()
