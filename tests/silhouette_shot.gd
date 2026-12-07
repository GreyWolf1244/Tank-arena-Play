extends Node3D
## Dev: big tanks side by side on a light stage, to compare silhouettes. With a display, saves
## user://sil_side.png (orthographic profile), user://sil_front.png (orthographic head-on) and
## user://sil_34.png (perspective three-quarter). TANKS=id,id,... (default hamr-9,commander,vehement).
var frame := 0
var tanks: Array[Tank] = []
var cam: Camera3D

func _ready() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.78, 0.78, 0.76)
	g.material_override = gm
	add_child(g)
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(300, 1, 300)
	cs.shape = bx
	body.add_child(cs)
	body.position = Vector3(0, -0.5, 0)
	add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.94, 0.96)
	env.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment = env
	add_child(we)
	var ids := (OS.get_environment("TANKS") if OS.get_environment("TANKS") != "" else "hamr-9,commander,vehement").split(",")
	for i in ids.size():
		var t := Tank.new()
		t.data = load("res://data/tanks/%s.tres" % ids[i])
		t.team = 0
		t.number_index = GameConfig.PLAYER_NUMBERS.get(ids[i], 0)
		t.respawn_delay = 0.0
		# Side by side, all facing -x (left in the side view), 7 m apart.
		t.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.0, (i - (ids.size() - 1) * 0.5) * 7.0))
		add_child(t)
		t.process_mode = Node.PROCESS_MODE_DISABLED
		tanks.append(t)
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()


func _process(_d: float) -> void:
	frame += 1
	var n := tanks.size()
	if frame == 2:
		# Profile: from +z looking -z, the tanks in a row along x instead.
		for i in n:
			tanks[i].global_position = Vector3((i - (n - 1) * 0.5) * 11.0, 0.0, 0.0)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 13.0 if n <= 2 else 19.5
		cam.look_at_from_position(Vector3(0, 2.2, 40), Vector3(0, 2.2, 0), Vector3.UP)
	if frame == 6:
		_save("sil_side")
		# Head-on: rotate them to face the camera, side by side.
		for i in n:
			tanks[i].global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3((i - (n - 1) * 0.5) * 7.0, 0.0, 0.0))
		cam.size = 9.0 if n <= 2 else 11.0
		cam.look_at_from_position(Vector3(0, 2.0, -40), Vector3(0, 2.0, 0), Vector3.UP)
	if frame == 10:
		_save("sil_front")
		for i in n:
			tanks[i].global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-30)), Vector3((i - (n - 1) * 0.5) * 9.0, 0.0, 0.0))
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 40.0
		cam.look_at_from_position(Vector3(-6, 7.5, -24), Vector3(0, 1.4, 0), Vector3.UP)
	if frame == 14:
		_save("sil_34")
		get_tree().quit()


func _save(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("user://%s.png" % nm)
	print("SHOT ", nm)
