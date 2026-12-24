class_name TeamIntro
extends Node3D
## Team introduction (Daniel's storyboard, 2026-12-07). Plays every match right after the
## broadcast intro (also when that one is skipped) and can't be skipped. The player's team
## (blue: the player + 4 bots) is introduced one by one. Everything on screen is a stand-in:
## clone tanks driven along scripted paths (no physics, no shells, no events), staged red
## dummies, and a tunnel entrance built for the shot under the blue end stand (the map has no
## tunnel there; it's scene-only and removed afterwards). The real match is paused and hidden
## the whole time; MatchReset puts it back to a clean start before control is handed over.
##
## Timeline (seconds of audio/music/team_intro.ogg = "Trap Beat" from 51.42 s; 160 BPM, a beat
## 0.375 s, a bar 1.5 s; the drop is at exactly 9.0):
##   0.0  fade in behind the GSL News heli as it runs in low toward the tunnel mouth
##   4.5  the heli peels up and away over the stand; the camera settles on the entrance
##   6.0  blue smoke blows out of the tunnel; strobes flash through it on the beat, faster
##        and faster (quarters, eighths from 7.5, sixteenths from 8.25); the crowd chants
##        HEY (from 2.96) and the narrator says "Let's meet the contestants!" at 6.4
##   9.0  DROP: white flash, the five tanks burst out of the smoke, the crowd erupts
##  12.0  tanks fan out; the camera cranes over and dives to a tilted ground-level shot of
##        tank 1: near-freeze 13.5-15.0, its banner glitches in behind it
##  16.5  tank 2 hits the plaza ramp and flies off the crest: near-freeze in mid-air 18.0-19.5
##  21.0  tanks 3 and 4 drift either side of a red dummy toward the camera, firing, blow it
##        up, carry on and cross: near-freeze 24.0-25.5 with both banners
##  27.0  tank 5 (the player) on the centre star, spinning in place with its turret, three red
##        tanks circling it; camera straight down from high, sweeps in low (29.0-30.0), Power
##        Play effect at 30.0, near-freeze 30.15-31.65 with the effect hanging, banner; back
##        to speed, the effect finishes and all three enemies blow up (32.25, 32.44, 32.62)
##  34.4  fade out; 35.1 reset everything, hand control over, fade in to the match
## Near-freeze = the story clock (and Engine.time_scale, so particles and tweens hang too)
## slows to SLOW but keeps moving; the music, camera drift and banners run in real time.
## Clock: follows the music's playback position but never runs ahead of real time since the
## start (web audio can report a bad time right after starting) and never steps back.
## Env: TEAMINTRO=0 turns it off (tests only); TEAMINTRO_FIXED_DT steps a fixed real time per
## frame (headless tests); TEAMINTRO_START jumps ahead (frame grabs).

signal finished

const MUSIC := preload("res://audio/music/team_intro.ogg")
const VOICE := preload("res://audio/voice/narrator_team.ogg")
const SND_HEY := preload("res://audio/crowd_hey.ogg")
const SND_CHEER := preload("res://audio/crowd_cheer.ogg")

const BEAT := 0.375
const T_PEEL := 4.5
const T_SMOKE := 6.0
const T_VOICE := 6.4
const T_HEY := 2.96
const T_DROP := 9.0
const T_SHOT_A := 12.0
const T_SHOT_B := 16.5
const T_SHOT_C := 21.0
const T_SHOT_D := 27.0
const T_SWEEP := 29.0
const T_PP := 29.85 ## Power Play fires; the freeze catches it 0.3 s in (ring half out, pillar thinning)
const FIN_CAM := Vector3(12.0, 2.4, 9.0) ## finale camera at the freeze, from the centre star
static var FIN_R := 12.0 ## radius the three red tanks circle at (Arena.spot("team_star")[2])
static var STAR := Vector2.ZERO ## the finale spot (x, z): Arena.spot("team_star")
const T_BOOM := [32.25, 32.44, 32.62]
const T_FADE := 34.4
const T_END := 35.1
const FREEZES := [[13.5, 1.5], [18.0, 1.5], [24.0, 1.5], [30.15, 1.5]] ## [start, real length]
const SLOW := 0.035 ## story-clock speed in a near-freeze
const EASE_IN := 0.12 ## seconds to slow into a freeze
const EASE_OUT := 0.2 ## and to speed back up

## The tunnel: centred on x = 0 in the blue end wall (z = +120), opening toward -Z.
static var GATE_Z := 340.0 * 0.5 - 0.15 ## field_size / 2 (Arena.spot("team_gate_z"))
## The walkout, the drift shot and the heli run were laid out for the old 240 m field with the
## gate at z 119.85; on the 340 m field (2026-12-23) they keep their shape, moved back with the
## gate by Z_OFF.
static var Z_OFF := GATE_Z - 119.85
const GATE_W := 12.4
const GATE_H := 6.2
const GATE_DEPTH := 4.4
## Tank 2's jump: up the blue end ramp of the east skyway and off its crest onto the deck.
static var RAMP_TOP_Z := StadiumMap.SKY_HALF.y ## Arena.spot("team_ramp") = [x, top z, h, length]
static var RAMP_L := 26.0 ## Arena._ramp_len(StadiumMap.SKY_TOP)
static var RAMP_H := StadiumMap.SKY_TOP
static var RAMP_X := StadiumMap.SKY_X
static var RAMP_SIDE := 1.0 ## -1 puts shot B's camera on the other side of the ramp (a wall on this one)
## Shot B's camera keys were laid out round the old plaza ramp (x 6, top z 30, 4.4 high) on a
## 60 m deck; _b() moves them onto the skyway deck (22 m wide: half the sideways offset).
static var B_OFF := Vector3(RAMP_X - 6.0, RAMP_H - 4.4, RAMP_TOP_Z - 30.0)
const JUMP_V := 34.0
const JUMP_G := 11.0
static var ENEMY_C := Vector3(-2, 0, 94 + Z_OFF) ## drift shot: the red dummy
const CROSS_X := 7.9 ## drift shot: where the two paths cross (z = 94)
const DRIFT_V := 17.0
const SMOKE_COL := Color(0.2, 0.44, 1.0)

var main: Node
var arena: Arena
var player: Tank

var _t := 0.0
var _begin_ms := 0
var _t0 := 0.0
var _base_scale := 1.0
var _fixed_dt := float(OS.get_environment("TEAMINTRO_FIXED_DT")) if OS.get_environment("TEAMINTRO_FIXED_DT") != "" else 0.0
var _done := false
var _cam: Camera3D
var _music: AudioStreamPlayer
var _hey: AudioStreamPlayer
var _cheer: AudioStreamPlayer
var _ui: CanvasLayer
var _fade: ColorRect
var _white: ColorRect
var _heli: NewsHeli
var _gate: Node3D
var _strobes: Array[Light3D] = []
var _beams: Array[MeshInstance3D] = []
var _beam_mats: Array[StandardMaterial3D] = []
var _beam_pivots: Array[Node3D] = []
var _glows: Array[MeshInstance3D] = [] ## bright cores at the strobes
var _glow_mats: Array[StandardMaterial3D] = []
var _smoke_burst: CPUParticles3D
var _smoke_haze: CPUParticles3D
var _smoke_drop: CPUParticles3D
var _smoke_mat: StandardMaterial3D
var _team: Array[Tank] = [] ## [tank 1 .. tank 4 (bots), tank 5 (the player)]
var _src: Array[Tank] = [] ## the real tanks they stand in for
var _enemies: Array[Tank] = [] ## [drift dummy, three finale circlers]
var _banners := {} ## key -> TeamBanner
var _played := {}
var _story: PackedFloat32Array ## S(T) sampled every TABLE_DT
const TABLE_DT := 0.005
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _hidden: Array = []
var _paused_nodes: Array = []
var _deck_y := StadiumMap.DECK_TOP
var _blown := {}
var _last_look := Vector3.ZERO
var _cam_keys_cache := {}
var _freeze_cam := {} ## freeze index -> camera transform when it started (banner placement)


