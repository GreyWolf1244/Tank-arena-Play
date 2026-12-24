class_name IntroCinematic
extends Node3D
## The broadcast-style opening before a bot match (Daniel's storyboard, 2026-12-04):
##   0.0  dark garage, the camera slides past a row of tanks facing it (player's tank last)
##  12.4  the garage door behind the camera opens and a bar of light washes over the tanks
##  14.10 hard CUT on the music's first big hit: three jets roar over trailing gold, white and
##        black smoke, the camera just below them, shaking as they pass (overhead at 14.65)
##  18.9  the GSL News helicopter passes under the camera, which follows it down through the
##        open roof (20.5), swings alongside for a lap of the arena (23.7), and lets it veer
##        off (30.9) while the camera keeps going and turns to the battlefield (33.4), where
##        the two teams are already fighting
##  40.7  fade, everything resets to the spawns and the match starts
## Times are bars of the intro track (100 BPM, 2.415 s a bar from the hit at 14.10). The
## timeline follows the music's playback position so the cuts stay on the beat.
## The narrators (audio/voice/narrator_1..3) speak at 1.0, 16.4 and 26.4.
## First match ever: no skip. After that, Space / Enter / Esc / click / tap skips.

signal finished

const MUSIC := preload("res://audio/music/intro.ogg")
const SND_JETS := preload("res://audio/sfx_jet_flyby.ogg")
const SND_DOOR := preload("res://audio/sfx_garage_door.ogg")
const VOICES := [
	[1.0, preload("res://audio/voice/narrator_1.ogg")],
	[16.4, preload("res://audio/voice/narrator_2.ogg")],
	[26.4, preload("res://audio/voice/narrator_3.ogg")],
]
const PROGRESS_FILE := "user://progress.cfg"

const T_DOOR := 12.4
const T_CUT := 14.10
const T_HELI := 18.9
const T_ROOF := 20.5
const T_ORBIT := 23.7
const T_SIDE := 25.5
const T_UNPAUSE := 26.5
const T_VEER := 30.9
const T_BATTLE := 33.4
const T_END := 40.7

const GARAGE_O := Vector3(0, -420, 0) ## the garage set lives far under the arena
const GARAGE_LAYER := 1 << 9 ## lit only by the garage's own lights
## The flight was laid out on the old 240 m field; on the 340 m one (2026-12-23) every
## horizontal distance scales by K (heights stay: the stands and roof keep theirs).
static var K := 340.0 / 240.0 ## Arena.spot("intro_k")
static var CAM_A := Vector3(0, 52, 150 * K) ## the jets shot: above the south stand roof
static var ORBIT_R := 85.0 * K
const ORBIT_Y := 16.0
const ORBIT_END := -3.49 ## heli lap: from the south end, clockwise, about 200 degrees
const CAM_END_PHI := -4.42 ## camera ends on the east side looking west at the fight
## Where the staged battle happens (east of the plaza), blue to the south, red to the north.
static var BATTLE_C := Vector3(48 * K, 0, 0) ## Arena.spot("intro_battle")

var main: Node ## the match scene (main.gd)
var arena: Arena
var player: Tank
var can_skip := false
## false when the team intro follows (main.gd): stay paused and black, it takes over from here.
var hand_over := true

var _t := 0.0
var _cam: Camera3D
var _music: AudioStreamPlayer
var _voice_next := 0
var _voices: Array[AudioStreamPlayer] = []
var _garage: Node3D
var _door_light: SpotLight3D
var _shaft: MeshInstance3D
var _shaft_mat: StandardMaterial3D
var _floor_bar: MeshInstance3D
var _floor_mat: StandardMaterial3D
var _garage_env: Environment
var _jets: Array[FighterJet] = []
var _heli: NewsHeli
var _heli_t := -1.0 ## last timeline time the heli's attitude was smoothed at
var _heli_yaw := 0.0
var _heli_yaw_rate := 0.0
var _heli_pitch := 0.0
var _heli_bank := 0.0
var _ui: CanvasLayer
var _fade: ColorRect
var _skip_label: Label
var _map_label: Label
var _done := false
var _played := {}
var _unpaused := false
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _cam_vel_pos := Vector3.ZERO
var _last_look := Vector3.ZERO
var _cam_key_cache := []
var _fly_cache := []
var _arena_sun: DirectionalLight3D
var _hidden_ui: Array = []
var _paused_nodes: Array = []
var _fixed_dt := float(OS.get_environment("INTRO_FIXED_DT")) if OS.get_environment("INTRO_FIXED_DT") != "" else 0.0 ## tests


static func times_seen() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(PROGRESS_FILE) != OK:
		return 0
	return int(cfg.get_value("intro", "seen", 0))


## Watch counts for other cinematics (the boot trailer uses "boot").
static func times_seen_key(key: String) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(PROGRESS_FILE) != OK:
		return 0
	return int(cfg.get_value(key, "seen", 0))


