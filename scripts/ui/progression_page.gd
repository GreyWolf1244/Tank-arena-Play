class_name ProgressionPage
extends Control
## The PROGRESSION page (Daniel, 2026-12-09): its own full screen over the garage (Esc / Android
## back / GARAGE button return). One card per set of tanks offered together (Progression.cards():
## STARTER, FIRST RESEARCH, every offer so far, the next offer, the rest in sets of 3), each with
## a group shot of its tanks (textures/cards/<id>.png cut-outs at the same scale on a studio
## backdrop) and a column per tank: name, tier, state. The research track runs through the
## middle of the row and around every card's border; it fills up to the current research when
## the page opens. A READY tank pulses with an UNLOCK button: clicking it unlocks it (cinematic,
## then the next offer). The row scrolls sideways: drag (touch or mouse) or the wheel.
## The last card is the split after the full tree (Daniel, 2026-12-09): two lanes stacked, the
## track forks into both; lane A holds Scatter, lane B Demolisher then Paradox (Daniel 2026-12-17; with
## no tank it is a locked COMING SOON slot whose lane is dashed and never fills). The track fills
## the lane being researched (or owned); the other lane is drawn plain.

const CYAN := Color(0.3, 0.9, 1.0)
const GOLD := Color(1.0, 0.84, 0.32)
const READY := Color(0.45, 1.0, 0.55)
const GREEN := Color(0.5, 1.0, 0.6)
const LOCKED := Color(1.0, 0.62, 0.55)
const BG := Color(0.02, 0.03, 0.055)
const CARD_H := 540.0
const COL_W := 204.0
const GAP := 92.0 ## between cards: room for the track's connector
const PAD_X := 84.0
const WRAP := 11.0 ## the track runs this far outside each card's border
const FILL_SPEED := 950.0 ## px/s of track while it animates in
const STAGE := preload("res://textures/cards/stage.jpg")
const LOCK_ICON := preload("res://textures/ui/lock.png")

var menu: MainMenu
var _scroll: ScrollContainer
var _strip: Control
var _row: HBoxContainer
var _track: Track
var _cards: Array = [] ## card Controls, in order
var _list: Array = []
var _goal_p := 0.0
var _shown_p := 0.0
var _anim_t := -1.0
var _anim_from := 0.0 ## track distance (px)
var _anim_to := 0.0
var _anim_dur := 1.0
var _user_scrolled := false
var _down := false
var _down_pos := Vector2.ZERO
var _down_scroll := 0
var _moved := false
var _pulse: Array = [] ## [Control, kind] that pulse while a tank is ready
var _t := 0.0
var _status_label: Label
var _status_button: Button
## Tests and stills: animate this many times faster (0 = jump to the end).
static var anim_speed := 1.0


func _init(p_menu: MainMenu) -> void:
	menu = p_menu
	name = "Progression"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 30


func _ready() -> void:
	rebuild(false)


## Builds the page again (after an unlock, a pick, a purchase). keep = the track animates on
## from where it was instead of from the start.
func rebuild(keep: bool) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cards.clear()
	_pulse.clear()
	_list = Progression.cards()
	_goal_p = Progression.track_progress(_list)
	if not keep:
		_shown_p = 0.0
		_user_scrolled = false
	_build_backdrop()
	_build_top()
	_build_row()
	_build_legend()
	# Lay out first, then measure the cards for the track and start the fill.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_fit_strip()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var bl := _branch_lanes()
	_track.build(_card_rects(), _strip.custom_minimum_size.x, _branch_rects(), bl[0], bl[1], bl[2])
	_track.landed = false
	_anim_from = _track.distance_at(_shown_p)
	_anim_to = _track.distance_at(_goal_p)
	_anim_dur = clampf(absf(_anim_to - _anim_from) / FILL_SPEED, 0.9, 2.8)
	if anim_speed <= 0.0:
		_anim_t = -1.0
		_track.fill = _anim_to
		_track.landed = true
		_shown_p = _goal_p
		_follow_head(true)
	else:
		_anim_t = -0.25 # a beat before the fill sets off
		_track.fill = _anim_from
		if keep:
			_follow_head(true)
	_track.queue_redraw()


func is_animating() -> bool:
	return _anim_t > -0.5 and _anim_t < _anim_dur


func card_count() -> int:
	return _cards.size()


func card(i: int) -> Control:
	return _cards[i] if i >= 0 and i < _cards.size() else null


func track() -> Track:
	return _track


func goal_progress() -> float:
	return _goal_p


# ------------------------------------------------------------------ build

