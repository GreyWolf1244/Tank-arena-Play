class_name OnlineLobby
extends Control
## The garage's ONLINE screen (Daniel's design, 2026-12-07). Over the garage:
##   choose  pick Team Deathmatch or Zone Control, then QUICK MATCH (any open lobby of that
##           mode), CREATE ROOM (a private room with a 4-letter code) or JOIN with a code.
##   status  connecting / "Server waking up..." (Render's free tier sleeps) / "Can't reach server".
##   lobby   both teams' slots: team colour, tier badge, tag, tank. The host has the
##           "Fill empty slots with bots" toggle (default on) and START; everyone else sees
##           the toggle read-only. Teams go by join order (the relay decides).
## Your identity is your gamer tag; your tank is the one selected in the garage.
## Net (scripts/autoload/net.gd) does the talking; this only draws Net's state.

signal closed

const CYAN := MainMenu.CYAN
const PANEL := MainMenu.PANEL
const TEAM_SIZE := 5

var _mode := GameConfig.MODE_TDM
var _page := ""
var _root: VBoxContainer
var _body: Control
var _title_sub: Label
var _mode_cards := {}
var _code_edit: LineEdit
var _status_label: Label
var _status_hint: Label
var _retry: Button
var _slots: Array = [[], []] ## per team: [panel, bar, badge, name, sub, tag]
var _bots_toggle: CheckButton
var _bots_note: Label
var _start: Button
var _lobby_note: Label
var _room_label: Label
var _last_code := ""
var _refresh_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mode = GameConfig.mode if GameConfig.mode == GameConfig.MODE_ZONE else GameConfig.MODE_TDM
	var veil := ColorRect.new()
	veil.color = Color(0, 0.01, 0.04, 0.62)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var box := _box(PANEL, CYAN.darkened(0.25), 3)
	box.content_margin_left = 40
	box.content_margin_right = 40
	box.content_margin_top = 30
	box.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", box)
	panel.custom_minimum_size = Vector2(1120, 0)
	center.add_child(panel)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 18)
	panel.add_child(_root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	_root.add_child(head)
	var title := Label.new()
	title.text = "ONLINE"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", CYAN)
	head.add_child(title)
	_title_sub = Label.new()
	_title_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	_title_sub.add_theme_font_size_override("font_size", 20)
	_title_sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	head.add_child(_title_sub)
	_room_label = Label.new()
	_room_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_room_label.add_theme_font_size_override("font_size", 24)
	_room_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	head.add_child(_room_label)
	Net.changed.connect(_refresh)
	_show_choose()


func _exit_tree() -> void:
	if Net.changed.is_connected(_refresh):
		Net.changed.disconnect(_refresh)


func _unhandled_input(event: InputEvent) -> void:
	if Net.state == "found":
		return # MATCH FOUND is playing; the match is on
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _page == "choose":
			_close()
		else:
			Net.leave()
			_show_choose()


func _process(delta: float) -> void:
	_refresh_t += delta
	if _refresh_t > 0.25:
		_refresh_t = 0.0
		if _page == "status":
			_refresh()


func _close() -> void:
	Net.leave()
	closed.emit()
	queue_free()


# ---------------------------------------------------------------- pages

func _clear_body() -> void:
	if _body != null:
		_root.remove_child(_body)
		_body.queue_free()
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 16)
	_root.add_child(_body)
	_slots = [[], []]
	_bots_toggle = null


