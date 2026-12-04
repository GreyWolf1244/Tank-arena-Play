class_name Quality
extends Node
## Keeps the frame rate up on any device by trading render quality for speed, step by step:
## first MSAA goes, then the 3D scene renders at a lower resolution (the HUD stays sharp).
## It watches the frame rate during a match and steps down when it stays under the target.
## The level it settles on is kept for the next match (static), so it only learns once.
##
## Levels: 0 MSAA 2x, full res | 1 no MSAA | 2 85% | 3 72% | 4 60%
## Phones (Android app or a phone browser) start at level 2.

const LEVELS: Array = [[true, 1.0], [false, 1.0], [false, 0.85], [false, 0.72], [false, 0.6]]
const TARGET_FPS := 50.0
const WINDOW := 2.0 ## seconds per measurement
const SETTLE := 4.0 ## ignore the first seconds of a match (loading hitches)

static var level := -1

var _t := 0.0
var _frames := 0
var _age := 0.0
var _bad := 0


func _ready() -> void:
	if level < 0:
		level = 2 if (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")) else 0
	if OS.get_environment("QUALITY") != "":
		level = int(OS.get_environment("QUALITY"))
	_apply()


func _process(delta: float) -> void:
	_age += delta
	if _age < SETTLE or get_tree().paused:
		return
	_t += delta
	_frames += 1
	if _t < WINDOW:
		return
	var fps := _frames / _t
	_t = 0.0
	_frames = 0
	# Two slow windows in a row before stepping down, so one explosion doesn't cost quality.
	_bad = _bad + 1 if fps < TARGET_FPS else 0
	if _bad >= 2 and level < LEVELS.size() - 1:
		_bad = 0
		level += 1
		_apply()
		print("Quality: %.0f fps, stepping down to level %d" % [fps, level])


func _apply() -> void:
	var vp := get_viewport()
	var l: Array = LEVELS[level]
	vp.msaa_3d = Viewport.MSAA_2X if l[0] else Viewport.MSAA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = l[1]