func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Soft light band across the middle where the cards sit.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.06, 0.1, 0.18, 0.0), Color(0.06, 0.1, 0.18, 0.85), Color(0.06, 0.1, 0.18, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 8
	gt.height = 128
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var band := TextureRect.new()
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.anchor_right = 1.0
	band.anchor_top = 0.5
	band.anchor_bottom = 0.5
	band.offset_top = -330
	band.offset_bottom = 330
	add_child(band)
	var top := ColorRect.new()
	top.color = Color(0, 0, 0, 0.35)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.anchor_right = 1.0
	top.offset_bottom = 112
	add_child(top)
	var line := ColorRect.new()
	line.color = Color(CYAN.r, CYAN.g, CYAN.b, 0.35)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.anchor_right = 1.0
	line.offset_top = 112
	line.offset_bottom = 114
	add_child(line)


func _build_top() -> void:
	var bar := HBoxContainer.new()
	bar.name = "TopBar"
	bar.anchor_right = 1.0
	bar.offset_left = 34
	bar.offset_right = -40
	bar.offset_top = 22
	bar.offset_bottom = 92
	bar.add_theme_constant_override("separation", 26)
	add_child(bar)
	var back := _button("‹  GARAGE", CYAN, Vector2(200, 68), 22)
	back.name = "Back"
	back.tooltip_text = "Back to the garage (Esc)"
	back.pressed.connect(func() -> void: menu.close_panels())
	bar.add_child(back)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(tv)
	var h := Label.new()
	h.text = "PROGRESSION"
	h.add_theme_font_size_override("font_size", 36)
	h.add_theme_color_override("font_color", CYAN)
	tv.add_child(h)
	var sub := Label.new()
	sub.text = "Each card is a set of tanks offered together. Your GSL XP fills the track."
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	tv.add_child(sub)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(sp)
	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.add_theme_font_size_override("font_size", 21)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_status_label)
	var tgt := Progression.target()
	var st := Progression.state()
	if tgt != "" and Progression.status(tgt) == "ready":
		_status_label.text = "%s IS READY TO UNLOCK" % Progression.display(tgt)
		_status_label.add_theme_color_override("font_color", READY)
		_status_button = _button("UNLOCK %s" % Progression.display(tgt), READY, Vector2(250, 64), 21)
		_status_button.name = "UnlockTop"
		_solid(_status_button, READY)
		_status_button.pressed.connect(_unlock.bind(tgt))
		bar.add_child(_status_button)
		_pulse.append([_status_button, "button"])
	elif tgt != "":
		_status_label.text = "RESEARCHING  %s     %s / %s XP" % [Progression.display(tgt), Credits.fmt(int(st.xp)), Credits.fmt(Progression.xp_cost(tgt))]
		_status_label.add_theme_color_override("font_color", Tiers.color(Progression.tier_of(tgt)).lerp(Color.WHITE, 0.4))
	elif not Progression.pending_offer().is_empty():
		_status_label.text = "CHOOSE YOUR NEXT TANK"
		_status_label.add_theme_color_override("font_color", CYAN)
		_status_button = _button("CHOOSE NEXT", CYAN, Vector2(220, 64), 21)
		_status_button.name = "ChooseTop"
		_status_button.pressed.connect(func() -> void: menu._open_offer(""))
		bar.add_child(_status_button)
		_pulse.append([_status_button, "button"])
	else:
		_status_label.text = ("ALL RESEARCHED" if Progression.shop().is_empty() else "NOTHING TO RESEARCH") + "\nXP turns into GSL Credits (2 XP = 1)"
		_status_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))


func _build_row() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "Line"
	_scroll.anchor_right = 1.0
	_scroll.anchor_bottom = 1.0
	_scroll.offset_top = 116
	_scroll.offset_bottom = -64
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE # drags are ours (see _input)
	var hb := _scroll.get_h_scroll_bar()
	hb.custom_minimum_size = Vector2(0, 14)
	hb.add_theme_stylebox_override("scroll", _flat(Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), 0, 7))
	hb.add_theme_stylebox_override("grabber", _flat(Color(CYAN.r, CYAN.g, CYAN.b, 0.45), Color(0, 0, 0, 0), 0, 7))
	hb.add_theme_stylebox_override("grabber_highlight", _flat(Color(CYAN.r, CYAN.g, CYAN.b, 0.7), Color(0, 0, 0, 0), 0, 7))
	hb.add_theme_stylebox_override("grabber_pressed", _flat(CYAN, Color(0, 0, 0, 0), 0, 7))
	add_child(_scroll)
	_strip = Control.new()
	_strip.name = "Strip"
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_strip)
	_track = Track.new()
	_track.name = "Track"
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.set_anchors_preset(Control.PRESET_FULL_RECT)
	_strip.add_child(_track)
	_row = HBoxContainer.new()
	_row.name = "Row"
	_row.add_theme_constant_override("separation", int(GAP))
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_row)
	for i in _list.size():
		var c := _card(i, _list[i])
		_row.add_child(c)
		_cards.append(c)


func _fit_strip() -> void:
	var ms := _row.get_combined_minimum_size()
	_row.size = ms
	var h := maxf(_scroll.size.y - 16.0, CARD_H + 2.0 * WRAP + 20.0)
	_row.position = Vector2(PAD_X, (h - ms.y) * 0.5)
	_strip.custom_minimum_size = Vector2(ms.x + 2.0 * PAD_X, h)


func _card_rects() -> Array:
	var out: Array = []
	for c in _cards:
		var cc := c as Control
		out.append(Rect2(_row.position + cc.position, cc.size))
	return out


## How the split card's lanes draw: [lane B is the COMING SOON slot, the lane the track fills (0 A,
## 1 B: B once its tank is the one researched, ready or owned while A's isn't), the other lane's
## tank is owned (its lane drawn lit)].
func _branch_lanes() -> Array:
	if _cards.is_empty():
		return [true, 0, false]
	var last := _cards[_cards.size() - 1] as Control
	if String(last.get_meta("kind", "")) != "branch" or bool(last.get_meta("soon", true)):
		return [true, 0, false]
	var lanes: Array = last.get_meta("lanes", [])
	var sa := _lane_status(lanes[0])
	var sb := _lane_status(lanes[1])
	var hot := ["research", "ready"]
	var act := 0
	if sb in hot or (sb == "owned" and not sa in hot and sa != "owned"):
		act = 1
	var other := sb if act == 0 else sa
	return [false, act, other == "owned"]


