extends Node3D
## Dev: showcase renders of the tank model in the arena (blue and red).
## PNGs: user://tank_0.png ..
var frame := 0
var view := 0
var cam := Camera3D.new()
var views: Array = []
func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var tank_id := OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "strongarm"
	var data: TankData = load("res://data/tanks/%s.tres" % tank_id)
	var base := Vector3(0, 0, 96)
	for i in 2:
		var t := Tank.new()
		t.data = data
		t.team = i
		t.number_index = GameConfig.PLAYER_NUMBERS.get(tank_id, 0) if i == 0 else 5
		t.respawn_delay = 0.0
		t.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-35.0 if i == 0 else 200.0)), base + Vector3(-5 + i * 14, 0.0, 0))
		add_child(t)
		if i == 0:
			t.turret.rotation.y = deg_to_rad(12)
			if tank_id == "wasp":
				var d := Drone.new()
				d.owner_tank = t
				add_child(d)
				d.global_position = base + Vector3(-1, 4.2, -5)
				d.set_physics_process(false)
	var p := base + Vector3(-5, 0, 0)
	views = [
		[p + Vector3(-9.0, 1.9, -5.2), p + Vector3(-0.6, 1.3, -0.6)],
		[p + Vector3(9.5, 2.2, 2.5), p + Vector3(0, 1.3, 0)],
		[p + Vector3(-2.5, 1.6, -9.0), p + Vector3(0, 1.3, 0)],
		[p + Vector3(-4.0, 6.5, 6.5), p + Vector3(0, 1.2, 0)],
		[base + Vector3(9, 2.4, -7.5), base + Vector3(9, 1.3, 0)],
		[p + Vector3(-3.2, 1.0, -3.6), p + Vector3(-1.6, 0.8, -2.0)],
	]
	cam.fov = 50.0
	add_child(cam)
	cam.look_at_from_position(views[0][0], views[0][1], Vector3.UP)
	cam.make_current()
func _process(_d: float) -> void:
	frame += 1
	if frame % 6 == 0:
		get_viewport().get_texture().get_image().save_png("user://tank_%d.png" % view)
		view += 1
		if view >= views.size():
			print("TANK SHOTS DONE")
			get_tree().quit()
			return
		cam.look_at_from_position(views[view][0], views[view][1], Vector3.UP)
