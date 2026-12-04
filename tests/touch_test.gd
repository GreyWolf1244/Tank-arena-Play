extends Node
## Dev: drives the player with fake touches and checks the touch controls work.
##   TOUCH_TEST=1 DISPLAY=:99 godot --path . --rendering-driver opengl3 --resolution 1600x720 res://tests/touch_test.tscn
## Saves touch_paused.png and touch_live.png to user://.
var t := 0.0
var m: Node
var step := 0
var start_pos := Vector3.ZERO
var start_yaw := 0.0
var shots := 0


func _ready() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	Events.shot_fired.connect(func(tk): if tk == m.player: shots += 1)


func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_window().get_final_transform() * p # events arrive in window pixels
	e.pressed = down
	Input.parse_input_event(e)


func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_window().get_final_transform() * p
	e.relative = get_window().get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)


func shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://%s.png" % name)
	print("saved ", name)


func _process(d: float) -> void:
	t += d
	var s := get_viewport().get_visible_rect().size
	if step == 0 and t > 4.0:
		shot("touch_paused")
		print("live before tap: ", GameInput.touch_live)
		touch(0, Vector2(s.x * 0.5, s.y * 0.4), true)
		touch(0, Vector2(s.x * 0.5, s.y * 0.4), false)
		step = 1
	elif step == 1 and t > 4.5:
		print("live after tap: ", GameInput.touch_live)
		start_pos = m.player.global_position
		start_yaw = m.camera.yaw
		touch(1, Vector2(200, s.y - 320), true) # stick
		drag(1, Vector2(200, s.y - 430), Vector2(0, -110)) # push forward
		touch(2, Vector2(s.x * 0.6, s.y * 0.4), true) # look
		drag(2, Vector2(s.x * 0.6 + 80, s.y * 0.4), Vector2(80, 0))
		touch(3, Vector2(s.x - 160, s.y - 170), true) # fire
		step = 2
	elif step == 2 and t > 7.0:
		shot("touch_live")
		print("moved m: %.1f  yaw change: %.2f  player shots: %d" % [m.player.global_position.distance_to(start_pos), m.camera.yaw - start_yaw, shots])
		print("intent fire=%s throttle=%.2f" % [m.player.intent.fire, m.player.intent.throttle])
		touch(4, Vector2(s.x - 345, s.y - 105), true) # sight toggle
		touch(4, Vector2(s.x - 345, s.y - 105), false)
		step = 3
	elif step == 3 and t > 8.0:
		print("zoomed: ", m.camera.zoomed)
		shot("touch_sight")
		print("TOUCH TEST DONE")
		get_tree().quit()