## A lane's state for the track: the one being researched or ready if any, else owned if its
## first tank is, else its first tank's.
func _lane_status(keys: Array) -> String:
	if keys.is_empty():
		return "locked"
	for k in keys:
		var st := Progression.status(k)
		if st == "research" or st == "ready":
			return st
	return Progression.status(keys[0])


## The split card's two lanes [lane A, lane B], in strip coordinates ([] without one).
func _branch_rects() -> Array:
	if _cards.is_empty():
		return []
	var last := _cards[_cards.size() - 1] as Control
	if String(last.get_meta("kind", "")) != "branch":
		return []
	var out: Array = []
	for nm in ["LaneA", "LaneB"]:
		var lane := last.find_child(nm, true, false) as Control
		if lane == null:
			return []
		var r := lane.get_global_rect()
		r.position -= _strip.get_global_rect().position
		out.append(r)
	return out


func _build_legend() -> void:
	var lg := HBoxContainer.new()
	lg.name = "Legend"
	lg.anchor_top = 1.0
	lg.anchor_bottom = 1.0
	lg.anchor_right = 1.0
	lg.offset_left = 40
	lg.offset_right = -40
	lg.offset_top = -52
	lg.offset_bottom = -18
	lg.add_theme_constant_override("separation", 22)
	add_child(lg)
	for spec in [["OWNED", GREEN], ["RESEARCHING / OFFERED", CYAN], ["READY TO UNLOCK", READY], ["IN THE SHOP", GOLD], ["LOCKED", LOCKED]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 7)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", _flat(spec[1], Color(0, 0, 0, 0), 0, 6))
		h.add_child(dot)
		var l := Label.new()
		l.text = spec[0]
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		h.add_child(l)
		lg.add_child(h)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lg.add_child(sp)
	var hint := Label.new()
	hint.text = ("Drag to see more" if GameInput.touch_mode else "Drag or scroll to see more") + "   ·   Esc: back to the garage"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	lg.add_child(hint)


## Title over a card.
func _card_title(c: Dictionary, i: int) -> String:
	match String(c.kind):
		"starter": return "STARTER TANK"
		"first": return "FIRST RESEARCH"
		"next": return "NEXT OFFER  ·  AFTER %s" % Progression.display(c.after)
		"later": return "COMING LATER"
	return ("OFFER %d  ·  AFTER %s" % [i - 1, Progression.display(c.after)]) if String(c.after) != "" else "OFFER %d" % (i - 1)


func _card(i: int, c: Dictionary) -> Control:
	if String(c.kind) == "branch":
		return _branch_card(i, c)
	var keys: Array = c.keys
	var n := keys.size()
	var w := maxf(262.0, 24.0 + n * COL_W + (n - 1) * 8.0)
	var states: Array = []
	var owned := 0
	var any_ready := false
	var current := false
	for k in keys:
		var s := Progression.status(k)
		states.append(s)
		owned += int(s == "owned")
		any_ready = any_ready or s == "ready"
		current = current or s == "research" or s == "ready" or s == "offer"
	var p := PanelContainer.new()
	p.name = "Card_%d" % i
	p.custom_minimum_size = Vector2(w, CARD_H)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_meta("kind", c.kind)
	p.set_meta("keys", keys)
	var border := Color(1, 1, 1, 0.16)
	if any_ready:
		border = READY
	elif current:
		border = CYAN
	elif owned == n:
		border = GREEN.darkened(0.35)
	elif owned > 0 or "shop" in states:
		border = Color(1, 1, 1, 0.3)
	var ps := _flat(Color(0.045, 0.065, 0.11, 0.97), border, 3 if (current or any_ready) else 2, 12)
	ps.content_margin_left = 12
	ps.content_margin_right = 12
	ps.content_margin_top = 10
	ps.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", ps)
	if any_ready:
		_pulse.append([p, "card"])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var tl := Label.new()
	tl.text = _card_title(c, i)
	tl.add_theme_font_size_override("font_size", 15)
	tl.add_theme_color_override("font_color", (CYAN if current else Color(1, 1, 1, 0.75)) if not any_ready else READY)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	head.add_child(tl)
	var cl := Label.new()
	cl.text = "%d / %d OWNED" % [owned, n] if n > 1 else ("OWNED" if owned == 1 else "")
	cl.add_theme_font_size_override("font_size", 13)
	cl.add_theme_color_override("font_color", GREEN if owned == n else Color(1, 1, 1, 0.5))
	head.add_child(cl)
	# The group shot.
	var pic := Control.new()
	pic.name = "Group"
	pic.custom_minimum_size = Vector2(w - 24.0, 250)
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	var stage := TextureRect.new()
	stage.texture = STAGE
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(stage)
	_group_shot(pic, keys, states, Vector2(w - 24.0, 250))
	# A column per tank.
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	for j in n:
		cols.add_child(_column(keys[j], states[j], c, (w - 24.0 - (n - 1) * 8.0) / n))
	return p


