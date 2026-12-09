class_name MatchFoundBanner
extends CanvasLayer
## MATCH FOUND (Daniel's reference, 2026-12-09): plays over the whole screen when an online
## match is on (the lobby filled up, or the host pressed START). Net (scripts/autoload/net.gd)
## starts it on the relay's "go", which reaches the host and every client at the same moment,
## and only loads the match once `held` fires. It sits on the root above the loading screen
## (layer 110 > 100), so it covers the scene change and fades away once the new scene is in.
##
## Art: textures/ui/match_found/ (bar, badge, letters) cut from the reference by
## tools/make_match_found_art.py; PARTS places them in the 2000x750 source. Everything
## here works in those source pixels, centred on (1000, 375), and the stage is scaled to fit.
## Fake glow only: additive CanvasItemMaterial quads with gradient textures. No shaders.
##
## Timeline (s, Hark's picks): 0 backdrop fades in, 0.06 whoosh, the two bar halves slide in
## from the sides and slam at 0.36 (flash + shake), 0.30 the badge drops in (lands 0.54), 0.56
## the letters punch in (land 0.72), 0.72 light streaks sweep, 0.95 shine across the letters,
## 0.85 mode + team counts under the bar; held at HOLD (2.5 s), then fades out once the match
## scene is up. The whole thing is a pure function of time (_apply), so stills can seek.
##
## Dev preview: ?matchfound=1 (web) / OVERMATCH_MATCHFOUND=1 plays it once over the garage.
## MATCHFOUND=0 (tests) turns it off: Net then loads the match at once like before.

signal held ## the hold is over: load the match now
signal gone ## faded out and freed

const DIR := "res://textures/ui/match_found/"
const SRC := Vector2(2000, 750)
const CENTER := Vector2(1000, 375)
const T_SLAM := 0.36
const T_BADGE := 0.30
const T_BADGE_LAND := 0.54
const T_TEXT := 0.56
const T_TEXT_LAND := 0.72
const T_STREAKS := 0.72
const T_SHINE := 0.95
const T_INFO := 0.85
const HOLD := 2.5
const OUT := 0.4
const YELLOW := Color(1.0, 0.82, 0.12)
## Where each layer sits in the 2000x750 source: copied from parts.json that
## tools/make_match_found_art.py writes (a .json isn't exported, so it's copied here).
const PARTS := {
	"bar": Rect2(0, 126, 2000, 516),
	"badge": Rect2(696, 45, 609, 304),
	"text": Rect2(331, 312, 1367, 149),
}

const SND_WHOOSH := preload("res://audio/sfx_jet_flyby.ogg")
const SND_SLAM := preload("res://audio/mine_stick.ogg")
const SND_CLUNK := preload("res://audio/clamp_latch.ogg")

## The banner that's up now (tests read it).
static var active: MatchFoundBanner = null
static var _dev_done := false

var t := 0.0
var preview := false ## dev preview: fades out on its own after the hold
var auto := true ## false: stills drive the clock with seek()
var mode_title := ""
var info := ""

var _root: Control
var _back: ColorRect
var _vignette: TextureRect
var _stage: Control
var _bar_l: Control
var _bar_r: Control
var _badge: TextureRect
var _badge_glow: TextureRect
var _text: TextureRect
var _text_glow: TextureRect
var _flash: TextureRect
var _flash2: TextureRect
var _shine_clip: Control
var _shine: TextureRect
var _streaks: Array = [] ## [rect, y, delay, speed, length]
var _info_box: Control
var _mode_lbl: Label
var _info_lbl: Label
var _whoosh: AudioStreamPlayer
var _held_sent := false
var _sounds := {}
var _out_t := -1.0
var _scene: Node
var _scene_frames := 0
var _scale := 1.0
var _add: CanvasItemMaterial
var _start_ms := 0


## Whether the banner plays at all (MATCHFOUND=0 turns it off for tests).
static func enabled() -> bool:
	return OS.get_environment("MATCHFOUND") != "0"


