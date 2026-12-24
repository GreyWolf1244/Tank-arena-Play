extends Node3D
## Dev: arena-only render cost. Builds the arena, renders from a few fixed cameras and prints
## frames per second, draw calls, objects and primitives for each, plus build/nav time.
##   DISPLAY=:99 GODOT --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/map_perf.tscn
var cam: Camera3D
var arena: Arena

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	arena = GameConfig.make_arena(OS.get_environment("MAP"))
	add_child(arena)
	print("BUILD_MS ", Time.get_ticks_msec() - t0)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 2000.0
	add_child(cam)
	cam.make_current()
	var h := Arena.DEFAULT_SIZE * 0.5
	var shots := {
		"overview": [Vector3(-h * 0.9, h * 0.55, -h * 1.05), Vector3(0, 0, 0)],
		"spawn_blue": [Vector3(0, 3.5, StadiumMap.HOME_Z + 8.0), Vector3(0, 1, 0)],
		"centre": [Vector3(20, 3.5, 30), Vector3(-20, 1, -40)],
	}
	var total := 0.0
	for k in shots:
		cam.look_at_from_position(shots[k][0], shots[k][1], Vector3.UP)
		for i in 10:
			await get_tree().process_frame
		var t1 := Time.get_ticks_usec()
		var n := 30
		for i in n:
			await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t1) / 1000.0 / n
		total += ms
		print("SHOT %s frame=%.1fms fps=%.1f draws=%d objs=%d prims=%dk" % [k, ms, 1000.0 / ms,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	print("PERF_AVG frame=%.1fms nodes=%d" % [total / shots.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	get_tree().quit()