## The split after the full tree: a title strip, then two stacked lanes, one per branch. A lane
## with a tank (Scatter in A; Demolisher then Paradox in B, Daniel 2026-12-17) gets a small group shot and a
## column per tank with the same states as any card. A branch with no tank yet (c.soon) shows the
## COMING SOON slot (a dark silhouette, never unlockable).
func _branch_card(i: int, c: Dictionary) -> Control:
	var keys: Array = c.keys
	var given: Array = c.get("lanes", [keys.slice(0, 1), keys.slice(1)])
	var soon_b: bool = not (c.get("soon", []) as Array).is_empty() or (given[1] as Array).is_empty()
	var lanes: Array = [given[0]] if soon_b else [given[0], given[1]]
	var n := 1
	for lk in lanes:
		n = maxi(n, (lk as Array).size())
	var lane_h := (CARD_H - 34.0 - 22.0) * 0.5
	var pic_w := 230.0
	var w := 24.0 + pic_w + 10.0 + n * COL_W + (n - 1) * 8.0
	var box := VBoxContainer.new()
	box.name = "Card_%d" % i
	box.custom_minimum_size = Vector2(w, CARD_H)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 22)
	box.set_meta("kind", "branch")
	box.set_meta("keys", keys)
	box.set_meta("lanes", lanes)
	box.set_meta("soon", soon_b)
	var title := Label.new()
	title.name = "SplitTitle"
	title.text = "THE TREE SPLITS  ·  CHOOSE A BRANCH"
	title.custom_minimum_size = Vector2(0, 34)
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", GOLD)
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	box.add_child(title)
	box.add_child(_branch_lane("LaneA", "BRANCH A  ·  AFTER THE LAST OFFER", lanes[0], c, w, lane_h, pic_w))
	if not soon_b:
		box.add_child(_branch_lane("LaneB", "BRANCH B  ·  AFTER THE LAST OFFER", lanes[1], c, w, lane_h, pic_w))
		return box
	box.add_child(_soon_lane(w, lane_h, pic_w, n))
	return box


## One branch lane with tanks: header, a small group shot, a column per tank.
func _branch_lane(lane_name: String, header: String, keys: Array, c: Dictionary, w: float, lane_h: float, pic_w: float) -> Control:
	var n := keys.size()
	var states: Array = []
	var owned := 0
	var any_ready := false
	var current := false
	for k in keys:
		var st := Progression.status(k)
		states.append(st)
		owned += int(st == "owned")
		any_ready = any_ready or st == "ready"
		current = current or st == "research" or st == "ready" or st == "offer"
	var a := PanelContainer.new()
	a.name = lane_name
	a.custom_minimum_size = Vector2(w, lane_h)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := Color(1, 1, 1, 0.22)
	if any_ready:
		border = READY
	elif current:
		border = CYAN
	elif owned == n:
		border = GREEN.darkened(0.35)
	var ps := _flat(Color(0.045, 0.065, 0.11, 0.97), border, 3 if (current or any_ready) else 2, 12)
	ps.content_margin_left = 12
	ps.content_margin_right = 12
	ps.content_margin_top = 8
	ps.content_margin_bottom = 10
	a.add_theme_stylebox_override("panel", ps)
	if any_ready:
		_pulse.append([a, "card"])
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.add_child(av)
	var ah := Label.new()
	ah.name = "LaneTitle"
	ah.text = header
	ah.add_theme_font_size_override("font_size", 14)
	ah.add_theme_color_override("font_color", READY if any_ready else (CYAN if current else Color(1, 1, 1, 0.75)))
	av.add_child(ah)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 10)
	arow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	av.add_child(arow)
	var pic := Control.new()
	pic.name = "Group"
	pic.custom_minimum_size = Vector2(pic_w, lane_h - 50.0)
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arow.add_child(pic)
	var stage := TextureRect.new()
	stage.texture = STAGE
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(stage)
	_group_shot(pic, keys, states, Vector2(pic_w, lane_h - 50.0))
	for j in n:
		var col := _column(keys[j], states[j], c, COL_W)
		col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		arow.add_child(col)
	return a


## The branch with no tank yet: a locked COMING SOON slot (kept for the next time a branch is
## empty, e.g. once Paradox moves out of lane B).
func _soon_lane(w: float, lane_h: float, pic_w: float, n: int) -> Control:
	var b := PanelContainer.new()
	b.name = "LaneB"
	b.custom_minimum_size = Vector2(w, lane_h)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := _flat(Color(0.03, 0.04, 0.07, 0.95), Color(1, 1, 1, 0.14), 2, 12)
	bs.content_margin_left = 12
	bs.content_margin_right = 12
	bs.content_margin_top = 8
	bs.content_margin_bottom = 10
	b.add_theme_stylebox_override("panel", bs)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bv)
	var bh := Label.new()
	bh.text = "BRANCH B"
	bh.add_theme_font_size_override("font_size", 14)
	bh.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	bv.add_child(bh)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(brow)
	var sil := Panel.new()
	sil.custom_minimum_size = Vector2(pic_w, lane_h - 50.0)
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sil.add_theme_stylebox_override("panel", _flat(Color(0.06, 0.07, 0.1, 1.0), Color(1, 1, 1, 0.08), 1, 8))
	brow.add_child(sil)
	var q := Label.new()
	q.text = "?"
	q.set_anchors_preset(Control.PRESET_FULL_RECT)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 92)
	q.add_theme_color_override("font_color", Color(1, 1, 1, 0.12))
	sil.add_child(q)
	var lk := TextureRect.new()
	lk.texture = LOCK_ICON
	lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lk.size = Vector2(30, 30)
	lk.position = Vector2(pic_w - 40.0, 8.0)
	lk.modulate = Color(1, 1, 1, 0.6)
	sil.add_child(lk)
	var soon := Button.new()
	soon.name = "Tank_%s" % Progression.BRANCH_SOON
	soon.disabled = true
	soon.focus_mode = Control.FOCUS_NONE
	soon.custom_minimum_size = Vector2(COL_W * n + (n - 1) * 8.0, 0)
	soon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	soon.set_meta("key", Progression.BRANCH_SOON)
	soon.set_meta("status", "locked")
	var dis := _flat(Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.1), 2, 8)
	soon.add_theme_stylebox_override("disabled", dis)
	soon.add_theme_stylebox_override("normal", dis)
	brow.add_child(soon)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.set_anchors_preset(Control.PRESET_FULL_RECT)
	sv.offset_left = 10
	sv.offset_right = -8
	sv.offset_top = 8
	sv.offset_bottom = -8
	soon.add_child(sv)
	var sn := Label.new()
	sn.text = "COMING SOON"
	sn.add_theme_font_size_override("font_size", 19)
	sn.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	sv.add_child(sn)
	var sc := Label.new()
	sc.name = "State"
	sc.text = "LOCKED"
	sc.add_theme_font_size_override("font_size", 14)
	sc.add_theme_color_override("font_color", Color(0.5, 0.52, 0.58))
	sv.add_child(sc)
	var si := Label.new()
	si.text = "A second branch of tanks is on the way."
	si.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	si.custom_minimum_size = Vector2(COL_W - 20.0, 0)
	si.add_theme_font_size_override("font_size", 13)
	si.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	sv.add_child(si)
	return b