## Puts the banner up on the tree root. mode_title e.g. "TEAM DEATHMATCH"; info e.g. "5 v 5  ·  2 PLAYERS  ·  8 BOTS".
static func show_on(tree: SceneTree, p_mode_title: String, p_info: String) -> MatchFoundBanner:
	if active != null and is_instance_valid(active):
		active.queue_free()
	var b := MatchFoundBanner.new()
	b.mode_title = p_mode_title
	b.info = p_info
	active = b
	tree.root.add_child(b)
	return b


## The dev trigger (?matchfound=1 / OVERMATCH_MATCHFOUND=1), once per run, over the garage.
static func dev_preview(tree: SceneTree) -> void:
	if _dev_done:
		return
	_dev_done = true
	var k := OS.get_environment("OVERMATCH_MATCHFOUND")
	if k == "" and OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('matchfound') || ''", true)
		if q is String:
			k = q
	if k.strip_edges() == "" or k.strip_edges() == "0":
		return
	var b := show_on(tree, GameConfig.mode_title(GameConfig.MODE_TDM).to_upper(), "5 v 5  ·  3 PLAYERS  ·  7 BOTS")
	b.preview = true


## "5 v 5  ·  2 PLAYERS  ·  8 BOTS" from the relay's roster ([[peer, tag, team, tank]]).
static func team_line(roster: Array, bots: bool) -> String:
	var a := 0
	var b := 0
	for e in roster:
		if int(e[2]) == 0:
			a += 1
		else:
			b += 1
	a = mini(a, 5)
	b = mini(b, 5)
	var humans := a + b
	var s := "%d PLAYER%s" % [humans, "" if humans == 1 else "S"]
	if bots:
		var nb := 10 - humans
		return "5 v 5  ·  %s  ·  %d BOT%s" % [s, nb, "" if nb == 1 else "S"] if nb > 0 else "5 v 5  ·  %s" % s
	return "%d v %d  ·  HUMANS ONLY" % [a, b]


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add = CanvasItemMaterial.new()
	_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_scene = get_tree().current_scene
	_start_ms = Time.get_ticks_msec()
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_apply(0.0)


func _exit_tree() -> void:
	if active == self:
		active = null


# ------------------------------------------------------------------ build

func _tex(name: String) -> Texture2D:
	return load(DIR + name) as Texture2D


func _part(key: String) -> Rect2:
	return PARTS.get(key, Rect2(Vector2.ZERO, SRC))


func _rect(parent: Control, tex: Texture2D, r: Rect2, additive := false) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = r.position - CENTER
	tr.size = r.size
	tr.pivot_offset = r.size * 0.5
	if additive:
		tr.material = _add
	parent.add_child(tr)
	return tr


