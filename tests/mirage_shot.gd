extends Node3D
## Dev: Mirage renders in the arena light. SHOTS=views,holo (default both). Writes
## user://mirage_<name>.png: three_quarter (front-left, like Daniel's card), side, top, front,
## rear (views); holo_own (deployed, seen by its own team: two tinted holograms beside the real
## one), holo_enemy (the same, seen by the other team: three identical tanks), holo_in (mid
## materialize), shatter (a hologram glitching out), real_me (the buff on the real tank).
## Run with a display: --rendering-driver opengl3 --resolution 1280x720.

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
	g.data = load("res://data/tanks/mirage.tres")
	g.team = 0
	g.username = "YOU"
	g.number_index = GameConfig.PLAYER_NUMBERS["mirage"]
	g.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	add_child(g)
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := g.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,holo").split(",")
	var fwd := -g.global_basis.z
	var right := g.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 8.5 - right * 7.0 + Vector3(0, 3.4, 0), c + Vector3(0, 1.0, 0) + fwd * 0.3, 8, null])
		queue.append(["side", c - right * 14.0 + Vector3(0, 1.5, 0), c + Vector3(0, 1.1, 0), 4, null])
		queue.append(["top", c + Vector3(0, 16.0, 0) + fwd * 0.01, c, 4, null])
		queue.append(["front", c + fwd * 10.0 + Vector3(0, 2.0, 0), c + Vector3(0, 1.1, 0), 4, null])
		queue.append(["rear", c - fwd * 9.0 - right * 5.0 + Vector3(0, 3.0, 0), c + Vector3(0, 1.1, 0), 4, null])
	var wide := c + fwd * 20.0 - right * 3.0 + Vector3(0, 6.0, 0)
	if "holo" in which:
		queue.append(["holo_in", wide, c + Vector3(0, 1.0, 0), 9, _deploy.bind(0)])
		queue.append(["holo_own", wide, c + Vector3(0, 1.0, 0), 40, null])
		queue.append(["holo_enemy", wide, c + Vector3(0, 1.0, 0), 40, _redeploy.bind(1)])
		queue.append(["shatter", wide, c + Vector3(0, 1.0, 0), 6, _shoot_down])
		queue.append(["real_me", c + fwd * 8.5 - right * 7.0 + Vector3(0, 3.4, 0), c + Vector3(0, 1.0, 0), 30, _perk])
	_next()


func _deploy(view: int) -> void:
	Tank.view_team = view
	g.kit.charge = 1.0
	g.kit._activate()
	for h in g.kit.holos:
		h.get_node("Bot").process_mode = Node.PROCESS_MODE_DISABLED
		h.get_node("Bot").queue_free()


func _redeploy(view: int) -> void:
	g.kit.dispel_holos("test", false)
	for n in get_tree().get_nodes_in_group("holograms"):
		n.queue_free()
	_deploy(view)


func _shoot_down() -> void:
	var h = g.kit.holos[1]
	h.apply_hit(600, null)


func _perk() -> void:
	g.kit.dispel_holos("test", true)


func _next() -> void:
	if queue.is_empty():
		print("MIRAGE SHOTS DONE")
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
	for h in g.kit.holos:
		if is_instance_valid(h):
			h.intent.clear()
			h.current_speed = 0.0
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://mirage_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()