## The tanks of a card side by side on the stage, bottoms on the floor, the same scale for all
## (so a heavy looks heavy), the middle one in front. Locked ones are dark silhouettes.
func _group_shot(pic: Control, keys: Array, states: Array, box: Vector2) -> void:
	var texs: Array = []
	for k in keys:
		var path := "res://textures/cards/%s.png" % GameSettings.art_key(k, "res://textures/cards", "png")
		texs.append(load(path) if ResourceLoader.exists(path) else null)
	var n := keys.size()
	var ov := 0.26 if n > 1 else 0.0
	var total := 0.0
	var maxh := 1.0
	for j in n:
		var t: Texture2D = texs[j]
		var tw := float(t.get_width()) if t != null else 300.0
		maxh = maxf(maxh, float(t.get_height()) if t != null else 260.0)
		total += tw * ((1.0 - ov) if j < n - 1 else 1.0)
	var s := minf((box.x - 18.0) / total, (box.y - 26.0) / maxh)
	s = minf(s, 0.66)
	var x := (box.x - total * s) * 0.5
	var floor_y := box.y - 14.0
	var nodes: Array = []
	for j in n:
		var t: Texture2D = texs[j]
		var sz := (Vector2(t.get_size()) if t != null else Vector2(300, 260)) * s
		var r := TextureRect.new()
		r.name = "Pic_%s" % keys[j]
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(x, floor_y - sz.y)
		r.size = sz
		# self_modulate: the tint stays on the tank, not on the lock icon on top of it.
		match String(states[j]):
			"locked":
				r.self_modulate = Color(0.15, 0.17, 0.23)
			"shop":
				r.self_modulate = Color(0.86, 0.86, 0.9)
		if n == 3 and j != 1:
			r.self_modulate = r.self_modulate.darkened(0.12)
		if states[j] == "locked":
			var lk := TextureRect.new()
			lk.texture = LOCK_ICON
			lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lk.size = Vector2(34, 34)
			lk.position = sz * Vector2(0.5, 0.55) - Vector2(17, 17)
			lk.modulate = Color(1, 1, 1, 0.8)
			r.add_child(lk)
		nodes.append(r)
		x += sz.x * (1.0 - ov)
	# Draw order: outer tanks behind, the middle one in front.
	var order: Array = [0, 2, 1] if n == 3 else range(n)
	for j in order:
		pic.add_child(nodes[j])