static func _radial(inner: Color, outer: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	return gt


static func _streak_tex(c: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 0.92, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.55), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	return gt


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP # nothing under it takes clicks while it's up
	add_child(_root)
	_back = ColorRect.new()
	_back.color = Color(0.01, 0.015, 0.04, 1.0)
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_back)
	_vignette = TextureRect.new()
	_vignette.texture = _radial(Color(0.10, 0.16, 0.32, 1.0), Color(0, 0, 0, 0))
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)

	# big soft flash behind everything at the slam
	_flash = _rect(_stage, _radial(Color(1.0, 0.85, 0.4, 1.0), Color(1, 0.6, 0.1, 0)), Rect2(CENTER - Vector2(1100, 420), Vector2(2200, 840)), true)

	# the bar: two halves (+ edge columns stretched outwards for screens wider than the art)
	var bar_tex := _tex("bar.webp")
	var br := _part("bar")
	_bar_l = Control.new()
	_bar_r = Control.new()
	for side in 2:
		var holder: Control = _bar_l if side == 0 else _bar_r
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(holder)
		var half := AtlasTexture.new()
		half.atlas = bar_tex
		half.region = Rect2(side * br.size.x * 0.5, 0, br.size.x * 0.5, br.size.y)
		_rect(holder, half, Rect2(br.position.x + side * br.size.x * 0.5, br.position.y, br.size.x * 0.5, br.size.y))
		var edge := AtlasTexture.new()
		edge.atlas = bar_tex
		edge.region = Rect2(2 if side == 0 else br.size.x - 4, 0, 2, br.size.y)
		var ex: float = br.position.x - 3000.0 if side == 0 else br.end.x
		_rect(holder, edge, Rect2(ex, br.position.y, 3000.0, br.size.y))

	_flash2 = _rect(_stage, _radial(Color(1, 1, 0.9, 1.0), Color(1, 0.8, 0.3, 0)), Rect2(CENTER - Vector2(520, 160), Vector2(1040, 320)), true)

	var tr := _part("text")
	_text = _rect(_stage, _tex("text.webp"), tr)
	_text_glow = _rect(_stage, _text.texture, tr, true)
	_shine_clip = Control.new()
	_shine_clip.clip_contents = true
	_shine_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine_clip.position = tr.position - CENTER
	_shine_clip.size = tr.size
	_stage.add_child(_shine_clip)
	_shine = TextureRect.new()
	_shine.texture = _streak_tex(Color(1, 0.95, 0.7))
	_shine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shine.stretch_mode = TextureRect.STRETCH_SCALE
	_shine.material = _add
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.size = Vector2(260, tr.size.y * 1.6)
	_shine.rotation = deg_to_rad(-0.0)
	_shine_clip.add_child(_shine)

	var bgr := _part("badge")
	_badge = _rect(_stage, _tex("badge.webp"), bgr)
	_badge_glow = _rect(_stage, _badge.texture, bgr, true)

	# light streaks: [rect, y, delay, speed px/s, length, colour]
	var st := _streak_tex(YELLOW)
	var specs := [
		[262.0, 0.00, 5200.0, 900.0, 9.0], [500.0, 0.05, 6000.0, 1100.0, 7.0],
		[210.0, 0.12, 4600.0, 700.0, 6.0], [548.0, 0.16, 5600.0, 800.0, 6.0],
		[300.0, 0.30, 4200.0, 600.0, 4.0], [470.0, 0.38, 5000.0, 700.0, 4.0],
		[595.0, 0.22, 4400.0, 500.0, 4.0], [168.0, 0.44, 3800.0, 500.0, 4.0],
	]
	for i in specs.size():
		var s: Array = specs[i]
		var r := TextureRect.new()
		r.texture = st
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.material = _add
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = Vector2(s[3], s[4])
		r.flip_h = i % 2 == 1 # every other one runs right to left
		_stage.add_child(r)
		_streaks.append([r, s[0], s[1], s[2], s[3]])

	# mode + team counts under the bar
	_info_box = VBoxContainer.new()
	(_info_box as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	(_info_box as VBoxContainer).add_theme_constant_override("separation", 2)
	_info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_info_box)
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 1.0
	bold.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	var lite := FontVariation.new()
	lite.base_font = ThemeDB.fallback_font
	lite.variation_embolden = 0.4
	lite.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	_mode_lbl = Label.new()
	_mode_lbl.text = mode_title
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.add_theme_font_override("font", bold)
	_mode_lbl.add_theme_font_size_override("font_size", 54)
	_mode_lbl.add_theme_color_override("font_color", YELLOW)
	_mode_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_mode_lbl.add_theme_constant_override("outline_size", 8)
	_info_box.add_child(_mode_lbl)
	_info_lbl = Label.new()
	_info_lbl.text = info
	_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_lbl.add_theme_font_override("font", lite)
	_info_lbl.add_theme_font_size_override("font_size", 38)
	_info_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_info_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_info_lbl.add_theme_constant_override("outline_size", 6)
	_info_box.add_child(_info_lbl)
	_info_box.size = Vector2(1600, 120)
	_info_box.position = Vector2(-800, 612 - CENTER.y)


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	# full width (the bar runs off both edges like the art), but never taller than the screen
	_scale = minf(vp.x / SRC.x * 1.02, vp.y * 0.96 / SRC.y)
	_stage.position = vp * 0.5
	_vignette.size = Vector2(vp.x * 1.3, vp.y * 1.5)
	_vignette.position = (vp - _vignette.size) * 0.5


