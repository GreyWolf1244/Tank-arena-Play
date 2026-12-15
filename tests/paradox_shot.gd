extends Node3D
## Dev: Paradox renders in the arena light. SHOTS=views,rewind (default all). Writes
## user://paradox_<name>.png: three_quarter (front-left, like Daniel's card), side, side_right,
## top, front, rear (views); timestamp (the owner's ghost marker at the timestamp spot), rewind
## (the trail and flash the moment it jumps back), afterimage (the residue soaking hits) and
## blast (the afterimage going off) (rewind). Run with a display: --rendering-driver opengl3
## --resolution 1280x720.

var cam := Camera3D.new()
var g: Tank
var queue: Array = [] ## [name, cam pos, look, frames to wait, setup Callable or null]
var wait := 0
var cur: Array = []
var base := Vector3(-24, 0, 100)
var hold_pos := true
var hold_at := Vector3(-24, 0, 100)


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	g = Tank.new()
	g.data = load("res://data/tanks/paradox.tres")
	g.team = 0
	g.username = "YOU"
	g.is_player = true
	g.number_index = GameConfig.PLAYER_NUMBERS["paradox"]
	g.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	add_child(g)
	Tank.view_team = 0
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := g.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,rewind").split(",")
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 10.0 - right * 8.5 + Vector3(0, 3.8, 0), c + Vector3(0, 1.2, 0) + fwd * 1.0, 8, null])
		queue.append(["side", c - right * 17.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0) + fwd * 1.0, 4, null])
		queue.append(["side_right", c + right * 17.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0) + fwd * 1.0, 4, null])
		queue.append(["top", c + Vector3(0, 20.0, 0) + fwd * 1.01, c + fwd * 1.0, 4, null])
		queue.append(["front", c + fwd * 14.0 + Vector3(0, 2.4, 0), c + Vector3(0, 1.4, 0), 4, null])
		queue.append(["rear", c - fwd * 10.0 - right * 6.0 + Vector3(0, 3.4, 0), c + Vector3(0, 1.3, 0), 4, null])
		queue.append(["close", c + fwd * 6.0 - right * 5.5 + Vector3(0, 2.6, 0), c + Vector3(0, 1.3, 0) + fwd * 0.5, 4, null])
		queue.append(["card", c + fwd * 9.0 - right * 9.5 + Vector3(0, 4.5, 0), c + Vector3(0, 1.0, 0), 4, null])
	if "rewind" in which:
		var w := c + right * 20.0 + Vector3(0, 11.0, 0) + fwd * 6.0
		queue.append(["timestamp", w, c + fwd * 6.0, 32, _stamp])
		queue.append(["rewind", w, c + fwd * 6.0, 5, _rewind])
		queue.append(["afterimage", c + fwd * 34.0 + right * 14.0 + Vector3(0, 8.0, 0), c + fwd * 14.0 + Vector3(0, 1.0, 0), 30, null])
		queue.append(["blast", c + fwd * 36.0 + right * 16.0 + Vector3(0, 9.0, 0), c + fwd * 16.0 + Vector3(0, 1.5, 0), 4, _blast])
	_next()


func _stamp() -> void:
	g.kit.charge = 1.0
	g.kit._activate() # timestamp here
	hold_pos = false
	g.intent.throttle = 1.0 # drive off, then rewind
	g.hp = 700
	g.kit.process_mode = Node.PROCESS_MODE_DISABLED


func _rewind() -> void:
	g.kit.process_mode = Node.PROCESS_MODE_INHERIT
	g.intent.throttle = 0.0
	g.kit.rewind()
	hold_pos = false
	Engine.time_scale = 0.25


func _blast() -> void:
	Engine.time_scale = 1.0
	var a = g.kit.afterimage
	if a != null and is_instance_valid(a):
		a.life_left = 0.01


func _next() -> void:
	if queue.is_empty():
		print("PARADOX SHOTS DONE")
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
	if hold_pos:
		g.global_position = hold_at
		g.velocity = Vector3.ZERO
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://paradox_%s.png" % cur[0])
	print("shot ", cur[0])

	_next()