func _column(k: String, st: String, c: Dictionary, w: float) -> Button:
	var tier := Progression.tier_of(k)
	var tc := Tiers.color(tier)
	var accent: Color = {"owned": GREEN, "research": CYAN, "ready": READY, "offer": CYAN, "shop": GOLD}.get(st, Color(0.5, 0.52, 0.58))
	var b := Button.new()
	b.name = "Tank_%s" % k
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 0)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.set_meta("key", k)
	b.set_meta("status", st)
	b.add_theme_stylebox_override("normal", _flat(Color(1, 1, 1, 0.035), accent.darkened(0.55), 2, 8))
	b.add_theme_stylebox_override("hover", _flat(Color(1, 1, 1, 0.08), accent.darkened(0.1), 2, 8))
	b.add_theme_stylebox_override("pressed", _flat(accent.darkened(0.7), accent, 2, 8))
	if st == "ready":
		b.add_theme_stylebox_override("normal", _flat(READY.darkened(0.8), READY, 3, 8))
		b.add_theme_stylebox_override("hover", _flat(READY.darkened(0.7), READY.lightened(0.3), 3, 8))
		_pulse.append([b, "column"])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -8
	v.offset_top = 8
	v.offset_bottom = -8
	b.add_child(v)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nr)
	var bd := TextureRect.new()
	bd.texture = Tiers.badge(tier)
	bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bd.custom_minimum_size = Vector2(26, 26)
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nr.add_child(bd)
	var nl := Label.new()
	nl.text = Progression.display(k)
	nl.add_theme_font_size_override("font_size", 19 if Progression.display(k).length() <= 9 else 16)
	nl.add_theme_color_override("font_color", tc.lerp(Color.WHITE, 0.4) if st != "locked" else Color(1, 1, 1, 0.6))
	nl.clip_text = true
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(nl)
	var d := Progression.data(k)
	var tl := Label.new()
	tl.text = "%s  ·  %s" % [Tiers.label(tier), d.role if d != null else ""]
	tl.add_theme_font_size_override("font_size", 12)
	tl.add_theme_color_override("font_color", tc.lerp(Color.WHITE, 0.2))
	tl.clip_text = true
	v.add_child(tl)
	var chip := Label.new()
	chip.name = "State"
	chip.add_theme_font_size_override("font_size", 14)
	chip.add_theme_color_override("font_color", accent)
	v.add_child(chip)
	var info := Label.new()
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(w - 20.0, 0)
	v.add_child(info)
	var xp := Progression.xp()
	var cost := Progression.xp_cost(k)
	match st:
		"owned":
			chip.text = "OWNED"
			info.text = Progression.BLURB.get(k, "")
			b.tooltip_text = "Put %s on the pad" % Progression.display(k)
			b.pressed.connect(_tap.bind(func() -> void: menu.show_owned(k)))
		"research":
			chip.text = "RESEARCHING"
			info.text = "%s / %s XP\nPlay matches to fill the track." % [Credits.fmt(xp), Credits.fmt(cost)]
			info.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
		"ready":
			chip.text = "READY TO UNLOCK"
			info.text = "%s / %s XP" % [Credits.fmt(xp), Credits.fmt(cost)]
			info.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
			var go := _button("UNLOCK", READY, Vector2(w - 20.0, 56), 22)
			go.name = "Unlock_%s" % k
			_solid(go, READY)
			go.pressed.connect(_tap.bind(_unlock.bind(k)))
			var sp := Control.new()
			sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(sp)
			v.add_child(go)
			_pulse.append([go, "button"])
			b.pressed.connect(_tap.bind(_unlock.bind(k)))
		"offer":
			chip.text = "OFFERED - PICK ONE"
			info.text = "%s XP to research\nTap to choose." % Credits.fmt(cost)
			b.pressed.connect(_tap.bind(func() -> void: menu._open_offer("")))
		"shop":
			chip.text = "IN THE SHOP"
			info.text = "%s GSL Credits\nTap to open the SHOP." % Credits.fmt(Progression.shop_price(k))
			b.pressed.connect(_tap.bind(func() -> void: menu.open_shop()))
		_:
			chip.text = "LOCKED"
			if String(c.kind) == "next":
				info.text = "Offered when %s unlocks\n%s XP to research" % [Progression.display(c.after), Credits.fmt(cost)]
			else:
				var why := Progression.lock_reason(k).trim_prefix("LOCKED - ")
				info.text = "%s\n%s XP to research" % [why.left(1).to_upper() + why.substr(1), Credits.fmt(cost)]
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if st in ["owned", "ready", "offer", "shop"] else Control.CURSOR_ARROW
	return b


## Runs a tap action unless the press was the end of a drag.
func _tap(action: Callable) -> void:
	if _moved:
		return
	action.call()


func _unlock(k: String) -> void:
	if _moved:
		return
	menu.unlock_tank(k)


# ------------------------------------------------------------------ input / animation

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _scroll == null or menu._overlay != null or UnlockCinematic.active != null:
		return
	var area := _scroll.get_global_rect()
	area.size.y -= 18.0 # leave the scrollbar to itself
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_moved = false
				_down = area.has_point(mb.position)
				_down_pos = mb.position
				_down_scroll = _scroll.scroll_horizontal
			else:
				_down = false
				if _moved: # the release that ends a drag must not press a card; clear after it
					set_deferred("_moved", false)
		elif mb.pressed and area.has_point(mb.position) and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			var dir := -1 if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] else 1
			_scroll.scroll_horizontal += dir * 140
			_user_scrolled = true
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _down:
		var dx: float = (event as InputEventMouseMotion).position.x - _down_pos.x
		if absf(dx) > 14.0:
			_moved = true
		if _moved:
			_scroll.scroll_horizontal = int(_down_scroll - dx)
			_user_scrolled = true


## Scrolls so the track's fill head stays in view (until the player scrolls by hand).
func _follow_head(force := false) -> void:
	if _track == null or (_user_scrolled and not force):
		return
	var hx := _track.head_x()
	_scroll.scroll_horizontal = int(maxf(hx - _scroll.size.x * 0.58, 0.0))


