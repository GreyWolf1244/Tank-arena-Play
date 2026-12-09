class_name CollectionPage
extends Control
## The COLLECTION page (Daniel, 2026-12-09): its own full screen over the garage, like the
## Progression page (garage hidden; Esc / Android back / the GARAGE button return). Left: the
## tanks you own as small icon tiles in a vertical list (drag or wheel to scroll). Right: the
## tank's card, laid out like Daniel's mockup: GSL logo + NAME + CLASS · ROLE banner (yellow /
## blue angular frames), tier chip, big arcade art (textures/ui/collection/<key>.webp), stat rows
## HP / DAMAGE / RELOAD / TOP SPEED with icons, POWER PLAY (yellow) and PERK (blue) panels.
## Every text is a real label from TankData / AbilityKit, nothing is baked into the art.
## Tapping a tile shows it AND puts it on the pad for PLAY; SELECT goes back to the garage.
## The frames and icons are drawn here (Shape / Glyph below): no shaders, no textures needed.

const NAVY := Color(0.105, 0.15, 0.235)
const NAVY_DEEP := Color(0.07, 0.1, 0.165)
const YELLOW := Color(1.0, 0.8, 0.13)
const BLUE := Color(0.12, 0.55, 1.0)
const SKY := Color(0.45, 0.82, 1.0)
const CYAN_TXT := Color(0.42, 0.86, 1.0)
const BG_TOP := Color(0.47, 0.8, 0.97)
const BG_BOTTOM := Color(0.33, 0.68, 0.93)
const DESIGN := Vector2(1240, 760) ## the card is laid out at this size, then scaled to fit
const LIST_W := 226.0
const TILE_H := 132.0
const GSL_LOGO := preload("res://textures/intro/gsl_logo.png")

var menu: MainMenu
var tiles := {} ## key -> Button
var _key := ""
var _scroll: ScrollContainer
var _list: VBoxContainer
var _card: Control
var _art: TextureRect
var _name: Label
var _role: Label
var _tier_chip: Shape
var _tier_badge: TextureRect
var _tier_label: Label
var _values := {} ## stat id -> Label
var _notes := {} ## stat id -> Label (small line under a stat: magazine, belt)
var _units := {} ## stat id -> small unit Label after the value (KMH)
var _stat_labels := {} ## stat id -> name Label
var _pp_name: Label
var _pp_text: Label
var _perk_name: Label
var _perk_text: Label
var _count: Label
var _select: Button
var _down := false
var _down_y := 0.0
var _down_scroll := 0
var _moved := false
var _arcade: FontVariation
var _arcade_lite: FontVariation


func _init(p_menu: MainMenu) -> void:
	menu = p_menu
	name = "Collection"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 30
	# Arcade lettering from the default font: heavy + slanted (no font file, no shader).
	_arcade = FontVariation.new()
	_arcade.base_font = ThemeDB.fallback_font
	_arcade.variation_embolden = 1.1
	_arcade.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	_arcade_lite = FontVariation.new()
	_arcade_lite.base_font = ThemeDB.fallback_font
	_arcade_lite.variation_embolden = 0.5
	_arcade_lite.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)


func _ready() -> void:
	_build()
	rebuild_list()
	var k := (load(GameConfig.tank_path) as TankData).key() if GameConfig.tank_path != "" else ""
	if not tiles.has(k) and not tiles.is_empty():
		k = tiles.keys()[0]
	show_tank(k)
	resized.connect(_fit_card)
	_fit_card()


func shown_key() -> String:
	return _key


func art_texture() -> Texture2D:
	return _art.texture if _art != null else null


# ------------------------------------------------------------------ build

