extends Node3D
## Dev: Lockdown renders in the arena light. SHOTS=views,legs (default both). Writes
## user://lockdown_<name>.png: three_quarter (front-left, like Daniel's card), side, top, front,
## rear (views, legs folded); deployed / deployed_side (legs out, pierce round loaded), mid
## (legs half way) (legs). Run with a display: --rendering-driver opengl3 --resolution 1280x720.

var cam := Camera3D.new()
var g: Tank
var queue: Array = [] ## [name, cam pos, look, frames to wait, setup Callable or null]
var wait := 0
var cur: Array = []
var base := Vector3(-24, 0, 100)


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	g = Tank.new()
	g.data = load("res://data/tanks/lockdown.tres")
	g.team = 0
	g.username = "YOU"
	g.number_index = GameConfig.PLAYER_NUMBERS["lockdown"]
	g.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	add_child(g)
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := g.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,legs").split(",")
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 10.0 - right * 8.5 + Vector3(0, 3.8, 0), c + Vector3(0, 1.2, 0) + fwd * 1.0, 8, null])
		queue.append(["side", c - right * 17.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0) + fwd * 2.0, 4, null])
		queue.append(["top", c + Vector3(0, 20.0, 0) + fwd * 2.01, c + fwd * 2.0, 4, null])
		queue.append(["front", c + fwd * 14.0 + Vector3(0, 2.4, 0), c + Vector3(0, 1.4, 0), 4, null])
		queue.append(["rear", c - fwd * 10.0 - right * 6.0 + Vector3(0, 3.4, 0), c + Vector3(0, 1.3, 0), 4, null])
	if "legs" in which:
		queue.append(["mid", c + fwd * 10.0 - right * 8.5 + Vector3(0, 3.8, 0), c + Vector3(0, 1.2, 0) + fwd * 1.0, 3, _legs.bind(0.5)])
		queue.append(["deployed", c + fwd * 10.0 - right * 8.5 + Vector3(0, 3.8, 0), c + Vector3(0, 1.2, 0) + fwd * 1.0, 6, _legs.bind(1.0)])
		queue.append(["deployed_side", c - right * 13.0 + Vector3(0, 1.0, 0) - fwd * 1.0, c + Vector3(0, 0.9, 0) - fwd * 1.0, 4, null])
		queue.append(["deployed_front", c + fwd * 12.0 + Vector3(0, 1.2, 0), c + Vector3(0, 1.0, 0), 4, null])
	_next()


func _legs(t: float) -> void:
	LockdownModel.pose_legs(g, t)
	LockdownModel.set_charged(g, t >= 1.0, 0.3)


func _next() -> void:
	if queue.is_empty():
		print("LOCKDOWN SHOTS DONE")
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
	g.kit.process_mode = Node.PROCESS_MODE_DISABLED # keeps the posed legs
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://lockdown_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()