func _ready() -> void:
	# This map's set points (Arena.camera_spots; the stadium's numbers when a map has none).
	GATE_Z = float(Arena.spot("team_gate_z", (arena.field_size if arena != null else 340.0) * 0.5 - 0.15))
	Z_OFF = GATE_Z - 119.85
	var jr: Array = Arena.spot("team_ramp", [StadiumMap.SKY_X, StadiumMap.SKY_HALF.y, StadiumMap.SKY_TOP, 26.0])
	RAMP_X = float(jr[0])
	RAMP_TOP_Z = float(jr[1])
	RAMP_H = float(jr[2])
	RAMP_L = float(jr[3])
	RAMP_SIDE = float(jr[4]) if jr.size() > 4 else 1.0
	B_OFF = Vector3(RAMP_X - 6.0, RAMP_H - 4.4, RAMP_TOP_Z - 30.0)
	ENEMY_C = Vector3(-2, 0, 94 + Z_OFF)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_base_scale = Engine.time_scale
	_build_story_table()
	_rng.seed = 7
	get_tree().paused = true
	MatchReset.reset(main) # whatever the broadcast intro left behind
	_hide_match()
	_build_ui()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.near = 0.15
	_cam.far = 1200.0
	add_child(_cam)
	_cam.make_current()
	var ts: Array = Arena.spot("team_star", [0.0, 0.0, 12.0])
	STAR = Vector2(float(ts[0]), float(ts[1]))
	FIN_R = float(ts[2])
	_deck_y = _ground(STAR.x, STAR.y, 30.0)
	_build_gate()
	_build_smoke()
	_build_tanks()
	_heli = NewsHeli.new()
	add_child(_heli)
	_music = _player(MUSIC, -4.0, "Music")
	_hey = _player(SND_HEY, -40.0, "Master")
	_cheer = _player(SND_CHEER, -40.0, "Master")
	_music.play()
	_heli.start_sound()
	_begin_ms = Time.get_ticks_msec()
	var start := float(OS.get_environment("TEAMINTRO_START")) if OS.get_environment("TEAMINTRO_START") != "" else 0.0
	if start > 0.0:
		_t = start
		_t0 = start
		_music.seek(start)
	print("TEAMINTRO: begin")
	_update(0.0)


func _player(s: AudioStream, db: float, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	if AudioServer.get_bus_index(bus) >= 0:
		p.bus = bus
	add_child(p)
	return p


func _exit_tree() -> void:
	if not _done:
		Engine.time_scale = _base_scale


# ---------------------------------------------------------------- clocks

## Story-clock speed at real time t: 1, or SLOW inside a near-freeze (eased at both ends).
static func rate_at(t: float) -> float:
	var w := 0.0
	for f in FREEZES:
		var a: float = f[0]
		var b: float = f[0] + f[1]
		var k := 0.0
		if t >= a - EASE_IN and t < a:
			k = smoothstep(a - EASE_IN, a, t)
		elif t >= a and t < b:
			k = 1.0
		elif t >= b and t < b + EASE_OUT:
			k = 1.0 - smoothstep(b, b + EASE_OUT, t)
		w = maxf(w, k)
	return lerpf(1.0, SLOW, w)


func _build_story_table() -> void:
	var n := int((T_END + 2.0) / TABLE_DT) + 2
	_story.resize(n)
	var s := 0.0
	for i in n:
		_story[i] = s
		s += rate_at(i * TABLE_DT + TABLE_DT * 0.5) * TABLE_DT


## Story time at real time t.
func story(t: float) -> float:
	var f := clampf(t / TABLE_DT, 0.0, _story.size() - 1.001)
	var i := int(f)
	return lerpf(_story[i], _story[i + 1], f - i)


func _process(delta: float) -> void:
	if _done:
		return
	# Real seconds since the last frame (Engine.time_scale is ours during near-freezes).
	var real := delta * _base_scale / maxf(Engine.time_scale, 0.0001)
	if _fixed_dt > 0.0 or DisplayServer.get_name() == "headless":
		_t += _fixed_dt if _fixed_dt > 0.0 else real
	else:
		var wall := _t0 + (Time.get_ticks_msec() - _begin_ms) / 1000.0 * _base_scale
		var mt := _t + real
		if _music.playing:
			mt = _music.get_playback_position() + clampf(AudioServer.get_time_since_last_mix(), 0.0, 0.1) \
				- AudioServer.get_output_latency()
		_t = maxf(_t, minf(mt, wall + 0.1))
	Engine.time_scale = _base_scale * rate_at(_t)
	_update(real)
	if _t >= T_END:
		_finish()


# ---------------------------------------------------------------- timeline

func _update(real: float) -> void:
	var t := _t
	_shake = maxf(_shake - real * 1.6, 0.0)
	_cues()
	_update_heli(t)
	_update_strobes(t)
	_update_tanks(t)
	_update_camera(t)
	_update_banners(t)
	_update_audio(t, real)
	var a := 0.0
	if t < 1.0:
		a = 1.0 - t / 1.0
	elif t > T_FADE:
		a = clampf((t - T_FADE) / (T_END - T_FADE - 0.1), 0.0, 1.0)
	_fade.color.a = a
	_white.color.a = maxf(_white.color.a - real * 3.2, 0.0)


func _once(key: String, at: float, f: Callable) -> void:
	if _t >= at and not _played.has(key):
		_played[key] = true
		f.call()


func _cues() -> void:
	_once("smoke", T_SMOKE, func():
		_smoke_burst.emitting = true
		_smoke_haze.emitting = true
		_shake = maxf(_shake, 0.35)
		Sfx.play_at(self, Sfx.MINE_BLAST, Vector3(0, 2, GATE_Z - 3), 6.0, 0.55, 30.0, 300.0)
		Sfx.play_at(self, Sfx.MISSILE_LAUNCH, Vector3(0, 2, GATE_Z - 3), 0.0, 0.5, 30.0, 300.0))
	_once("voice", T_VOICE, func():
		var v := _player(VOICE, 3.0, "Master")
		v.play()
		v.finished.connect(v.queue_free)
		Music.duck(VOICE.get_length() + 0.1, -7.0, 0.15, 0.5))
	_once("hey", T_HEY, func(): _hey.play())
	_once("cheer", T_DROP - 0.8, func(): _cheer.play())
	_once("drop", T_DROP, func():
		_white.color.a = 0.85
		_shake = 1.0
		_smoke_drop.emitting = true
		for tk in _team:
			Sfx.play_at(self, Sfx.CANNON, Vector3(tk.global_position.x, 2, GATE_Z - 4), 2.0, 0.45, 30.0, 300.0))
	_once("haze_off", T_DROP + 1.5, func(): _smoke_haze.emitting = false)
	_once("heli_gone", 9.5, func(): _heli.visible = false)
	# Drift shot: the two drifting tanks fire at the dummy, it blows up as they pass.
	for i in 4:
		var who := 2 + i % 2
		var at: float = [0.55, 0.95, 1.35, 1.75][i]
		_once("cfire%d" % i, _real_at(T_SHOT_C, at), _fire.bind(_team[who], _enemies[0]))
	_once("cboom", _real_at(T_SHOT_C, 2.05), _blow_up.bind(_enemies[0], 0.9))
	_once("pp", T_PP, _power_play)
	for i in 3:
		_once("dboom%d" % i, T_BOOM[i], _blow_up.bind(_enemies[1 + i], 1.0))


## Real time at which story time (since the real time t0) reaches `ds`.
func _real_at(t0: float, ds: float) -> float:
	var target := story(t0) + ds
	var lo := t0
	var hi := T_END + 1.0
	for i in 30:
		var m := (lo + hi) * 0.5
		if story(m) < target:
			lo = m
		else:
			hi = m
	return hi


# ---------------------------------------------------------------- the helicopter

func _heli_keys() -> Array:
	return [[-1.0, Vector3(46, 30, 26 + Z_OFF)], [0.0, Vector3(38, 26, 40 + Z_OFF)], [1.5, Vector3(26, 19.5, 62 + Z_OFF)],
		[3.0, Vector3(13, 13.5, 84 + Z_OFF)], [4.5, Vector3(5, 10.5, 100 + Z_OFF)], [5.6, Vector3(9, 15, 110 + Z_OFF)],
		[6.7, Vector3(24, 26, 117 + Z_OFF)], [8.2, Vector3(48, 40, 128 + Z_OFF)], [9.8, Vector3(72, 52, 136 + Z_OFF)]]


func _heli_pos(t: float) -> Vector3:
	return hermite(_heli_keys(), t)


func _update_heli(t: float) -> void:
	if not _heli.visible:
		return
	var p := _heli_pos(t)
	_heli.global_position = p
	var v := (_heli_pos(t + 0.25) - _heli_pos(t - 0.25)) / 0.5
	var yaw := atan2(-v.x, -v.z)
	var v0 := _heli_pos(t) - _heli_pos(t - 0.4)
	var v1 := _heli_pos(t + 0.4) - _heli_pos(t)
	var rate := wrapf(atan2(-v1.x, -v1.z) - atan2(-v0.x, -v0.z), -PI, PI) / 0.4
	var bank := clampf(-rate * 0.5, -0.5, 0.5)
	var flat := Vector2(v.x, v.z).length()
	var pitch := -clampf(flat / 45.0, 0.0, 1.0) * 0.18 + clampf(v.y / 14.0, -0.25, 0.4)
	_heli.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, -bank)
	if t > 6.5:
		_heli.sound.volume_db = lerpf(2.0, -30.0, clampf((t - 6.5) / 3.0, 0.0, 1.0))


