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
	if frame == 60:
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
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if frame == 150:
		_shot("user://shot_menu.png")
		get_tree().quit()


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