func _build() -> void:
	var bg := Backdrop.new()
	bg.name = "Backdrop"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Top bar: GARAGE back, title + count, SELECT on the right.
	var back := ProgressionPage._button("‹  GARAGE", MainMenu.CYAN, Vector2(LIST_W, 68), 22)
	back.name = "Back"
	back.tooltip_text = "Back to the garage (Esc)"
	back.position = Vector2(34, 22)
	back.pressed.connect(func() -> void: menu.close_panels())
	add_child(back)
	var title := Label.new()
	title.text = "COLLECTION"
	title.add_theme_font_override("font", _arcade)
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", NAVY)
	title.add_theme_constant_override("outline_size", 10)
	title.position = Vector2(34 + LIST_W + 34, 24)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	_count = Label.new()
	_count.name = "Count"
	_count.add_theme_font_override("font", _arcade_lite)
	_count.add_theme_font_size_override("font_size", 17)
	_count.add_theme_color_override("font_color", NAVY)
	_count.position = Vector2(34 + LIST_W + 38, 70)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)
	_select = Button.new()
	_select.name = "Select"
	_select.text = "SELECT"
	_select.focus_mode = Control.FOCUS_NONE
	_select.custom_minimum_size = Vector2(240, 68)
	_select.add_theme_font_override("font", _arcade)
	_select.add_theme_font_size_override("font_size", 26)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		_select.add_theme_color_override(k, NAVY_DEEP)
	_select.add_theme_stylebox_override("normal", _flat(YELLOW, NAVY, 3, 6))
	_select.add_theme_stylebox_override("hover", _flat(YELLOW.lightened(0.25), NAVY, 3, 6))
	_select.add_theme_stylebox_override("pressed", _flat(YELLOW.darkened(0.18), NAVY, 3, 6))
	_select.tooltip_text = "Drive this tank: back to the garage with it on the pad"
	_select.anchor_left = 1.0
	_select.anchor_right = 1.0
	_select.offset_left = -40 - 240
	_select.offset_right = -40
	_select.offset_top = 22
	_select.offset_bottom = 90
	_select.pressed.connect(func() -> void:
		if _key != "":
			menu.show_owned(_key))
	add_child(_select)

	# Left: the owned tanks, a vertical list of icon tiles.
	_scroll = ScrollContainer.new()
	_scroll.name = "List"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE # own drag / wheel in _input
	_scroll.anchor_bottom = 1.0
	_scroll.offset_left = 34
	_scroll.offset_right = 34 + LIST_W
	_scroll.offset_top = 108
	_scroll.offset_bottom = -24
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "Tiles"
	_list.add_theme_constant_override("separation", 10)
	_list.custom_minimum_size.x = LIST_W
	_scroll.add_child(_list)

	# Right: the tank card at DESIGN size, scaled into the space left of the list.
	_card = Control.new()
	_card.name = "Card"
	_card.size = DESIGN
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_build_card()


