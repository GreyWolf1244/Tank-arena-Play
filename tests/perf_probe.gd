extends Node
## Dev: runs a real match (main.tscn, TDM) and prints per-second performance numbers:
## fps, script time per frame (process + physics), draw calls, objects, nodes.
##   DISPLAY=:99 godot --path . --rendering-driver opengl3 res://tests/perf_probe.tscn
##   (or --headless for script cost only). PERF_TIME=seconds (default 40).
var _t := 0.0
var _acc := {"proc": 0.0, "phys": 0.0, "frames": 0}
var _len := 40.0
var _sum := {"proc": 0.0, "phys": 0.0, "n": 0}

func _ready() -> void:
	if OS.get_environment("PERF_TIME") != "":
		_len = float(OS.get_environment("PERF_TIME"))
	GameConfig.mode = GameConfig.MODE_TDM
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# Let the player drive itself so the camera moves through the map like a real game.
	await get_tree().process_frame
	var you: Tank = main.player
	for c in you.get_children():
		if c is PlayerController:
			c.queue_free()
	var bc := BotController.new()
	bc.tank = you
	bc.arena = main.arena
	bc.game = main.game
	bc.personality = "capture"
	if OS.get_environment("HIDE") == "hud":
		main.hud.visible = false
	if OS.get_environment("HIDE") == "tanks":
		for t in get_tree().get_nodes_in_group("tanks"):
			t.visible = false
	if OS.get_environment("HIDE") == "arena":
		for c in main.arena.get_children():
			if c is VisualInstance3D or c is StaticBody3D: c.visible = false
	var cnt := 0
	for c in _all(main.player): if c is GeometryInstance3D: cnt += 1
	print("tank geoms: ", cnt)
	you.add_child(bc)

func _process(delta: float) -> void:
	_t += delta
	_acc.proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_acc.phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_acc.frames += 1
	if int(_t) != int(_t - delta):
		var f: int = maxi(_acc.frames, 1)
		var p: float = _acc.proc / f
		var ph: float = _acc.phys / f
		print("t=%2ds fps=%3d proc=%.2fms phys=%.2fms draws=%d objs=%d prims=%dk nodes=%d" % [
			int(_t), Engine.get_frames_per_second(), p, ph,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		if _t > 3.0:
			_sum.proc += p
			_sum.phys += ph
			_sum.n += 1
		_acc = {"proc": 0.0, "phys": 0.0, "frames": 0}
	if _t >= _len:
		print("PERF AVG proc=%.2fms phys=%.2fms" % [_sum.proc / maxi(_sum.n, 1), _sum.phys / maxi(_sum.n, 1)])
		get_tree().quit()

func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
