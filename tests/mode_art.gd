extends Node3D
## Dev: renders the garage GAME MODE card art (2026-12-08): user://mode_zone.png (the centre
## zone held by both teams), user://mode_tdm.png (a blue and a red tank trading shots),
## user://mode_online.png (wide over the arena, many tanks). Convert with tools/make_mode_art.py.
## Run with a display: --rendering-driver opengl3 --resolution 1280x720.

var cam := Camera3D.new()
var shots: Array = []
var f := 0
var props: Array = []


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	cam.fov = 50.0
	add_child(cam)
	cam.make_current()
	shots = ["zone", "tdm", "online"]
	_stage(shots[0])


func _tank(key: String, team: int, pos: Vector3, yaw: float, turret := 0.0) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/%s.tres" % key)
	t.team = team
	t.respawn_delay = 0.0
	add_child(t)
	t.process_mode = Node.PROCESS_MODE_DISABLED
	t.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	t.turret.rotation.y = turret
	props.append(t)
	return t


func _flash(t: Tank) -> void:
	var m := t.muzzle.global_transform
	var fwd := -m.basis.z.normalized()
	for spec in [[0.4, Vector3(0.45, 0.45, 1.0), Color(1.0, 0.97, 0.85)], [1.0, Vector3(0.8, 0.8, 1.6), Color(1.0, 0.7, 0.3)]]:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = spec[2]
		mi.material_override = mat
		add_child(mi)
		mi.global_transform = Transform3D(m.basis.orthonormalized().scaled_local(spec[1]), m.origin + fwd * spec[0])
		props.append(mi)


func _stage(id: String) -> void:
	for p in props:
		if is_instance_valid(p):
			p.queue_free()
	props.clear()
	f = 0
	match id:
		"zone":
			var y := StadiumMap.DECK_TOP + 0.2
			_tank("strongarm", 0, Vector3(-4, y, 3), 0.5)
			_tank("commander", 0, Vector3(5, y, 6), -0.3)
			_tank("vehement", 1, Vector3(3, y, -6), PI + 0.4)
			_tank("ghost", 1, Vector3(-7, y, -4), PI - 0.6)
			cam.look_at_from_position(Vector3(16, y + 17, 22), Vector3(0, y, 0), Vector3.UP)
		"tdm":
			var b := Vector3(-24, 0.2, 100)
			var a := _tank("hamr-9", 0, b + Vector3(-12, 0, 2), -PI * 0.5 - 0.25, 0.2)
			_tank("relentless_tank", 1, b + Vector3(12, 0, -1), PI * 0.5 - 0.2, -0.25)
			await get_tree().process_frame
			_flash(a)
			cam.look_at_from_position(b + Vector3(0, 3.5, -19), b + Vector3(0, 1.2, 0), Vector3.UP)
		"online":
			var keys := ["wasp", "pulse", "duo", "mirage", "enforcer", "ripoff", "lockdown", "hamr-9"]
			for i in keys.size():
				_tank(keys[i], i % 2, Vector3(-30 + i * 8.5, 0.2, 60 + (i % 3) * 6), PI * (i % 2))
			cam.look_at_from_position(Vector3(0, 30, 120), Vector3(0, 0, 55), Vector3.UP)


func _process(_d: float) -> void:
	if shots.is_empty():
		return
	f += 1
	if f == 10:
		get_viewport().get_texture().get_image().save_png("user://mode_%s.png" % shots[0])
		print("MODE ART ", shots[0])
		shots.pop_front()
		if shots.is_empty():
			get_tree().quit()
			return
		_stage(shots[0])
