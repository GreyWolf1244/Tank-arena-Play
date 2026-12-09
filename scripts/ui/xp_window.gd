class_name XpWindow
extends PanelContainer
## Post-match XP window on the left of the garage (Daniel, 2026-12-09): after every finished
## match (win, loss or draw; offline or online), never on first boot. Slides in, then a bar
## fills from the XP before the match to the XP after it toward the current research target,
## with the numbers counting up. At the cost it turns green: "READY TO UNLOCK - open
## Progression". Hides itself after a few seconds (not while the pointer is on it); a click
## opens the Progression page, the x just closes it. Built from Progression.take_match_window().

signal open_progression
signal closed

const CYAN := Color(0.3, 0.9, 1.0)
const READY := Color(0.45, 1.0, 0.55)
const GOLD := Color(1.0, 0.84, 0.32)
const DELAY := 1.2 ## the loading screen slides off first
const SLIDE := 0.35
const FILL_AT := 0.55 ## after the slide-in
const FILL := 1.7
const HOLD := 4.5 ## after the fill (longer when a tank is ready)
const HOLD_READY := 7.5
const TICK := preload("res://audio/ui_type_tick.ogg")
## Tests and stills: time runs this much faster.
static var speed := 1.0

var r: Dictionary
var t := 0.0
var _from := 0.0 ## bar values 0..1
var _to := 0.0
var _x0 := 0
var _x1 := 0
var _cost := 0
var _bar: Control
var _xp_label: Label
var _ready_label: Label
var _hover := false
var _done := false
var _ready_shown := false
var _tick: AudioStreamPlayer
var _last_n := -1
var _home := Vector2.ZERO
var _fill_k := 0.0


func _init(p_result: Dictionary) -> void:
	r = p_result
	name = "XpWindow"
	t = -DELAY
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(440, 0)
	z_index = 20
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.05, 0.09, 0.94)
	box.border_color = CYAN.darkened(0.3)
	box.set_border_width_all(2)
	box.border_width_left = 5
	box.set_corner_radius_all(10)
	box.content_margin_left = 18
	box.content_margin_right = 12
	box.content_margin_top = 10
	box.content_margin_bottom = 14
	add_theme_stylebox_override("panel", box)
	modulate.a = 0.0
	_build()


func _build() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var h := Label.new()
	h.text = "MATCH XP"
	h.add_theme_font_size_override("font_size", 15)
	h.add_theme_color_override("font_color", CYAN)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(h)
	var gain := Label.new()
	gain.name = "Gain"
	gain.text = "+%s XP" % Credits.fmt(int(r.get("total", 0)))
	gain.add_theme_font_size_override("font_size", 28)
	gain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(gain)
	var x := Button.new()
	x.name = "Close"
	x.text = "×"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(44, 44)
	x.add_theme_font_size_override("font_size", 26)
	x.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	x.add_theme_color_override("font_hover_color", Color.WHITE)
	x.tooltip_text = "Close"
	x.pressed.connect(dismiss)
	top.add_child(x)
	var tgt := String(r.get("target", ""))
	if tgt != "":
		var nr := HBoxContainer.new()
		nr.add_theme_constant_override("separation", 8)
		nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nr)
		var tier := Progression.tier_of(tgt)
		var bd := TextureRect.new()
		bd.texture = Tiers.badge(tier)
		bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bd.custom_minimum_size = Vector2(28, 28)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nr.add_child(bd)
		var nl := Label.new()
		nl.text = Progression.display(tgt)
		nl.add_theme_font_size_override("font_size", 22)
		nl.add_theme_color_override("font_color", Tiers.color(tier).lerp(Color.WHITE, 0.4))
		nr.add_child(nl)
		var rl := Label.new()
		rl.text = "RESEARCH"
		rl.add_theme_font_size_override("font_size", 13)
		rl.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nr.add_child(rl)
		_cost = maxi(int(r.get("cost", 1)), 1)
		_x0 = int(r.get("xp_before", 0))
		_x1 = int(r.get("xp", 0))
		_from = clampf(float(_x0) / _cost, 0.0, 1.0)
		_to = clampf(float(_x1) / _cost, 0.0, 1.0)
		_bar = Control.new()
		_bar.name = "Bar"
		_bar.custom_minimum_size = Vector2(0, 20)
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.draw.connect(_draw_bar)
		v.add_child(_bar)
		var br := HBoxContainer.new()
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(br)
		_xp_label = Label.new()
		_xp_label.name = "XP"
		_xp_label.add_theme_font_size_override("font_size", 16)
		_xp_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		_xp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(_xp_label)
		var hint := Label.new()
		hint.text = "OPEN PROGRESSION  ›"
		hint.add_theme_font_size_override("font_size", 13)
		hint.add_theme_color_override("font_color", Color(CYAN.r, CYAN.g, CYAN.b, 0.7))
		br.add_child(hint)
		_ready_label = Label.new()
		_ready_label.name = "Ready"
		_ready_label.text = "READY TO UNLOCK  —  open Progression"
		_ready_label.add_theme_font_size_override("font_size", 19)
		_ready_label.add_theme_color_override("font_color", READY)
		_ready_label.visible = false
		v.add_child(_ready_label)
		_set_xp(_x0)
	else:
		var msg := Label.new()
		msg.name = "Msg"
		msg.add_theme_font_size_override("font_size", 17)
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.custom_minimum_size = Vector2(390, 0)
		if bool(r.get("offer_pending", false)):
			msg.text = "XP banked. CHOOSE YOUR NEXT TANK in Progression and it goes into it."
			msg.add_theme_color_override("font_color", CYAN)
		elif int(r.get("converted", 0)) > 0:
			msg.text = "Nothing left to research: +%s GSL CREDITS" % Credits.fmt(int(r.converted))
			msg.add_theme_color_override("font_color", GOLD)
		else:
			msg.text = "Every tank is unlocked."
			msg.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		v.add_child(msg)
	_tick = AudioStreamPlayer.new()
	_tick.stream = TICK
	_tick.volume_db = -18.0
	_tick.max_polyphony = 3
	add_child(_tick)


