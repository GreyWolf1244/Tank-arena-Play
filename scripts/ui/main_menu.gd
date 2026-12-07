class_name MainMenu
extends Control
## Main menu: a 3D garage (Garage) with the selected tank on a pad and a slowly circling
## camera. Tank list on the left, stats top right, mode selector + PLAY bottom right.

const CYAN := Color(0.3, 0.9, 1.0)
const PANEL := Color(0.08, 0.11, 0.18, 0.92)
const TANK_BLURB := {
	"vehement": "Heavy, 2000 HP, 600 damage, 8 s reload.  Go boom: after 2 hits, F lobs a sticky mine that clamps onto a wall, the floor or an enemy tank (and rides along), then blows 1 s later: 400 damage around it.  Overcharge: every hit charges your next round: it can't be stopped by armour (ricochets still bounce) and sets the target on fire, 5% of its max HP a second for 5 s.",
	"pulse": "Support, 1400 HP.  And the backup has arrived: charges over time and faster with hits; F raises the two canisters, they spin up and slam down, and a healing pulse gives every ally within 28 m up to 500 HP.  The backup has backup: below 50% HP a repair drone flies out and heals you 45 HP a second for 6 s (10 s cooldown after it leaves).",
	"duo": "Striker, 1600 HP.  Death from the sky: after 10 hits, F calls in the Skyguard attack helicopter: it strafes every enemy on a flyby, then hoses one with its machine gun for 4 s and flies out.  You can't hide: every hit marks that enemy for 1 s on your whole team's screens, and marked enemies take 1.5x from the Skyguard.",
	"ripoff": "Light, 1000 HP. Minigun: 50-round belt, 0.08 s per round, 10 s belt reload.  Controlled Destruction: hits charge it; F calls in a missile you steer yourself (1000 dmg), and your whole team sees every enemy until it blows.  Fast as what?: below 80% HP, 3 hits give +30% top speed for 5 s.",
	"commander": "Heavy/Assault, 1800 HP.  Eat This: charges over time and faster with hits; F loads a volley, and your next shot fires three shells.  Who needs a bullseye?: land 3 hits within 7 s and six HE rockets (90 each) launch from the roof pods.",
	"hamr-9": "6-round magazine (0.7 s per shot, 8 s clip reload).  Lost you... Psych!: after 6 hits, F locks onto every enemy, even behind walls; aim at one and fire 3 missiles (300 each) that climb and dive onto it.  Strike Master: a missile kill refills your clip instantly.",
	"wasp": "Swarm of Angry Bees: charges over time; F launches a drone that hunts your current target from above for 10 s, then dives in and self-destructs.  Speed Demon: each hit gives a Speed Mark (5 s, +10% speed, -10% reload, up to 3).",
	"strongarm": "Relentless: each hit you land earns a mark. At 4 marks, F halves your reload but drops armor 10% for 5 s.  Veteran at this: at 30% HP, +15% armor and speed for 8 s.",
}

var _tank_buttons: Array[Button] = []
var _tanks: Array[TankData] = []
var _mode_index := 0
var _garage: Garage
var _name_label: Label
var _role_label: Label
var _bars := {}
var _bar_values := {}
var _abilities: RichTextLabel
var _mode_name: Label
var _mode_desc: Label
var _tag_button: Button
var _tag_popup: Control

## Stat bars: label, getter, and whether lower is better. Bars are scaled to the best tank.
const STATS: Array = [
	["HP", "max_hp", false],
	["DAMAGE", "shell_damage", false],
	["RELOAD", "reload_time", true],
	["SPEED", "forward_speed", false],
	["PENETRATION", "shell_penetration", false],
]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in GameConfig.TANKS:
		_tanks.append(load(p))
	_garage = Garage.new()
	_garage.name = "Garage"
	add_child(_garage)
	_build()
	_select_tank(_index_of(GameConfig.tank_path))
	_select_mode(0 if GameConfig.mode == GameConfig.MODE_ZONE else 1)
	Music.play("garage", 1.5)
	if LoadingScreen.returning != null and is_instance_valid(LoadingScreen.returning):
		LoadingScreen.returning.finish_return()
	if GameConfig.player_tag() == "" and OS.get_environment("NO_TAG_PROMPT") != "1":
		_open_tag_popup(true)


