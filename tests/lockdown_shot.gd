extends Node3D
## Dev: Lockdown renders in the arena light. SHOTS=views,legs (default both). Writes
## user://lockdown_<name>.png: three_quarter (front-left, like Daniel's card), side, top, front,
## rear (views, legs folded); deployed / deployed_side (legs out, pierce round loaded), mid
## (legs half way) (legs); pierce_fire / pierce_wall (the pierce round leaving the gun and going
## through a wall at a tank behind it) (pierce). Run with a display: --rendering-driver opengl3 --resolution 1280x720.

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
	if "elev" in which: # gun at full elevation / depression, mount turned to the side (clipping check)
		queue.append(["elev_up", c - right * 15.0 + Vector3(0, 2.2, 0), c + Vector3(0, 2.0, 0), 4, _gun_pose.bind(0.0, 1.0)])
		queue.append(["elev_down", c - right * 15.0 + Vector3(0, 2.2, 0), c + Vector3(0, 2.0, 0), 4, _gun_pose.bind(0.0, -1.0)])
		queue.append(["elev_side_down", c + fwd * 12.0 - right * 5.0 + Vector3(0, 5.0, 0), c + Vector3(0, 1.8, 0), 4, _gun_pose.bind(PI * 0.5, -1.0)])
		queue.append(["elev_rear_down", c - fwd * 10.0 - right * 9.0 + Vector3(0, 4.0, 0), c + Vector3(0, 1.8, 0), 4, _gun_pose.bind(PI, -1.0)])
	if "pierce" in which:
		var side_cam := c - right * 30.0 + fwd * 15.0 + Vector3(0, 9.0, 0)
		var look := c + fwd * 15.0 + Vector3(0, 1.0, 0)
		queue.append(["pierce_fire", side_cam, look, 4, _pierce_setup])
		queue.append(["pierce_wall", side_cam, look, 4, null])
		queue.append(["pierce_hit", side_cam, look, 5, null])
	_next()


func _pierce_setup() -> void:
	_legs(1.0)
	var fwd := -g.global_basis.z
	var wall := StaticBody3D.new()
	wall.collision_layer = Tank.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(10.0, 5.0, 1.0)
	cs.shape = bs
	wall.add_child(cs)
	var wm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	wm.mesh = bm
	wm.material_override = MeshUtil.material(Color(0.55, 0.55, 0.58), 0.0, 0.8, 0.0)
	wall.add_child(wm)
	add_child(wall)
	wall.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), base + fwd * 20.0 + Vector3(0, 2.5, 0))
	var e := Tank.new()
	e.data = load("res://data/tanks/strongarm.tres")
	e.team = 1
	e.respawn_delay = 0.0
	add_child(e)
	e.global_transform = Transform3D(Basis(Vector3.UP, 0.0), base + fwd * 34.0)
	_target = e
	await get_tree().process_frame
	await get_tree().process_frame
	var s := Shell.new()
	s.setup(g, (e.get_center() - g.muzzle.global_position).normalized() * 70.0, g.data) # slowed down for the still
	s.pierce = true
	s.damage = 1000
	s.tracer_scale = 1.8
	s._color = Shell.PIERCE_COLOR
	add_child(s)
	s.global_position = g.muzzle.global_position
	g.pierce_fx()


var _target: Tank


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
	if _target != null:
		_target.global_position = base - g.global_basis.z * 34.0
	g.kit.process_mode = Node.PROCESS_MODE_DISABLED # keeps the posed legs
	wait -= 1
	if wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("user://lockdown_%s.png" % cur[0])
	print("shot ", cur[0])
	_next()


func _gun_pose(yaw: float, elev: float) -> void:
	g.process_mode = Node.PROCESS_MODE_DISABLED
	g.turret.rotation.y = yaw
	g.gun.rotation.x = deg_to_rad(g.data.gun_elevation) * elev if elev > 0.0 else -deg_to_rad(g.data.gun_depression) * -elev
