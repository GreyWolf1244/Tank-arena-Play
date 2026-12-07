class_name QuoteBubble
extends Node3D
## Garage idle quote: after a while with no clicks/keys/taps, a holo speech bubble (Daniel's
## textures/ui/quote_bubble.png) flickers in above the tank on the pad, types out the selected
## tank's quote (TankData.quote) letter by letter, holds, then flickers away.
##
## The bubble is a 2D NinePatchRect + Label drawn in a SubViewport and shown on a Sprite3D that
## sits in the garage's world frame (not a billboard), so as the camera circles the pad it turns
## in perspective together with the tank. It is aimed at where the camera will be halfway through
## its life, so over its ~10 s it sweeps from about -20 to +20 degrees and never goes edge-on.
## The nine-patch keeps a fixed width; only its plain middle band stretches in height, so the
## quote marks, corner cuts and the tail never stretch.
##
## Test hooks: QUOTE_T=<s> shows the bubble frozen that many seconds into its life;
## QUOTE_IDLE=<s> sets the idle wait (default random 12-18 s).

signal shown

const TEX := preload("res://textures/ui/quote_bubble.png")
const TICK := preload("res://audio/ui_type_tick.ogg")

## Texture layout (880 x 403 px): nine-patch margins and the text box inside it.
const W := 880
const M_LEFT := 340   ## includes the tail
const M_RIGHT := 145  ## includes the closing quote marks
const M_TOP := 125    ## includes the opening quote marks
const M_BOTTOM := 183 ## includes the closing quote marks and the tail
const MIN_H := M_TOP + M_BOTTOM
const TEXT_X := 178
const TEXT_W := 556
const TEXT_TOP := 52
const TEXT_BOTTOM_PAD := 106 ## from the texture's bottom edge to the text's last line
const TAIL_TIP := Vector2(200, 27) ## x from the left, y up from the bottom edge
const FONT_SIZE := 42

const WORLD_W := 5.6 ## bubble width in metres
const TIP_HEIGHT := 0.15 ## tail tip this far above the top of the tank (capped at TIP_MAX)
const TIP_MAX := 3.1
const TIP_X := -1.0 ## tail tip this far left of the tank's centre (bubble's own x), so the bubble sits over the tank

## Timeline (seconds)
const T_IN := 0.55
const CHAR_DT := 0.045
const HOLD := 3.2
const T_OUT := 0.45

var garage: Garage
var quote := ""
var _vp: SubViewport
var _patch: NinePatchRect
var _label: Label
var _sprite: Sprite3D
var _tick: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _idle := 0.0
var _wait := 15.0
var _active := false
var _t := 0.0
var _type_end := 0.0
var _life := 0.0
var _char_times: PackedFloat32Array = []
var _last_chars := 0
var _frozen := -1.0


func _ready() -> void:
	_rng.randomize()
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.size = Vector2i(W, TEX.get_height())
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_patch = NinePatchRect.new()
	_patch.texture = TEX
	_patch.patch_margin_left = M_LEFT
	_patch.patch_margin_right = M_RIGHT
	_patch.patch_margin_top = M_TOP
	_patch.patch_margin_bottom = M_BOTTOM
	_vp.add_child(_patch)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(0.86, 0.97, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0.1, 0.6, 1.0, 0.55))
	_label.add_theme_constant_override("shadow_offset_x", 0)
	_label.add_theme_constant_override("shadow_offset_y", 0)
	_label.add_theme_constant_override("shadow_outline_size", 10)
	_label.add_theme_constant_override("line_spacing", 2)
	_patch.add_child(_label)
	_sprite = Sprite3D.new()
	_sprite.texture = _vp.get_texture()
	_sprite.pixel_size = WORLD_W / W
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.render_priority = 2
	_sprite.visible = false
	add_child(_sprite)
	_tick = AudioStreamPlayer.new()
	_tick.stream = TICK
	_tick.volume_db = -20.0
	_tick.max_polyphony = 3
	add_child(_tick)
	_new_wait()
	if OS.get_environment("QUOTE_T") != "":
		_frozen = float(OS.get_environment("QUOTE_T"))


func _new_wait() -> void:
	_wait = float(OS.get_environment("QUOTE_IDLE")) if OS.get_environment("QUOTE_IDLE") != "" \
		else _rng.randf_range(12.0, 18.0)
	_idle = 0.0


## The garage calls this whenever the tank on the pad changes: any bubble goes away at once.
func set_quote(text: String) -> void:
	quote = text
	cancel()


func cancel() -> void:
	_active = false
	_sprite.visible = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_new_wait()


func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if press:
		if _active and _frozen < 0.0:
			_flicker_out_now()
		else:
			_new_wait()


func _flicker_out_now() -> void:
	# A short flicker out instead of a hard cut, from wherever it was.
	if _t < _life - T_OUT:
		_t = _life - T_OUT
	_new_wait()


func _process(delta: float) -> void:
	if not _active:
		if quote == "" or garage == null or garage.tank == null:
			return
		_idle += delta
		if _idle >= _wait or _frozen >= 0.0:
			_start()
		return
	if _frozen >= 0.0:
		_t = _frozen
	else:
		_t += delta
	if _t >= _life:
		cancel()
		return
	_apply()


