extends Node3D
## Dev: Power Play activation effects. With a display, saves user://pp_<frame>.png for the
## Duo's flare salvo (TANK=<id> for another tank). Headless just checks it runs.
var frame := 0
var tank: Tank
var cam: Camera3D

func _ready() -> void:
	# Light stage (the full arena is too slow under llvmpipe): ground, sun and a sky.
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	g.mesh = pm
	g.position = Vector3(-30, 0, 100)
	add_child(g)
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(300, 1, 300)
	cs.shape = bx
	body.add_child(cs)
	body.position = Vector3(-30, -0.5, 100)
	add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.9)
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment = env
	add_child(we)
	var id := OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "duo"
	tank = Tank.new()
	tank.data = load("res://data/tanks/%s.tres" % id)
	tank.team = 0
	tank.respawn_delay = 0.0
	tank.transform = Transform3D(Basis(), Vector3(-30, 0.2, 100))
	add_child(tank)
	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	cam.look_at_from_position(Vector3(-6, 6, 122), Vector3(-30, 14, 100), Vector3.UP)

func _process(_d: float) -> void:
	frame += 1
	if frame == 19 and OS.get_environment("TANK") != "":
		var tp := tank.global_position
		print("tank at ", tp)
		cam.look_at_from_position(tp + Vector3(10, 7, 12), tp + Vector3(0, 1.5, 0), Vector3.UP)
	if frame == 20:
		PowerPlayFx.activate(tank, tank.kit.id if tank.kit else "duo")
		print("PP FX fired")
	if frame in ([22, 25, 28, 34] if OS.get_environment("TANK") != "" else [24, 45, 80, 140, 200]) and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("user://pp_%d.png" % frame)
		print("SHOT ", frame)
	if frame == 210:
		print("PP TEST DONE")
		get_tree().quit()
