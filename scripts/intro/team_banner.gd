class_name TeamBanner
extends Node3D
## One name banner for the team intro (scripts/intro/team_intro.gd): Daniel's gold tech HUD
## banner (textures/banners/team, cut into strips by tools/split_hud_banner.py) with the tank's
## gamer tag and tank name on it. It lives in world space behind its tank, fixed while the
## camera moves (like the end cinematic's banner), turned a little off the camera for depth.
##
## Build (real time, `bt` seconds since it appeared, so it reads even while the action is
## near-frozen):
##   0.00-0.28  glitch: strips flicker in and out at random sideways offsets, cyan ghost copy
##   0.28       slam: everything snaps together, the banner punches in from 125% with a flash
##   0.32-0.60  the tag decodes left to right out of random characters, then slams (scale)
##   0.62-0.92  the tank name slides in underneath, with its tier (badge + RARE/EPIC/...) after it
## Afterwards a strip glitches for a frame now and then. leave() glitches it out.

const DIR := "res://textures/banners/team/"
const TEX_WHOLE := preload("res://textures/banners/team/whole.png")
const SND_TICK := preload("res://audio/ui_type_tick.ogg")
const SND_SLAM := preload("res://audio/cannon_heavy.ogg")
const GLITCH := 0.28
const SLAM := 0.2
const TAG_IN := 0.32
const TAG_DONE := 0.6
const NAME_IN := 0.62
const SCRAMBLE := "#$%&@0123456789ABCDEFGHKMNPRSTVWXZ/\\<>"

var tag := "PLAYER"
var tank_name := ""
var tier := "" ## Tiers id; shown after the tank name in tier colour when set
var accent := Color(0.3, 0.85, 1.0)
var width := 10.0 ## world metres

var _strips: Array[Sprite3D] = []
var _strip_final: Array[Vector3] = []
var _ghost: Sprite3D
var _flash: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _h := 1.0 ## banner height in texture px
var _tag: Label3D
var _name: Label3D
var _tier_label: Label3D
var _tier_badge: Sprite3D
var _body: Node3D
var _t0 := -1.0
var _leave_t := -1.0
var _px := 0.01
var _box := Rect2()
var _rng := RandomNumberGenerator.new()
var _slammed := false
var _tag_slammed := false
var _last_tick := -1
var _tag_size := 1.0
var gone := false


func _ready() -> void:
	_rng.seed = hash(tag)
	var f := FileAccess.open(DIR + "parts.json", FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var w: float = d.size[0]
	var h: float = d.size[1]
	_h = h
	_px = width / w
	var tb: Array = d.text_box
	_box = Rect2(tb[0], tb[1], tb[2], tb[3])
	_body = Node3D.new()
	add_child(_body)
	for s in d.strips:
		var sp := _sprite(load(DIR + s.file), 0)
		var r: Array = s.rect
		var fin := Vector3((r[0] + r[2] * 0.5 - w * 0.5) * _px, (h * 0.5 - r[1] - r[3] * 0.5) * _px, 0.0)
		sp.position = fin
		_strips.append(sp)
		_strip_final.append(fin)
	_ghost = _sprite(TEX_WHOLE, 1)
	_ghost.modulate = Color(accent.r, accent.g, accent.b, 0.0)
	# Slam flash: the banner itself drawn again additively, so it blooms gold-white.
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_texture = TEX_WHOLE
	_flash_mat.albedo_color = Color(1, 1, 1, 0)
	_flash_mat.render_priority = 3
	_flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, h * _px)
	_flash.mesh = q
	_flash.material_override = _flash_mat
	_flash.position = Vector3(0, 0, width * 0.003)
	_body.add_child(_flash)
	# Text sits in the black box, a hair in front of the plate.
	var box_c := Vector3((_box.position.x + _box.size.x * 0.5 - w * 0.5) * _px, (h * 0.5 - _box.position.y - _box.size.y * 0.5) * _px, 0.0)
	var box_h := _box.size.y * _px
	var box_w := _box.size.x * _px
	_tag = _label(tag, 4)
	_tag_size = 0.42 * box_h
	_fit(_tag, tag, _tag_size, box_w * 0.92)
	_tag.position = box_c + Vector3(0, box_h * 0.13, width * 0.006)
	_tag.modulate = Color(1, 1, 1, 0)
	_tag.outline_modulate.a = 0.0
	_name = _label(tank_name, 4)
	_fit(_name, tank_name, 0.17 * box_h, box_w * 0.7)
	_name.modulate = Color(1.0, 0.8, 0.28, 0)
	_name.outline_modulate.a = 0.0
	_name.position = box_c + Vector3(0, -box_h * 0.3, width * 0.006)
	if Tiers.valid(tier) and tank_name != "":
		_add_tier(box_w * 0.86)
	_name.set_meta("final", _name.position)
	for s in _strips:
		s.visible = false
	_body.visible = false