func _build_card() -> void:
	var c := _card
	# Tank art first (behind the frames), with a soft floor shadow.
	var sh := Shadow.new()
	sh.position = Vector2(90, 478)
	sh.size = Vector2(680, 84)
	c.add_child(sh)
	_art = TextureRect.new()
	_art.name = "Art"
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.position = Vector2(0, 112)
	_art.size = Vector2(856, 446)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(_art)

	# ---- header banner: logo plate (yellow frame) + name plate with trailing stripes.
	var stripes := Shape.new()
	stripes.position = Vector2(700, 14)
	stripes.size = Vector2(240, 104)
	stripes.mode = "stripes"
	c.add_child(stripes)
	var plate := Shape.new()
	plate.name = "Banner"
	plate.position = Vector2(150, 14)
	plate.size = Vector2(650, 104)
	plate.points = [Vector2(0, 0), Vector2(650, 0), Vector2(590, 104), Vector2(0, 104)]
	plate.fill = NAVY
	plate.border = BLUE
	plate.border_w = 3.0
	plate.top_band = YELLOW
	c.add_child(plate)
	var logo_plate := Shape.new()
	logo_plate.position = Vector2(0, 0)
	logo_plate.size = Vector2(196, 132)
	logo_plate.points = [Vector2(24, 0), Vector2(170, 0), Vector2(196, 26), Vector2(196, 106), Vector2(172, 132), Vector2(0, 132), Vector2(0, 24)]
	logo_plate.fill = NAVY_DEEP
	logo_plate.border = YELLOW
	logo_plate.border_w = 7.0
	logo_plate.inner = YELLOW.darkened(0.35)
	c.add_child(logo_plate)
	var logo := TextureRect.new()
	logo.name = "Logo"
	var at := AtlasTexture.new()
	at.atlas = GSL_LOGO
	at.region = Rect2(14, 22, 312, 340) # the hex G only (the source has the S cut at the edge)
	logo.texture = at
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(30, 18)
	logo.size = Vector2(136, 96)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(logo)
	var div := ColorRect.new()
	div.color = CYAN_TXT
	div.position = Vector2(222, 30)
	div.size = Vector2(4, 72)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(div)
	_name = _label("", 58, Color.WHITE, _arcade)
	_name.name = "TankName"
	_name.position = Vector2(244, 14)
	_name.size = Vector2(520, 70)
	_name.add_theme_color_override("font_outline_color", NAVY_DEEP)
	_name.add_theme_constant_override("outline_size", 6)
	c.add_child(_name)
	_role = _label("", 24, CYAN_TXT, _arcade_lite)
	_role.name = "Role"
	_role.position = Vector2(248, 78)
	_role.size = Vector2(480, 32)
	c.add_child(_role)

	# Tier chip, top right.
	_tier_chip = Shape.new()
	_tier_chip.name = "TierChip"
	_tier_chip.position = Vector2(930, 22)
	_tier_chip.size = Vector2(300, 74)
	_tier_chip.points = [Vector2(22, 0), Vector2(300, 0), Vector2(300, 52), Vector2(278, 74), Vector2(0, 74), Vector2(0, 22)]
	_tier_chip.fill = NAVY
	_tier_chip.border_w = 4.0
	c.add_child(_tier_chip)
	_tier_badge = TextureRect.new()
	_tier_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tier_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tier_badge.position = Vector2(948, 31)
	_tier_badge.size = Vector2(56, 56)
	_tier_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(_tier_badge)
	_tier_label = _label("", 30, Color.WHITE, _arcade)
	_tier_label.name = "Tier"
	_tier_label.position = Vector2(1014, 36)
	_tier_label.size = Vector2(206, 46)
	c.add_child(_tier_label)

	# ---- stats: four plates in a light frame.
	var frame := Shape.new()
	frame.position = Vector2(860, 118)
	frame.size = Vector2(380, 392)
	frame.points = [Vector2(0, 18), Vector2(18, 0), Vector2(380, 0), Vector2(380, 374), Vector2(362, 392), Vector2(0, 392)]
	frame.fill = Color(1, 1, 1, 0.16)
	frame.border = Color(0.86, 0.96, 1.0, 0.95)
	frame.border_w = 3.0
	c.add_child(frame)
	var rows := [["hp", "heart", "HP"], ["damage", "burst", "DAMAGE"], ["reload", "reload", "RELOAD"], ["speed", "chevrons", "TOP SPEED"]]
	for i in rows.size():
		var r: Array = rows[i]
		var y: float = 132.0 + i * 94.0
		var row := Shape.new()
		row.name = "Stat_%s" % r[0]
		row.position = Vector2(874, y)
		row.size = Vector2(352, 82)
		row.points = [Vector2(14, 0), Vector2(352, 0), Vector2(352, 64), Vector2(334, 82), Vector2(0, 82), Vector2(0, 14)]
		row.fill = NAVY
		row.border = BLUE
		row.border_w = 3.0
		row.right_accent = YELLOW
		c.add_child(row)
		var g := Glyph.new()
		g.kind = r[1]
		g.position = Vector2(888, y + 15)
		g.size = Vector2(52, 52)
		c.add_child(g)
		var l := _label(r[2], 23, Color.WHITE, _arcade_lite)
		l.name = "StatName_%s" % r[0]
		l.position = Vector2(950, y + 12)
		l.size = Vector2(150, 34)
		c.add_child(l)
		_stat_labels[r[0]] = l
		var u := _label("", 20, Color.WHITE, _arcade_lite)
		u.name = "Unit_%s" % r[0]
		u.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		u.position = Vector2(1120, y + 22)
		u.size = Vector2(90, 46)
		c.add_child(u)
		_units[r[0]] = u
		var note := _label("", 14, CYAN_TXT, null)
		note.position = Vector2(951, y + 46)
		note.size = Vector2(150, 24)
		c.add_child(note)
		_notes[r[0]] = note
		var v := _label("", 38, Color.WHITE, _arcade)
		v.name = "Value_%s" % r[0]
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.position = Vector2(1040, y + 14)
		v.size = Vector2(170, 54)
		c.add_child(v)
		_values[r[0]] = v

	# ---- POWER PLAY (yellow) and PERK (blue) panels.
	var pp := _ability_panel(Vector2(0, 540), Vector2(600, 216), YELLOW, NAVY_DEEP, "bolt", "POWER PLAY")
	pp[0].name = "PowerPlay"
	pp[1].name = "AbilityName_pp"
	pp[2].name = "AbilityText_pp"
	_pp_name = pp[1]
	_pp_text = pp[2]
	var pk := _ability_panel(Vector2(632, 540), Vector2(608, 216), SKY, NAVY_DEEP, "star", "PERK")
	pk[0].name = "Perk"
	pk[1].name = "AbilityName_perk"
	pk[2].name = "AbilityText_perk"
	_perk_name = pk[1]
	_perk_text = pk[2]


