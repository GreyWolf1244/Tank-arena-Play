extends Node
## First scene: the boot trailer, then the garage menu. In a browser the page needs a click
## before it may play sound, so the trailer waits behind a "click to start" card there.
## BOOT=0 skips straight to the menu (tests and dev).

var _trailer: BootTrailer
var _gate: Control


func _ready() -> void:
	if OS.get_environment("BOOT") == "0":
		_to_menu.call_deferred()
		return
	var gate := (OS.has_feature("web") or OS.get_environment("BOOT_GATE") == "1") and OS.get_environment("BOOT_NO_GATE") != "1"
	if gate:
		_show_gate()
	_build.call_deferred(gate)


const HEADPHONES := preload("res://textures/ui/headphones.png")


func _show_gate() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120 # above the trailer's own UI and its black fade (it starts fully black)
	add_child(layer)
	_gate = ColorRect.new()
	(_gate as ColorRect).color = Color(0.01, 0.015, 0.025)
	_gate.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_gate)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gate.add_child(c)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(v)
	var t := Label.new()
	t.text = "OVERMATCH"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	t.add_theme_constant_override("outline_size", 0)
	v.add_child(t)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	v.add_child(gap)
	# Daniel's headphones icon (tank in the middle, sound arrows all round).
	var icon := TextureRect.new()
	icon.texture = HEADPHONES
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var vh := get_viewport().get_visible_rect().size.y
	var ih := clampf(vh * 0.36, 150.0, 300.0)
	icon.custom_minimum_size = Vector2(ih * HEADPHONES.get_width() / HEADPHONES.get_height(), ih)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon)
	var hp := Label.new()
	hp.text = "HEADPHONES RECOMMENDED  |  DIRECTIONAL AUDIO"
	hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp.add_theme_font_size_override("font_size", 18)
	hp.add_theme_color_override("font_color", Color(1.0, 0.74, 0.12))
	v.add_child(hp)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap2)
	var s := Label.new()
	s.text = "TAP TO CONTINUE" if GameInput.touch_mode else "CLICK TO CONTINUE"
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add_theme_font_size_override("font_size", 26)
	s.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	v.add_child(s)
	var tw := s.create_tween().set_loops()
	tw.tween_property(s, "modulate:a", 0.35, 0.7)
	tw.tween_property(s, "modulate:a", 1.0, 0.7)
	# The icon breathes a little so the card doesn't look frozen while the trailer builds.
	icon.pivot_offset = icon.custom_minimum_size * 0.5
	var tw2 := icon.create_tween().set_loops()
	tw2.tween_property(icon, "scale", Vector2.ONE * 1.03, 1.1).set_trans(Tween.TRANS_SINE)
	tw2.tween_property(icon, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE)


func _input(event: InputEvent) -> void: # _input: the full-screen gate and trailer UI would eat a GUI click
	if _gate == null:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventKey and event.pressed):
		get_viewport().set_input_as_handled()
		if _trailer == null:
			return
		_gate.get_parent().queue_free()
		_gate = null
		_trailer.begin()


func _build(wait: bool) -> void:
	await get_tree().process_frame # let the gate draw before the heavy build
	_trailer = BootTrailer.new()
	_trailer.name = "BootTrailer"
	_trailer.set_meta("wait", wait)
	add_child(_trailer)
	_trailer.finished.connect(_to_menu)
	if not wait:
		_trailer.begin()


func _to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
