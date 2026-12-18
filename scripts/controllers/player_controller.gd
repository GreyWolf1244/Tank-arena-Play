class_name PlayerController
extends Node
## Turns keyboard and mouse into a TankIntent. Bots will fill the same intent from AI.

var tank: Tank
var camera: TankCamera
var _reversing := false ## touch drive: backing toward the stick direction


## Touch drive (Daniel, 2026-12-15): the tank goes where the stick points on screen, whatever
## way the hull faces. The stick is read relative to the camera; the hull steers its nose (or
## its tail, when the target is behind it) toward that direction. Steering saturates at
## STEER_FULL so small corrections stay gentle, and throttle holds full power until the hull is
## more than 45 degrees off, so driving and turning keeps the momentum.
const STEER_FULL := deg_to_rad(28.0)
const REVERSE_ENTER := deg_to_rad(120.0)
const REVERSE_EXIT := deg_to_rad(60.0)
const DEADZONE := 0.15

static func touch_drive(stick: Vector2, cam_yaw: float, hull_yaw: float, reversing: bool) -> Dictionary:
	var mag := minf(stick.length(), 1.0)
	if mag < DEADZONE:
		return {"throttle": 0.0, "steer": 0.0, "reversing": reversing}
	var cf := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var cr := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var want := cf * -stick.y + cr * stick.x
	var want_yaw := atan2(-want.x, -want.z)
	var err := wrapf(hull_yaw - want_yaw, -PI, PI) # > 0: target is to the right
	if reversing and absf(err) < REVERSE_EXIT:
		reversing = false
	elif not reversing and absf(err) > REVERSE_ENTER:
		reversing = true
	var e := wrapf(err + PI, -PI, PI) if reversing else err # tail error when backing
	var steer := clampf(e / STEER_FULL, -1.0, 1.0)
	var drive := clampf(remap(absf(e), deg_to_rad(45.0), deg_to_rad(90.0), 1.0, 0.2), 0.2, 1.0)
	if absf(e) > deg_to_rad(100.0):
		drive = 0.0 # far off (just switched): pivot first
	var throttle := mag * drive * (-1.0 if reversing else 1.0)
	return {"throttle": throttle, "steer": steer * (1.0 if mag > 0.4 else 0.6), "reversing": reversing}


func _ready() -> void:
	tank.set_own_view_layers()


func _physics_process(_delta: float) -> void:
	var it := tank.intent
	if not tank.alive:
		it.clear()
		camera.zoomed = false
		return
	if tank.kit != null and tank.kit.in_missile_view():
		# Steering Controlled Destruction: the tank sits still, the missile takes the input.
		it.clear()
		it.has_aim = false
		camera.zoomed = false
		return
	var active := camera.is_input_active()
	if GameInput.touch_mode:
		if active:
			var d := touch_drive(GameInput.touch_move, camera.yaw, tank._yaw, _reversing)
			it.throttle = d.throttle
			it.steer = d.steer
			_reversing = d.reversing
		else:
			it.throttle = 0.0
			it.steer = 0.0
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
