class_name PlayerController
extends Node
## Turns keyboard and mouse into a TankIntent. Bots will fill the same intent from AI.

var tank: Tank
var camera: TankCamera


func _ready() -> void:
	tank.set_own_view_layers()


func _physics_process(_delta: float) -> void:
	var it := tank.intent
	if not tank.alive:
		it.clear()
		camera.zoomed = false
		return
	if tank.kit != null and tank.kit.is_guiding():
		# Steering Controlled Destruction: the tank sits still, the missile takes the input.
		it.clear()
		it.has_aim = false
		camera.zoomed = false
		return
	var active := camera.is_input_active()
	if GameInput.touch_mode:
		it.throttle = -GameInput.touch_move.y if active else 0.0
		it.steer = GameInput.touch_move.x if active else 0.0
		it.fire = active and GameInput.touch_fire
		it.zoom = active and GameInput.touch_zoom
		it.ability = active and GameInput.touch_ability
		GameInput.touch_ability = false
		camera.zoomed = it.zoom
		it.aim_point = camera.aim_point
		it.has_aim = true
		return
	it.throttle = Input.get_axis("move_back", "move_forward") if active else 0.0
	it.steer = Input.get_axis("turn_left", "turn_right") if active else 0.0
	it.fire = active and Input.is_action_pressed("fire")
	it.zoom = active and Input.is_action_pressed("zoom")
	it.ability = active and Input.is_action_just_pressed("ability")
	camera.zoomed = it.zoom
	it.aim_point = camera.aim_point
	it.has_aim = true