func _build() -> void:
	# Soft dark edges so the white text reads over the bright garage.
	add_child(_shade(Control.PRESET_LEFT_WIDE, Vector2(520, 0), true))
	add_child(_shade(Control.PRESET_BOTTOM_WIDE, Vector2(0, 220), false))

	# Title, top left.
	var title_box := VBoxContainer.new()
	title_box.position = Vector2(48, 30)
	title_box.add_theme_constant_override("separation", -6)
	add_child(title_box)
	var title := Label.new()
	title.text = "OVERMATCH"
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", CYAN)
	title_box.add_child(title)
	var sub := Label.new()
	sub.text = "GARAGE"
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	title_box.add_child(sub)
	_tag_button = Button.new()
	_tag_button.flat = true
	_tag_button.focus_mode = Control.FOCUS_NONE
	_tag_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tag_button.add_theme_font_size_override("font_size", 16)
	_tag_button.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_tag_button.add_theme_color_override("font_hover_color", CYAN)
	_tag_button.tooltip_text = "Change your tag"
	_tag_button.pressed.connect(_open_tag_popup.bind(false))
	title_box.add_child(_tag_button)
	_refresh_tag()

	# Tank list, left side.
	var list := VBoxContainer.new()
	list.position = Vector2(48, 150)
	# Seven tanks and up: slimmer cards so the list still clears the controls hint.
	var crowded := _tanks.size() >= 7
	var packed := _tanks.size() >= 8 # eight and up: slimmer still
	list.add_theme_constant_override("separation", (5 if packed else 7) if crowded else 10)
	add_child(list)
	list.add_child(_heading("YOUR TANKS"))
	for i in _tanks.size():
		var d := _tanks[i]
		var b := _card_button("%s\n%s" % [d.display_name.to_upper(), d.role], d.body_color, Vector2(270, (50 if packed else 56) if crowded else 66))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_select_tank.bind(i))
		list.add_child(b)
		_tank_buttons.append(b)
	var soon := _card_button("MORE TANKS  coming soon" if crowded else "MORE TANKS\ncoming soon", Color(0.5, 0.5, 0.55), Vector2(270, 38 if crowded else 66))
	soon.alignment = HORIZONTAL_ALIGNMENT_LEFT
	soon.add_theme_font_size_override("font_size", 15 if crowded else 18)
	soon.disabled = true
	soon.modulate = Color(1, 1, 1, 0.45)
	list.add_child(soon)

	# Tank info panel, top right.
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _box(PANEL, Color(1, 1, 1, 0.1), 2))
	info.anchor_left = 1.0
	info.anchor_right = 1.0
	info.offset_left = -500
	info.offset_right = -40
	info.offset_top = 32
	add_child(info)
	var ib := VBoxContainer.new()
	ib.add_theme_constant_override("separation", 8)
	info.add_child(ib)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 40)
	ib.add_child(_name_label)
	_role_label = Label.new()
	_role_label.add_theme_font_size_override("font_size", 17)
	_role_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	ib.add_child(_role_label)
	for st in STATS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := Label.new()
		l.text = st[0]
		l.custom_minimum_size = Vector2(130, 0)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(200, 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = 1.0
		bar.step = 0.0
		bar.add_theme_stylebox_override("background", _bar_box(Color(1, 1, 1, 0.1)))
		bar.add_theme_stylebox_override("fill", _bar_box(CYAN))
		row.add_child(bar)
		var v := Label.new()
		v.custom_minimum_size = Vector2(86, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_theme_font_size_override("font_size", 16)
		row.add_child(v)
		ib.add_child(row)
		_bars[st[1]] = bar
		_bar_values[st[1]] = v
	_abilities = RichTextLabel.new()
	_abilities.bbcode_enabled = true
	_abilities.fit_content = true
	_abilities.scroll_active = false
	_abilities.custom_minimum_size = Vector2(440, 0)
	_abilities.add_theme_font_size_override("normal_font_size", 15)
	_abilities.add_theme_font_size_override("bold_font_size", 16)
	_abilities.add_theme_constant_override("line_separation", 4)
	ib.add_child(_abilities)

	# Bottom right: mode selector, then PLAY.
	var bottom := HBoxContainer.new()
	bottom.anchor_left = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_right = -40
	bottom.offset_bottom = -36
	bottom.add_theme_constant_override("separation", 14)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	add_child(bottom)

	var mode_panel := PanelContainer.new()
	mode_panel.add_theme_stylebox_override("panel", _box(PANEL, Color(1, 1, 1, 0.12), 2))
	mode_panel.custom_minimum_size = Vector2(380, 92)
	bottom.add_child(mode_panel)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 2)
	mode_panel.add_child(mv)
	var mh := Label.new()
	mh.text = "MODE"
	mh.add_theme_font_size_override("font_size", 13)
	mh.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	mv.add_child(mh)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mv.add_child(mrow)
	var prev := _arrow_button("<")
	prev.pressed.connect(func() -> void: _select_mode(_mode_index - 1))
	mrow.add_child(prev)
	_mode_name = Label.new()
	_mode_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_name.add_theme_font_size_override("font_size", 22)
	mrow.add_child(_mode_name)
	var nxt := _arrow_button(">")
	nxt.pressed.connect(func() -> void: _select_mode(_mode_index + 1))
	mrow.add_child(nxt)
	_mode_desc = Label.new()
	_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc.custom_minimum_size = Vector2(350, 0)
	_mode_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_desc.add_theme_font_size_override("font_size", 13)
	_mode_desc.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	mv.add_child(_mode_desc)

	var play := Button.new()
	play.text = "PLAY"
	play.custom_minimum_size = Vector2(250, 92)
	play.add_theme_font_size_override("font_size", 38)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		play.add_theme_color_override(k, Color(0.02, 0.05, 0.1))
	play.add_theme_stylebox_override("normal", _box(CYAN, CYAN, 0))
	play.add_theme_stylebox_override("hover", _box(CYAN.lightened(0.3), CYAN, 0))
	play.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.2), CYAN, 0))
	play.add_theme_stylebox_override("focus", _box(CYAN, Color.WHITE, 3))
	play.pressed.connect(_deploy)
	bottom.add_child(play)

	# Controls hint, bottom left.
	var hint := Label.new()
	hint.text = "Left thumb drive   Drag right side aim   FIRE / SIGHT / POWER buttons" if GameInput.touch_mode \
		else "WASD drive   Mouse aim   LMB fire   RMB or Left Shift sight   F ability"
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 48
	hint.offset_top = -60
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	add_child(hint)


