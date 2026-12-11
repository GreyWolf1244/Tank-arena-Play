extends Node3D
## Dev: Scatter renders in the arena light. SHOTS=views,door,spread (default all). Writes
## user://scatter_<name>.png: three_quarter (front-left, like Daniel's card), side, top, front,
## rear (views); door_open (door up, pod out, all four rockets), door_launch (two rockets gone,
## one climbing out of the pod) (door); spread (a shotgun blast, five pellets in the air, slowed
## down) and spread_behind (the same ~20 m out, from behind the turret) (spread). Run with a display: --rendering-driver opengl3 --resolution 1280x720.

var cam := Camera3D.new()
var g: Tank
var queue: Array = [] ## [name, cam pos, look, frames to wait, setup Callable or null]
var wait := 0
var cur: Array = []
var base := Vector3(-24, 0, 100)


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	if OS.get_environment("CAMO_OFF") != "":
		var o := OS.get_environment("CAMO_OFF").split(",")
		ScatterModel.CAMO_OFFSET = Vector3(float(o[0]), float(o[1]), float(o[2]))
	g = Tank.new()
	g.data = load("res://data/tanks/scatter.tres")
	g.team = 0
	g.username = "YOU"
	g.number_index = GameConfig.PLAYER_NUMBERS["scatter"]
	g.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	add_child(g)
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := g.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,door,spread").split(",")
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 10.0 - right * 8.5 + Vector3(0, 3.8, 0), c + Vector3(0, 1.2, 0) + fwd * 1.0, 8, null])
		queue.append(["side", c - right * 17.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0) + fwd * 1.0, 4, null])
		queue.append(["side_right", c + right * 17.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0) + fwd * 1.0, 4, null])
		queue.append(["top", c + Vector3(0, 20.0, 0) + fwd * 1.01, c + fwd * 1.0, 4, null])
		queue.append(["front", c + fwd * 14.0 + Vector3(0, 2.4, 0), c + Vector3(0, 1.4, 0), 4, null])
		queue.append(["rear", c - fwd * 10.0 - right * 6.0 + Vector3(0, 3.4, 0), c + Vector3(0, 1.3, 0), 4, null])
	if "door" in which:
		var dc := c + fwd * 3.0 + right * 10.0 + Vector3(0, 5.0, 0)
		queue.append(["door_open", dc, c + Vector3(0, 2.2, 0) + right * 1.0, 6, _door.bind(0)])
		queue.append(["door_launch", c + fwd * 6.0 + right * 13.0 + Vector3(0, 6.0, 0), c + Vector3(0, 4.0, 0) + right * 1.5, 4, _door.bind(2)])
	if "spread" in which:
		queue.append(["spread", c + fwd * 8.0 - right * 9.0 + Vector3(0, 4.5, 0), c + fwd * 9.0 + Vector3(0, 1.6, 0), 3, _spread])
		# The five pellets ~20 m out, seen from behind the turret down the gun line.
		queue.append(["spread_behind", c - fwd * 6.0 + right * 3.5 + Vector3(0, 7.5, 0), c + fwd * 22.0 + Vector3(0, 1.2, 0), 25, _spread.bind(0.1)])
	_next()


func _door(fired: int) -> void:
	ScatterModel.pose(g, 1.0, 1.0, AbilityKit.NAIL_ROCKETS - fired)
	if fired > 0:
		var r := Missile.new()
		r.owner_tank = g
		r.pop_up = true
		r.aim_fallback = base - g.global_basis.z * 60.0
		add_child(r)
		r.global_position = ScatterModel.tube_mouth(g, fired) + Vector3(0, 2.2, 0)
		r.look_at(r.global_position + Vector3(0.05, 1, 0), Vector3.FORWARD)
		r.process_mode = Node.PROCESS_MODE_DISABLED
		Effects.flash(self, ScatterModel.tube_mouth(g, fired), Color(1.0, 0.75, 0.3), 1.8, 0.5)


func _spread(scale := 0.03) -> void:
	ScatterModel.pose(g, 0.0, 0.0, AbilityKit.NAIL_ROCKETS)
	g.dispersion = deg_to_rad(g.data.base_dispersion)
	g._launch_pellets()
	Engine.time_scale = scale


func _next() -> void:
	if queue.is_empty():
		print("SCATTER SHOTS DONE")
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
	g.kit.process_mode = Node.PROCESS_MODE_DISABLED # keeps the posed door
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://scatter_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()
