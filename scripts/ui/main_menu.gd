class_name MainMenu
extends Control
## Main menu: pick a tank and a game mode, then deploy. Built in code like the rest of the UI.

const CYAN := Color(0.3, 0.9, 1.0)
const BG_TOP := Color(0.04, 0.07, 0.13)
const BG_BOTTOM := Color(0.09, 0.13, 0.22)
const PANEL := Color(0.08, 0.11, 0.18, 0.92)
const TANK_BLURB := {
	"commander": "Heavy/Assault, 1800 HP.  Eat This: charges over time and faster with hits; F loads a volley, and your next shot fires three shells.  Who needs a bullseye?: land 3 hits within 7 s and six HE rockets (90 each) launch from the roof pods.",
	"hamr-9": "6-round magazine (0.7 s per shot, 8 s clip reload).  Lost you... Psych!: after 6 hits, F locks onto every enemy, even behind walls; aim at one and fire 3 missiles (300 each) that climb and dive onto it.  Strike Master: a missile kill refills your clip instantly.",
	"wasp": "Swarm of Angry Bees: charges over time; F launches a drone that hunts your current target from above for 10 s, then dives in and self-destructs.  Speed Demon: each hit gives a Speed Mark (5 s, +10% speed, -10% reload, up to 3).",
	"strongarm": "Relentless: each hit you land earns a mark. At 4 marks, F halves your reload but drops armor 10% for 5 s.  Veteran at this: at 30% HP, +15% armor and speed for 8 s.",
}

var _tank_buttons: Array[Button] = []
var _mode_buttons: Array[Button] = []
var _tanks: Array[TankData] = []
var _detail: RichTextLabel
var _mode_desc: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for p in GameConfig.TANKS:
		_tanks.append(load(p))
	_build()
	_select_tank(_index_of(GameConfig.tank_path))
	_select_mode(0 if GameConfig.mode == GameConfig.MODE_ZONE else 1)


func _build() -> void:
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, BG_TOP)
	grad.set_color(1, BG_BOTTOM)
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)

	# Everything but DEPLOY sits in a scroll area, so the button stays on screen at any
	# window size (the canvas also scales with the window; see project.godot stretch).
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	var title := Label.new()
	title.text = "TANK ARENA"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := Label.new()
	sub.text = "5v5 tank battles"
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	col.add_child(_heading("CHOOSE YOUR TANK"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for i in _tanks.size():
		var d := _tanks[i]
		var b := _card_button("%s\n%s" % [d.display_name.to_upper(), d.role], d.body_color, Vector2(190, 92))
		b.pressed.connect(_select_tank.bind(i))
		row.add_child(b)
		_tank_buttons.append(b)

	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", _box(PANEL, Color(1, 1, 1, 0.08), 2))
	detail_panel.custom_minimum_size = Vector2(0, 150)
	col.add_child(detail_panel)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.fit_content = true
	_detail.scroll_active = false
	_detail.add_theme_font_size_override("normal_font_size", 17)
	_detail.add_theme_font_size_override("bold_font_size", 17)
	_detail.add_theme_constant_override("line_separation", 8)
	detail_panel.add_child(_detail)

	col.add_child(_heading("GAME MODE"))
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 14)
	mrow.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(mrow)
	for i in GameConfig.MODES.size():
		var b := _card_button(GameConfig.MODES[i][1], CYAN, Vector2(300, 56))
		b.pressed.connect(_select_mode.bind(i))
		mrow.add_child(b)
		_mode_buttons.append(b)
	_mode_desc = Label.new()
	_mode_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_desc.add_theme_font_size_override("font_size", 17)
	_mode_desc.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	col.add_child(_mode_desc)

	var deploy := Button.new()
	deploy.text = "DEPLOY"
	deploy.custom_minimum_size = Vector2(320, 64)
	deploy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	deploy.add_theme_font_size_override("font_size", 30)
	deploy.add_theme_color_override("font_color", Color(0.02, 0.05, 0.1))
	deploy.add_theme_color_override("font_hover_color", Color(0.02, 0.05, 0.1))
	deploy.add_theme_color_override("font_pressed_color", Color(0.02, 0.05, 0.1))
	deploy.add_theme_stylebox_override("normal", _box(CYAN, CYAN, 0))
	deploy.add_theme_stylebox_override("hover", _box(CYAN.lightened(0.3), CYAN, 0))
	deploy.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.2), CYAN, 0))
	deploy.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color.WHITE, 2))
	deploy.pressed.connect(_deploy)
	outer.add_child(deploy)
	var hint := Label.new()
	hint.text = "Left thumb drive   Drag right side aim   FIRE / SIGHT / POWER buttons" if GameInput.touch_mode \
		else "WASD drive   Mouse aim   LMB fire   RMB or Left Shift sight   F ability"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	outer.add_child(hint)


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	return l


func _card_button(text: String, accent: Color, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _box(PANEL, accent.darkened(0.45), 3))
	b.add_theme_stylebox_override("hover", _box(PANEL.lightened(0.08), accent.darkened(0.15), 3))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.7), accent, 4))
	b.add_theme_stylebox_override("hover_pressed", _box(accent.darkened(0.6), accent, 4))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	return b


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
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


func _index_of(path: String) -> int:
	for i in GameConfig.TANKS.size():
		if GameConfig.TANKS[i] == path:
			return i
	return 0


func _select_tank(i: int) -> void:
	for k in _tank_buttons.size():
		_tank_buttons[k].button_pressed = k == i
	GameConfig.tank_path = GameConfig.TANKS[i]
	var d := _tanks[i]
	var info: Array = AbilityKit.INFO.get(d.display_name.to_lower(), ["-", "-", 0.0])
	var hex := d.body_color.to_html(false)
	_detail.text = (
		"[b][color=#%s]%s[/color][/b]  -  %s\n" % [hex, d.display_name.to_upper(), d.role]
		+ "HP [b]%d[/b]     Top speed [b]%d km/h[/b]     Damage [b]%d[/b]     Reload [b]%.1f s[/b]     Penetration [b]%d mm[/b]\n" % [d.max_hp, int(d.forward_speed * 3.6), d.shell_damage, d.reload_time, int(d.shell_penetration)]
		+ "Armor  hull front [b]%d[/b] / side [b]%d[/b] / rear [b]%d[/b] mm     turret front [b]%d[/b] mm\n" % [int(d.armor_hull_front), int(d.armor_hull_side), int(d.armor_hull_rear), int(d.armor_turret_front)]
		+ "Power Play (F): [b][color=#4de6ff]%s[/color][/b]     Perk: [b]%s[/b]\n" % [info[0], info[1]]
		+ "[color=#ffffffaa]%s[/color]" % TANK_BLURB.get(d.display_name.to_lower(), "")
	)


func _select_mode(i: int) -> void:
	for k in _mode_buttons.size():
		_mode_buttons[k].button_pressed = k == i
	GameConfig.mode = GameConfig.MODES[i][0]
	_mode_desc.text = GameConfig.MODES[i][2]


func _deploy() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