# ---------------------------------------------------------------- the strobes

## 0..1 flash strength at time t (sharp attack, fast decay), and which side flashed.
func strobe(t: float) -> Vector2:
	if t < T_SMOKE or t > T_DROP + 0.6:
		return Vector2.ZERO
	if t >= T_DROP:
		return Vector2(exp(-(t - T_DROP) / 0.25), 0.5)
	var step := BEAT
	var base := T_SMOKE
	if t >= T_DROP - 0.75:
		step = BEAT * 0.25
		base = T_DROP - 0.75
	elif t >= T_DROP - 1.5:
		step = BEAT * 0.5
		base = T_DROP - 1.5
	var n := floorf((t - base) / step)
	var since := t - (base + n * step)
	var grow := smoothstep(T_SMOKE, T_DROP, t)
	return Vector2(exp(-since / (0.07 + 0.03 * (1.0 - grow))) * (0.55 + 0.45 * grow), fmod(n, 2.0))


func _update_strobes(t: float) -> void:
	var s := strobe(t)
	var amb := 0.0
	if t >= T_SMOKE and t < T_DROP:
		amb = 0.15 + 0.25 * smoothstep(T_SMOKE, T_DROP, t)
	for i in _strobes.size():
		var l := _strobes[i]
		var side := 0.0 if i % 2 == 0 else 1.0
		var on := s.x * (1.0 if s.y == side or s.y == 0.5 else 0.25)
		l.light_energy = (amb + on) * float(l.get_meta("peak"))
		l.visible = l.light_energy > 0.02
	for i in _glows.size():
		var side := 0.0 if i % 2 == 0 else 1.0
		var on := s.x * (1.0 if s.y == side or s.y == 0.5 else 0.2)
		_glow_mats[i].albedo_color.a = clampf(on * 0.9 + amb * 0.3, 0.0, 1.0)
		_glows[i].visible = _glow_mats[i].albedo_color.a > 0.01
		_glows[i].scale = Vector3.ONE * (0.6 + on * 1.4)
	for i in _beams.size():
		var side := 0.0 if i % 2 == 0 else 1.0
		var on := s.x * (1.0 if s.y == side or s.y == 0.5 else 0.3)
		_beam_mats[i].albedo_color.a = (amb * 0.2 + on) * 0.13
		_beams[i].visible = _beam_mats[i].albedo_color.a > 0.005
		_beam_pivots[i].rotation.z = float(_beam_pivots[i].get_meta("rz")) + sin(t * 1.7 + i) * 0.12
	# The smoke catches the light: brighter with every flash.
	var b := 0.72 + 1.25 * s.x + amb * 0.4
	_smoke_mat.albedo_color = Color(b, b, b, 1.0)


# ---------------------------------------------------------------- tanks

## Path keys (story seconds since the drop, position) for the walkout. Ground height is
## looked up, y here is ignored.
func _walk_keys(i: int) -> Array:
	match i:
		0: # tank 1: out to the left, toward the ground-level shot
			return [[0.35, Vector3(-3.6, 0, 129 + Z_OFF)], [1.35, Vector3(-4.5, 0, 115 + Z_OFF)], [2.6, Vector3(-12, 0, 104 + Z_OFF)],
				[4.0, Vector3(-20, 0, 95 + Z_OFF)], [5.5, Vector3(-24, 0, 83 + Z_OFF)], [7.5, Vector3(-18, 0, 70 + Z_OFF)]]
		1: # tank 2: straight down the field toward the plaza ramp
			return [[0.35, Vector3(3.6, 0, 129 + Z_OFF)], [1.35, Vector3(4.5, 0, 115 + Z_OFF)], [2.6, Vector3(6.5, 0, 103 + Z_OFF)],
				[4.0, Vector3(7, 0, 90 + Z_OFF)], [6.0, Vector3(7, 0, 66 + Z_OFF)]]
		2:
			return [[0.8, Vector3(-2.5, 0, 133 + Z_OFF)], [1.8, Vector3(-2.5, 0, 119 + Z_OFF)], [3.0, Vector3(-9, 0, 108 + Z_OFF)],
				[4.5, Vector3(-24, 0, 104 + Z_OFF)], [6.0, Vector3(-40, 0, 100 + Z_OFF)]]
		3:
			return [[0.8, Vector3(2.5, 0, 133 + Z_OFF)], [1.8, Vector3(2.5, 0, 119 + Z_OFF)], [3.0, Vector3(11, 0, 110 + Z_OFF)],
				[4.5, Vector3(26, 0, 109 + Z_OFF)], [6.0, Vector3(40, 0, 106 + Z_OFF)]]
		_: # tank 5, the player: leads the way out, center
			return [[0.0, Vector3(0, 0, 126 + Z_OFF)], [1.0, Vector3(0, 0, 112 + Z_OFF)], [2.5, Vector3(0.5, 0, 96 + Z_OFF)],
				[4.0, Vector3(1.5, 0, 80 + Z_OFF)], [6.0, Vector3(2, 0, 56 + Z_OFF)]]


func _update_tanks(t: float) -> void:
	var s := story(t)
	for tk in _team:
		tk.visible = false
	for e in _enemies:
		e.visible = false
	if t >= T_DROP - 0.3 and t < T_SHOT_B:
		var u := s - story(T_DROP)
		for i in 5:
			var keys := _walk_keys(i)
			var p := hermite(keys, u)
			var v := hermite(keys, u + 0.1) - hermite(keys, u - 0.1)
			var yaw := atan2(-v.x, -v.z) if v.length() > 0.05 else PI * 0.0
			_put(_team[i], p, yaw, 0.0, 0.0)
			_team[i].visible = true
			# Inside the tunnel they sit level; out on the field they lean a touch into turns.
			_turret(_team[i], sin(u * 1.3 + i) * 0.18 * clampf(u - 1.0, 0.0, 1.0))
	elif t >= T_SHOT_B and t < T_SHOT_C:
		_jump_pose(s - story(T_SHOT_B))
	elif t >= T_SHOT_C and t < T_SHOT_D:
		_drift_pose(s - story(T_SHOT_C))
	elif t >= T_SHOT_D:
		_finale_pose(s - story(T_SHOT_D), t)


func _turret(tk: Tank, yaw: float) -> void:
	tk.turret.rotation.y = yaw


func _put(tk: Tank, p: Vector3, yaw: float, pitch: float, roll: float, ground := true) -> void:
	if ground:
		p.y = _ground(p.x, p.z, p.y + 8.0)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), p)
	# Tracks roll with the speed (the tank's own track scroll runs in its physics step).
	var last: Vector3 = tk.get_meta("last_p", p)
	tk.set_meta("last_p", p)
	if tk._track_mat != null:
		var d := (p - last).length()
		tk._track_scroll = fmod(tk._track_scroll + d * tk._track_mat.uv1_scale.z, 1.0)
		tk._track_mat.uv1_offset = Vector3(0, -tk._track_scroll, -tk._track_scroll)