func _show_choose() -> void:
	_page = "choose"
	_clear_body()
	_room_label.text = ""
	var tank := _my_tank()
	_title_sub.text = "Playing as %s in %s" % [Net.my_tag(), tank.display_name if tank != null else "?"]
	var h := _caption("MODE")
	_body.add_child(h)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_body.add_child(row)
	_mode_cards.clear()
	for m in [GameConfig.MODE_TDM, GameConfig.MODE_ZONE]:
		var card := _card(_mode_title(m), CYAN, Vector2(0, 104))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.text = "%s\n%s" % [_mode_title(m), _mode_desc(m)]
		card.custom_minimum_size = Vector2(500, 110)
		card.add_theme_font_size_override("font_size", 18)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.pressed.connect(_pick_mode.bind(m))
		row.add_child(card)
		_mode_cards[m] = card
	_pick_mode(_mode)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	_body.add_child(actions)
	var quick := _primary("QUICK MATCH", Vector2(330, 78))
	quick.pressed.connect(func() -> void: _go(""))
	actions.add_child(quick)
	var create := _card("CREATE ROOM", Color(1.0, 0.85, 0.35), Vector2(230, 78))
	create.toggle_mode = false
	create.pressed.connect(func() -> void: _go("new"))
	actions.add_child(create)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = "CODE"
	_code_edit.max_length = 4
	_code_edit.custom_minimum_size = Vector2(190, 78)
	_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_edit.add_theme_font_size_override("font_size", 28)
	_code_edit.add_theme_stylebox_override("normal", _box(Color(0.02, 0.04, 0.08, 0.95), Color(1, 1, 1, 0.2), 2))
	_code_edit.add_theme_stylebox_override("focus", _box(Color(0.02, 0.04, 0.08, 0.95), CYAN, 2))
	_code_edit.text_submitted.connect(func(_t: String) -> void: _join_code())
	actions.add_child(_code_edit)
	var join := _card("JOIN", Color(1.0, 0.85, 0.35), Vector2(120, 78))
	join.toggle_mode = false
	join.pressed.connect(_join_code)
	actions.add_child(join)
	var foot := HBoxContainer.new()
	_body.add_child(foot)
	var note := _caption("Quick Match puts you in an open lobby for this mode. Teams fill by join order; the host decides whether bots fill the empty slots.")
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	var back := _card("BACK", Color(0.6, 0.6, 0.65), Vector2(150, 54))
	back.toggle_mode = false
	back.pressed.connect(_close)
	foot.add_child(back)


func _pick_mode(m: String) -> void:
	_mode = m
	for k in _mode_cards:
		(_mode_cards[k] as Button).button_pressed = k == m


func _join_code() -> void:
	var c := _code_edit.text.strip_edges().to_upper()
	if c.length() != 4:
		_code_edit.placeholder_text = "4 LETTERS"
		_code_edit.text = ""
		return
	_go(c)


func _go(code: String) -> void:
	Net.join(_mode, code)
	_show_status()


func _show_status() -> void:
	_page = "status"
	_clear_body()
	_room_label.text = ""
	_title_sub.text = _mode_title(_mode)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 40)
	_body.add_child(spacer)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 34)
	_body.add_child(_status_label)
	_status_hint = Label.new()
	_status_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_hint.add_theme_font_size_override("font_size", 18)
	_status_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	_body.add_child(_status_hint)
	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 30)
	_body.add_child(spacer2)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_body.add_child(row)
	_retry = _primary("TRY AGAIN", Vector2(240, 60))
	_retry.pressed.connect(func() -> void: _go(Net._join_code))
	row.add_child(_retry)
	var cancel := _card("CANCEL", Color(0.6, 0.6, 0.65), Vector2(180, 60))
	cancel.toggle_mode = false
	cancel.pressed.connect(func() -> void:
		Net.leave()
		_show_choose())
	row.add_child(cancel)
	_refresh()


