extends Node3D
## Dev: Enforcer renders in the arena light. SHOTS=views,clamp,stun,charged (default all).
## Writes user://enf_<name>.png: three_quarter, side, top, front, rear (views), clamp (a
## latched tread clamp on a Strongarm), stun (a shocked Strongarm with sparks, its plate),
## charged (Enforcer with charged rounds: arcs on the barrel).
## Run with a display: --rendering-driver opengl3 --resolution 1280x720.

var cam := Camera3D.new()
var enf: Tank
var victim: Tank
var queue: Array = [] ## [name, cam pos, look, frames to wait, setup Callable or null]
var frame := 0
var wait := 0
var cur: Array = []
var hud: Hud


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var base := Vector3(-20, 0, 100)
	enf = _tank("enforcer", 0, base, -PI * 0.5 + 0.0, GameConfig.PLAYER_NUMBERS["enforcer"])
	victim = _tank("strongarm", 1, base + Vector3(18, 0, 0), PI * 0.5, 5)
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var c := enf.global_position
	var which := (OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "views,clamp,stun,charged").split(",")
	# Enforcer faces +X here (yaw -90 deg): its front is +X, its left side is -Z... we place cameras by its basis.
	var fwd := -enf.global_basis.z
	var right := enf.global_basis.x
	if "views" in which:
		queue.append(["three_quarter", c + fwd * 8.5 - right * 6.5 + Vector3(0, 3.6, 0), c + Vector3(0, 1.2, 0) + fwd * 0.3, 8, null])
		queue.append(["side", c - right * 13.0 + Vector3(0, 1.6, 0), c + Vector3(0, 1.3, 0), 4, null])
		queue.append(["top", c + Vector3(0, 15.0, 0) + fwd * 0.01, c, 4, null])
		queue.append(["front", c + fwd * 10.0 + Vector3(0, 2.2, 0), c + Vector3(0, 1.3, 0), 4, null])
		queue.append(["rear", c - fwd * 9.0 + right * 5.0 + Vector3(0, 3.5, 0), c + Vector3(0, 1.3, 0), 4, null])
	var v := victim.global_position
	if "clamp" in which:
		queue.append(["clamp", v + Vector3(-5.0, 2.2, 5.5), v + Vector3(0, 0.8, 0), 20, _do_clamp])
	if "stun" in which:
		queue.append(["stun", v + Vector3(-6.5, 3.2, 6.5), v + Vector3(0, 1.2, 0), 14, _do_stun])
	if "charged" in which:
		queue.append(["charged", c + fwd * 7.0 - right * 5.0 + Vector3(0, 3.2, 0), c + Vector3(0, 1.8, 0) + fwd * 2.0, 14, _do_charged])
	_next()


func _tank(id: String, team: int, pos: Vector3, yaw: float, number: int) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/%s.tres" % id)
	t.team = team
	t.number_index = number
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(t)
	return t


func _do_clamp() -> void:
	var cl := TreadClamp.new()
	add_child(cl)
	cl.launch(enf, (victim.get_center() - enf.get_muzzle_position()).normalized())


func _do_stun() -> void:
	victim.clear_status()
	victim.add_shock(40.0, enf)
	victim.add_shock(40.0, enf)
	victim.add_shock(40.0, enf)


func _do_charged() -> void:
	enf.kit.passive_left = AbilityKit.CHARGED_TIME


func _next() -> void:
	if queue.is_empty():
		print("ENF SHOTS DONE")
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
	if cur[0] == "charged":
		enf.kit.passive_left = AbilityKit.CHARGED_TIME
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://enf_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()