## Tank 2 up the plaza ramp and off the crest. sb = story seconds since the shot started.
func _jump_pose(sb: float) -> void:
	var tk := _team[1]
	tk.visible = true
	var th := atan2(RAMP_H, RAMP_L)
	var ramp_t := RAMP_L / cos(th) / JUMP_V
	var crest := 1.0 # story seconds after the shot starts
	var y0 := _ground(RAMP_X, RAMP_TOP_Z + RAMP_L + 4.0, 10.0)
	var p: Vector3
	var pitch := 0.0
	if sb < crest - ramp_t:
		var d := (crest - ramp_t - sb) * JUMP_V
		p = Vector3(RAMP_X, y0, RAMP_TOP_Z + RAMP_L + d)
		pitch = th * clampf(1.0 - d / 3.0, 0.0, 1.0) * 0.5
	elif sb < crest:
		var along := (crest - sb) * JUMP_V
		p = Vector3(RAMP_X, RAMP_H - along * sin(th), RAMP_TOP_Z + along * cos(th))
		pitch = th
	else:
		var tau := sb - crest
		var vh := JUMP_V * cos(th)
		var vy := JUMP_V * sin(th)
		var air := 2.0 * vy / JUMP_G
		if tau < air:
			p = Vector3(RAMP_X, RAMP_H + vy * tau - 0.5 * JUMP_G * tau * tau, RAMP_TOP_Z - vh * tau)
			pitch = th - tau * 0.32
		else:
			# Touchdown on the deck: slam, then roll on, slowing.
			var since := tau - air
			var d := vh * air + vh * 0.7 * since - 6.0 * since * since
			p = Vector3(RAMP_X, RAMP_H, RAMP_TOP_Z - d)
			pitch = (th - air * 0.32) * exp(-since * 10.0) - 0.05 * sin(clampf(since * 7.0, 0.0, PI))
			if not _played.has("land"):
				_played["land"] = true
				_shake = maxf(_shake, 0.6)
				Effects.flash(self, p + Vector3(0, 0.4, 0), Color(0.75, 0.7, 0.62, 0.5), 7.0, 0.5)
				Sfx.play_at(self, Sfx.CANNON, p, 0.0, 0.4, 20.0, 200.0)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, 0.0, 0.0)), p)
	_turret(tk, sin(sb * 1.1) * 0.08)


## Tank 3 / tank 4 drift path: x runs at DRIFT_V, z swings across 94 (S-curve) so they pass
## either side of the dummy and cross at CROSS_X. Tank 4 runs 0.6 s behind.
func _drift_xz(which: int, sc: float) -> Vector3:
	var lag := 0.0 if which == 0 else 0.6
	var x := -38.0 + DRIFT_V * (sc - lag)
	var side := -1.0 if which == 0 else 1.0
	var z := ENEMY_C.z - side * 8.0 * tanh((x - CROSS_X) / 9.0)
	return Vector3(x, 0, z)


func _drift_pose(sc: float) -> void:
	var e := _enemies[0]
	e.visible = true
	if not _blown.has(e):
		# Facing the two coming at it, turret on the nearer one.
		_put(e, ENEMY_C, PI * 0.5, 0.0, 0.0)
		var aim := _team[2].global_position - e.global_position
		e.turret.rotation.y = wrapf(atan2(-aim.x, -aim.z) - PI * 0.5, -PI, PI)
	for w in 2:
		var tk := _team[2 + w]
		tk.visible = true
		var p := _drift_xz(w, sc)
		var v := _drift_xz(w, sc + 0.05) - _drift_xz(w, sc - 0.05)
		var travel := atan2(-v.x, -v.z)
		# Drift: the hull swings out of the line of travel (opposite ways for the two), most
		# through the S of the pass, and the tank leans away from the slide.
		var amt := smoothstep(0.2, 1.0, sc) * (1.0 - 0.4 * smoothstep(3.6, 4.6, sc))
		var d := (0.62 if w == 0 else -0.62) * amt
		var yaw := travel + d
		_put(tk, p, yaw, 0.0, -d * 0.06)
		var tgt := ENEMY_C if not _blown.has(e) or sc < 2.6 else p + v.normalized() * 30.0
		var rel := tgt - tk.global_position
		var want := wrapf(atan2(-rel.x, -rel.z) - yaw, -PI, PI)
		tk.turret.rotation.y = lerp_angle(tk.turret.rotation.y, want, 0.35)


## Finale: tank 5 spins on the centre star, turret turning the same way, three red tanks
## circling. sd = story seconds since the shot started.
func _finale_pose(sd: float, t: float) -> void:
	var tk := _team[4]
	tk.visible = true
	var c := Vector3(STAR.x, _deck_y, STAR.y)
	var spin := 0.9 * minf(sd, _sd_settle()) + 0.9 * _ease_after(sd - _sd_settle(), 1.4)
	tk.global_transform = Transform3D(Basis(Vector3.UP, 0.4 + spin), c)
	tk.turret.rotation.y = spin * 0.65
	for i in 3:
		var e := _enemies[1 + i]
		e.visible = true
		var th := 0.6 * sd + i * TAU / 3.0
		var r := FIN_R
		var p := c + Vector3(sin(th) * r, 0, cos(th) * r)
		var yaw := th + PI * 0.5 + PI # driving round anticlockwise (seen from above)
		if not _blown.has(e):
			e.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
			var rel := c - p
			e.turret.rotation.y = wrapf(atan2(-rel.x, -rel.z) - yaw, -PI, PI)
		else:
			# Wrecks coast to a stop where they died.
			var died: float = e.get_meta("died_sd")
			var th2 := 0.6 * died + 0.6 * _ease_after(sd - died, 0.6) + i * TAU / 3.0
			e.global_transform = Transform3D(Basis(Vector3.UP, th2 + PI * 1.5), c + Vector3(sin(th2) * r, 0, cos(th2) * r))


## Story time in the finale at which the spin starts winding down (after the booms).
func _sd_settle() -> float:
	return story(T_BOOM[2] + 0.3) - story(T_SHOT_D)


## Distance covered by something slowing from speed 1 to 0 over `tau` seconds, at time x.
static func _ease_after(x: float, tau: float) -> float:
	if x <= 0.0:
		return 0.0
	x = minf(x, tau)
	return x - x * x / (2.0 * tau)


# ---------------------------------------------------------------- firing and explosions

func _fire(tk: Tank, target: Tank) -> void:
	if not is_instance_valid(tk) or not is_instance_valid(target):
		return
	var from := tk.get_muzzle_position()
	var to := target.get_center() + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.2, 1.0), 0)
	Effects.flash(self, from, Color(1.0, 0.85, 0.5), 1.6, 0.12)
	Effects.flash(self, from - tk.get_gun_direction() * 0.3, Color(1.0, 0.95, 0.8), 0.9, 0.08)
	Sfx.play_at(self, Sfx.CANNON if tk.data.role != "Light" else Sfx.CANNON_LIGHT, from, 2.0, 1.0, 26.0, 300.0)
	tk._kick_gun()
	var tr := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.22, 4.5)
	tr.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.75, 0.35)
	tr.material_override = m
	add_child(tr)
	tr.global_position = from
	tr.look_at(to, Vector3.UP)
	var tw := tr.create_tween()
	tw.tween_property(tr, "global_position", to, maxf(from.distance_to(to) / 260.0, 0.04))
	tw.tween_callback(func() -> void:
		Effects.flash(self, to, Color(1.0, 0.7, 0.3), 2.2, 0.18)
		Sfx.play_at(self, Sfx.MINE_STICK, to, -2.0, 0.7, 18.0, 200.0)
		tr.queue_free())
	_shake = maxf(_shake, 0.18)