func _shade(preset: int, min_size: Vector2, horizontal: bool) -> TextureRect:
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.6))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 64
	gt.height = 64
	gt.fill_from = Vector2(0, 0) if horizontal else Vector2(0, 1)
	gt.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 0)
	var r := TextureRect.new()
	r.texture = gt
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(preset)
	r.custom_minimum_size = min_size
	if horizontal:
		r.offset_right = min_size.x
	else:
		r.offset_top = -min_size.y
	return r


func _arrow_button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(44, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.08), CYAN.darkened(0.3), 2))
	b.add_theme_stylebox_override("hover", _box(Color(1, 1, 1, 0.16), CYAN, 2))
	b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.6), CYAN, 2))
	return b


func _bar_box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	return s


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
	_garage.show_tank(d, GameConfig.PLAYER_NUMBERS.get(d.display_name.to_lower(), 0))
	_name_label.text = d.display_name.to_upper()
	_name_label.add_theme_color_override("font_color", d.body_color.lerp(Color.WHITE, 0.25))
	_role_label.text = "%s     Armor %d / %d / %d mm" % [d.role, int(d.armor_hull_front), int(d.armor_hull_side), int(d.armor_hull_rear)]
	for st in STATS:
		var key: String = st[1]
		var v: float = d.get(key)
		var best := 0.0
		for t in _tanks:
			var tv: float = t.get(key)
			best = maxf(best, (1.0 / tv) if st[2] else tv)
		_bars[key].value = (((1.0 / v) if st[2] else v) / best) if best > 0.0 else 0.0
		var txt := ""
		match key:
			"reload_time": txt = "%.1f s" % v
			"forward_speed": txt = "%d km/h" % int(v * 3.6)
			"shell_penetration": txt = "%d mm" % int(v)
			_: txt = "%d" % int(v)
		_bar_values[key].text = txt
	var info: Array = AbilityKit.INFO.get(d.display_name.to_lower(), ["-", "-", 0.0])
	_abilities.text = (
		"[b][color=#4de6ff]POWER PLAY (F): %s[/color][/b]\n[b]PERK: %s[/b]\n" % [info[0], info[1]]
		+ "[color=#ffffffaa]%s[/color]" % TANK_BLURB.get(d.display_name.to_lower(), "")
	)