static func mark_seen_key(key: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_FILE)
	cfg.set_value(key, "seen", int(cfg.get_value(key, "seen", 0)) + 1)
	cfg.save(PROGRESS_FILE)


static func mark_seen() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_FILE)
	cfg.set_value("intro", "seen", int(cfg.get_value("intro", "seen", 0)) + 1)
	cfg.save(PROGRESS_FILE)


func _ready() -> void:
	# This map's set points (Arena.camera_spots; the stadium's numbers when a map has none).
	K = float(Arena.spot("intro_k", 340.0 / 240.0))
	CAM_A = Vector3(0, 52, 150 * K)
	ORBIT_R = 85.0 * K
	BATTLE_C = Arena.spot("intro_battle", Vector3(48 * K, 0, 0))
	process_mode = Node.PROCESS_MODE_ALWAYS
	can_skip = times_seen() >= 1 or OS.get_environment("INTRO_SKIPPABLE") == "1"
	_build_ui()
	_build_garage()
	_build_sky_shot()
	_cam = Camera3D.new()
	_cam.fov = 52.0
	_cam.near = 0.2
	_cam.far = 1200.0
	add_child(_cam)
	_cam.make_current()
	for n in arena.get_children():
		if n is DirectionalLight3D:
			_arena_sun = n
			n.light_cull_mask &= ~GARAGE_LAYER
	_stage_battle()
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	_music.volume_db = -4.0
	add_child(_music)
	_music.play()
	var start := float(OS.get_environment("INTRO_START")) if OS.get_environment("INTRO_START") != "" else 0.0
	if start > 0.0:
		seek(start)
	_update(0.0)


## Jumps the timeline (tests use it to grab frames of each shot).
func seek(t: float) -> void:
	_t = t
	_music.seek(t)
	while _voice_next < VOICES.size() and VOICES[_voice_next][0] < t:
		_voice_next += 1
	if t > T_CUT:
		_garage.visible = false


func _process(delta: float) -> void:
	if _done:
		return
	# Follow the music's clock (so the cuts land on the hits), but never step backwards.
	if _fixed_dt > 0.0:
		delta = _fixed_dt
	var mt := _t + delta
	if _music.playing and DisplayServer.get_name() != "headless" and _fixed_dt <= 0.0:
		var pos := _music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		if absf(pos - mt) < 0.5:
			mt = maxf(_t, pos)
	_t = mt
	_update(delta)
	if _t >= T_END:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _done or not can_skip:
		return
	var skip := false
	if event is InputEventKey and event.pressed and not event.echo:
		skip = event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_KP_ENTER]
	elif event is InputEventMouseButton and event.pressed:
		skip = true
	elif event is InputEventScreenTouch and event.pressed:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_finish()


# ---------------------------------------------------------------- timeline

func _update(delta: float) -> void:
	if _map_label != null:
		_map_label.modulate.a = clampf((_t - 1.5) / 0.8, 0.0, 1.0)
	var t := _t
	_cues()
	_shake = maxf(_shake - delta * 1.1, 0.0)
	if t < T_CUT:
		_garage_shot(t)
	elif t < T_HELI:
		_jet_shot(t, delta)
	else:
		_heli_shot(t, delta)
	_update_jets(t)
	_update_heli(t)
	# Fade in from black at the top, out at the end.
	var a := 0.0
	if t < 1.8:
		a = 1.0 - t / 1.8
	elif t > T_END - 0.6:
		a = clampf((t - (T_END - 0.6)) / 0.6, 0.0, 1.0)
	_fade.color.a = a
	# Duck the music a little under the narrators.
	var talking := false
	for v in _voices:
		if is_instance_valid(v) and v.playing:
			talking = true
	_music.volume_db = move_toward(_music.volume_db, -9.0 if talking else -4.0, delta * 14.0)
	if t > T_END - 2.0:
		_music.volume_db = minf(_music.volume_db, lerpf(-4.0, -30.0, (t - (T_END - 2.0)) / 2.0))


func _cues() -> void:
	while _voice_next < VOICES.size() and _t >= VOICES[_voice_next][0]:
		var v := AudioStreamPlayer.new()
		v.stream = VOICES[_voice_next][1]
		v.volume_db = 1.0
		add_child(v)
		v.play()
		v.finished.connect(v.queue_free)
		_voices.append(v)
		_voice_next += 1
	_once("door", T_DOOR, func(): _play(SND_DOOR, -2.0))
	_once("jets", T_CUT, func():
		_play(SND_JETS, 3.0)
		_garage.visible = false
		_shake = 0.35)
	_once("shake", T_CUT + 0.3, func(): _shake = 1.0)
	_once("heli", T_HELI - 1.5, func(): _heli.start_sound())
	_once("battle", T_UNPAUSE, _unpause_battle)