func _blow_up(tk: Tank, power: float) -> void:
	if _blown.has(tk):
		return
	_blown[tk] = true
	tk.set_meta("died_sd", story(_t) - story(T_SHOT_D))
	var c := tk.get_center()
	tk.wreck_visual()
	PowerPlayFx.mine_blast(self, c, 6.0)
	ExplosionFx.spawn(self, c, 1.1, ExplosionFx.WRECK)
	Sfx.play_at(self, Sfx.EXPLOSION, c, 6.0, 0.8, 34.0, 400.0)
	Sfx.play_at(self, Sfx.CANNON, c, 3.0, 0.5, 30.0, 400.0)
	# The turret pops up and tumbles back down.
	var tur := tk.turret
	var home := tur.position
	var tw := tur.create_tween()
	tw.set_parallel(true)
	tw.tween_property(tur, "position", home + Vector3(_rng.randf_range(-0.6, 0.6), 3.2 * power, _rng.randf_range(-0.6, 0.6)), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(tur, "rotation", tur.rotation + Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-2, 2), _rng.randf_range(-0.8, 0.8)), 0.7)
	tw.chain().tween_property(tur, "position", home + Vector3(0, 0.15, 0), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var smoke := _burn_smoke()
	tk.add_child(smoke)
	smoke.position = Vector3(0, 1.6, 0)
	smoke.emitting = true
	_shake = maxf(_shake, 0.75 * power)
	_cheer.volume_db = maxf(_cheer.volume_db, -4.0)


func _power_play() -> void:
	var tk := _team[4]
	var id := tk.data.key()
	PowerPlayFx.activate(tk, id)
	if id == "pulse":
		PowerPlayFx.heal_pulse(tk, AbilityKit.HEAL_RADIUS)
	if id == "ghost":
		Sfx.play_at(self, Sfx.GHOST_CLOAK, tk.get_center(), 4.0, 1.0, 30.0, 300.0)
	if id == "relentless_tank":
		PowerPlayFx.emp_blast(tk, AbilityKit.EMP_RADIUS, false) # the look only: nobody is caught in it
	if id == "lockdown":
		# The look only: the legs swing out and back in (no lock, no pierce round).
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: LockdownModel.pose_legs(tk, v), 0.0, 1.0, 0.7)
		tw.tween_interval(1.4)
		tw.tween_method(func(v: float) -> void: LockdownModel.pose_legs(tk, v), 1.0, 0.0, 0.5)
	if id == "paradox":
		# The look only: the drums light up, the timestamp ring snaps out, and a ghost of the
		# tank flickers beside it for a moment (no rewind, no afterimage).
		ParadoxModel.set_charge(tk, true)
		PowerPlayFx.paradox_stamp(tk)
		var gx := tk.global_transform.translated(tk.global_basis.x * 5.0)
		var gh := PowerPlayFx.ghost_copy(tk.get_parent(), tk, gx, PowerPlayFx.PARADOX_CYAN, 0.35)
		var gm: StandardMaterial3D = gh.get_meta("mat")
		var twp := create_tween()
		twp.tween_interval(1.2)
		twp.tween_property(gm, "albedo_color:a", 0.0, 0.5)
		twp.tween_callback(func() -> void:
			gh.queue_free()
			if is_instance_valid(tk):
				ParadoxModel.set_charge(tk, false))
	if id == "scatter":
		# The look only: the door swings up, the pod slides out and back (no rockets fired).
		var tws := create_tween()
		tws.tween_method(func(v: float) -> void:
			var p := AbilityKit.nail_pose(v)
			ScatterModel.pose(tk, p.x, p.y, AbilityKit.NAIL_ROCKETS), 0.0, AbilityKit.NAIL_CLOSE - 0.01, 0.6)
		tws.tween_interval(1.2)
		tws.tween_method(func(v: float) -> void:
			var p := AbilityKit.nail_pose(v)
			ScatterModel.pose(tk, p.x, p.y, AbilityKit.NAIL_ROCKETS), AbilityKit.NAIL_CLOSE, AbilityKit.NAIL_END + 0.01, 0.5)
	if id == "mirage":
		# The look only: the deploy flicker and holo-materialize (no holograms in the cinematic).
		MirageHologram.flicker_tank(tk, MirageHologram.MATERIALIZE)
		MirageHologram.materialize_fx(tk)
	Effects.flash(self, tk.get_center() + Vector3(0, 1.0, 0), PowerPlayFx.COLORS.get(id, Color(1, 0.8, 0.4)), 6.0, 0.5)
	Sfx.play_at(self, Sfx.HEAL_PULSE if id == "pulse" else Sfx.MISSILE_LAUNCH, tk.get_center(), 4.0, 0.7, 30.0, 300.0)
	_shake = maxf(_shake, 0.5)


# ---------------------------------------------------------------- camera

func _update_camera(t: float) -> void:
	var pos: Vector3
	var look: Vector3
	var roll := 0.0
	var fov := 50.0
	if t < T_DROP:
		# Behind the heli, then settling on the tunnel mouth for the smoke and the strobes.
		# Chase: a little behind, above and to the right of the heli, on its own lagging path.
		var chase := _heli_pos(t - 0.85) + Vector3(4.0, 4.2, -3.0)
		var settle := hermite([[3.6, _heli_pos(3.6 - 0.85) + Vector3(4.0, 4.2, -3.0)], [4.6, Vector3(9.5, 6.5, 87 + Z_OFF)],
			[6.0, Vector3(5, 4.0, 95 + Z_OFF)], [9.0, Vector3(3.2, 2.9, 101 + Z_OFF)], [10.0, Vector3(3.6, 2.6, 101.5 + Z_OFF)]], t)
		pos = chase.lerp(settle, smoothstep(3.6, 5.2, t))
		var hl := Vector3.ZERO
		for i in 7:
			hl += _heli_pos(t - 0.3 + i * 0.1)
		hl = hl / 7.0 + Vector3(0, -1.5, 0)
		var gate := Vector3(0, 3.2, GATE_Z)
		look = hl.lerp(gate, smoothstep(4.0, 6.0, t))
		fov = lerpf(54.0, 47.0, smoothstep(0.0, 6.0, t)) - 3.0 * smoothstep(6.0, T_DROP, t)
	elif t < T_SHOT_B:
		var u := story(t) - story(T_DROP)
		var a := _team[0]
		var fz := _freeze_pose_a()
		pos = hermite([[T_DROP - 1.0, Vector3(3.2, 2.9, 101 + Z_OFF)], [T_DROP, Vector3(3.6, 2.6, 101.5 + Z_OFF)],
			[10.5, Vector3(13.5, 1.9, 101 + Z_OFF)], [T_SHOT_A, Vector3(16, 2.4, 96 + Z_OFF)], [12.6, Vector3(8, 6.5, 99 + Z_OFF)],
			[13.1, Vector3(-8, 4.5, 93 + Z_OFF)], [13.5, fz[0]], [15.0, fz[0] - fz[2] * 1.3], [16.5, fz[0] - fz[2] * 1.8]], t)
		var lead := _team[4].get_center()
		look = Vector3(1, 2.4, 116 + Z_OFF).lerp(lead + Vector3(0, 0.5, 0), smoothstep(T_DROP + 0.2, 11.2, t))
		look = look.lerp(a.get_center() + Vector3(0, 1.5, 0), smoothstep(11.6, 13.3, t))
		roll = 0.14 * smoothstep(12.8, 13.5, t)
		fov = lerpf(62.0, 56.0, smoothstep(T_DROP, 12.0, t))
		fov = lerpf(fov, 44.0, smoothstep(12.6, 13.5, t)) + 6.0 * smoothstep(15.0, 16.5, t)
		if u < 0.0:
			look = Vector3(0, 3.0, GATE_Z)
	elif t < T_SHOT_C:
		var tk := _team[1]
		var c := tk.get_center()
		pos = hermite([[T_SHOT_B - 1.0, _b(Vector3(-13, 5.4, 26))], [T_SHOT_B, _b(Vector3(-12, 5.4, 22))],
			[17.6, _b(Vector3(-9, 5.6, 12))], [18.0, _b(Vector3(-8.5, 5.7, 10.5))], [19.5, _b(Vector3(-6.5, 5.9, 8.5))],
			[20.4, _b(Vector3(-4, 6.5, 2))], [21.0, _b(Vector3(-2, 7.0, -4))]], t)
		look = c + Vector3(0, 0.6, 0)
		fov = lerpf(46.0, 56.0, smoothstep(T_SHOT_B, 17.9, t)) - 4.0 * smoothstep(18.0, 19.5, t) + 8.0 * smoothstep(19.5, 20.6, t)
	elif t < T_SHOT_D:
		# Front three-quarter, off the line they drive along, so the X of their paths shows.
		pos = hermite([[T_SHOT_C - 1.0, Vector3(30, 4.4, 111 + Z_OFF)], [T_SHOT_C, Vector3(29, 4.2, 110.5 + Z_OFF)],
			[24.0, Vector3(23.5, 3.4, 109 + Z_OFF)], [25.5, Vector3(22.5, 3.5, 110.5 + Z_OFF)], [27.0, Vector3(25, 4.2, 111.5 + Z_OFF)]], t)
		var mid := (_team[2].get_center() + _team[3].get_center()) * 0.5
		look = ENEMY_C.lerp(mid, smoothstep(T_SHOT_C + 1.0, 23.8, t)) + Vector3(0, 1.4, 0)
		look = look.lerp(Vector3(29, 1.8, 80 + Z_OFF), smoothstep(25.9, 26.9, t) * 0.0)
		fov = lerpf(44.0, 50.0, smoothstep(T_SHOT_C, 24.0, t)) + 10.0 * smoothstep(25.5, 26.8, t)
	else:
		var c := Vector3(STAR.x, _deck_y, STAR.y)
		var top := c + Vector3(0, 46, 0.4)
		pos = hermite([[T_SHOT_D - 1.0, top + Vector3(0, 2, 0)], [T_SHOT_D, top + Vector3(0, 0.5, 0)],
			[T_SWEEP, top + Vector3(0.5, -6.0, 0.5)], [29.4, c + Vector3(9, 24, 12)], [29.75, c + Vector3(16, 8, 10)],
			[FREEZES[3][0], c + FIN_CAM], [31.65, c + FIN_CAM * 0.93 + Vector3(0, 0.2, 0)],
			[33.0, c + FIN_CAM * 1.25 + Vector3(0, 1.2, 0)], [T_END, c + FIN_CAM * 1.55 + Vector3(0, 2.6, 0)],
			[T_END + 1.0, c + FIN_CAM * 1.6 + Vector3(0, 2.8, 0)]], t)
		look = c + Vector3(0, 2.3, 0)
		fov = lerpf(40.0, 66.0, smoothstep(T_SWEEP, 29.7, t)) - 18.0 * smoothstep(29.7, FREEZES[3][0], t)
		# Straight down from up high: roll the view slowly; on the way down it levels out.
		var k := smoothstep(T_SWEEP, 29.6, t)
		var r := 0.35 * (t - T_SHOT_D)
		var up := Vector3(sin(r), 0, -cos(r)).lerp(Vector3.UP, k).normalized()
		_place_cam(pos, look, 0.0, fov, up)
		return
	_place_cam(pos, look, roll, fov)