## Name row: NAME  [badge] TIER. The tier pieces are children of the name label so they slide
## with it; their alpha follows it in _name_alpha().
func _add_tier(max_w: float) -> void:
	var font := ThemeDB.fallback_font
	var tt := Tiers.label(tier)
	var wn := font.get_string_size(tank_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.font_size).x
	var wt := font.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.font_size).x
	var cap := float(_name.font_size) * 0.74 # cap height in label px
	var gap := cap * 0.9
	var bh := cap * 1.55 # badge height
	var total := wn + gap + bh + gap * 0.35 + wt
	var ps := _name.pixel_size
	if total * ps > max_w:
		ps = max_w / total
		_name.pixel_size = ps
	var x0 := -total * 0.5
	var name_cx := x0 + wn * 0.5
	_name.position.x += name_cx * ps
	var bx := x0 + wn + gap + bh * 0.5
	_tier_badge = Sprite3D.new()
	_tier_badge.texture = Tiers.badge(tier)
	_tier_badge.pixel_size = bh * ps / float(_tier_badge.texture.get_height())
	_tier_badge.shaded = false
	_tier_badge.double_sided = false
	_tier_badge.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_tier_badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tier_badge.render_priority = 5
	_tier_badge.position = Vector3((bx - name_cx) * ps, cap * 0.04 * ps, 0.001)
	_tier_badge.modulate.a = 0.0
	_name.add_child(_tier_badge)
	_tier_label = Label3D.new()
	_tier_label.text = tt
	_tier_label.font_size = _name.font_size
	_tier_label.pixel_size = ps
	_tier_label.outline_size = _name.outline_size
	_tier_label.outline_modulate = Color(0, 0, 0, 0)
	_tier_label.shaded = false
	_tier_label.double_sided = false
	_tier_label.render_priority = 4
	_tier_label.outline_render_priority = 3
	_tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tier_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tc := Tiers.color(tier).lerp(Color.WHITE, 0.12)
	_tier_label.modulate = Color(tc.r, tc.g, tc.b, 0.0)
	var tx := x0 + wn + gap + bh + gap * 0.35 + wt * 0.5
	_tier_label.position = Vector3((tx - name_cx) * ps, 0, 0)
	_name.add_child(_tier_label)


func _name_alpha(a: float) -> void:
	_name.modulate.a = a
	_name.outline_modulate.a = a * 0.85
	if _tier_label != null:
		_tier_label.modulate.a = a
		_tier_label.outline_modulate.a = a * 0.85
		_tier_badge.modulate.a = a


