extends Node
## Dev tool: runs the practice range and saves screenshots (third person, then gunner sight).
##   godot --path . --rendering-driver opengl3 res://tests/screenshot.tscn

var frame := 0
var main: Node


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	frame += 1
	var cam: TankCamera = main.camera
	if frame == 5:
		cam.yaw = deg_to_rad(10)
		cam.pitch = -0.12
		main.player.kit.charge = 0.65
	if frame == 60:
		print("PERF draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			" primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		_shot("user://shot_third_person.png")
		Input.action_press("fire")
	if frame == 66:
		Input.action_release("fire")
		_shot("user://shot_firing.png")
	if frame == 75:
		Input.action_press("zoom")
		cam.yaw = deg_to_rad(18)
		cam.pitch = -0.03
	if frame == 140:
		_shot("user://shot_sight.png")
	if frame == 145:
		Input.action_release("zoom")
	if frame == 150:
		var over := Camera3D.new()
		over.far = 1500.0
		over.fov = 70.0
		add_child(over)
		over.look_at_from_position(Vector3(70, 48, 118), Vector3(0, 0, -15), Vector3.UP)
		over.make_current()
		cam.process_mode = Node.PROCESS_MODE_DISABLED
		main.hud.visible = false
	if frame == 158:
		print("PERF overview draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		_shot("user://shot_overview.png")
	if frame == 160:
		get_tree().quit()


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