static func _b(v: Vector3) -> Vector3:
	return Vector3(RAMP_X + (v.x - 6.0) * 0.5 * RAMP_SIDE, v.y + B_OFF.y, v.z + B_OFF.z)


## Camera at tank 1's freeze: ahead of it and to its right, at ground level, looking back.
## Returns [position, look point, drift direction].
func _freeze_pose_a() -> Array:
	var keys := _walk_keys(0)
	var u := story(FREEZES[0][0]) - story(T_DROP)
	var p := hermite(keys, u)
	var v := (hermite(keys, u + 0.1) - hermite(keys, u - 0.1)).normalized()
	var right := v.cross(Vector3.UP).normalized()
	var cam := p + v * 12.5 + right * 4.2 + Vector3(0, 0.8, 0)
	return [cam, p + Vector3(0, 1.4, 0), right]


func _place_cam(pos: Vector3, look: Vector3, roll: float, fov: float, up := Vector3.UP) -> void:
	var s := _shake * _shake
	var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * s * 0.3
	_cam.fov = fov
	var dir := look - pos
	if dir.length() < 0.01:
		return
	_cam.global_transform = Transform3D(Basis.looking_at(dir.normalized(), up), pos + off)
	_cam.rotate_object_local(Vector3.FORWARD, roll + _rng.randf_range(-1, 1) * s * 0.02)
	_last_look = look
	if not _cam.current:
		_cam.make_current()


# ---------------------------------------------------------------- banners

## Which tanks get a banner in which freeze, and where it sits on screen (fractions).
func _banner_specs(fi: int) -> Array:
	match fi:
		0:
			return [[0, Vector2(0.58, 0.3), 26.0, 0.46, -0.3]]
		1:
			return [[1, Vector2(0.5, 0.25), 30.0, 0.5, 0.25]]
		2:
			return [[2, Vector2(0.27, 0.27), 30.0, 0.38, 0.3], [3, Vector2(0.73, 0.27), 30.0, 0.38, -0.3]]
		_:
			return [[4, Vector2(0.5, 0.24), 22.0, 0.52, -0.2]]


func _update_banners(t: float) -> void:
	for fi in FREEZES.size():
		var f: Array = FREEZES[fi]
		var start: float = f[0]
		if t >= start and not _played.has("banner%d" % fi):
			_played["banner%d" % fi] = true
			_spawn_banners(fi, t)
	var ends := [T_SHOT_B - 0.3, T_SHOT_C - 0.3, T_SHOT_D - 0.3, T_END + 1.0]
	for key in _banners.keys():
		var b: TeamBanner = _banners[key]
		if not is_instance_valid(b):
			continue
		if t >= ends[int(b.get_meta("freeze"))]:
			b.leave(t)
		b.update(t)


