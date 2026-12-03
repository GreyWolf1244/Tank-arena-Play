extends Node3D
## Dev: renders the empty arena from a few angles quickly (no tanks, no match).
## PNGs: user://q_0.png .. q_4.png
const VIEWS := [
	[Vector3(-100, 62, 150), Vector3(0, 0, 5)],
	[Vector3(-8, 12, 70), Vector3(4, 3, 20)],
	[Vector3(80, 20, 28), Vector3(34, 3, 62)],
	[Vector3(4, 2.4, 41), Vector3(40, 2.0, 41)],
	[Vector3(24, 3.0, 26), Vector3(24, 2.0, -10)],
	[Vector3(-78, 24, -98), Vector3(-6, 2, -12)],
	[Vector3(96, 22, -70), Vector3(10, 2, 10)],
]
var frame := 0
var view := 0
var cam := Camera3D.new()
func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	cam.far = 1500.0
	cam.fov = 70.0
	add_child(cam)
	cam.look_at_from_position(VIEWS[0][0], VIEWS[0][1], Vector3.UP)
	cam.make_current()
func _process(_d: float) -> void:
	frame += 1
	if frame % 6 == 0:
		if view == 0:
			print("PERF draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("user://q_%d.png" % view)
		view += 1
		if view >= VIEWS.size():
			print("QUICK DONE")
			get_tree().quit()
			return
		cam.look_at_from_position(VIEWS[view][0], VIEWS[view][1], Vector3.UP)
