class_name LoadingScreen
extends CanvasLayer
## Shown while main.gd builds the match. The art is the selected tank flying off a ramp
## with its gun firing (rendered in-engine by tests/loading_art.tscn), with a slow push-in,
## a kick and flash when it appears, muzzle-flash glow pulses and speed streaks. Bottom: the
## mode, your tank, and an angled, segmented progress bar (LoadingBar).

const CYAN := Color(0.3, 0.9, 1.0)
const ART_SIZE := Vector2(1600, 900)
## Where the muzzle flash sits in the art, as a fraction of the image.
const FLASH_AT := Vector2(0.605, 0.215)

var _data: TankData
var _mode_title := ""
var _map_name := "" ## the arena this match is on (GameConfig.MAPS name)
var _art: TextureRect
var _flash_glow: TextureRect
var _white: ColorRect
var _bar: LoadingBar
var _stage: Label
var _streaks: Array[ColorRect] = []
var _t := 0.0
var _target := 0.0
var _shown := 0.0
var _root: Control
var _kicker := "DEPLOYING"
var _slide_in := false

## The loading screen that covers the trip back to the garage (survives the scene change).
static var returning: LoadingScreen = null


func setup(data: TankData, mode_title: String, kicker := "DEPLOYING", map_name := "") -> void:
	_map_name = map_name
	_data = data
	_mode_title = mode_title
	_kicker = kicker


## Leave the match for the garage behind a loading screen, so the scene swap and garage build
## don't show as a frozen frame. The menu closes it once the garage has drawn (MainMenu._ready).
## slide: the screen slides in from the right (end-of-match cinematic) instead of cutting in.
static func back_to_garage(tree: SceneTree, data: TankData, slide := false) -> void:
	if returning != null and is_instance_valid(returning):
		return
	var ls := LoadingScreen.new()
	ls.setup(data, "THE GARAGE", "RETURNING TO")
	ls._slide_in = slide
	returning = ls
	tree.root.add_child(ls)
	ls.set_progress(0.25, "LEAVING THE ARENA")
	Music.play("loading", 0.4)
	if slide:
		await tree.create_timer(0.55, true, false, true).timeout
	for i in 3:
		await tree.process_frame
	ls.set_progress(0.45, "PARKING THE TANKS")
	await tree.process_frame
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tree.change_scene_to_file("res://scenes/menu.tscn")