func _sprite(tex: Texture2D, prio: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = _px
	s.shaded = false
	s.double_sided = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.render_priority = prio
	_body.add_child(s)
	return s


func _label(text: String, prio: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 128
	l.outline_size = 22
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.shaded = false
	l.double_sided = false
	l.render_priority = prio
	l.outline_render_priority = prio - 1
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.add_child(l)
	return l


## Sizes a label so its letters are `height` tall but the whole string fits `max_w`.
func _fit(l: Label3D, text: String, height: float, max_w: float) -> void:
	var font := ThemeDB.fallback_font
	var sz := font.get_string_size(text if text != "" else "M", HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
	var ps := height / float(l.font_size) * 1.35 # font size is the line height; caps are ~0.74 of it
	if sz.x * ps > max_w:
		ps = max_w / sz.x
	l.pixel_size = ps


## Where a banner goes: centred on screen point `anchor` (pixels), `depth` metres from the
## camera, `frac` of the screen wide, turned `yaw_off` radians off facing the camera.
## Returns [width, Transform3D]; set width before adding the banner to the tree.
static func placement(cam: Camera3D, anchor: Vector2, depth: float, frac: float, yaw_off: float) -> Array:
	var vp := cam.get_viewport().get_visible_rect().size
	var vfov := deg_to_rad(cam.fov)
	var hfov := 2.0 * atan(tan(vfov * 0.5) * vp.x / vp.y)
	var w := 2.0 * depth * tan(hfov * 0.5) * frac
	var pos := cam.project_position(anchor, depth)
	var to_cam := cam.global_position - pos
	to_cam.y = 0.0
	var b := Basis.looking_at(-to_cam.normalized(), Vector3.UP).rotated(Vector3.UP, yaw_off)
	return [w, Transform3D(b, pos)]


func begin(now: float) -> void:
	_t0 = now


func leave(now: float) -> void:
	if _leave_t < 0.0:
		_leave_t = now


func _hash(a: int, b: int) -> float:
	return float(hash(Vector2i(a, b) + Vector2i(_rng.seed % 9973, 0)) % 10000) / 10000.0


func update(now: float) -> void:
	if _t0 < 0.0 or gone:
		return
	var bt := now - _t0
	_body.visible = bt >= 0.0
	if bt < 0.0:
		return
	var frame := int(bt * 30.0)
	if _leave_t >= 0.0:
		var lt := now - _leave_t
		if lt > 0.22:
			gone = true
			visible = false
			return
		for i in _strips.size():
			var s := _strips[i]
			s.visible = _hash(i, frame + 500) > lt / 0.22
			s.position = _strip_final[i] + Vector3((_hash(i, frame + 900) - 0.5) * width * 0.25, 0, 0)
		_tag.modulate.a = 1.0 - lt / 0.22
		_tag.outline_modulate.a = _tag.modulate.a * 0.85
		_name_alpha(_tag.modulate.a)
		return
	# Glitch build.
	if bt < GLITCH:
		var k := bt / GLITCH
		for i in _strips.size():
			var s := _strips[i]
			s.visible = _hash(i, frame) < 0.25 + k * 0.7
			var off := (_hash(i, frame + 77) - 0.5) * width * 0.3 * (1.0 - k * 0.6)
			s.position = _strip_final[i] + Vector3(off, (_hash(i, frame + 33) - 0.5) * width * 0.01, 0)
			var c := Color(1, 1, 1) if _hash(i, frame + 11) > 0.35 else accent.lerp(Color.WHITE, 0.3)
			s.modulate = Color(c.r, c.g, c.b, 0.55 + 0.45 * _hash(i, frame + 5))
		_ghost.visible = _hash(99, frame) > 0.4
		_ghost.position = Vector3((_hash(98, frame) - 0.5) * width * 0.08, 0, -0.01)
		_ghost.modulate.a = 0.35
		_body.scale = Vector3.ONE * 1.25
		if frame != _last_tick and frame % 2 == 0:
			_last_tick = frame
			_tick(-14.0, 0.9 + _hash(7, frame) * 0.5)
		return
	# Slam together.
	if not _slammed:
		_slammed = true
		_boom(-9.0, 0.55)
	var ks := clampf((bt - GLITCH) / SLAM, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - ks, 3.0)
	_body.scale = Vector3.ONE * (1.25 - 0.25 * e + sin(ks * PI) * 0.035)
	_flash_mat.albedo_color.a = (1.0 - ks) * 0.9
	_ghost.modulate.a = (1.0 - ks) * 0.4
	_ghost.position = Vector3((1.0 - ks) * width * 0.03, 0, -0.01)
	_ghost.visible = ks < 1.0
	for i in _strips.size():
		var s := _strips[i]
		s.visible = true
		s.modulate = Color.WHITE
		s.position = _strip_final[i]
	# Idle shimmer: now and then one strip jumps for a frame.
	if bt > GLITCH + SLAM + 0.3:
		var i := int(_hash(3, frame) * _strips.size())
		if _hash(4, frame) > 0.93:
			_strips[i].position.x += (_hash(5, frame) - 0.5) * width * 0.05
	# The tag decodes left to right, then slams.
	if bt >= TAG_IN:
		var k := clampf((bt - TAG_IN) / (TAG_DONE - TAG_IN), 0.0, 1.0)
		var n := int(k * tag.length())
		var s := tag.substr(0, n)
		for j in range(n, tag.length()):
			s += SCRAMBLE[int(_hash(j, frame + 300) * SCRAMBLE.length())] if tag[j] != " " else " "
		_tag.text = s
		_tag.modulate = Color(1, 1, 1, 0.55 + 0.45 * k if k < 1.0 else 1.0)
		_tag.outline_modulate.a = _tag.modulate.a * 0.85
		if k < 1.0 and frame != _last_tick:
			_last_tick = frame
			_tick(-16.0, 1.4 + _hash(8, frame) * 0.4)
		if k >= 1.0:
			if not _tag_slammed:
				_tag_slammed = true
				_boom(-11.0, 0.75)
			var kt := clampf((bt - TAG_DONE) / 0.18, 0.0, 1.0)
			_tag.scale = Vector3.ONE * (1.0 + (1.0 - kt) * (1.0 - kt) * 0.28)
	if bt >= NAME_IN and tank_name != "":
		var kn := clampf((bt - NAME_IN) / 0.3, 0.0, 1.0)
		var fin: Vector3 = _name.get_meta("final")
		_name.position = fin + Vector3(-(1.0 - kn) * (1.0 - kn) * width * 0.25, 0, 0)
		_name_alpha(kn)


func _tick(db: float, pitch: float) -> void:
	_play(SND_TICK, db, pitch)


func _boom(db: float, pitch: float) -> void:
	_play(SND_SLAM, db, pitch)


func _play(s: AudioStream, db: float, pitch: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## World corners of the black text box (tests check how much of it the tank hides).
func text_corners() -> Array[Vector3]:
	var w := width / _px
	var out: Array[Vector3] = []
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := _box.position + _box.size * c
		out.append(_body.to_global(Vector3((p.x - w * 0.5) * _px, (_h * 0.5 - p.y) * _px, 0.0)))
	return out
