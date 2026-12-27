class_name SettingsPanel
extends Control
## SETTINGS overlay (Daniel, 2026-12-25): opened from the garage's gear button (top right) and
## from the match's pause screen (Esc / the II button). One setting so far:
##   TANK MODELS  Classic (default) | Detailed (Meshy)   (GameSettings, saved in user://settings.cfg)
## A change applies at once: every tank with a Meshy model rebuilds its look in place (garage
## pad, the running match, cinematics); loading art and Progression cards follow next time
## they're shown. Esc, CLOSE or a click on the dark veil closes it.

signal closed

const CYAN := Color(0.3, 0.9, 1.0)
const PANEL := Color(0.08, 0.11, 0.18, 0.96)
const HINTS := {
	GameSettings.MODELS_DETAILED: "The 3D-modelled look, on tanks that have one (Strongarm, Wasp, Duo and HAMR-9 so far).",
	GameSettings.MODELS_CLASSIC: "The original built-in look on every tank (default).",
}

## The open panel (null when closed): TouchControls leaves touches to it while it's up.
static var current: SettingsPanel

var _buttons := {} ## value -> Button
var _hint: Label


## Opens the panel over `parent` (a Control or a CanvasLayer). Returns it.
static func open(parent: Node) -> SettingsPanel:
	if current != null and is_instance_valid(current):
		return current
	var p := SettingsPanel.new()
	p.name = "Settings"
	parent.add_child(p)
	return p


static func is_open() -> bool:
	return current != null and is_instance_valid(current) and current.is_inside_tree()


func _ready() -> void:
	current = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 60
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0, 0.01, 0.04, 0.45)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			close())
	add_child(veil)
	# On the right, so the tank on the garage pad (or the match) stays in view while it switches.
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = 0
	panel.offset_right = -40
	panel.offset_top = 0
	panel.offset_bottom = 0
	var box := _box(PANEL, CYAN.darkened(0.2), 3)
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 26
	box.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(430, 0)
	panel.add_child(v)

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", CYAN)
	v.add_child(title)
	v.add_child(_rule())

	var head := Label.new()
	head.text = "TANK MODELS"
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	v.add_child(head)
	var row := HBoxContainer.new()
	row.name = "TankModels"
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for c in GameSettings.MODEL_CHOICES:
		var b := Button.new()
		b.name = "Opt_%s" % c[0]
		b.text = c[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(208, 58)
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("normal", _box(PANEL, CYAN.darkened(0.55), 2))
		b.add_theme_stylebox_override("hover", _box(PANEL.lightened(0.08), CYAN.darkened(0.15), 2))
		b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.7), CYAN, 4))
		b.add_theme_stylebox_override("hover_pressed", _box(CYAN.darkened(0.6), CYAN, 4))
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		b.pressed.connect(choose.bind(String(c[0])))
		row.add_child(b)
		_buttons[c[0]] = b
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(430, 44)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	v.add_child(_hint)
	var note := Label.new()
	note.name = "Note"
	note.text = "Applies right away, in the garage and in a match. Tanks without a detailed model always use Classic. Only changes what you see: hitboxes and aim are the same, and online players each see their own choice."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(430, 0)
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	v.add_child(note)
	v.add_child(_rule())

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(bottom)
	var close_b := Button.new()
	close_b.name = "Close"
	close_b.text = "CLOSE"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.custom_minimum_size = Vector2(150, 48)
	close_b.add_theme_font_size_override("font_size", 20)
	close_b.add_theme_stylebox_override("normal", _box(PANEL, Color(0.6, 0.6, 0.65).darkened(0.3), 2))
	close_b.add_theme_stylebox_override("hover", _box(PANEL.lightened(0.08), Color(0.8, 0.8, 0.85), 2))
	close_b.add_theme_stylebox_override("pressed", _box(PANEL.darkened(0.2), Color(0.8, 0.8, 0.85), 2))
	close_b.pressed.connect(close)
	bottom.add_child(close_b)
	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func choose(value: String) -> void:
	GameSettings.set_tank_models(value)
	_refresh()


func close() -> void:
	if is_queued_for_deletion():
		return
	if current == self:
		current = null
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	if current == self:
		current = null


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _refresh() -> void:
	var cur := GameSettings.tank_models()
	for k in _buttons:
		(_buttons[k] as Button).set_pressed_no_signal(k == cur)
	_hint.text = HINTS.get(cur, "")


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(CYAN.r, CYAN.g, CYAN.b, 0.25)
	r.custom_minimum_size = Vector2(0, 2)
	return r


static func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(8)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


## A gear-icon button ("SETTINGS" under it in `caption` mode). Drawn, no texture.
static func gear_button(caption := true) -> Button:
	var b := Button.new()
	b.name = "SettingsButton"
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Settings"
	b.custom_minimum_size = Vector2(96, 84) if caption else Vector2(56, 56)
	b.add_theme_stylebox_override("normal", _box(Color(0.04, 0.06, 0.1, 0.72), CYAN.darkened(0.55), 2))
	b.add_theme_stylebox_override("hover", _box(Color(0.08, 0.11, 0.18, 0.92), CYAN, 2))
	b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.72), CYAN, 3))
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_bottom = -22 if caption else 0
	icon.draw.connect(func() -> void:
		var c := icon.size * 0.5
		var r := minf(icon.size.x, icon.size.y) * 0.3
		var col := Color(0.85, 0.97, 1.0)
		for i in 8:
			var a := TAU * i / 8.0
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			var p0 := c + d * r * 0.8
			var p1 := c + d * r * 1.32
			icon.draw_colored_polygon(PackedVector2Array([p0 + n * r * 0.26, p1 + n * r * 0.18, p1 - n * r * 0.18, p0 - n * r * 0.26]), col)
		icon.draw_circle(c, r, col)
		icon.draw_circle(c, r * 0.42, Color(0.06, 0.09, 0.15)))
	b.add_child(icon)
	if caption:
		var l := Label.new()
		l.text = "SETTINGS"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.88))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.anchor_top = 1.0
		l.anchor_bottom = 1.0
		l.anchor_right = 1.0
		l.offset_top = -28
		l.offset_bottom = -8
		b.add_child(l)
	return b