func _process(delta: float) -> void:
	_t += delta
	if _anim_t > -0.5 and _anim_t < _anim_dur:
		_anim_t += delta * anim_speed
		var k := clampf(_anim_t / _anim_dur, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		_track.fill = lerpf(_anim_from, _anim_to, e)
		_track.queue_redraw()
		_follow_head()
		if k >= 1.0:
			_shown_p = _goal_p
			_track.landed = true
	_track.pulse = 0.5 + 0.5 * sin(_t * 5.0)
	if _track.landed and _track.ready_glow:
		_track.queue_redraw()
	var pz := 0.5 + 0.5 * sin(_t * 5.0)
	for e in _pulse:
		var n = e[0]
		if not is_instance_valid(n):
			continue
		match String(e[1]):
			"button":
				(n as Control).pivot_offset = (n as Control).size * 0.5
				(n as Control).scale = Vector2.ONE * (1.0 + 0.045 * pz)
			"column", "card":
				(n as Control).self_modulate = Color(1, 1, 1, 1).lerp(Color(1.35, 1.35, 1.35), pz)


# ------------------------------------------------------------------ style helpers

static func _flat(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


## A filled button (dark text on the accent): the UNLOCK buttons.
static func _solid(b: Button, c: Color) -> void:
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color(0.02, 0.08, 0.03))
	b.add_theme_stylebox_override("normal", _flat(c, c, 0, 8))
	b.add_theme_stylebox_override("hover", _flat(c.lightened(0.25), c, 0, 8))
	b.add_theme_stylebox_override("pressed", _flat(c.darkened(0.2), c, 0, 8))


static func _button(text: String, accent: Color, min_size: Vector2, font: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_stylebox_override("normal", _flat(Color(0.05, 0.08, 0.13, 0.95), accent.darkened(0.35), 2, 8))
	b.add_theme_stylebox_override("hover", _flat(Color(0.09, 0.13, 0.2, 0.98), accent, 2, 8))
	b.add_theme_stylebox_override("pressed", _flat(accent.darkened(0.65), accent, 3, 8))
	b.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.5))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	return b


