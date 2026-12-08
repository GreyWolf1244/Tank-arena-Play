extends Node3D
## Dev: Ghost renders in the arena light. SHOTS=views,cloak (default both).
## Writes user://ghost_<name>.png: three_quarter (front-left, like Daniel's card), side, top,
## front (views); cloak_own (cloaked, seen by its own team: see-through purple), cloak_enemy
## (the same Ghost cloaked, seen by the other team, rolling: only the shimmer), decloak (mid
## reveal flicker), cloak_on (mid cloak-in flicker, own view).
## Run with a display: --rendering-driver opengl3 --resolution 1280x720.

var cam := Camera3D.new()
var g: Tank
var queue: Array = [] ## [name, cam pos, look, frames to wait, setup Callable or null]
var wait := 0
var cur: Array = []
var base := Vector3(-20, 0, 100)


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	g = Tank.new()
	g.data = load("res://data/tanks/ghost.tres")
	g.team = 0
	g.number_index = GameConfig.PLAYER_NUMBERS["ghost"]
	g.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	add_child(g)
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := g.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,cloak").split(",")
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 8.5 - right * 7.0 + Vector3(0, 3.4, 0), c + Vector3(0, 1.0, 0) + fwd * 0.3, 8, null])
		queue.append(["side", c - right * 14.0 + Vector3(0, 1.5, 0), c + Vector3(0, 1.1, 0), 4, null])
		queue.append(["top", c + Vector3(0, 16.0, 0) + fwd * 0.01, c, 4, null])
		queue.append(["front", c + fwd * 10.0 + Vector3(0, 2.0, 0), c + Vector3(0, 1.1, 0), 4, null])
	var q := c + fwd * 8.5 - right * 7.0 + Vector3(0, 3.4, 0)
	var look := c + Vector3(0, 1.0, 0) + fwd * 0.3
	if "cloak" in which:
		queue.append(["cloak_on", q, look, 13, _cloak_own])
		queue.append(["cloak_own", q, look, 40, null])
		queue.append(["cloak_enemy", q, look, 10, _cloak_enemy])
		queue.append(["cloak_enemy_still", q, look, 6, _enemy_still])
		queue.append(["decloak", q, look, 14, _decloak])
	_next()


func _cloak_own() -> void:
	Tank.view_team = 0
	g.kit.charge = 1.0
	g.kit._activate()


func _cloak_enemy() -> void:
	Tank.view_team = 1
	g.current_speed = g.data.forward_speed # rolling: the faint shimmer shows
	g._cloak_clock = 0.07 # near the shimmer's brightest


func _enemy_still() -> void:
	g.current_speed = 0.0


func _decloak() -> void:
	Tank.view_team = 0
	g.current_speed = 0.0
	g.kit.break_cloak("fired")


func _next() -> void:
	if queue.is_empty():
		print("GHOST SHOTS DONE")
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
	if cur[0] == "cloak_enemy":
		g.current_speed = g.data.forward_speed
	# Pin it on the pad (shots that fake its speed would otherwise drive it away).
	g.global_position = base
	if cur[0] == "cloak_on" or cur[0] == "decloak":
		get_viewport().get_texture().get_image().save_png("user://ghost_%s_f%02d.png" % [cur[0], wait])
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://ghost_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()