func _once(key: String, at: float, f: Callable) -> void:
	if _t >= at and not _played.has(key):
		_played[key] = true
		f.call()


func _play(stream: AudioStream, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _place_cam(pos: Vector3, look: Vector3, roll := 0.0) -> void:
	var s := _shake * _shake
	var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * s * 0.35
	_cam.global_position = pos + off
	var dir := (look - pos)
	if dir.length() < 0.01:
		return
	_cam.look_at(pos + off + dir + off * 2.5, Vector3.UP)
	_cam.rotate_object_local(Vector3.FORWARD, _rng.randf_range(-1, 1) * s * 0.025 + roll)
	_last_look = look


# ---------------------------------------------------------------- shot 1: the garage

func _garage_shot(t: float) -> void:
	_cam.environment = _garage_env
	var k := smoothstep(0.0, 13.2, t)
	var x := lerpf(-17.0, 11.6, k)
	var z := lerpf(10.5, 8.2, k)
	var pos := GARAGE_O + Vector3(x, 1.75 - k * 0.35, z)
	var look := GARAGE_O + Vector3(x + lerpf(5.0, 0.6, k), 1.05, 0.0)
	# The door: a slit of light that widens for the last moment before the cut.
	var d := clampf((t - T_DOOR) / (T_CUT - T_DOOR), 0.0, 1.0)
	var d2 := d * d
	_door_light.light_energy = d2 * 14.0
	_door_light.spot_angle = lerpf(12.0, 48.0, d)
	_shaft.visible = d > 0.0
	_shaft.scale = Vector3(1.0, maxf(0.02, d2 * 4.5), 1.0)
	_shaft_mat.albedo_color.a = 0.05 + d * 0.13
	_floor_bar.visible = d > 0.0
	_floor_bar.position.z = lerpf(7.0, 1.2, d)
	_floor_mat.albedo_color.a = 0.12 + d * 0.22
	_garage_env.tonemap_exposure = 0.9 + d2 * 0.9
	if d > 0.0:
		_shake = maxf(_shake, 0.08)
	_place_cam(pos, look)


# ---------------------------------------------------------------- shot 2: the jets

func _jet_shot(t: float, _delta: float) -> void:
	_cam.environment = null
	var k := t - T_CUT
	# Looking up and ahead, then easing down toward the stadium as the jets shrink away.
	var tilt := lerpf(24.0, -16.0, smoothstep(1.6, 4.8, k))
	var pos := CAM_A + Vector3(0, 0, -k * 2.5)
	var look := pos + Vector3(0, tan(deg_to_rad(tilt)) * 40.0, -40.0)
	_place_cam(pos, look)


func _jet_pos(i: int, t: float) -> Vector3:
	var offs := [Vector3(-10, 0, 9), Vector3(0, 1.5, 0), Vector3(10, 0, 9)]
	var k := t - T_CUT
	return CAM_A + Vector3(0, 11.0, 32.0) + offs[i] + Vector3(0, k * 3.0, -85.0 * k)


func _update_jets(t: float) -> void:
	var on := t >= T_CUT - 0.2 and t < T_HELI + 6.0
	for i in _jets.size():
		var j := _jets[i]
		j.visible = on
		j.smoke.emitting = on
		if on:
			j.global_position = _jet_pos(i, t)


# ---------------------------------------------------------------- shot 3: the helicopter

## Where the heli is at time t, plus a point a little ahead (for facing and the camera).
func _heli_pos(t: float) -> Vector3:
	if t < T_ROOF:
		# From behind the camera, under it, toward the south roof edge.
		var k := (t - T_HELI) / (T_ROOF - T_HELI)
		return _k(Vector3(6, 37, 152)).lerp(_k(Vector3(12, 32, 118)), k)
	if t < T_ORBIT:
		# Down through the open roof, curving left onto the lap.
		var k := (t - T_ROOF) / (T_ORBIT - T_ROOF)
		var p0 := _k(Vector3(12, 32, 118)) # same point the approach ends on, so there's no hop
		var p1 := p0 + _k(Vector3(3, -4, -17)) # carries the approach's heading on, then one long left turn
		var p3 := Vector3(0, ORBIT_Y, ORBIT_R)
		var p2 := p3 + _k(Vector3(18, 2, 0))
		var u := 1.0 - k
		return p0 * u * u * u + p1 * 3.0 * u * u * k + p2 * 3.0 * u * k * k + p3 * k * k * k
	if t < T_VEER:
		var phi := _heli_phi(t)
		return Vector3(sin(phi) * ORBIT_R, ORBIT_Y + sin((t - T_ORBIT) * 0.8) * 1.5, cos(phi) * ORBIT_R)
	# Veer: climb hard and peel away outward.
	var e := _heli_pos(T_VEER - 0.001)
	var k2 := t - T_VEER
	var phi2 := _heli_phi(T_VEER) + _heli_dphi() * k2 * 0.8
	var r := ORBIT_R + k2 * k2 * 5.0
	return Vector3(sin(phi2) * r, e.y + k2 * k2 * 3.5 + k2 * 5.0, cos(phi2) * r)


static func _k(v: Vector3) -> Vector3:
	return Vector3(v.x * K, v.y, v.z * K)


## Angular speed at the end of the lap (rad/s), so the veer carries on from it.
func _heli_dphi() -> float:
	return ORBIT_END / (T_VEER - T_ORBIT) * 1.5


func _heli_phi(t: float) -> float:
	# Eases in from the approach, then sweeps faster round the far end.
	var k := clampf((t - T_ORBIT) / (T_VEER - T_ORBIT), 0.0, 1.0)
	return ORBIT_END * (k * 0.5 + k * k * 0.5)


func _update_heli(t: float) -> void:
	var on := t >= T_HELI - 1.0 and t < T_BATTLE + 3.0
	_heli.visible = on
	if not on:
		return
	var p := _heli_pos(t)
	_heli.global_position = p
	# Attitude is smoothed, never snapped (Daniel, 2026-12-05): heading follows a wide-window
	# velocity, the bank comes from how fast that heading is actually turning (a coordinated
	# turn), and every angle eases toward its target so it rolls in and out of turns.
	var v := (_heli_pos(t + 0.3) - _heli_pos(t - 0.3)) / 0.6
	var flat := Vector3(v.x, 0, v.z)
	var dt := t - _heli_t
	var reset := _heli_t < 0.0 or dt <= 0.0 or dt > 0.25
	_heli_t = t
	if flat.length() < 0.5:
		return
	var yaw_target := atan2(-flat.x, -flat.z)
	var pitch_target := -clampf(flat.length() / 45.0, 0.0, 1.0) * 0.16 + clampf(v.y / 12.0, -0.3, 0.45)
	if reset:
		_heli_yaw = yaw_target
		_heli_pitch = pitch_target
		_heli_yaw_rate = 0.0
		_heli_bank = 0.0
	else:
		var prev := _heli_yaw
		_heli_yaw = lerp_angle(_heli_yaw, yaw_target, 1.0 - exp(-dt * 4.0))
		var rate := wrapf(_heli_yaw - prev, -PI, PI) / dt
		_heli_yaw_rate = lerpf(_heli_yaw_rate, rate, 1.0 - exp(-dt * 3.0))
		_heli_pitch = lerpf(_heli_pitch, pitch_target, 1.0 - exp(-dt * 2.5))
		var bank_target := clampf(-_heli_yaw_rate * 0.55, -0.55, 0.55)
		_heli_bank = lerpf(_heli_bank, bank_target, 1.0 - exp(-dt * 2.2))
	if OS.get_environment("HELI_DEBUG") != "" and int(t * 4.0) != int((t - dt) * 4.0):
		print("HELI t=%.2f yaw=%.2f target=%.2f bank=%.2f pitch=%.2f" % [t, _heli_yaw, yaw_target, _heli_bank, _heli_pitch])
	_heli.global_basis = Basis(Vector3.UP, _heli_yaw) * Basis(Vector3.RIGHT, _heli_pitch) * Basis(Vector3.FORWARD, -_heli_bank)


func _heli_shot(t: float, _delta: float) -> void:
	_cam.environment = null
	if not _fly_keys().is_empty():
		_fly_shot(t)
		return
	# The camera flies its own smooth path (a time-keyed spline, see _cam_keys) and is never
	# attached to the heli: it only turns to keep the heli framed, banks into its own turns,
	# and widens its lens when it dives. Everything is a pure function of t, so seeking works.
	var pos := _cam_path(t)
	var look_dir := _heli_look(t)
	# Out of the jets shot: keep looking ahead and down until the heli has passed under us,
	# then swing onto it, turning the view direction (not the look point) so it never snaps.
	var jet_dir := Vector3(0, tan(deg_to_rad(-16.0)) * 40.0, -40.0).normalized()
	var pick := smoothstep(T_HELI + 0.55, T_HELI + 1.9, t)
	var dir := jet_dir.slerp(look_dir, pick)
	# Toward the end, ease off the heli and onto the staged battle.
	var battle_dir := (BATTLE_C + Vector3(0, 2.0, 0) - pos).normalized()
	dir = dir.slerp(battle_dir, smoothstep(T_VEER + 0.6, T_BATTLE + 0.6, t))
	# Bank: roll into the camera's own turn (from how fast its heading swings).
	var h0 := _cam_path(t - 0.25) - _cam_path(t - 0.5)
	var h1 := _cam_path(t + 0.25) - _cam_path(t)
	var yaw_rate := 0.0
	if Vector2(h0.x, h0.z).length() > 0.05 and Vector2(h1.x, h1.z).length() > 0.05:
		yaw_rate = wrapf(atan2(-h1.x, -h1.z) - atan2(-h0.x, -h0.z), -PI, PI) / 0.5
	var roll := clampf(-yaw_rate * 0.42, -0.38, 0.38) * (1.0 - smoothstep(T_BATTLE, T_END - 1.0, t))
	roll += sin(t * 0.9) * 0.015 # a breath of handheld sway
	var speed := (_cam_path(t + 0.1) - _cam_path(t - 0.1)).length() / 0.2
	_cam.fov = clampf(52.0 + (speed - 14.0) * 0.3, 52.0, 64.0)
	roll = 0.0 # bank turned off for now (Daniel, 2026-12-05); delete this line to bring it back
	_place_cam(pos, pos + dir * 30.0, roll)


## The camera's flight after the jets: over the south roof, a dive into the bowl behind and
## inside the heli, a curving run that slides past it on the lap, and a long low sweep round
## to the east side where it settles on the staged battle. [time, position]
func _cam_keys() -> Array:
	if not _cam_key_cache.is_empty():
		return _cam_key_cache
	var keys := []
	keys.append([T_HELI - 0.5, CAM_A + Vector3(0, 0, -(T_HELI - 0.5 - T_CUT) * 2.5)])
	keys.append([T_HELI, CAM_A + Vector3(0, 0, -(T_HELI - T_CUT) * 2.5)])
	keys.append([19.9, _k(Vector3(-7, 49.5, 133))])
	keys.append([21.0, _k(Vector3(-15, 42, 121))])
	keys.append([22.3, _k(Vector3(-19, 33, 104))])
	# On the lap: its own arc inside the heli's, starting behind it and drifting ahead.
	var arc := [[23.6, 0.55, 64.0, 26.0], [25.0, 0.42, 60.0, 21.0], [26.5, 0.2, 58.0, 16.0],
		[28.0, -0.02, 62.0, 12.5], [29.5, -0.2, 66.0, 13.5], [30.9, -0.3, 64.0, 17.0]]
	for a in arc:
		var phi: float = _heli_phi(a[0]) + a[1]
		keys.append([a[0], Vector3(sin(phi) * a[2] * K, a[3], cos(phi) * a[2] * K)])
	# Peel off with the heli climbing out, then a long sweep to the east side.
	var end_pos := Vector3(sin(CAM_END_PHI) * 84.0 * K, 19.0, cos(CAM_END_PHI) * 84.0 * K)
	var phi_v := _heli_phi(T_VEER) - 0.3
	keys.append([32.6, Vector3(sin(phi_v - 0.35) * 66.0 * K, 22.0, cos(phi_v - 0.35) * 66.0 * K)])
	keys.append([35.0, Vector3(sin(lerpf(phi_v - 0.35, CAM_END_PHI, 0.7)) * 78.0 * K, 21.0, cos(lerpf(phi_v - 0.35, CAM_END_PHI, 0.7)) * 78.0 * K)])
	keys.append([T_END, end_pos])
	keys.append([T_END + 1.0, end_pos + (end_pos - Vector3(0, 19.0, 0)).normalized() * 1.5])
	_cam_key_cache = keys
	return keys


## A map's own flyover (Arena.camera_spots "intro_fly": [spec seconds, position, look at],
## Frostgate): from the heli's entrance to the end, the camera flies that path on its own (the
## heli keeps its lap in the background). Spec time 0..20 s maps onto T_HELI..T_END - 0.8; the
## first key starts where the jets shot left the camera, so there's no cut. No bank or tilt.
func _fly_keys() -> Array:
	if _fly_cache.is_empty():
		var src: Array = Arena.spot("intro_fly", [])
		if src.is_empty():
			_fly_cache = [null]
			return []
		var span: float = float(src[src.size() - 1][0])
		var k := (T_END - 0.8 - T_HELI) / maxf(span, 0.1)
		var jets_end := CAM_A + Vector3(0, 0, -(T_HELI - T_CUT) * 2.5)
		for i in src.size():
			var e: Array = src[i]
			var pos: Vector3 = e[1]
			if i == 0:
				pos = jets_end
			_fly_cache.append([T_HELI + float(e[0]) * k, pos, e[2]])
		_fly_cache.append([T_END + 1.0, _fly_cache[_fly_cache.size() - 1][1] + Vector3(0, 0.6, 1.2), _fly_cache[_fly_cache.size() - 1][2]])
	return [] if _fly_cache[0] == null else _fly_cache


func _fly_eval(k: Array, t: float, c: int) -> Vector3:
	t = clampf(t, k[0][0], k[k.size() - 1][0])
	var i := 0
	while i < k.size() - 2 and t > k[i + 1][0]:
		i += 1
	var t0: float = k[i][0]
	var t1: float = k[i + 1][0]
	var h := t1 - t0
	var u := (t - t0) / h
	var u2 := u * u
	var u3 := u2 * u
	var p0: Vector3 = k[i][c]
	var p1: Vector3 = k[i + 1][c]
	var a0: int = maxi(i - 1, 0)
	var b0: int = mini(i + 1, k.size() - 1)
	var m0: Vector3 = (k[b0][c] - k[a0][c]) / (k[b0][0] - k[a0][0])
	var a1: int = maxi(i, 0)
	var b1: int = mini(i + 2, k.size() - 1)
	var m1: Vector3 = (k[b1][c] - k[a1][c]) / (k[b1][0] - k[a1][0])
	return p0 * (2 * u3 - 3 * u2 + 1) + m0 * h * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + m1 * h * (u3 - u2)


func _fly_shot(t: float) -> void:
	var k := _fly_keys()
	var pos := _fly_eval(k, t, 1)
	var look := _fly_eval(k, t, 2)
	# Ease out of the jets shot's view (ahead and down) onto the path's look point.
	var jet_dir := Vector3(0, tan(deg_to_rad(-16.0)) * 40.0, -40.0).normalized()
	var dir := jet_dir.slerp((look - pos).normalized(), smoothstep(T_HELI, T_HELI + 1.2, t))
	var speed := (_fly_eval(k, t + 0.1, 1) - _fly_eval(k, t - 0.1, 1)).length() / 0.2
	_cam.fov = clampf(52.0 + (speed - 14.0) * 0.2, 52.0, 62.0)
	_place_cam(pos, pos + dir * 30.0, 0.0) # bank / tilt off (Daniel)


## Cubic Hermite through the keys with time-based tangents: smooth position and speed.
func _cam_path(t: float) -> Vector3:
	var k := _cam_keys()
	t = clampf(t, k[0][0], k[k.size() - 1][0])
	var i := 0
	while i < k.size() - 2 and t > k[i + 1][0]:
		i += 1
	var t0: float = k[i][0]
	var t1: float = k[i + 1][0]
	var p0: Vector3 = k[i][1]
	var p1: Vector3 = k[i + 1][1]
	var m0 := _cam_tangent(k, i)
	var m1 := _cam_tangent(k, i + 1)
	var h := t1 - t0
	var u := (t - t0) / h
	var u2 := u * u
	var u3 := u2 * u
	return p0 * (2 * u3 - 3 * u2 + 1) + m0 * h * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + m1 * h * (u3 - u2)


func _cam_tangent(k: Array, i: int) -> Vector3:
	var a: int = maxi(i - 1, 0)
	var b: int = mini(i + 1, k.size() - 1)
	return (k[b][1] - k[a][1]) / (k[b][0] - k[a][0])


## Where to look to keep the heli framed: a short running average of its path, a touch ahead
## of it, so the frame leads it and doesn't twitch with its sway.
func _heli_look(t: float) -> Vector3:
	var acc := Vector3.ZERO
	for i in 9:
		acc += _heli_pos(t - 0.3 + i * 0.1)
	var target := acc / 9.0 + Vector3(0, 0.6, 0)
	return (target - _cam_path(t)).normalized()


# ---------------------------------------------------------------- the staged battle

## Moves every tank into two lines facing each other east of the plaza, invulnerable, and
## hands the player's tank to a bot for now. They fight from T_UNPAUSE until the end.
func _stage_battle() -> void:
	var blue: Array[Tank] = []
	var red: Array[Tank] = []
	for n in get_tree().get_nodes_in_group("tanks"):
		var tk := n as Tank
		if tk is MirageHologram:
			continue
		(blue if tk.team == 0 else red).append(tk)
	for list: Array[Tank] in [blue, red]:
		for i in list.size():
			var tk := list[i]
			var side := 1.0 if tk.team == 0 else -1.0
			var p := BATTLE_C + Vector3(-14.0 + i * 8.0 + (side * 2.0), 0.0, side * (26.0 + (i % 2) * 7.0) * K)
			if arena.nav_map.is_valid():
				p = NavigationServer3D.map_get_closest_point(arena.nav_map, p)
			p.y += 0.3
			var face := BATTLE_C + Vector3(-6.0 + i * 3.0, 0, 0)
			tk.global_transform = Transform3D(Basis.looking_at(Vector3(face.x - p.x, 0, face.z - p.z).normalized(), Vector3.UP), p)
			tk._yaw = tk.global_basis.get_euler().y
			tk.invulnerable = true
	# The player's tank drives itself for the show.
	if player != null:
		var pc := player.get_node_or_null("PlayerController")
		if pc != null:
			pc.process_mode = Node.PROCESS_MODE_DISABLED
		var bot := BotController.new()
		bot.name = "IntroBot"
		bot.tank = player
		bot.arena = arena
		bot.game = main.game
		bot.personality = "capture"
		player.add_child(bot)
	if main.game != null:
		main.game.set_physics_process(false)
	for n in [main.hud, main.get_node_or_null("TouchControls")]:
		if n != null and n.visible:
			n.visible = false
			_hidden_ui.append(n)
	for n in [main.camera]:
		if n != null:
			_paused_nodes.append([n, n.process_mode])
			n.process_mode = Node.PROCESS_MODE_DISABLED
	# The staged battle is real tanks shooting real shells: the crew chief stays quiet (it
	# used to queue lines that played later, or in the middle of the intro).
	var crew := main.get_node_or_null("Callouts") as Callouts
	if crew != null:
		crew.set_muted(true)


func _unpause_battle() -> void:
	_unpaused = true
	get_tree().paused = false


func _finish() -> void:
	if _done:
		return
	_done = true
	mark_seen()
	_fade.color.a = 1.0
	for v in _voices:
		if is_instance_valid(v):
			v.stop()
	get_tree().paused = true
	# Hand the player's tank back, then clear everything the staged battle left behind (shells,
	# mines, burns, marks, Power Play charge and counters, scores, stats) and put every tank
	# back at its spawn (MatchReset).
	if player != null:
		var bot := player.get_node_or_null("IntroBot")
		if bot != null:
			player.remove_child(bot)
			bot.queue_free()
		var pc := player.get_node_or_null("PlayerController")
		if pc != null:
			pc.process_mode = Node.PROCESS_MODE_INHERIT
	MatchReset.reset(main)
	if main.game != null:
		main.game.set_physics_process(true)
	var crew := main.get_node_or_null("Callouts") as Callouts
	if crew != null:
		crew.reset()
		crew.set_muted(not hand_over)
	if _arena_sun != null:
		_arena_sun.light_cull_mask |= GARAGE_LAYER
	_garage.queue_free()
	for j in _jets:
		j.queue_free()
	_heli.queue_free()
	if not hand_over:
		# The team intro starts this frame on its own black screen and does the hand-over.
		for e in _paused_nodes:
			e[0].process_mode = e[1]
		for n in _hidden_ui:
			n.visible = true
		_ui.visible = false
		var tq := create_tween()
		tq.tween_property(_music, "volume_db", -50.0, 0.4)
		tq.tween_callback(queue_free)
		finished.emit()
		return
	for e in _paused_nodes:
		e[0].process_mode = e[1]
	for n in _hidden_ui:
		n.visible = true
	_cam.current = false
	main.camera.get_active_camera().current = true
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -40.0, 1.2)
	tw.parallel().tween_property(_fade, "color:a", 0.0, 0.7).set_delay(0.25)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	finished.emit()
	await tw.finished
	queue_free()