## The research track: a line through the middle of the row that splits around every card
## (top and bottom branches tracing its border) and joins again on the far side. `fill` is the
## distance along it that is lit; both branches of a card fill together.
class Track extends Control:
	const W := 6.0
	const R := 20.0 ## corner radius of the wrap
	var fill := 0.0
	var pulse := 0.0
	var landed := false
	var ready_glow := false
	var ready_card := -1 ## card whose wrap glows READY green
	var _segs: Array = [] ## {kind: "line"|"wrap", top: PackedVector2Array, bot, len, card}
	var _total := 0.0
	var _rects: Array = []
	var _soon: Array = [] ## the coming-soon lane's polylines (drawn dashed and dim, never filled)
	var _idle: Array = [] ## the other branch lane's polylines when it holds a tank (drawn plain)
	var _idle_lit := false
	var fork := Vector2.INF ## where the track splits (INF: no split card)

	## From `a` along the middle line to the fork, then a smooth S-bend to `to` (a lane's left middle).
	static func _fork_lane(a: Vector2, f: Vector2, to: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array([a])
		if f.x > a.x + 0.5:
			pts.append(f)
		var n := 14
		for k in range(1, n + 1):
			var t := float(k) / n
			var e := t * t * (3.0 - 2.0 * t)
			pts.append(Vector2(lerpf(f.x, to.x, t), lerpf(f.y, to.y, e)))
		return pts

	func soon_lanes() -> Array:
		return _soon

	func idle_lanes() -> Array:
		return _idle

	func build(rects: Array, width: float, branch: Array = [], b_soon := true, active := 0, idle_lit := false) -> void:
		_rects = rects
		_segs.clear()
		_soon.clear()
		_idle.clear()
		_idle_lit = idle_lit
		_total = 0.0
		fork = Vector2.INF
		if rects.is_empty():
			return
		var cy: float = (rects[0] as Rect2).get_center().y
		var x := 0.0
		for i in rects.size():
			var r: Rect2 = (rects[i] as Rect2).grow(ProgressionPage.WRAP)
			if i == rects.size() - 1 and branch.size() == 2:
				# The split: the line forks a little before the last card; one lane runs into the
				# active branch (A, or B once its tank is the one researched) and wraps it (this is
				# the part that fills); the other lane is drawn plain (lit when its tank is owned),
				# or dashed and dim when lane B is the COMING SOON slot.
				var ra: Rect2 = (branch[0] as Rect2).grow(ProgressionPage.WRAP)
				var rb: Rect2 = (branch[1] as Rect2).grow(ProgressionPage.WRAP)
				if b_soon:
					active = 0
				var ract: Rect2 = ra if active == 0 else rb
				var ridle: Rect2 = rb if active == 0 else ra
				var fx := r.position.x - ProgressionPage.GAP * 0.62
				fork = Vector2(fx, cy)
				_add(_fork_lane(Vector2(x, cy), fork, Vector2(ract.position.x, ract.get_center().y)), PackedVector2Array(), i)
				_add(_wrap_branch(ract, ract.get_center().y, -1.0), _wrap_branch(ract, ract.get_center().y, 1.0), i)
				# Nothing comes after the split yet: the track ends at the lanes' right edge (it used
				# to run on to the strip's edge and off the screen).
				var other: Array = _soon if b_soon else _idle
				other.append(_fork_lane(fork, fork, Vector2(ridle.position.x, ridle.get_center().y)))
				other.append(_wrap_branch(ridle, ridle.get_center().y, -1.0))
				other.append(_wrap_branch(ridle, ridle.get_center().y, 1.0))
				ready_glow = Progression.is_ready()
				ready_card = int(floor(Progression.track_progress())) if ready_glow else -1
				return
			_add(PackedVector2Array([Vector2(x, cy), Vector2(r.position.x, cy)]), PackedVector2Array(), i)
			var top := _wrap_branch(r, cy, -1.0)
			var bot := _wrap_branch(r, cy, 1.0)
			_add(top, bot, i)
			x = r.end.x
		_add(PackedVector2Array([Vector2(x, cy), Vector2(width, cy)]), PackedVector2Array(), rects.size())
		ready_glow = Progression.is_ready()
		ready_card = int(floor(Progression.track_progress())) if ready_glow else -1

	func _add(top: PackedVector2Array, bot: PackedVector2Array, card: int) -> void:
		var l := _len(top)
		_segs.append({"kind": "wrap" if bot.size() > 0 else "line", "top": top, "bot": bot, "len": l, "card": card, "start": _total})
		_total += l

	## Left middle -> corner -> along the top (side -1) or bottom (side 1) edge -> corner ->
	## right middle. The bottom branch is the top one mirrored about the middle line.
	func _wrap_branch(r: Rect2, cy: float, side: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var y0 := r.position.y
		pts.append(Vector2(r.position.x, cy))
		var c1 := Vector2(r.position.x + R, y0 + R)
		for k in range(0, 9):
			var a := PI + (PI * 0.5) * (k / 8.0)
			pts.append(c1 + Vector2(cos(a), sin(a)) * R)
		var c2 := Vector2(r.end.x - R, y0 + R)
		for k in range(0, 9):
			var a := PI * 1.5 + (PI * 0.5) * (k / 8.0)
			pts.append(c2 + Vector2(cos(a), sin(a)) * R)
		pts.append(Vector2(r.end.x, cy))
		if side > 0.0:
			for i in pts.size():
				pts[i] = Vector2(pts[i].x, 2.0 * cy - pts[i].y)
		return pts

	static func _len(p: PackedVector2Array) -> float:
		var l := 0.0
		for i in range(1, p.size()):
			l += p[i - 1].distance_to(p[i])
		return l

	static func _cut(p: PackedVector2Array, d: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		if p.is_empty():
			return out
		out.append(p[0])
		var acc := 0.0
		for i in range(1, p.size()):
			var sl := p[i - 1].distance_to(p[i])
			if acc + sl >= d:
				out.append(p[i - 1].lerp(p[i], clampf((d - acc) / maxf(sl, 0.001), 0.0, 1.0)))
				return out
			out.append(p[i])
			acc += sl
		return out

	## Track distance for a progress value in card units (Progression.track_progress).
	func distance_at(p: float) -> float:
		if _segs.is_empty():
			return 0.0
		var i := int(floor(p))
		var f := p - i
		if i >= _rects.size():
			return _total
		var d := 0.0
		for s in _segs:
			if int(s.card) < i:
				d += float(s.len)
			elif int(s.card) == i:
				d += float(s.len) * (1.0 if s.kind == "line" else f)
		return d

	func total() -> float:
		return _total

	func head_x() -> float:
		for s in _segs:
			if fill <= float(s.start) + float(s.len):
				var pts := _cut(s.top, fill - float(s.start))
				return pts[pts.size() - 1].x
		return size.x

	func _draw() -> void:
		var dim := Color(1, 1, 1, 0.1)
		var cyan := ProgressionPage.CYAN
		var heads: Array = []
		for s in _segs:
			var top: PackedVector2Array = s.top
			var bot: PackedVector2Array = s.bot
			draw_polyline(top, dim, W, true)
			if bot.size() > 0:
				draw_polyline(bot, dim, W, true)
		# The other branch lane with a tank: plain (lit when that tank is owned).
		for lane in _idle:
			draw_polyline(lane as PackedVector2Array, Color(cyan.r, cyan.g, cyan.b, 0.85) if _idle_lit else dim, W, true)
		# The coming-soon lane: dashed and dim.
		for lane in _soon:
			var pl: PackedVector2Array = lane
			var acc := 0.0
			for i in range(1, pl.size()):
				var p0 := pl[i - 1]
				var p1 := pl[i]
				var sl := p0.distance_to(p1)
				var d := 0.0
				while d < sl:
					var on := fmod(acc + d, 22.0) < 12.0
					var step := minf(sl - d, 4.0)
					if on:
						draw_line(p0.lerp(p1, d / sl), p0.lerp(p1, (d + step) / sl), Color(1, 1, 1, 0.13), W - 1.0, true)
					d += step
				acc += sl
		if fork != Vector2.INF:
			draw_circle(fork, 9.0, Color(ProgressionPage.GOLD.r, ProgressionPage.GOLD.g, ProgressionPage.GOLD.b, 0.25))
			draw_circle(fork, 5.0, ProgressionPage.GOLD)
		for s in _segs:
			var into := fill - float(s.start)
			if into <= 0.0:
				continue
			var top: PackedVector2Array = s.top
			var bot: PackedVector2Array = s.bot
			var full := into >= float(s.len)
			var col := cyan
			if landed and s.kind == "wrap" and int(s.card) == ready_card:
				col = cyan.lerp(ProgressionPage.READY, 0.55 + 0.45 * pulse)
			var pt := top if full else _cut(top, into)
			draw_polyline(pt, Color(col.r, col.g, col.b, 0.22), W * 2.6, true)
			draw_polyline(pt, col, W, true)
			heads = [pt[pt.size() - 1]]
			if bot.size() > 0:
				var pb := bot if full else _cut(bot, into)
				draw_polyline(pb, Color(col.r, col.g, col.b, 0.22), W * 2.6, true)
				draw_polyline(pb, col, W, true)
				heads.append(pb[pb.size() - 1])
		# Glowing head(s) at the front of the fill; gold-green and pulsing when a tank is ready.
		if fill > 0.5 and fill < _total - 0.5:
			var col := ProgressionPage.READY if (landed and ready_glow) else Color(0.75, 0.97, 1.0)
			var rad := 7.0 + (3.0 * pulse if landed else 0.0)
			for h in heads:
				draw_circle(h, rad * 2.2, Color(col.r, col.g, col.b, 0.18))
				draw_circle(h, rad, col)