## [panel Shape, name Label, text Label]
func _ability_panel(pos: Vector2, sz: Vector2, accent: Color, tab_text: Color, glyph: String, title: String) -> Array:
	var c := _card
	var body := Shape.new()
	body.position = pos + Vector2(0, 46)
	body.size = sz - Vector2(0, 46)
	var w := body.size.x
	var h := body.size.y
	body.points = [Vector2(0, 0), Vector2(w - 26, 0), Vector2(w, 26), Vector2(w, h - 30), Vector2(w - 30, h), Vector2(26, h), Vector2(0, h - 26)]
	body.fill = NAVY
	body.border = accent if accent == YELLOW else BLUE
	body.border_w = 5.0
	body.inner = BLUE if accent == YELLOW else SKY.darkened(0.2)
	c.add_child(body)
	var tab := Shape.new()
	tab.position = pos + Vector2(74, 10)
	tab.size = Vector2(sz.x * 0.62, 62)
	var tw := tab.size.x
	tab.points = [Vector2(0, 0), Vector2(tw - 22, 0), Vector2(tw, 22), Vector2(tw - 26, 62), Vector2(0, 62)]
	tab.fill = accent
	tab.border = accent.lightened(0.35)
	tab.border_w = 2.0
	c.add_child(tab)
	var hexs := Shape.new()
	hexs.position = pos + Vector2(4, 0)
	hexs.size = Vector2(108, 94)
	hexs.points = [Vector2(27, 0), Vector2(81, 0), Vector2(108, 47), Vector2(81, 94), Vector2(27, 94), Vector2(0, 47)]
	hexs.fill = NAVY_DEEP if accent == YELLOW else Color(0.1, 0.3, 0.75)
	hexs.border = accent
	hexs.border_w = 5.0
	c.add_child(hexs)
	var g := Glyph.new()
	g.kind = glyph
	g.color = YELLOW if accent == YELLOW else Color.WHITE
	g.position = pos + Vector2(30, 19)
	g.size = Vector2(56, 56)
	c.add_child(g)
	var t := _label(title, 34, tab_text, _arcade)
	t.position = pos + Vector2(126, 16)
	t.size = Vector2(tw - 70, 50)
	c.add_child(t)
	var n := _label("", 22, accent.lerp(Color.WHITE, 0.15), _arcade_lite)
	n.name = "AbilityName"
	n.position = pos + Vector2(34, 104)
	n.size = Vector2(sz.x - 64, 32)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.add_child(n)
	var d := _label("", 19, Color.WHITE, null)
	d.name = "AbilityText"
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.position = pos + Vector2(34, 136)
	d.size = Vector2(sz.x - 64, 76)
	d.add_theme_constant_override("line_spacing", 0)
	c.add_child(d)
	return [body, n, d]