func _spawn_banners(fi: int, t: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var specs := _banner_specs(fi)
	if specs.size() == 2:
		# The left-hand banner goes to whichever tank is further left on screen.
		var xa := _cam.unproject_position(_team[specs[0][0]].get_center()).x
		var xb := _cam.unproject_position(_team[specs[1][0]].get_center()).x
		if xa > xb:
			var a0 = specs[0][0]
			specs[0][0] = specs[1][0]
			specs[1][0] = a0
	for n in specs.size():
		var spec: Array = specs[n]
		var tk := _team[spec[0]]
		var dist := _cam.global_position.distance_to(tk.get_center())
		var depth: float = maxf(spec[2], dist + 9.0)
		var frac: float = spec[3]
		var anchor := _banner_anchor(tk, Vector2(vp.x * spec[1].x, vp.y * spec[1].y), frac, vp)
		var pl := TeamBanner.placement(_cam, anchor, depth, frac, spec[4])
		var b := TeamBanner.new()
		b.width = pl[0]
		b.tag = _src[spec[0]].tag().to_upper()
		b.tank_name = tk.data.display_name.to_upper()
		b.tier = tk.data.tier
		b.accent = Color(0.35, 0.8, 1.0)
		add_child(b)
		b.global_transform = pl[1]
		b.begin(t + 0.12 * n)
		b.set_meta("freeze", fi)
		b.set_meta("slot", spec[0])
		_banners["%d_%d" % [fi, spec[0]]] = b
	_cheer.volume_db = maxf(_cheer.volume_db, -6.0)


## Screen rect the tank covers right now (its hull and turret box).
func _tank_rect(tk: Tank) -> Rect2:
	var d := tk.data
	var hx := d.hull_size.x * 0.5
	var hz := d.hull_size.z * 0.5
	var top := Tank.GROUND_CLEARANCE + d.hull_size.y + d.turret_size.y + 0.4
	var r := Rect2()
	var first := true
	for x in [-hx, hx]:
		for y in [0.0, top]:
			for z in [-hz - d.barrel_length * 0.6, hz]:
				var w := tk.global_transform * Vector3(x, y, z)
				if _cam.is_position_behind(w):
					continue
				var p := _cam.unproject_position(w)
				if first:
					r = Rect2(p, Vector2.ZERO)
					first = false
				else:
					r = r.expand(p)
	return r


## Banner text box, relative to the banner's centre, as fractions of its on-screen width.
const BOX_L := -0.372
const BOX_R := 0.34
const BOX_T := -0.0758 ## (40 - 146.5) / 1400
const BOX_B := 0.0581 ## (228 - 146.5) / 1400
const BAR_H := 70.0


## Moves the banner's screen anchor up (or aside) until the tank hides at most a little of
## the text box: Daniel wants at least 75% of every letter visible.
func _banner_anchor(tk: Tank, want: Vector2, frac: float, vp: Vector2) -> Vector2:
	var bw := vp.x * frac
	var bh := bw * 293.0 / 1400.0
	var tr := _tank_rect(tk).grow(6.0)
	var a := want
	# A rolled (Dutch) camera tips the banner on screen: leave room for its high corner.
	var roll := absf(_cam.rotation.z)
	var min_y := BAR_H + bh * 0.5 + 6.0 + bw * 0.5 * sin(roll)
	# Raise it until the text box clears the tank's top, as far as the letterbox allows.
	var box_bottom := a.y + BOX_B * bw
	if box_bottom > tr.position.y:
		a.y = maxf(tr.position.y - BOX_B * bw - 4.0, min_y)
	var box := Rect2(a.x + BOX_L * bw, a.y + BOX_T * bw, (BOX_R - BOX_L) * bw, (BOX_B - BOX_T) * bw)
	var hidden := box.intersection(tr).get_area() / maxf(box.get_area(), 1.0)
	if hidden > 0.2:
		# Not enough room above: slide it sideways, to whichever side has more space.
		var left_room := tr.position.x
		var right_room := vp.x - tr.end.x
		if right_room >= left_room:
			a.x = maxf(a.x, tr.end.x - BOX_L * bw + 8.0)
		else:
			a.x = minf(a.x, tr.position.x - BOX_R * bw - 8.0)
		a.x = clampf(a.x, bw * 0.5, vp.x - bw * 0.5)
	# Keep the whole banner on screen, with room for the camera to drift a little.
	a.x = clampf(a.x, bw * 0.5 + vp.x * 0.03, vp.x - bw * 0.5 - vp.x * 0.03)
	return a


## For tests: share of each banner's text box the tank covers on screen right now.
func banner_cover() -> Dictionary:
	var out := {}
	var vp := get_viewport().get_visible_rect().size
	for key in _banners.keys():
		var b: TeamBanner = _banners[key]
		if not is_instance_valid(b) or b.gone:
			continue
		var pts: Array[Vector2] = []
		for w in b.text_corners():
			pts.append(_cam.unproject_position(w))
		var box := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			box = box.expand(p)
		var tk := _team[int(b.get_meta("slot"))]
		var cover := box.intersection(_tank_rect(tk)).get_area() / maxf(box.get_area(), 1.0)
		var onscreen := box.intersection(Rect2(0, BAR_H, vp.x, vp.y - 2.0 * BAR_H)).get_area() / maxf(box.get_area(), 1.0)
		out[key] = {"cover": cover, "onscreen": onscreen, "tag": b.tag}
	return out


# ---------------------------------------------------------------- audio levels

func _update_audio(t: float, real: float) -> void:
	if _hey.playing:
		var hv := lerpf(-16.0, -1.0, smoothstep(T_HEY, T_DROP, t))
		if t > T_DROP:
			hv = lerpf(-1.0, -40.0, clampf((t - T_DROP) / 0.6, 0.0, 1.0))
		_hey.volume_db = hv
	if _cheer.playing:
		var cv := -12.0
		if t < T_DROP + 0.4:
			cv = lerpf(-30.0, 0.0, smoothstep(T_DROP - 0.8, T_DROP + 0.3, t))
		elif t < T_DROP + 3.0:
			cv = lerpf(0.0, -10.0, smoothstep(T_DROP + 0.4, T_DROP + 3.0, t))
		if t > T_FADE - 0.5:
			cv = lerpf(-12.0, -40.0, clampf((t - (T_FADE - 0.5)) / 1.2, 0.0, 1.0))
		# Banner slams and booms push it up (in _spawn_banners / _blow_up); it eases back down.
		_cheer.volume_db = move_toward(_cheer.volume_db, cv, real * 6.0) if _cheer.volume_db > cv else cv
	if t > T_FADE:
		_music.volume_db = lerpf(-4.0, -30.0, clampf((t - T_FADE) / (T_END - T_FADE), 0.0, 1.0))


# ---------------------------------------------------------------- hand over

func _finish() -> void:
	if _done:
		return
	_done = true
	print("TEAMINTRO: finished at t=%.2f" % _t)
	Engine.time_scale = _base_scale
	_fade.color.a = 1.0
	get_tree().paused = true
	# Props out first, then everything real back to a clean start.
	for n in [_gate, _heli]:
		if is_instance_valid(n):
			n.queue_free()
	for tk in _team + _enemies:
		tk.queue_free()
	for b in _banners.values():
		if is_instance_valid(b):
			b.queue_free()
	_smoke_burst.queue_free()
	_smoke_haze.queue_free()
	_smoke_drop.queue_free()
	MatchReset.reset(main)
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	for e in _paused_nodes:
		if is_instance_valid(e[0]):
			e[0].process_mode = e[1]
	var crew := main.get_node_or_null("Callouts") as Callouts
	if crew != null:
		crew.reset()
		crew.set_muted(false)
	_cam.current = false
	if main.camera != null:
		main.camera.get_active_camera().current = true
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -50.0, 0.8)
	tw.parallel().tween_property(_cheer, "volume_db", -50.0, 0.8)
	tw.parallel().tween_property(_fade, "color:a", 0.0, 0.6).set_delay(0.2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	finished.emit()
	await tw.finished
	queue_free()


func _hide_match() -> void:
	for n in get_tree().get_nodes_in_group("tanks"):
		var tk := n as Tank
		if tk.visible:
			tk.visible = false
			_hidden.append(tk)
	for n in [main.get("hud"), main.get_node_or_null("TouchControls")]:
		if n != null and n.visible:
			n.visible = false
			_hidden.append(n)
	for n in [main.get("camera")]:
		if n != null:
			_paused_nodes.append([n, n.process_mode])
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var crew := main.get_node_or_null("Callouts") as Callouts
	if crew != null:
		crew.set_muted(true)


# ---------------------------------------------------------------- building

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 50
	add_child(_ui)
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_white)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 70)
		bar.offset_bottom = 70 if top else 0
		bar.offset_top = 0 if top else -70
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(bar)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)


## The tunnel mouth under the blue end stand: frame, lintel, dark interior, lamp strips,
## and the strobes and light beams for the smoke. A pure black plate at the back hides
## the tanks until they drive out through it.
func _build_gate() -> void:
	_gate = Node3D.new()
	_gate.name = "TeamGate"
	add_child(_gate)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.0, 0.0, 0.0)
	var q := QuadMesh.new()
	q.size = Vector2(GATE_W, GATE_H)
	var plate := MeshInstance3D.new()
	plate.mesh = q
	plate.material_override = black
	plate.position = Vector3(0, GATE_H * 0.5, GATE_Z)
	plate.rotation.y = PI
	_gate.add_child(plate)
	var dark := MeshUtil.material(Color(0.16, 0.17, 0.19), 0.0, 0.85, 0.1)
	var steel := MeshUtil.material(Color(0.32, 0.33, 0.36), 0.0, 0.5, 0.6)
	var blue := MeshUtil.material(Arena.BLUE, 0.2, 0.45, 0.2)
	var lamp := MeshUtil.material(Color(0.35, 0.75, 1.0), 2.6)
	var zc := GATE_Z - GATE_DEPTH * 0.5
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.5, GATE_H, GATE_DEPTH), Vector3(side * (GATE_W * 0.5 + 0.25), GATE_H * 0.5, zc), dark)
		_box(Vector3(1.3, GATE_H + 1.4, 1.0), Vector3(side * (GATE_W * 0.5 + 0.9), (GATE_H + 1.4) * 0.5, GATE_Z - GATE_DEPTH - 0.3), steel)
		_box(Vector3(0.08, 0.16, GATE_DEPTH - 0.4), Vector3(side * (GATE_W * 0.5 - 0.02), GATE_H - 0.6, zc), lamp)
		_box(Vector3(0.08, 0.16, GATE_DEPTH - 0.4), Vector3(side * (GATE_W * 0.5 - 0.02), 0.5, zc), lamp)
		_box(Vector3(0.2, 0.06, 1.6), Vector3(side * 4.2, 0.03, GATE_Z - GATE_DEPTH - 2.0), MeshUtil.material(Color(0.95, 0.95, 0.9), 0.3))
	_box(Vector3(GATE_W + 1.0, 0.5, GATE_DEPTH), Vector3(0, GATE_H + 0.25, zc), dark)
	_box(Vector3(GATE_W + 3.9, 1.5, 1.1), Vector3(0, GATE_H + 0.75, GATE_Z - GATE_DEPTH - 0.3), blue)
	_box(Vector3(GATE_W + 3.9, 0.12, 1.15), Vector3(0, GATE_H + 0.06, GATE_Z - GATE_DEPTH - 0.3), lamp)
	_box(Vector3(GATE_W, 0.03, GATE_DEPTH), Vector3(0, 0.015, zc), MeshUtil.material(Color(0.08, 0.08, 0.09), 0.0, 0.9, 0.0))
	var label := Label3D.new()
	label.text = "BLUE TEAM"
	label.font_size = 150
	label.pixel_size = 0.0085
	label.outline_size = 0
	label.modulate = Color(0.95, 0.97, 1.0)
	label.shaded = false
	label.double_sided = false
	label.position = Vector3(0, GATE_H + 0.78, GATE_Z - GATE_DEPTH - 0.87)
	label.rotation.y = PI
	_gate.add_child(label)
	# Strobes: inside the mouth and on the frame, white and team blue, no shadows.
	var spots := [[Vector3(-4.6, 5.2, GATE_Z - 1.2), Color(0.8, 0.9, 1.0), 9.0, 22.0],
		[Vector3(4.6, 5.2, GATE_Z - 1.2), Color(0.45, 0.7, 1.0), 9.0, 22.0],
		[Vector3(-3.0, 2.0, GATE_Z - 0.6), Color(1, 1, 1), 6.0, 16.0],
		[Vector3(3.0, 2.0, GATE_Z - 0.6), Color(0.6, 0.8, 1.0), 6.0, 16.0],
		[Vector3(-8.2, 8.4, GATE_Z - GATE_DEPTH - 0.6), Color(1, 1, 1), 7.0, 34.0],
		[Vector3(8.2, 8.4, GATE_Z - GATE_DEPTH - 0.6), Color(0.5, 0.75, 1.0), 7.0, 34.0]]
	for s in spots:
		var l := OmniLight3D.new()
		l.position = s[0]
		l.light_color = s[1]
		l.omni_range = s[3]
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		l.light_energy = 0.0
		l.set_meta("peak", s[2])
		l.visible = false
		_gate.add_child(l)
		_strobes.append(l)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.albedo_texture = _glow_tex()
		gm.albedo_color = Color(s[1].r, s[1].g, s[1].b, 0.0)
		gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		gm.billboard_keep_scale = true
		var gq := QuadMesh.new()
		gq.size = Vector2(2.2, 2.2)
		var glow := MeshInstance3D.new()
		glow.mesh = gq
		glow.material_override = gm
		glow.position = s[0] + Vector3(0, 0, -0.3)
		glow.visible = false
		_gate.add_child(glow)
		_glows.append(glow)
		_glow_mats.append(gm)
	# Light beams fanning out through the smoke (additive cones, no shaders).
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var cone := CylinderMesh.new()
		cone.top_radius = 0.25
		cone.bottom_radius = 2.4
		cone.height = 26.0
		cone.radial_segments = 12
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		m.albedo_color = Color(0.75, 0.88, 1.0, 0.0) if i < 4 else Color(0.4, 0.65, 1.0, 0.0)
		var pivot := Node3D.new()
		pivot.position = Vector3(side * (2.0 + (i / 2) * 2.2), GATE_H - 0.4 + (i / 2) * 0.4, GATE_Z - 0.8)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = m
		mi.position = Vector3(0, -13.0, 0) # cone tip at the pivot
		pivot.add_child(mi)
		# Point down and out into the field: tilt the -Y axis toward -Z and sideways.
		pivot.rotation = Vector3(1.15 - (i / 2) * 0.12, 0, side * (0.25 + (i / 2) * 0.18))
		pivot.set_meta("rz", pivot.rotation.z)
		_gate.add_child(pivot)
		_beams.append(mi)
		_beam_pivots.append(pivot)
		_beam_mats.append(m)