# ------------------------------------------------------------------ timeline

func _process(delta: float) -> void:
	if not auto:
		return
	t += minf(delta, 0.1)
	# The hold ends on the wall clock, so a slow machine (frames over 0.1 s, where the animation
	# runs slow) still loads the match when everyone else does; its animation jumps to the end.
	if not _held_sent and (Time.get_ticks_msec() - _start_ms) / 1000.0 >= HOLD:
		t = maxf(t, HOLD)
	_sound_cues()
	if not _held_sent and t >= HOLD:
		_held_sent = true
		held.emit()
		if preview:
			close()
	if _out_t < 0.0 and _held_sent and not preview:
		# fade once the match scene is in and has drawn a couple of frames
		var cur := get_tree().current_scene
		if cur != null and cur != _scene:
			_scene_frames += 1
			if _scene_frames > 3:
				close()
	if _out_t < 0.0 and t > HOLD + 25.0:
		close() # never strand it
	_apply(t)
	if _out_t >= 0.0 and t >= _out_t + OUT:
		gone.emit()
		queue_free()


## Fade out now (match loaded, preview done, or the online match fell through).
func close() -> void:
	if _out_t < 0.0:
		_out_t = t
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Stills: jump to a time (no sounds).
func seek(p_t: float) -> void:
	auto = false
	t = p_t
	_apply(t)


func _sound_cues() -> void:
	if _cue("whoosh", 0.06):
		_whoosh = _sfx(SND_WHOOSH, -7.0, 1.8)
	if _cue("whoosh_off", 0.9) and _whoosh != null and is_instance_valid(_whoosh):
		_whoosh.create_tween().tween_property(_whoosh, "volume_db", -60.0, 0.4)
	if _cue("slam", T_SLAM):
		_sfx(SND_SLAM, 0.0, 0.62)
		_sfx(SND_SLAM, -4.0, 0.45)
	if _cue("badge", T_BADGE_LAND):
		_sfx(SND_CLUNK, -5.0, 1.15)
	if _cue("text", T_TEXT_LAND):
		_sfx(SND_SLAM, -3.0, 0.85)


func _cue(k: String, at: float) -> bool:
	if t >= at and not _sounds.has(k):
		_sounds[k] = true
		return true
	return false


func _sfx(stream: AudioStream, db: float, pitch: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "Master"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


static func _k(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)


static func _out_expo(x: float) -> float:
	return 1.0 if x >= 1.0 else 1.0 - pow(2.0, -10.0 * x)


static func _out_back(x: float) -> float:
	var c := 1.9
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)


static func _pulse(x: float, at: float, decay: float) -> float:
	return 0.0 if x < at else exp(-(x - at) / decay)