func _show_lobby() -> void:
	_page = "lobby"
	_clear_body()
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 24)
	_body.add_child(teams)
	for t in 2:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		teams.add_child(col)
		var hl := Label.new()
		hl.text = "BLUE TEAM" if t == 0 else "RED TEAM"
		hl.add_theme_font_size_override("font_size", 22)
		hl.add_theme_color_override("font_color", Tank.TEAM_COLORS[t].lightened(0.25))
		col.add_child(hl)
		for i in TEAM_SIZE:
			col.add_child(_slot_row(t))
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 16)
	_body.add_child(opts)
	_bots_toggle = CheckButton.new()
	_bots_toggle.text = "Fill empty slots with bots"
	_bots_toggle.focus_mode = Control.FOCUS_NONE
	_bots_toggle.add_theme_font_size_override("font_size", 20)
	_bots_toggle.toggled.connect(func(on: bool) -> void: Net.set_bots(on))
	opts.add_child(_bots_toggle)
	_bots_note = _caption("")
	_bots_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bots_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opts.add_child(_bots_note)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	_body.add_child(foot)
	_lobby_note = Label.new()
	_lobby_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lobby_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lobby_note.add_theme_font_size_override("font_size", 18)
	_lobby_note.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	foot.add_child(_lobby_note)
	var leave := _card("LEAVE", Color(0.6, 0.6, 0.65), Vector2(160, 70))
	leave.toggle_mode = false
	leave.pressed.connect(func() -> void:
		Net.leave()
		_show_choose())
	foot.add_child(leave)
	_start = _primary("START", Vector2(250, 70))
	_start.pressed.connect(func() -> void: Net.start())
	foot.add_child(_start)


func _slot_row(team: int) -> PanelContainer:
	var p := PanelContainer.new()
	var st := _box(Color(0.04, 0.06, 0.11, 0.92), Color(1, 1, 1, 0.08), 1)
	st.content_margin_left = 0
	st.content_margin_right = 12
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(0, 58)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(7, 0)
	bar.color = Tank.TEAM_COLORS[team]
	h.add_child(bar)
	var badge := TextureRect.new()
	badge.custom_minimum_size = Vector2(34, 34)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(badge)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)
	var nm := Label.new()
	nm.add_theme_font_size_override("font_size", 20)
	nm.clip_text = true
	v.add_child(nm)
	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 13)
	v.add_child(sub)
	var tag := Label.new()
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	h.add_child(tag)
	_slots[team].append([p, bar, badge, nm, sub, tag])
	return p


# ---------------------------------------------------------------- drawing Net's state

func _refresh() -> void:
	if not is_inside_tree():
		return
	# MATCH FOUND (scripts/ui/match_found.gd) takes over the screen: the pop-up goes away. It
	# comes back only if the match falls through before loading (it then says why).
	visible = Net.state != "found" and not Net.online()
	if Net.state == "found":
		return
	if Net.state == "lobby":
		if _page != "lobby":
			_show_lobby()
		_draw_lobby()
		return
	if Net.online():
		_title_sub.text = "Match starting..."
		return
	if _page == "lobby" and Net.state == "idle":
		# Dropped out of the lobby (host left, connection lost): say why.
		_show_status()
	if _page != "status":
		return
	_title_sub.text = _mode_title(_mode)
	if Net.failed:
		_status_label.text = "CAN'T REACH SERVER" if Net.status.begins_with("Can't reach") else "DISCONNECTED"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
		_status_hint.text = Net.status
		_retry.visible = true
		return
	_status_label.remove_theme_color_override("font_color")
	_retry.visible = false
	var s := Net.status
	if s.begins_with("Server waking"):
		var lines := s.split("\n")
		_status_label.text = lines[0].to_upper().replace(" S", " s")
		_status_hint.text = lines[1] if lines.size() > 1 else ""
	else:
		_status_label.text = s.to_upper() if s != "" else "CONNECTING..."
		_status_hint.text = "Server: " + Net.relay_url()