## Called by the menu once its garage is built: fill the bar over a few frames, then fade.
func finish_return() -> void:
	set_progress(0.8, "OPENING THE GARAGE")
	for i in 4:
		await get_tree().process_frame
	set_progress(1.0, "READY")
	await wait_full()
	returning = null
	close()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var id := _data.key() if _data != null else "strongarm"
	var path := "res://textures/loading/%s.jpg" % GameSettings.art_key(id, "res://textures/loading", "jpg")
	if not ResourceLoader.exists(path):
		path = "res://textures/loading/strongarm.jpg"
	_art = TextureRect.new()
	_art.texture = load(path)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_root.add_child(_art)

	# Glow over the muzzle flash that pulses like the gun keeps firing.
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.5, 0.9))
	g.set_color(1, Color(1.0, 0.5, 0.1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 128
	gt.height = 128
	_flash_glow = TextureRect.new()
	_flash_glow.texture = gt
	_flash_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flash_glow.material = mat
	_root.add_child(_flash_glow)

	# Speed streaks sweeping across.
	for i in 7:
		var s := ColorRect.new()
		s.color = Color(1, 1, 1, 0.0)
		s.size = Vector2(randf_range(160, 420), randf_range(2, 4))
		s.rotation = deg_to_rad(-9)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.set_meta("speed", randf_range(1400, 2400))
		s.set_meta("y", randf_range(0.15, 0.75))
		s.position = Vector2(randf_range(-600, 1600), 0)
		_root.add_child(s)
		_streaks.append(s)

	# Dark gradient behind the text and bar.
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.0))
	grad.set_color(1, Color(0.01, 0.02, 0.04, 0.88))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = gtex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_top = 0.55
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)

	var info := VBoxContainer.new()
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.anchor_right = 1.0
	info.offset_left = 64
	info.offset_right = -64
	info.offset_top = -230
	info.offset_bottom = -40
	info.add_theme_constant_override("separation", 4)
	info.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(info)
	var dep := Label.new()
	dep.text = _kicker + ("  ·  " + _map_name.to_upper() if _map_name != "" else "")
	dep.add_theme_font_size_override("font_size", 18)
	dep.add_theme_color_override("font_color", CYAN)
	info.add_child(dep)
	var mode := Label.new()
	mode.text = _mode_title
	mode.add_theme_font_size_override("font_size", 52)
	info.add_child(mode)
	# Your tank: tier badge and tier name in tier colour, then name / class.
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	info.add_child(trow)
	if _data != null and Tiers.valid(_data.tier):
		var badge := TextureRect.new()
		badge.texture = Tiers.badge(_data.tier)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size = Vector2(26, 26)
		trow.add_child(badge)
		var tl := Label.new()
		tl.text = Tiers.label(_data.tier)
		tl.add_theme_font_size_override("font_size", 18)
		tl.add_theme_color_override("font_color", Tiers.color(_data.tier).lerp(Color.WHITE, 0.15))
		trow.add_child(tl)
	var tank := Label.new()
	if _data != null:
		tank.text = ("/   %s   /   %s" if Tiers.valid(_data.tier) else "%s   /   %s") % [_data.display_name.to_upper(), _data.role.to_upper()]
	tank.add_theme_font_size_override("font_size", 18)
	tank.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	trow.add_child(tank)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	info.add_child(gap)
	_stage = Label.new()
	_stage.add_theme_font_size_override("font_size", 15)
	_stage.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	info.add_child(_stage)
	_bar = LoadingBar.new()
	_bar.custom_minimum_size = Vector2(0, 34)
	info.add_child(_bar)

	# Kick-in: white flash that fades, like the shot just went off.
	_white = ColorRect.new()
	_white.color = Color(1, 0.95, 0.85, 0.85)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_white)
	create_tween().tween_property(_white, "color:a", 0.0, 0.45)
	if _slide_in:
		_white.color.a = 0.0
		_root.position.x = 2400.0
		var tw := create_tween()
		tw.tween_property(_root, "position:x", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_progress(p: float, stage: String) -> void:
	_target = clampf(p, 0.0, 1.0)
	if _stage != null:
		_stage.text = stage


## Resolves once the bar has filled and held for a moment.
func wait_full() -> void:
	while _shown < 0.995:
		await get_tree().process_frame
	await get_tree().create_timer(0.35, true, false, true).timeout


func close() -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	_t += delta
	_shown = move_toward(_shown, _target, delta * 1.6)
	_shown = lerpf(_shown, _target, minf(delta * 6.0, 1.0))
	if _bar != null:
		_bar.value = _shown
		_bar.queue_redraw()
	var vs := _root.size
	if vs.x <= 0.0:
		return
	# Art covers the screen, slowly pushing in, with a short shake on entry.
	var zoom := 1.04 + minf(_t, 12.0) * 0.006
	var sc := maxf(vs.x / ART_SIZE.x, vs.y / ART_SIZE.y) * zoom
	var sz := ART_SIZE * sc
	var shake := Vector2.ZERO
	if _t < 0.5:
		var k := (0.5 - _t) * 22.0
		shake = Vector2(sin(_t * 90.0), cos(_t * 77.0)) * k
	var drift := Vector2(-_t * 3.0, -_t * 1.2)
	_art.position = (vs - sz) * 0.5 + shake + drift
	_art.size = sz
	# Muzzle glow pulses every ~1.6 s.
	var phase := fmod(_t, 1.6)
	var pulse := exp(-phase * 6.0)
	var gsize := sz.x * (0.12 + pulse * 0.1)
	_flash_glow.size = Vector2(gsize, gsize)
	_flash_glow.position = _art.position + sz * FLASH_AT - Vector2(gsize, gsize) * 0.5
	_flash_glow.modulate.a = 0.35 + pulse * 0.65
	for s in _streaks:
		s.position.x += float(s.get_meta("speed")) * delta
		if s.position.x > vs.x + 100.0:
			s.position.x = -s.size.x - randf_range(0, 900)
			s.set_meta("y", randf_range(0.12, 0.7))
		s.position.y = vs.y * float(s.get_meta("y"))
		s.color.a = 0.18