func _ready() -> void:
	_home = position


func is_ready_shown() -> bool:
	return _ready_shown


## 0..1 of the bar right now.
func bar_value() -> float:
	return lerpf(_from, _to, _fill_k)


func _set_xp(n: int) -> void:
	if _xp_label != null:
		_xp_label.text = "%s / %s XP" % [Credits.fmt(n), Credits.fmt(_cost)]


func _draw_bar() -> void:
	var w := _bar.size.x
	var hgt := _bar.size.y
	var rr := Rect2(0, 0, w, hgt)
	_bar.draw_rect(rr, Color(1, 1, 1, 0.1))
	var cur := bar_value()
	var full := cur >= 0.999 and _ready_shown
	var gcol := READY if full else CYAN
	_bar.draw_rect(Rect2(0, 0, w * cur, hgt), gcol)
	_bar.draw_rect(Rect2(0, 0, w * _from, hgt), Color(0.5, 0.58, 0.68) if not full else READY.darkened(0.25)) # before this match
	if cur > _from + 0.002 and cur < 0.999:
		_bar.draw_rect(Rect2(w * cur - 3.0, -2.0, 4.0, hgt + 4.0), Color(0.85, 1.0, 1.0)) # leading edge
	if full:
		var p := 0.5 + 0.5 * sin(t * 6.0)
		_bar.draw_rect(rr.grow(2.0 + 2.0 * p), Color(READY.r, READY.g, READY.b, 0.35 + 0.3 * p), false, 2.0)


func _process(delta: float) -> void:
	t += delta * speed
	if t < 0.0:
		return
	# Slide in from the left.
	var s := clampf(t / SLIDE, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - s, 3.0)
	position.x = _home.x - 60.0 * (1.0 - e)
	if not _done:
		modulate.a = e
	if _bar != null:
		var k := clampf((t - FILL_AT) / FILL, 0.0, 1.0)
		_fill_k = 1.0 - pow(1.0 - k, 2.4)
		var n := int(round(lerpf(_x0, _x1, _fill_k)))
		if n != _last_n:
			if _last_n >= 0 and k < 1.0 and (n / 25) != (_last_n / 25):
				_tick.pitch_scale = 0.9 + 0.5 * k
				_tick.play()
			_last_n = n
			_set_xp(n)
		if not _ready_shown and k >= 1.0 and bool(r.get("ready", false)):
			_ready_shown = true
			_ready_label.visible = true
		if _ready_shown:
			_ready_label.modulate.a = 0.7 + 0.3 * sin(t * 6.0)
		_bar.queue_redraw()
	var hold := (HOLD_READY if bool(r.get("ready", false)) else HOLD) + FILL_AT + FILL
	if _hover:
		t = minf(t, hold - 0.5)
	if t > hold and not _done:
		_done = true
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		tw.tween_callback(_finish)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		_hover = true
	elif what == NOTIFICATION_MOUSE_EXIT:
		_hover = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		accept_event()
		open_progression.emit()
		dismiss()


## Closes it now (x, a click, or the garage opening a page).
func dismiss() -> void:
	if _done and not is_queued_for_deletion():
		_finish()
		return
	_done = true
	_finish()


func _finish() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()