func _select_mode(i: int) -> void:
	_mode_index = wrapi(i, 0, GameConfig.MODES.size())
	GameConfig.mode = GameConfig.MODES[_mode_index][0]
	_mode_name.text = GameConfig.MODES[_mode_index][1]
	_mode_desc.text = GameConfig.MODES[_mode_index][2]


func _deploy() -> void:
	GameConfig.show_loading = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _refresh_tag() -> void:
	var t := GameConfig.player_tag()
	_tag_button.text = ("PLAYER  %s   [ EDIT ]" % t) if t != "" else "PLAYER  -   [ SET TAG ]"


## Tag prompt (Daniel, 2026-12-06): on first launch the player picks the name everyone sees
## in the kill feed and over their tank. Ready for multiplayer later.
func _open_tag_popup(first_time: bool) -> void:
	if _tag_popup != null:
		return
	var veil := ColorRect.new()
	veil.color = Color(0, 0.01, 0.04, 0.72)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	_tag_popup = veil
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var panel := PanelContainer.new()
	var box := _box(PANEL, CYAN.darkened(0.2), 3)
	box.content_margin_left = 36
	box.content_margin_right = 36
	box.content_margin_top = 28
	box.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(440, 0)
	panel.add_child(v)
	var h := Label.new()
	h.text = "WELCOME TO OVERMATCH" if first_time else "CHANGE YOUR TAG"
	h.add_theme_font_size_override("font_size", 30)
	h.add_theme_color_override("font_color", CYAN)
	v.add_child(h)
	var sub := Label.new()
	sub.text = "Pick your tag. It shows over your tank and in the kill feed."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	v.add_child(sub)
	var edit := LineEdit.new()
	edit.placeholder_text = "Your tag"
	edit.max_length = 16
	edit.text = GameConfig.player_tag()
	edit.add_theme_font_size_override("font_size", 24)
	edit.custom_minimum_size = Vector2(0, 52)
	edit.add_theme_stylebox_override("normal", _box(Color(0.02, 0.04, 0.08, 0.95), Color(1, 1, 1, 0.2), 2))
	edit.add_theme_stylebox_override("focus", _box(Color(0.02, 0.04, 0.08, 0.95), CYAN, 2))
	v.add_child(edit)
	var err := Label.new()
	err.text = "3 to 16 characters: letters, numbers, _ - ."
	err.add_theme_font_size_override("font_size", 14)
	err.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	v.add_child(err)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	if not first_time:
		var cancel := _card_button("CANCEL", Color(0.6, 0.6, 0.65), Vector2(130, 48))
		cancel.toggle_mode = false
		cancel.pressed.connect(_close_tag_popup)
		row.add_child(cancel)
	var ok := _card_button("SAVE TAG" if not first_time else "LET'S GO", CYAN, Vector2(160, 48))
	ok.toggle_mode = false
	row.add_child(ok)
	var submit := func(_t: String) -> void:
		var tag := edit.text.strip_edges()
		var problem := GameConfig.tag_problem(tag)
		if problem != "":
			err.text = problem
			err.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
			return
		GameConfig.set_player_tag(tag)
		_refresh_tag()
		_close_tag_popup()
	ok.pressed.connect(submit.bind(""))
	edit.text_submitted.connect(submit)
	edit.call_deferred("grab_focus")


func _close_tag_popup() -> void:
	if _tag_popup != null:
		_tag_popup.queue_free()
		_tag_popup = null