func _label(t: String, font_size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = t
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Scales the card into the space right of the list (keeps the mockup's proportions).
func _fit_card() -> void:
	if _card == null:
		return
	var left := 34.0 + LIST_W + 34.0
	var area := Rect2(left, 108.0, size.x - left - 34.0, size.y - 108.0 - 20.0)
	var s := minf(area.size.x / DESIGN.x, area.size.y / DESIGN.y)
	_card.scale = Vector2(s, s)
	_card.position = area.position + (area.size - DESIGN * s) * Vector2(0.5, 0.0)


# ------------------------------------------------------------------ list

## The owned tanks (Daniel: owned only), in roster order. Rebuilt when ownership changes.
func rebuild_list() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	tiles.clear()
	menu._tank_buttons.clear()
	for i in menu._tanks.size():
		var d: TankData = menu._tanks[i]
		if Progression.owns(d.key()):
			var b := _tile(i, d)
			_list.add_child(b)
			tiles[d.key()] = b
			menu._tank_buttons.append(b)
	_count.text = "%d / %d TANKS OWNED" % [tiles.size(), menu._tanks.size()]
	_mark()


func _tile(i: int, d: TankData) -> Button:
	var b := Button.new()
	b.name = "Tile_%s" % d.key()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LIST_W, TILE_H)
	b.clip_contents = true
	var tc := Tiers.color(d.tier)
	b.add_theme_stylebox_override("normal", _flat(NAVY, tc.darkened(0.15), 3, 8))
	b.add_theme_stylebox_override("hover", _flat(NAVY.lightened(0.1), tc.lightened(0.3), 3, 8))
	b.add_theme_stylebox_override("pressed", _flat(Color(0.16, 0.3, 0.5), YELLOW, 5, 8))
	b.add_theme_stylebox_override("hover_pressed", _flat(Color(0.18, 0.33, 0.55), YELLOW.lightened(0.3), 5, 8))
	var icon := TextureRect.new()
	icon.name = "Icon"
	var p := "res://textures/ui/collection/icon_%s.webp" % d.key()
	icon.texture = load(p) if ResourceLoader.exists(p) else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(12, 8)
	icon.size = Vector2(LIST_W - 24, TILE_H - 46)
	b.add_child(icon)
	var badge := TextureRect.new()
	badge.texture = Tiers.badge(d.tier)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(10, TILE_H - 36)
	badge.size = Vector2(26, 26)
	b.add_child(badge)
	var nl := _label(d.display_name.to_upper(), 19, Color.WHITE, _arcade_lite)
	nl.position = Vector2(42, TILE_H - 38)
	nl.size = Vector2(LIST_W - 52, 30)
	b.add_child(nl)
	var pad := _label("ON PAD", 12, NAVY_DEEP, null)
	pad.name = "OnPad"
	pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ps := _flat(YELLOW, YELLOW, 0, 4)
	ps.content_margin_left = 6
	ps.content_margin_right = 6
	ps.content_margin_top = 0
	ps.content_margin_bottom = 0
	pad.add_theme_stylebox_override("normal", ps)
	pad.position = Vector2(LIST_W - 70, 8)
	pad.size = Vector2(60, 20)
	pad.visible = false
	b.add_child(pad)
	b.set_meta("tank_index", i)
	b.set_meta("key", d.key())
	b.tooltip_text = "%s · %s" % [d.display_name, Tiers.label(d.tier).capitalize()]
	b.pressed.connect(_tile_pressed.bind(d.key()))
	return b


func _tile_pressed(key: String) -> void:
	if _moved: # the release that ends a drag doesn't pick
		_mark()
		return
	pick(key)


## Tap on a tile: show the tank and put it on the pad (PLAY drives it).
func pick(key: String) -> void:
	if not Progression.owns(key):
		return
	menu._select_tank(menu._index_of("res://data/tanks/%s.tres" % key))
	show_tank(key)


func _mark() -> void:
	var pad_key := ""
	if GameConfig.tank_path != "" and ResourceLoader.exists(GameConfig.tank_path):
		pad_key = (load(GameConfig.tank_path) as TankData).key()
	for k in tiles:
		var b: Button = tiles[k]
		if not is_instance_valid(b):
			continue
		b.set_pressed_no_signal(k == _key)
		var op := b.get_node_or_null("OnPad")
		if op != null:
			op.visible = k == pad_key


# ------------------------------------------------------------------ detail

func show_tank(key: String) -> void:
	if key == "":
		return
	var d: TankData = load("res://data/tanks/%s.tres" % key)
	if d == null:
		return
	var changed := key != _key
	_key = key
	_name.text = d.display_name.to_upper()
	var fs := 58
	var f: Font = _arcade
	while fs > 34 and f.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 470.0:
		fs -= 2
	_name.add_theme_font_size_override("font_size", fs)
	_role.text = "  ·  ".join(d.role.to_upper().split("/"))
	var tc := Tiers.color(d.tier)
	_tier_chip.border = tc
	_tier_chip.top_band = tc
	_tier_chip.queue_redraw()
	_tier_badge.texture = Tiers.badge(d.tier)
	_tier_label.text = Tiers.label(d.tier)
	_tier_label.add_theme_color_override("font_color", tc.lerp(Color.WHITE, 0.25))
	var p := "res://textures/ui/collection/%s.webp" % key
	_art.texture = load(p) if ResourceLoader.exists(p) else null
	# Stats straight from TankData (Daniel's doc numbers).
	_values.hp.text = "%d" % d.max_hp
	_values.damage.text = "%d" % d.shell_damage
	var rl := d.reload_time
	_values.reload.text = ("%.2fs" % rl) if rl < 0.1 else (("%.1fs" % rl) if absf(rl - roundf(rl)) > 0.01 else "%ds" % roundi(rl))
	_values.speed.text = "%d" % roundi(d.forward_speed * 3.6)
	_units.speed.text = "KMH"
	_notes.hp.text = ""
	_notes.damage.text = "PEN %d MM" % int(d.shell_penetration)
	_notes.reload.text = ("%d-ROUND MAG · %ss" % [d.magazine_size, _num(d.clip_reload)]) if d.magazine_size > 1 else ""
	_notes.speed.text = ""
	_fit_stats()
	var info: Array = AbilityKit.INFO.get(key, ["-", "-", 0.0])
	var short: Array = AbilityKit.SHORT.get(key, ["", ""])
	_pp_name.text = String(info[0]).to_upper()
	_pp_text.text = short[0]
	_perk_name.text = String(info[1]).to_upper()
	_perk_text.text = short[1]
	_mark()
	if changed:
		_reveal(key)
	if changed and is_inside_tree():
		_art.modulate.a = 0.0
		_art.pivot_offset = _art.size * 0.5
		_art.scale = Vector2(0.94, 0.94)
		var tw := _art.create_tween().set_parallel(true)
		tw.tween_property(_art, "modulate:a", 1.0, 0.18)
		tw.tween_property(_art, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Value (and unit) right-aligned in each plate, shrunk until it clears the stat name.
func _fit_stats() -> void:
	const RIGHT := 1212.0
	for id in _values:
		var v: Label = _values[id]
		var u: Label = _units[id]
		var l: Label = _stat_labels[id]
		var lend := l.position.x + _arcade_lite.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 12.0
		var uw := 0.0
		if u.text != "":
			uw = _arcade_lite.get_string_size(u.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 6.0
		u.position.x = RIGHT - 90.0
		var fs := 40
		while fs > 22 and _arcade.get_string_size(v.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > RIGHT - uw - lend:
			fs -= 1
		v.add_theme_font_size_override("font_size", fs)
		v.size.x = RIGHT - uw - lend
		v.position.x = lend


## Scrolls the list so the shown tank's tile is in view (after the list has laid out).
func _reveal(key: String) -> void:
	if not is_inside_tree():
		await ready
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_scroll) and tiles.has(key) and is_instance_valid(tiles[key]) and not _down:
		_scroll.ensure_control_visible(tiles[key])


static func _num(v: float) -> String:
	return ("%d" % roundi(v)) if absf(v - roundf(v)) < 0.01 else "%.1f" % v


# ------------------------------------------------------------------ input

## Drag (touch arrives as emulated mouse) or the wheel scrolls the list; a drag never picks.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _scroll == null or menu._overlay != null:
		return
	var area := _scroll.get_global_rect()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_moved = false
				_down = area.has_point(mb.position)
				_down_y = mb.position.y
				_down_scroll = _scroll.scroll_vertical
			else:
				_down = false
				if _moved:
					set_deferred("_moved", false)
		elif mb.pressed and area.has_point(mb.position) and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll.scroll_vertical += (-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1) * 110
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _down:
		var dy: float = (event as InputEventMouseMotion).position.y - _down_y
		if absf(dy) > 14.0:
			_moved = true
		if _moved:
			_scroll.scroll_vertical = int(_down_scroll - dy)


static func _flat(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s


# ------------------------------------------------------------------ drawn parts

## Light blue backdrop with diagonal streaks (the mockup's arcade background).
class Backdrop extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var n := 24
		for i in n:
			var y0: float = size.y * i / n
			var c: Color = BG_TOP.lerp(BG_BOTTOM, float(i) / (n - 1))
			draw_rect(Rect2(0, y0, size.x, size.y / n + 1.0), c)
		# Streaks: slanted bands, a few bright, most faint (fixed layout, no randomness).
		var specs := [[0.04, 46, 0.1], [0.13, 14, 0.2], [0.22, 90, 0.07], [0.37, 22, 0.16], [0.46, 8, 0.3],
			[0.58, 120, 0.06], [0.7, 30, 0.14], [0.78, 10, 0.26], [0.88, 64, 0.08], [0.97, 18, 0.18]]
		var slant := size.y * 0.55
		for s in specs:
			var x: float = s[0] * (size.x + slant) - slant * 0.5
			var w: float = s[1]
			var col := Color(1, 1, 1, s[2])
			draw_colored_polygon(PackedVector2Array([Vector2(x + slant, 0), Vector2(x + slant + w, 0), Vector2(x + w, size.y), Vector2(x, size.y)]), col)
		# Soft vignette at the bottom so the panels sit on something.
		draw_rect(Rect2(0, size.y * 0.86, size.x, size.y * 0.14), Color(0.1, 0.3, 0.55, 0.12))
		draw_rect(r, Color(1, 1, 1, 0.0))


## Soft floor shadow under the tank art: stacked translucent ellipses.
class Shadow extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		for i in 6:
			var k: float = 1.0 - i * 0.14
			var pts := PackedVector2Array()
			for a in 40:
				var t: float = TAU * a / 40.0
				pts.append(c + Vector2(cos(t) * c.x * k, sin(t) * c.y * k))
			draw_colored_polygon(pts, Color(0.05, 0.16, 0.32, 0.07))


## An angular arcade frame: filled polygon, a thick border, optional inner line, a coloured
## band along the top edge and an accent block at the right end. `points` are in local px.
class Shape extends Control:
	var points: Array = []
	var fill := Color(0.1, 0.15, 0.23)
	var border := Color(0.12, 0.55, 1.0)
	var border_w := 3.0
	var inner := Color(0, 0, 0, 0)
	var top_band := Color(0, 0, 0, 0)
	var right_accent := Color(0, 0, 0, 0)
	var mode := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if mode == "stripes":
			# Blue and yellow slanted stripes trailing the name plate.
			var cols := [Color(0.12, 0.55, 1.0), Color(0.3, 0.75, 1.0), Color(1.0, 0.8, 0.13), Color(1.0, 0.8, 0.13, 0.55)]
			var xs := [10.0, 52.0, 104.0, 150.0]
			var ws := [30.0, 26.0, 34.0, 18.0]
			for i in cols.size():
				var x: float = xs[i]
				var w: float = ws[i]
				draw_colored_polygon(PackedVector2Array([Vector2(x + 60, 0), Vector2(x + 60 + w, 0), Vector2(x + w, size.y), Vector2(x, size.y)]), cols[i])
			return
		var pts := PackedVector2Array(points if not points.is_empty() else [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		draw_colored_polygon(pts, fill)
		if top_band.a > 0.0:
			# A thin band hugging the top edge (inside the frame).
			var y := border_w + 2.0
			draw_line(Vector2(pts[0].x + border_w + 4.0, y + 2.0), Vector2(pts[1].x - border_w - 18.0, y + 2.0), top_band, 4.0)
		if right_accent.a > 0.0:
			var x1 := size.x
			draw_colored_polygon(PackedVector2Array([Vector2(x1 - 10, 6), Vector2(x1, 6), Vector2(x1, size.y - 22), Vector2(x1 - 10, size.y - 16)]), right_accent)
		var loop := pts.duplicate()
		loop.append(pts[0])
		if inner.a > 0.0:
			var c := Vector2.ZERO
			for p in pts:
				c += p
			c /= pts.size()
			var inl := PackedVector2Array()
			for p in loop:
				inl.append(p + (c - p).normalized() * (border_w + 3.0))
			draw_polyline(inl, inner, 2.0, true)
		draw_polyline(loop, border, border_w, true)
		# Round off the joins.
		for p in pts:
			draw_circle(p, border_w * 0.5, border)


## Flat icons for the stat rows and the ability panels, drawn in a square.
class Glyph extends Control:
	var kind := "heart"
	var color := Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) * 0.5
		var c := o + Vector2(s, s) * 0.5
		match kind:
			"heart":
				var pts := PackedVector2Array()
				for i in 48:
					var t: float = TAU * i / 48.0
					var x: float = 16.0 * pow(sin(t), 3)
					var y: float = -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
					pts.append(c + Vector2(x, y + 1.5) * (s / 36.0))
				draw_colored_polygon(pts, color)
			"burst":
				var pts := PackedVector2Array()
				for i in 16:
					var t: float = TAU * i / 16.0 - PI / 2.0
					var r: float = s * (0.5 if i % 2 == 0 else 0.22)
					pts.append(c + Vector2(cos(t), sin(t)) * r)
				draw_colored_polygon(pts, color)
			"reload":
				var r := s * 0.36
				draw_arc(c, r, deg_to_rad(-60), deg_to_rad(250), 32, color, s * 0.1, true)
				var tip := c + Vector2(cos(deg_to_rad(-60)), sin(deg_to_rad(-60))) * r
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.2, -s * 0.06), tip + Vector2(s * 0.08, -s * 0.16), tip + Vector2(s * 0.04, s * 0.16)]), color)
				draw_line(c, c + Vector2(0, -r * 0.62), color, s * 0.08, true)
				draw_line(c, c + Vector2(r * 0.5, r * 0.2), color, s * 0.08, true)
			"chevrons":
				for k in 2:
					var x0: float = o.x + s * (0.1 + 0.36 * k)
					draw_colored_polygon(PackedVector2Array([Vector2(x0, o.y + s * 0.12), Vector2(x0 + s * 0.2, o.y + s * 0.12), Vector2(x0 + s * 0.48, c.y), Vector2(x0 + s * 0.2, o.y + s * 0.88), Vector2(x0, o.y + s * 0.88), Vector2(x0 + s * 0.28, c.y)]), color)
			"bolt":
				var p := [Vector2(0.62, 0.0), Vector2(0.18, 0.56), Vector2(0.46, 0.56), Vector2(0.34, 1.0), Vector2(0.84, 0.38), Vector2(0.54, 0.38), Vector2(0.7, 0.0)]
				var pts := PackedVector2Array()
				for q in p:
					pts.append(o + (q as Vector2) * s)
				draw_colored_polygon(pts, color)
			"star":
				var pts := PackedVector2Array()
				for i in 10:
					var t: float = TAU * i / 10.0 - PI / 2.0
					pts.append(c + Vector2(cos(t), sin(t)) * s * (0.5 if i % 2 == 0 else 0.22))
				draw_colored_polygon(pts, color)
			"chevron_up":
				var w := s * 0.16
				draw_polyline(PackedVector2Array([o + Vector2(s * 0.12, s * 0.7), o + Vector2(s * 0.5, s * 0.3), o + Vector2(s * 0.88, s * 0.7)]), color, w, true)