# ---------------------------------------------------------------- building

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 50
	add_child(_ui)
	# Letterbox bars.
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 86)
		bar.offset_bottom = 86 if top else 0
		bar.offset_top = 0 if top else -86
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(bar)
	_skip_label = Label.new()
	_skip_label.text = "TAP TO SKIP" if GameInput.touch_mode else "SPACE  SKIP"
	_skip_label.add_theme_font_size_override("font_size", 22)
	_skip_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_skip_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_label.offset_left = -220
	_skip_label.offset_top = -64
	_skip_label.offset_right = -36
	_skip_label.offset_bottom = -30
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_label.visible = can_skip
	_ui.add_child(_skip_label)
	# The arena's name (GameConfig.MAPS) in the bottom letterbox bar.
	_map_label = Label.new()
	_map_label.text = ((arena.display_name if arena != null else "") + "   ·   " + GameConfig.mode_title(GameConfig.mode)).to_upper()
	_map_label.add_theme_font_size_override("font_size", 24)
	_map_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_map_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_map_label.offset_left = 40
	_map_label.offset_top = -66
	_map_label.offset_right = 900
	_map_label.offset_bottom = -30
	_map_label.modulate.a = 0.0
	_ui.add_child(_map_label)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)


func _build_garage() -> void:
	_garage = Node3D.new()
	_garage.name = "IntroGarage"
	add_child(_garage)
	_garage.global_position = GARAGE_O
	_garage_env = Environment.new()
	_garage_env.background_mode = Environment.BG_COLOR
	_garage_env.background_color = Color(0.0, 0.0, 0.0)
	_garage_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_garage_env.ambient_light_color = Color(0.35, 0.45, 0.6)
	_garage_env.ambient_light_energy = 0.12
	_garage_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_garage_env.tonemap_exposure = 0.9
	var concrete := MeshUtil.material(Color(0.32, 0.33, 0.35), 0.0, 0.8, 0.05)
	concrete.albedo_texture = preload("res://textures/concrete.jpg")
	concrete.uv1_scale = Vector3(6, 6, 6)
	concrete.uv1_triplanar = true
	var metal := MeshUtil.material(Color(0.2, 0.21, 0.23), 0.0, 0.6, 0.5)
	_gbox(Vector3(60, 0.4, 40), Vector3(0, -0.2, 4), concrete)
	_gbox(Vector3(60, 12, 0.6), Vector3(0, 6, -6), metal)
	_gbox(Vector3(60, 0.6, 40), Vector3(0, 12, 4), metal)
	for x in [-30.0, 30.0]:
		_gbox(Vector3(0.6, 12, 40), Vector3(x, 6, 4), metal)
	# Cyan floor guide strips in front of each bay and dim strip lights on the back wall.
	var cyan := MeshUtil.material(Color(0.25, 0.85, 1.0), 1.6)
	var amber := MeshUtil.material(Color(1.0, 0.6, 0.15), 1.2)
	for i in 5:
		var x := -12.0 + i * 6.0
		_gbox(Vector3(4.6, 0.03, 0.12), Vector3(x, 0.02, 3.4), cyan)
		_gbox(Vector3(0.12, 0.03, 6.5), Vector3(x - 2.9, 0.02, 0.0), amber)
		_gbox(Vector3(3.5, 0.12, 0.12), Vector3(x, 7.5, -5.65), cyan)
		var l := OmniLight3D.new()
		l.position = Vector3(x, 6.8, -3.5)
		l.omni_range = 9.0
		l.light_energy = 0.9
		l.light_color = Color(0.45, 0.75, 1.0)
		l.light_cull_mask = GARAGE_LAYER
		_garage.add_child(l)
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 10.5, 1.5)
		spot.rotation = Vector3(-PI * 0.5 + 0.25, 0, 0)
		spot.spot_range = 13.0
		spot.spot_angle = 24.0
		spot.light_energy = 2.2
		spot.light_color = Color(0.85, 0.9, 1.0)
		spot.light_cull_mask = GARAGE_LAYER
		_garage.add_child(spot)
	# The tanks, facing the camera. The player's own tank is the last one the camera reaches.
	var order: Array = []
	var start := maxi(GameConfig.TANKS.find(GameConfig.tank_path), 0)
	for i in 5:
		order.append(GameConfig.TANKS[(start + 1 + i) % GameConfig.TANKS.size()])
	order[4] = GameConfig.TANKS[start]
	for i in 5:
		var data: TankData = load(order[i])
		var tk := Tank.new()
		tk.data = data
		tk.team = 0
		tk.number_index = GameConfig.PLAYER_NUMBERS.get(data.key(), 0) if i == 4 else 2 + i
		tk.is_player = i == 4
		_garage.add_child(tk)
		tk.position = Vector3(-12.0 + i * 6.0, 0.2, 0.0)
		tk.rotation.y = PI + (i - 2) * 0.05
		tk.process_mode = Node.PROCESS_MODE_DISABLED
		tk.remove_from_group("tanks")
		if tk._engine != null:
			tk._engine.stop()
			tk._engine.queue_free()
			tk._engine = null
		for c in tk.find_children("*", "VisualInstance3D", true, false):
			(c as VisualInstance3D).layers = GARAGE_LAYER
	# Door light from behind the camera, the light shaft through the air and the bar on the floor.
	_door_light = SpotLight3D.new()
	_door_light.position = Vector3(11.0, 1.6, 24.0)
	_door_light.rotation = Vector3(-0.03, 0.0, 0.0)
	_door_light.spot_range = 45.0
	_door_light.spot_attenuation = 0.4
	_door_light.light_color = Color(1.0, 0.9, 0.72)
	_door_light.light_energy = 0.0
	_door_light.light_cull_mask = GARAGE_LAYER
	_garage.add_child(_door_light)
	_shaft_mat = StandardMaterial3D.new()
	_shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shaft_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shaft_mat.albedo_color = Color(1.0, 0.88, 0.65, 0.1)
	_shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shaft = MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(40, 1.0, 24)
	_shaft.mesh = sm
	_shaft.material_override = _shaft_mat
	_shaft.position = Vector3(2, 0.0, 12)
	_shaft.layers = GARAGE_LAYER
	_shaft.visible = false
	_garage.add_child(_shaft)
	_floor_mat = _shaft_mat.duplicate()
	_floor_mat.albedo_color = Color(1.0, 0.92, 0.75, 0.5)
	_floor_bar = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(44, 0.02, 3.2)
	_floor_bar.mesh = fm
	_floor_bar.material_override = _floor_mat
	_floor_bar.position = Vector3(2, 0.04, 16)
	_floor_bar.layers = GARAGE_LAYER
	_floor_bar.visible = false
	_garage.add_child(_floor_bar)


func _gbox(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.layers = GARAGE_LAYER
	_garage.add_child(mi)


func _build_sky_shot() -> void:
	for c in [Color(0.95, 0.72, 0.2), Color(0.96, 0.96, 0.95), Color(0.06, 0.06, 0.07)]:
		var j := FighterJet.new().setup(c)
		j.rotation.y = 0.0 # nose -Z: flying north over the stadium
		add_child(j)
		j.visible = false
		_jets.append(j)
	_heli = NewsHeli.new()
	add_child(_heli)
	_heli.visible = false