func _start() -> void:
	var tank := garage.tank
	_label.text = quote
	var font := _label.get_theme_font("font")
	var text_h := font.get_multiline_string_size(quote, HORIZONTAL_ALIGNMENT_LEFT, TEXT_W, FONT_SIZE,
		-1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var lines := maxf(1.0, roundf(text_h / font.get_height(FONT_SIZE)))
	text_h += 2.0 * (lines - 1.0) # the label's line_spacing
	text_h = maxf(text_h, float(FONT_SIZE))
	# Height: the default texture holds the text box between TEXT_TOP and H - TEXT_BOTTOM_PAD;
	# grow or shrink only the middle band (never below the two fixed margins).
	var h := int(maxf(MIN_H, ceilf(TEXT_TOP + text_h + TEXT_BOTTOM_PAD + 6.0)))
	_vp.size = Vector2i(W, h)
	_patch.size = Vector2(W, h)
	_label.position = Vector2(TEXT_X, TEXT_TOP + maxf(0.0, (h - TEXT_TOP - TEXT_BOTTOM_PAD - text_h) * 0.5))
	_label.size = Vector2(TEXT_W, text_h + 4.0)
	_label.visible_characters = 0
	# Per-character reveal times, with small pauses after punctuation.
	_char_times.clear()
	var t := T_IN + 0.15
	for i in quote.length():
		_char_times.append(t)
		var ch := quote[i]
		t += CHAR_DT
		if ch in ".!?…":
			t += 0.16
		elif ch in ",-:":
			t += 0.08
	_type_end = t
	_life = _type_end + HOLD + T_OUT
	_last_chars = 0
	# Place: tail tip just above the tank's top, bubble to the tip's right; aimed at the camera's
	# mid-life position so it turns through the view like the tank does.
	var top := 2.4
	var ab := _tank_aabb(tank)
	if ab.size != Vector3.ZERO:
		top = ab.end.y
	var ps := WORLD_W / W
	var yaw := garage._angle + Garage.ORBIT_SPEED * minf(_life, 12.0) * 0.5
	if OS.get_environment("QUOTE_YAW") != "": # test: turn the bubble (and so the pad's frame) further
		yaw += deg_to_rad(float(OS.get_environment("QUOTE_YAW")))
	var basis := Basis(Vector3.UP, yaw)
	var tip := basis * Vector3(TIP_X, 0.0, 0.0) + Vector3(0.0, minf(top + TIP_HEIGHT, TIP_MAX), 0.0)
	var centre_local := Vector3((W * 0.5 - TAIL_TIP.x) * ps, (h * 0.5 - TAIL_TIP.y) * ps, 0.0)
	_sprite.global_transform = Transform3D(basis, tip + basis * centre_local)
	_sprite.visible = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_active = true
	_t = 0.0
	if _frozen >= 0.0: # test: put the camera where it would be that far into the bubble's life
		garage._angle += Garage.ORBIT_SPEED * _frozen
		garage._update_camera(0.0)
	_apply()
	shown.emit()


func _tank_aabb(tank: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in tank.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible or m.mesh == null:
			continue
		var b: AABB = m.global_transform * m.get_aabb()
		if b.size.length() > 30.0:
			continue
		out = b if first else out.merge(b)
		first = false
	return out


func _apply() -> void:
	# Typing.
	var n := 0
	while n < _char_times.size() and _char_times[n] <= _t:
		n += 1
	if n != _last_chars:
		_label.visible_characters = n
		if n > _last_chars and _frozen < 0.0 and quote[n - 1] != " " and n % 2 == 0:
			_tick.pitch_scale = _rng.randf_range(0.9, 1.15)
			_tick.play()
		_last_chars = n
	# Hologram flicker: stuttering on/off that settles in, a faint shimmer while it holds, and the
	# reverse on the way out, with a little vertical squash at the edges.
	var a := 1.0
	var sy := 1.0
	var out_t := _life - T_OUT
	if _t < T_IN:
		var p := _t / T_IN
		a = _flick(p, _t)
		sy = lerpf(0.82, 1.0, smoothstep(0.0, 1.0, p))
	elif _t > out_t:
		var p := 1.0 - (_t - out_t) / T_OUT
		a = _flick(p, _t + 7.3)
		sy = lerpf(1.08, 1.0, p)
	else:
		var n2 := sin(_t * 23.0) * sin(_t * 7.1 + 1.3)
		a = 0.93 + 0.07 * n2
		if fmod(_t * 1.7, 3.1) < 0.06:
			a = 0.55
	_sprite.modulate = Color(1, 1, 1, a)
	_sprite.scale = Vector3(1.0, sy, 1.0)


## On/off stutter that is mostly off at p 0 and steady on at p 1 (deterministic in t).
func _flick(p: float, t: float) -> float:
	var slot := floorf(t * 30.0)
	var r := fposmod(sin(slot * 12.9898 + 4.1) * 43758.5453, 1.0)
	if r < p * p * 0.9 + 0.1 * p:
		return lerpf(0.55, 1.0, p)
	return 0.05 + 0.15 * p