func _apply(tt: float) -> void:
	var out := 0.0 if _out_t < 0.0 else _k(tt, _out_t, _out_t + OUT)
	_root.modulate.a = 1.0 - out * out
	# backdrop
	var bk := _k(tt, 0.0, 0.22)
	_back.color.a = 0.88 * bk
	_vignette.modulate.a = 0.8 * bk
	# shake after each impact
	var sh := 16.0 * _pulse(tt, T_SLAM, 0.07) + 6.0 * _pulse(tt, T_TEXT_LAND, 0.06) + 4.0 * _pulse(tt, T_BADGE_LAND, 0.06)
	var shake := Vector2(sin(tt * 91.0), cos(tt * 73.0)) * sh
	var vp := get_viewport().get_visible_rect().size
	_stage.position = vp * 0.5 + shake
	var punch := 1.0 + 0.05 * _pulse(tt, T_SLAM, 0.09)
	_stage.scale = Vector2.ONE * _scale * punch * (1.0 + 0.05 * out)
	# bar halves slide in from the sides
	var bp := _out_expo(_k(tt, 0.06, T_SLAM))
	_bar_l.position.x = -2200.0 * (1.0 - bp)
	_bar_r.position.x = 2200.0 * (1.0 - bp)
	_bar_l.modulate.a = _k(tt, 0.06, 0.14)
	_bar_r.modulate.a = _bar_l.modulate.a
	_flash.modulate.a = 0.85 * _pulse(tt, T_SLAM, 0.16) + 0.12 * _k(tt, T_SLAM, T_SLAM + 0.3) * (0.8 + 0.2 * sin(tt * 3.0))
	_flash.scale = Vector2.ONE * (0.6 + 0.5 * _k(tt, T_SLAM, T_SLAM + 0.4))
	_flash2.modulate.a = 0.9 * _pulse(tt, T_TEXT_LAND, 0.12) + 0.5 * _pulse(tt, T_SLAM, 0.08)
	# badge drops in from above
	var ba := _k(tt, T_BADGE, T_BADGE_LAND)
	var bb := _out_back(ba) if ba > 0.0 else 0.0
	_badge.visible = tt >= T_BADGE
	_badge.modulate.a = _k(tt, T_BADGE, T_BADGE + 0.08)
	_badge.position.y = _part_y(_badge) - 320.0 * (1.0 - bb)
	_badge.scale = Vector2.ONE * (1.0 + 0.45 * (1.0 - bb))
	_badge_glow.visible = _badge.visible
	_badge_glow.position = _badge.position
	_badge_glow.scale = _badge.scale * (1.0 + 0.08 * _k(tt, T_BADGE_LAND, T_BADGE_LAND + 0.3))
	_badge_glow.modulate.a = 0.75 * _pulse(tt, T_BADGE_LAND, 0.18) + (0.10 + 0.06 * sin(tt * 4.0)) * _k(tt, T_BADGE_LAND, T_BADGE_LAND + 0.4)
	# letters punch in
	var ta := _k(tt, T_TEXT, T_TEXT_LAND)
	var te := 1.0 - pow(1.0 - ta, 3.0)
	_text.visible = tt >= T_TEXT
	_text.modulate.a = _k(tt, T_TEXT, T_TEXT + 0.07)
	_text.scale = Vector2.ONE * (2.1 - 1.1 * te)
	_text_glow.visible = _text.visible
	_text_glow.scale = Vector2.ONE * (1.0 + 0.05 * _k(tt, T_TEXT_LAND, T_TEXT_LAND + 0.3)) if tt >= T_TEXT_LAND else _text.scale
	_text_glow.modulate.a = (0.85 * _pulse(tt, T_TEXT_LAND, 0.11)) if tt >= T_TEXT_LAND else 0.25 * _text.modulate.a
	# shine across the letters (twice)
	var sw := _k(tt, T_SHINE, T_SHINE + 0.45) if tt < T_SHINE + 1.2 else _k(tt, T_SHINE + 1.2, T_SHINE + 1.65)
	_shine.visible = tt >= T_SHINE and sw < 1.0
	_shine.position = Vector2(-300.0 + (_shine_clip.size.x + 300.0) * sw, -_shine_clip.size.y * 0.3)
	_shine.modulate.a = 0.55
	# light streaks: a burst after the letters land, then a slow loop while it holds
	for s in _streaks:
		var r: TextureRect = s[0]
		var start: float = T_STREAKS + float(s[2])
		var lt := tt - start
		var span := SRC.x + float(s[4]) + 800.0
		var period := span / float(s[3]) + 0.9
		if lt < 0.0:
			r.visible = false
			continue
		var loops := int(lt / period)
		var lp := lt - loops * period
		var x := -SRC.x * 0.5 - float(s[4]) - 400.0 + lp * float(s[3])
		if r.flip_h:
			x = -x - float(s[4])
		r.visible = lp * float(s[3]) < span
		r.position = Vector2(x, float(s[1]) - CENTER.y)
		r.modulate.a = 1.0 if loops == 0 else 0.45
	# mode + counts
	var ia := _k(tt, T_INFO, T_INFO + 0.22)
	_info_box.modulate.a = ia
	_info_box.position.y = 612.0 - CENTER.y + 24.0 * (1.0 - _out_expo(ia))


func _part_y(tr: TextureRect) -> float:
	if not tr.has_meta("y0"):
		tr.set_meta("y0", tr.position.y)
	return float(tr.get_meta("y0"))