func _glow_tex() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	t.gradient = g
	return t


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	_gate.add_child(mi)
	return mi


func _build_smoke() -> void:
	_smoke_mat = PowerPlayFx.smoke_material().duplicate() as StandardMaterial3D
	_smoke_burst = _smoke(50, 6.5, 1.0, Vector3(5.0, 1.4, 0.6), 6.0, 13.0)
	_smoke_burst.one_shot = true
	_smoke_burst.explosiveness = 0.9
	_smoke_burst.spread = 62.0
	_smoke_burst.damping_min = 6.0
	_smoke_burst.damping_max = 9.0
	# A second blast as the tanks punch through it on the drop.
	_smoke_drop = _smoke(34, 5.0, 1.0, Vector3(5.5, 1.2, 0.6), 7.0, 15.0)
	_smoke_drop.one_shot = true
	_smoke_drop.explosiveness = 0.95
	_smoke_drop.spread = 75.0
	_smoke_drop.damping_min = 6.0
	_smoke_drop.damping_max = 9.0
	_smoke_haze = _smoke(22, 4.5, 0.0, Vector3(5.5, 1.2, 0.5), 2.0, 5.0)
	_smoke_haze.scale_amount_min = 5.0
	_smoke_haze.scale_amount_max = 8.0


func _smoke(amount: int, life: float, explo: float, box: Vector3, v0: float, v1: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.explosiveness = explo
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3(0, 0.12, -1)
	p.spread = 48.0
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.damping_min = 4.5
	p.damping_max = 7.0
	p.gravity = Vector3(0, 0.35, 0)
	p.angular_velocity_min = -20.0
	p.angular_velocity_max = 20.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 9.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(0.35, 1.0))
	sc.add_point(Vector2(1, 1.45))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	g.colors = PackedColorArray([Color(SMOKE_COL.r, SMOKE_COL.g, SMOKE_COL.b, 0.0), Color(SMOKE_COL.r, SMOKE_COL.g, SMOKE_COL.b, 0.68),
		Color(SMOKE_COL.r * 0.85, SMOKE_COL.g * 0.9, SMOKE_COL.b, 0.42), Color(SMOKE_COL.r, SMOKE_COL.g, SMOKE_COL.b, 0.0)])
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	p.mesh = qm
	p.material_override = _smoke_mat
	add_child(p)
	p.global_position = Vector3(0, 1.8, GATE_Z - 1.2)
	return p


func _burn_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 2.6
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.8
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.55, 0.2, 0.8), Color(0.2, 0.19, 0.18, 0.65), Color(0.15, 0.15, 0.15, 0.0)])
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	p.mesh = qm
	p.material_override = PowerPlayFx.smoke_material()
	return p


## Stand-ins: the player's team (clones of the real tanks, same paint, numbers and tags) and
## red dummies made from the real red line-up. No physics or abilities run on them.
func _build_tanks() -> void:
	var blue: Array[Tank] = []
	var red: Array[Tank] = []
	for n in get_tree().get_nodes_in_group("tanks"):
		var tk := n as Tank
		if tk == player or tk is MirageHologram:
			continue
		(blue if tk.team == player.team else red).append(tk)
	blue.sort_custom(func(a: Tank, b: Tank) -> bool: return a.number_index < b.number_index)
	_src = []
	for tk in blue.slice(0, 4):
		_src.append(tk)
	while _src.size() < 4:
		_src.append(player)
	_src.append(player) # tank 5, the finale, is the player
	for tk in _src:
		_team.append(_clone(tk.data, player.team, tk.number_index, tk.username))
	for i in 4:
		var data: TankData = red[i % red.size()].data if not red.is_empty() else player.data
		_enemies.append(_clone(data, 1 - player.team, 6 + i, "red"))


func _clone(data: TankData, team: int, number: int, uname: String) -> Tank:
	var c := Tank.new()
	c.data = data
	c.team = team
	c.number_index = number
	c.respawn_delay = 0.0
	c.username = uname
	c.name = "Team " + data.display_name
	add_child(c)
	c.remove_from_group("tanks")
	c.set_physics_process(false)
	c.collision_layer = 0
	c.collision_mask = 0
	for z in c.armor_zones:
		z.collision_layer = 0
	if c.kit != null:
		c.kit.process_mode = Node.PROCESS_MODE_DISABLED
	if c._engine != null:
		c._engine.queue_free()
		c._engine = null
	c.visible = false
	return c


# ---------------------------------------------------------------- helpers

## Ground height under (x, z), looking down from y.
func _ground(x: float, z: float, from_y := 20.0) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -2.0, z), Tank.LAYER_WORLD)
	var hit := space.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else 0.0


## Cubic Hermite through [time, position] keys with time-based tangents; holds the ends.
static func hermite(k: Array, t: float) -> Vector3:
	if t <= k[0][0]:
		return k[0][1]
	if t >= k[k.size() - 1][0]:
		return k[k.size() - 1][1]
	var i := 0
	while i < k.size() - 2 and t > k[i + 1][0]:
		i += 1
	var t0: float = k[i][0]
	var t1: float = k[i + 1][0]
	var p0: Vector3 = k[i][1]
	var p1: Vector3 = k[i + 1][1]
	var m0 := _tangent(k, i)
	var m1 := _tangent(k, i + 1)
	var h := t1 - t0
	var u := (t - t0) / h
	var u2 := u * u
	var u3 := u2 * u
	return p0 * (2 * u3 - 3 * u2 + 1) + m0 * h * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + m1 * h * (u3 - u2)


static func _tangent(k: Array, i: int) -> Vector3:
	if i == 0 or i == k.size() - 1:
		var a: int = maxi(i - 1, 0)
		var b: int = mini(i + 1, k.size() - 1)
		return (k[b][1] - k[a][1]) / (k[b][0] - k[a][0]) * 0.5
	return (k[i + 1][1] - k[i - 1][1]) / (k[i + 1][0] - k[i - 1][0])