func _draw_lobby() -> void:
	if Net.state == "starting":
		return
	_mode = Net.mode
	_title_sub.text = _mode_title(Net.mode)
	_room_label.text = ("ROOM  %s" % Net.room_code) if Net.room_code != "" else "QUICK MATCH"
	var per_team := [[], []]
	for e in Net.roster:
		per_team[clampi(int(e[2]), 0, 1)].append(e)
	var host := Net.am_lobby_host()
	for t in 2:
		for i in TEAM_SIZE:
			var s: Array = _slots[t][i]
			var badge: TextureRect = s[2]
			var nm: Label = s[3]
			var sub: Label = s[4]
			var tag: Label = s[5]
			var bar: ColorRect = s[1]
			if i < per_team[t].size():
				var e: Array = per_team[t][i]
				var td := _tank_data(int(e[3]))
				nm.text = str(e[1])
				nm.remove_theme_color_override("font_color")
				sub.text = ("%s  %s  %s" % [td.display_name.to_upper(), td.role.to_upper(), Tiers.label(td.tier)]) if td != null else "?"
				sub.add_theme_color_override("font_color", Tiers.color(td.tier).lightened(0.2) if td != null else Color.WHITE)
				badge.texture = Tiers.badge(td.tier) if td != null else null
				badge.modulate = Color.WHITE
				var bits := []
				if int(e[0]) == Net.host_id:
					bits.append("HOST")
				if int(e[0]) == Net.my_id:
					bits.append("YOU")
				tag.text = "  ".join(bits)
				bar.color = Tank.TEAM_COLORS[t]
			else:
				nm.text = "BOT" if Net.bots else "OPEN SLOT"
				nm.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
				sub.text = "fills in when the match starts" if Net.bots else ("waiting for a player" if Net.roster.size() < 10 else "")
				sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.25))
				badge.texture = null
				tag.text = ""
				bar.color = Tank.TEAM_COLORS[t].darkened(0.55)
	if _bots_toggle != null:
		_bots_toggle.set_block_signals(true)
		_bots_toggle.button_pressed = Net.bots
		_bots_toggle.set_block_signals(false)
		_bots_toggle.disabled = not host
		var a: int = per_team[0].size()
		var b: int = per_team[1].size()
		if Net.bots:
			_bots_note.text = "5v5: bots take the %d empty slot%s." % [10 - a - b, "" if 10 - a - b == 1 else "s"]
		else:
			_bots_note.text = "Humans only: %dv%d." % [a, b]
		if not host:
			_bots_note.text += "  (the host decides)"
	var n := Net.roster.size()
	_start.visible = host
	_start.disabled = n < 2
	if host:
		_lobby_note.text = ("You're the host. START when everyone's in." if n >= 2 else "You're the host. Waiting for at least one more player...")
	else:
		_lobby_note.text = "Waiting for the host to start..."
	if Net.room_code != "":
		_lobby_note.text += "  Share code %s to invite friends." % Net.room_code
	if Net.status != "" and Net.status != "The host is starting the match...":
		_lobby_note.text = Net.status


# ---------------------------------------------------------------- helpers

func _my_tank() -> TankData:
	var i := Net.my_tank_index()
	return _tank_data(i)


func _tank_data(i: int) -> TankData:
	if i < 0 or i >= GameConfig.TANKS.size():
		return null
	return load(GameConfig.TANKS[i]) as TankData


func _mode_title(m: String) -> String:
	return GameConfig.mode_title(m)


func _mode_desc(m: String) -> String:
	for e in GameConfig.MODES:
		if e[0] == m:
			return e[2]
	return ""


func _caption(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	return l


func _primary(t: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color(0.02, 0.05, 0.1))
	b.add_theme_color_override("font_disabled_color", Color(0.02, 0.05, 0.1, 0.5))
	b.add_theme_stylebox_override("normal", _box(CYAN, CYAN, 0))
	b.add_theme_stylebox_override("hover", _box(CYAN.lightened(0.3), CYAN, 0))
	b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.2), CYAN, 0))
	b.add_theme_stylebox_override("disabled", _box(CYAN.darkened(0.55), CYAN.darkened(0.55), 0))
	return b


func _card(t: String, accent: Color, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = t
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
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.skew = Vector2(0.0, 0.0)
	return s
