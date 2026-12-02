extends Node3D
## Dev: renders the empty arena from a few angles quickly (no tanks, no match).
var frame := 0
var cam := Camera3D.new()
func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	cam.far = 1500.0
	cam.fov = 70.0
	add_child(cam)
	cam.look_at_from_position(Vector3(70, 48, 118), Vector3(0, 0, -15), Vector3.UP)
	cam.make_current()
func _process(_d: float) -> void:
	frame += 1
	if frame == 8:
		print("PERF draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("user://q_over.png")
		cam.look_at_from_position(Vector3(0, 30, 48), Vector3(0, 0, 4), Vector3.UP)
	if frame == 14:
		get_viewport().get_texture().get_image().save_png("user://q_low.png")
		cam.look_at_from_position(Vector3(22, 6, 22), Vector3(44, 2, 32), Vector3.UP)
	if frame == 20:
		get_viewport().get_texture().get_image().save_png("user://q_bridge.png")
		print("QUICK DONE")
		get_tree().quit()
