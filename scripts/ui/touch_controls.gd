class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets (Android build, and the web build on a phone).
## Left side: a floating stick drives the hull. Right side: drag anywhere to aim, plus
## FIRE (hold, and drag it to aim while firing), SIGHT (toggle), POWER (Power Play) and
## ZOOM (cycles sight zoom, or camera distance outside the sight). II pauses, MENU leaves.
## Everything is read by PlayerController and TankCamera through GameInput.

const STICK_RADIUS := 110.0
const DEADZONE := 0.18
const LOOK_SENS := 0.0045
const CAM_DISTANCES: Array[float] = [8.0, 11.0, 15.0]

var tank: Tank
var camera: TankCamera
var game: MatchState
var main: Node

var _canvas: Control
var _font: Font
var _touches := {} ## touch index -> role: "stick", "look", "fire" or a button name
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _cam_step := 1


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


## Button name -> [centre, radius] for the current screen size.
func _buttons() -> Dictionary:
	var s := _size()
	var b := {}
	if GameInput.touch_live:
		b["fire"] = [Vector2(s.x - 160, s.y - 170), 92.0]
		b["sight"] = [Vector2(s.x - 345, s.y - 105), 60.0]
		b["power"] = [Vector2(s.x - 320, s.y - 285), 60.0]
		b["zoom"] = [Vector2(s.x - 150, s.y - 370), 46.0]
		b["pause"] = [Vector2(s.x - 70, 150), 38.0]
	else:
		b["menu"] = [Vector2(s.x / 2.0, s.y - 70), 50.0]
	return b


func _hit_button(p: Vector2) -> String:
	var b := _buttons()
	for name: String in b:
		if p.distance_to(b[name][0]) <= b[name][1] * 1.15:
			return name
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_down(event.index, event.position)
		else:
			_on_up(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)
		get_viewport().set_input_as_handled()


func _on_down(i: int, p: Vector2) -> void:
	if game != null and game.over:
		return
	if SettingsPanel.is_open():
		return # the SETTINGS overlay takes the tap (as the emulated mouse click)
	var btn := _hit_button(p)
	if not GameInput.touch_live:
		var hud: Variant = main.get("hud") if main != null else null
		if hud is Hud and (hud as Hud).settings_hit(p):
			return # the SETTINGS button opens the overlay instead of deploying
		if btn == "menu":
			if main and main.has_method("back_to_menu"):
				main.back_to_menu()
			return
		GameInput.touch_live = true # tap anywhere to deploy
		_touches.clear()
		return
	if btn != "":
		_touches[i] = btn
		match btn:
			"fire":
				GameInput.touch_fire = true
			"sight":
				GameInput.touch_zoom = not GameInput.touch_zoom
			"power":
				GameInput.touch_ability = true
			"zoom":
				_cycle_zoom()
			"pause":
				_release_all()
				GameInput.touch_live = false
		return
	if p.x < _size().x * 0.42 and not _touches.values().has("stick"):
		_touches[i] = "stick"
		_stick_origin = p
		_stick_pos = p
	else:
		_touches[i] = "look"


func _on_up(i: int) -> void:
	var role: String = _touches.get(i, "")
	_touches.erase(i)
	if role == "stick":
		GameInput.touch_move = Vector2.ZERO
	elif role == "fire":
		GameInput.touch_fire = false


func _on_drag(i: int, p: Vector2, rel: Vector2) -> void:
	var role: String = _touches.get(i, "")
	if role == "stick":
		var off := (p - _stick_origin).limit_length(STICK_RADIUS)
		_stick_pos = _stick_origin + off
		var v := off / STICK_RADIUS
		v.x = 0.0 if absf(v.x) < DEADZONE else signf(v.x) * inverse_lerp(DEADZONE, 1.0, absf(v.x))
		v.y = 0.0 if absf(v.y) < DEADZONE else signf(v.y) * inverse_lerp(DEADZONE, 1.0, absf(v.y))
		GameInput.touch_move = v
	elif (role == "look" or role == "fire") and tank != null and tank.kit != null and tank.kit.in_missile_view():
		GameInput.touch_look += rel # the guided missile steers from the drag
	elif (role == "look" or role == "fire") and camera != null:
		var s := LOOK_SENS
		if camera.zoomed:
			s *= TankCamera.SCOPE_FOVS[camera.scope_zoom] / TankCamera.TP_FOV * 1.4
		camera.yaw -= rel.x * s
		camera.pitch -= rel.y * s


func _cycle_zoom() -> void:
	if camera == null:
		return
	if camera.zoomed:
		camera.scope_zoom = (camera.scope_zoom + 1) % TankCamera.SCOPE_FOVS.size()
	else:
		_cam_step = (_cam_step + 1) % CAM_DISTANCES.size()
		camera.distance = CAM_DISTANCES[_cam_step]


func _release_all() -> void:
	_touches.clear()
	GameInput.touch_move = Vector2.ZERO
	GameInput.touch_fire = false
	GameInput.touch_zoom = false


func _process(_delta: float) -> void:
	if tank != null and not tank.alive:
		GameInput.touch_zoom = false
	_canvas.queue_redraw()


func _on_draw() -> void:
	if game != null and game.over:
		return
	var s := _size()
	if GameInput.touch_live:
		# Stick: faint resting ring, or the live stick under the thumb.
		var held := _touches.values().has("stick")
		var base := _stick_origin if held else Vector2(s.x * 0.12, s.y - 320)
		var knob := _stick_pos if held else base
		_canvas.draw_circle(base, STICK_RADIUS, Color(1, 1, 1, 0.10 if held else 0.06))
		_canvas.draw_arc(base, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.35 if held else 0.18), 3.0, true)
		_canvas.draw_circle(knob, 44.0, Color(1, 1, 1, 0.45 if held else 0.2))
		if not held:
			_label(base + Vector2(0, STICK_RADIUS + 26), "DRIVE", 16, Color(1, 1, 1, 0.35))
	var b := _buttons()
	for name: String in b:
		var c: Vector2 = b[name][0]
		var r: float = b[name][1]
		var on := _touches.values().has(name) or (name == "sight" and GameInput.touch_zoom)
		var col := Color(0.35, 0.85, 1.0)
		var text := name.to_upper()
		match name:
			"fire":
				col = Color(1.0, 0.35, 0.25)
			"power":
				var ready := tank != null and tank.kit != null and tank.kit.is_ready()
				col = Color(1.0, 0.85, 0.2) if ready else Color(0.6, 0.6, 0.6)
				if tank != null and tank.kit != null and not ready:
					_canvas.draw_arc(c, r + 6, -PI / 2, -PI / 2 + TAU * tank.kit.charge, 40, Color(1.0, 0.85, 0.2, 0.8), 5.0, true)
			"pause":
				text = "II"
			"menu":
				col = Color(1, 1, 1)
		_canvas.draw_circle(c, r, Color(col.r, col.g, col.b, 0.45 if on else 0.2))
		_canvas.draw_arc(c, r, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.9), 3.0, true)
		_label(c + Vector2(0, 7), text, 22 if r > 50 else 18, Color(1, 1, 1, 0.95))


func _label(pos: Vector2, text: String, size: int, col: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w / 2.0, 0)
	_canvas.draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.7))
	_canvas.draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
