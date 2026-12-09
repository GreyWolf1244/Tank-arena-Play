class_name UnlockCinematic
extends CanvasLayer
## Tank unlock cinematic (Daniel's storyboard, 2026-12-08; timings, shots and look are Hark's
## picks). Plays over the garage every time a tank unlocks (research XP or the shop):
##  1. A dark room, only a faint floor sheen. A low hum.
##  2. A giant screen on the back wall flickers on in the tank's tier colour (GSL logo,
##     "NEW TANK UNLOCKED"): the new tank stands in pure silhouette against it, camera low.
##  3. A spotlight above clunks on and reveals the whole tank.
##  4. A quick showcase: slow orbit (turret traverses), low track close-up, a push-in on the
##     barrel and one shot.
##  5. Hero frame with the name banner (name, tier, class, quote) and CONTINUE, then back to
##     the garage (where the offer popup for the next research pick opens, if one is pending).
## Cut to Daniel's track (audio/music/unlock.ogg, Pixabay "Sports Action version 5" by
## bombinsound): the music starts at MUSIC_AT so its first hit (0.6 s into the file) lands on the
## screen switching on; the spotlight, the cuts and the banner sit on later hits/downbeats
## (onsets measured with an FFT spectral-flux pass, 184.6 bpm, bars every 1.29 s).
## Skippable with a click, Esc, Space or Enter after SKIP_AFTER seconds.
## Built in its own SubViewport world (no arena), so it works for every tank built from TankData.
## Web rules: no custom shaders, no shadows, no glow (fake bloom with additive quads),
## no BILLBOARD_PARTICLES, no runtime audio buses.
##
## Hook: `await UnlockCinematic.play_keys(host, [keys])` from the garage. Dev trigger:
## ?unlockcine=wasp (web) / OVERMATCH_UNLOCKCINE=wasp plays it once when the garage opens.
## UNLOCKCINE=0 turns it off (old stills/tests that expect the offer popup at once).

signal finished
signal phase(name: String)

const MUSIC := preload("res://audio/music/unlock.ogg")
const HUM := preload("res://audio/engine_loop.ogg")
const SND_SCREEN := preload("res://audio/ghost_decloak.ogg")
const SND_ZAP := preload("res://audio/shock_zap.ogg")
const SND_CLUNK := preload("res://audio/clamp_latch.ogg")
const SND_THUD := preload("res://audio/mine_stick.ogg")
const SND_TRAVERSE := preload("res://audio/drum_spin.ogg")
const SND_GUN := preload("res://audio/cannon_heavy.ogg")
const SND_BOOM := preload("res://audio/explosion.ogg")
const TEX_LOGO := preload("res://textures/tanks/emblem_gsl_white.png")

## Timeline (seconds). Synced to unlock.ogg started at MUSIC_AT (cine time = file time + 0.6).
const MUSIC_AT := 0.6
const T_SCREEN := 1.2 ## file 0.60: first hit
const T_SPOT := 2.86 ## file 2.26: the band slams back in after the first break
const T_ORBIT := 5.3 ## file 4.70: slam after the second break
const T_TRACKS := 7.03 ## file 6.43: downbeat, then a break (turret traverse in the quiet)
const T_BARREL := 7.95 ## file 7.35: slam
const T_FIRE := 8.33 ## file 7.73: accent
const T_HERO := 9.62 ## file 9.02: strong downbeat, the break after it lets the banner read
const T_CONTINUE := 10.4 ## file 9.80: slam, CONTINUE shows
const T_AUTO := 14.8 ## music has faded out (file ends at 14.6)
const SKIP_AFTER := 1.0
const PHASES := [["screen", T_SCREEN], ["spot", T_SPOT], ["orbit", T_ORBIT], ["tracks", T_TRACKS],
	["barrel", T_BARREL], ["fire", T_FIRE], ["hero", T_HERO], ["continue", T_CONTINUE]]
const SCREEN_Z := -14.0
const SCREEN_W := 24.0
const SCREEN_H := 13.5
const SCREEN_Y0 := 0.3

## The cinematic playing now (null when none).
static var active: UnlockCinematic = null
## How many have started this run (tests).
static var started := 0
## Timeline speed (tests run it fast).
static var speed := 1.0
static var _dev_done := false
static var _enabled := -1

var key := ""
var data: TankData
var host: Node

var _t := 0.0
var _real := 0.0
var _next_phase := 0
var _exiting := false
var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _tank: Tank
var _aabb := AABB(Vector3(-1.5, 0, -2.5), Vector3(3, 2.2, 5))
var _s := 1.0 ## size factor (camera distances), 1 = a Wasp-sized tank
var _tc := Color.WHITE
var _env: Environment
var _screen_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D
var _refl_mat: StandardMaterial3D
var _screen_text: Array = [] ## Label3D / Sprite3D on the screen (flicker with it)
var _back_light: OmniLight3D
var _spot: SpotLight3D
var _fill: OmniLight3D
var _cone_mat: StandardMaterial3D
var _pool_mat: StandardMaterial3D
var _lens_mat: StandardMaterial3D
var _dust: CPUParticles3D
var _floor_mat: StandardMaterial3D
var _shake := 0.0
var _turret_from := 0.0
var _music: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _fade: ColorRect
var _banner: Control
var _continue: Button
var _skip_hint: Label
var _garage_was_visible := true


# ------------------------------------------------------------------ API

static func enabled() -> bool:
	if _enabled < 0:
		_enabled = 0 if OS.get_environment("UNLOCKCINE") == "0" else 1
	return _enabled == 1


static func set_enabled(v: bool) -> void:
	_enabled = 1 if v else 0


## The dev trigger key (?unlockcine=<id> / OVERMATCH_UNLOCKCINE=<id>), once per run.
static func dev_key() -> String:
	if _dev_done:
		return ""
	_dev_done = true
	var k := OS.get_environment("OVERMATCH_UNLOCKCINE")
	if k == "" and OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('unlockcine') || ''", true)
		if q is String:
			k = q
	k = k.strip_edges().to_lower()
	return k if Progression.data(k) != null else ""


## Starts the cinematic for one tank over `host` (the garage menu). Returns it, or null when
## it can't play (unknown key, turned off, one already running).
static func play(p_host: Node, p_key: String) -> UnlockCinematic:
	if not enabled() or p_host == null or not is_instance_valid(p_host) or not p_host.is_inside_tree():
		return null
	if active != null and is_instance_valid(active):
		return null
	var d := Progression.data(p_key)
	if d == null:
		return null
	var c := UnlockCinematic.new()
	c.key = p_key
	c.data = d
	c.host = p_host
	c.name = "UnlockCinematic"
	active = c
	started += 1
	p_host.add_child(c)
	return c


## Plays one cinematic per key in turn (plus the dev trigger, once) and returns when the last
## one is done. Returns at once when there's nothing to play.
static func play_keys(p_host: Node, keys: Array) -> void:
	var list := []
	for k in keys:
		if not k in list:
			list.append(k)
	var d := dev_key()
	if d != "" and not d in list:
		list.append(d)
	for k in list:
		if p_host == null or not is_instance_valid(p_host):
			return
		var c := play(p_host, k)
		if c != null:
			await c.finished


# ------------------------------------------------------------------ life

func _ready() -> void:
	layer = 95 # under the loading screen (100) so it can slide off first
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tc = Tiers.color(data.tier)
	_build_ui()
	_build_world()
	_build_tank()
	_build_room()
	_build_lights()
	_hide_garage(true)
	if Music.has_method("stop"):
		Music.stop(0.5)
	_hum = _player(HUM, -16.0, 0.42, "Master")
	if _hum.stream is AudioStreamOggVorbis:
		_hum.stream = _hum.stream.duplicate()
		_hum.stream.loop = true
	_hum.play()
	_set_screen(0.0)
	_update_camera(0.0)
	phase.emit("dark")


func _exit_tree() -> void:
	if active == self:
		active = null


func _process(delta: float) -> void:
	_real += delta
	var prev := _t
	_t += delta * speed
	if prev < MUSIC_AT and _t >= MUSIC_AT and not _exiting:
		_music = _player(MUSIC, -6.0, 1.0, "Music")
		_music.play()
	while not _exiting and _next_phase < PHASES.size() and _t >= PHASES[_next_phase][1]:
		_enter(PHASES[_next_phase][0])
		_next_phase += 1
	if _t >= T_AUTO and not _exiting:
		finish()
	_animate(delta)


func _enter(p: String) -> void:
	phase.emit(p)
	match p:
		"screen":
			_sfx(SND_SCREEN, -4.0, 0.62)
			_sfx(SND_ZAP, -16.0, 0.55)
		"spot":
			_sfx(SND_CLUNK, 2.0, 0.5)
			_sfx(SND_THUD, -2.0, 0.55)
			if _dust != null:
				_dust.emitting = true
			_shake = 0.08
			if _hum != null:
				var tw := create_tween()
				tw.tween_property(_hum, "volume_db", -30.0, 1.5)
		"orbit", "tracks", "barrel":
			_shake = 0.05
			if p == "tracks":
				_sfx(SND_TRAVERSE, -10.0, 0.5)
		"fire":
			_fire()
		"hero":
			_shake = 0.06
			_show_banner()
		"continue":
			if _continue != null:
				_continue.visible = true
				_continue.modulate.a = 0.0
				create_tween().tween_property(_continue, "modulate:a", 1.0, 0.3)


func _input(event: InputEvent) -> void:
	if _exiting:
		return
	var press := false
	if event is InputEventMouseButton and event.pressed:
		press = true
	elif event is InputEventKey and event.pressed and not event.echo:
		press = event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled() # the garage underneath gets nothing
	if press:
		skip()


## Click / Esc / Space: ends it (after SKIP_AFTER seconds of real time).
func skip() -> void:
	if _real < SKIP_AFTER or _exiting:
		return
	phase.emit("skip")
	finish()


## Fades out and hands back to the garage.
func finish() -> void:
	if _exiting:
		return
	_exiting = true
	phase.emit("exit")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_fade, "color:a", 1.0, 0.35 / maxf(speed, 1.0))
	if _music != null:
		tw.tween_property(_music, "volume_db", -50.0, 0.4 / maxf(speed, 1.0))
	if _hum != null:
		tw.tween_property(_hum, "volume_db", -60.0, 0.3 / maxf(speed, 1.0))
	tw.chain().tween_callback(_done)


func _done() -> void:
	_hide_garage(false)
	if Music.has_method("play"):
		Music.play("garage", 1.5)
	if active == self:
		active = null
	# Fade the black off over the garage from a throwaway layer, then free everything.
	if host != null and is_instance_valid(host) and host.is_inside_tree():
		var cl := CanvasLayer.new()
		cl.layer = 95
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(r)
		host.add_child(cl)
		var tw := cl.create_tween()
		tw.tween_property(r, "color:a", 0.0, 0.4 / maxf(speed, 1.0))
		tw.tween_callback(cl.queue_free)
	finished.emit()
	queue_free()


func _hide_garage(off: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var g = host.get_node_or_null("Garage")
	if g == null or not is_instance_valid(g) or not g is Node3D:
		return
	if off:
		_garage_was_visible = g.visible
		g.visible = false
		g.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		g.visible = _garage_was_visible
		g.process_mode = Node.PROCESS_MODE_INHERIT


# ------------------------------------------------------------------ per frame

func _animate(delta: float) -> void:
	var t := _t
	# Screen: off, a stuttering flicker for 0.45 s, then on (a little settle after).
	var sb := 0.0
	if t >= T_SCREEN:
		var f := t - T_SCREEN
		if f < 0.45:
			var on := false
			for iv in [[0.0, 0.06], [0.12, 0.17], [0.24, 0.3], [0.36, 0.45]]:
				if f >= iv[0] and f < iv[1]:
					on = true
			sb = 0.9 if on else 0.08
		else:
			sb = 1.0 - 0.06 * exp(-(f - 0.45) * 3.0) * sin(f * 40.0)
	_set_screen(sb)
	# Spotlight: clunk on hard, a quick flutter, then steady.
	var sp := 0.0
	if t >= T_SPOT:
		var f := t - T_SPOT
		sp = 1.0 if f > 0.22 else (0.85 if fmod(f, 0.08) < 0.05 else 0.3)
	_set_spot(sp)
	# Turret: traverse during the orbit and the track shot, face the camera side for the shot,
	# swing back to straight ahead for the hero frame.
	if _tank != null and is_instance_valid(_tank) and _tank.turret != null:
		var ty := 0.0
		if t >= T_ORBIT and t < T_BARREL:
			var k := clampf((t - T_ORBIT) / (T_BARREL - T_ORBIT), 0.0, 1.0)
			ty = sin(k * PI) * deg_to_rad(40.0)
		elif t >= T_BARREL and t < T_HERO:
			ty = _barrel_yaw()
		elif t >= T_HERO:
			ty = lerp_angle(_barrel_yaw(), deg_to_rad(6.0), clampf((t - T_HERO) / 0.8, 0.0, 1.0))
		_tank.turret.rotation.y = ty
	_shake = maxf(_shake - delta * 0.25 * speed, 0.0)
	_update_camera(delta)


func _set_screen(b: float) -> void:
	var c := _tc.lerp(Color.WHITE, 0.08)
	if _screen_mat != null:
		_screen_mat.albedo_color = Color(0.015, 0.015, 0.02).lerp(c * 0.95, b)
	if _halo_mat != null:
		_halo_mat.albedo_color = Color(c.r, c.g, c.b, 0.3 * b)
	if _refl_mat != null:
		_refl_mat.albedo_color = Color(c.r, c.g, c.b, 0.42 * b)
	for n in _screen_text:
		if is_instance_valid(n):
			n.modulate = Color(1, 1, 1, clampf(b * 1.1 - 0.1, 0.0, 1.0))
	if _back_light != null:
		_back_light.light_energy = 1.3 * b
	if _floor_mat != null:
		_floor_mat.albedo_color = Color(0.03, 0.032, 0.04)


func _set_spot(p: float) -> void:
	if _spot != null:
		_spot.light_energy = 7.0 * p
	if _fill != null:
		_fill.light_energy = 0.9 * p
	if _cone_mat != null:
		_cone_mat.albedo_color = Color(1.0, 0.96, 0.88, 0.03 * p)
	if _pool_mat != null:
		_pool_mat.albedo_color = Color(1.0, 0.95, 0.85, 0.22 * p)
	if _lens_mat != null:
		_lens_mat.albedo_color = Color(0.08, 0.08, 0.08).lerp(Color(1.6, 1.55, 1.4), p)
	if _env != null:
		_env.ambient_light_energy = lerpf(0.02, 0.32, p)


## Camera per shot. Tank at the origin, nose toward +Z (the camera side).
func _update_camera(_delta: float) -> void:
	if _cam == null:
		return
	var t := _t
	var s := _s
	var h := _aabb.size.y
	var c := Vector3(0, h * 0.45, 0)
	var pos: Vector3
	var look: Vector3
	if t < T_SPOT:
		# Low front, looking up a little so the screen fills the frame behind the tank.
		var k := clampf(t / T_SPOT, 0.0, 1.0)
		pos = Vector3(0.5 * s, 0.55, 7.8 * s + 2.4 - k * 0.5)
		look = Vector3(0, h * 0.75 + 1.0, -6.0)
	elif t < T_ORBIT:
		# Reveal: a slow rise and push in.
		var k := clampf((t - T_SPOT) / (T_ORBIT - T_SPOT), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var a := Vector3(0.5 * s, 0.55, 7.8 * s + 1.9)
		var b := Vector3(2.4 * s, 1.6 * s, 6.6 * s + 1.4)
		pos = a.lerp(b, k)
		look = Vector3(0, h * 0.75 + 1.0, -6.0).lerp(c, k)
	elif t < T_TRACKS:
		# Slow orbit from the front-right round to the side.
		var k := clampf((t - T_ORBIT) / (T_TRACKS - T_ORBIT), 0.0, 1.0)
		var ang := deg_to_rad(lerpf(28.0, 88.0, k))
		var r := 7.6 * s + 1.2
		pos = Vector3(sin(ang) * r, 2.3 * s, cos(ang) * r)
		look = c
	elif t < T_BARREL:
		# Low along the tracks, sliding from the rear wheels toward the nose.
		var k := clampf((t - T_TRACKS) / (T_BARREL - T_TRACKS), 0.0, 1.0)
		var side := _aabb.end.x + 2.3 * s
		var z0 := _aabb.position.z * 0.6
		var z1 := _aabb.end.z * 0.35
		var z := lerpf(z0, z1, k)
		pos = Vector3(side, 0.5 * s + 0.1, z)
		look = Vector3(_aabb.end.x * 0.25, 0.55 * s, z + 2.6 * s)
	elif t < T_HERO:
		# Push in on the turret and barrel from the front quarter.
		var k := clampf((t - T_BARREL) / (T_HERO - T_BARREL), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 2.0)
		var m := _muzzle()
		var a := m + Vector3(-2.8 * s, 0.75 * s, 3.4 * s)
		var b := m + Vector3(-1.6 * s, 0.45 * s, 1.7 * s)
		pos = a.lerp(b, k)
		look = m.lerp(_tank_turret_pos(), 0.55)
	else:
		# Hero frame: front three-quarter, tank right of centre (banner on the left), slow drift.
		var k := clampf((t - T_HERO) / 5.0, 0.0, 1.0)
		var ang := deg_to_rad(lerpf(-34.0, -26.0, k))
		var r := 8.6 * s + 1.6
		pos = Vector3(sin(ang) * r, 1.9 * s, cos(ang) * r)
		var fwd := (c - pos).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		look = c - right * (2.3 * s)
	if _shake > 0.0:
		pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * s
	_cam.position = pos
	if not pos.is_equal_approx(look):
		_cam.look_at(look, Vector3.UP)


## Turret yaw (tank-local) that points the gun just past the push-in camera.
func _barrel_yaw() -> float:
	var tp := _tank_turret_pos()
	var cam_end := tp + Vector3(-2.0 * _s, 0.0, 4.0 * _s)
	var d := cam_end - tp
	var world_yaw := atan2(-d.x, -d.z) - deg_to_rad(42.0)
	return wrapf(world_yaw - PI, -PI, PI)


func _muzzle() -> Vector3:
	if _tank != null and is_instance_valid(_tank) and _tank.muzzle != null:
		return _tank.muzzle.global_position
	return Vector3(0, _aabb.size.y * 0.7, _aabb.end.z)


func _tank_turret_pos() -> Vector3:
	if _tank != null and is_instance_valid(_tank) and _tank.turret != null:
		return _tank.turret.global_position + Vector3(0, 0.3, 0)
	return Vector3(0, _aabb.size.y * 0.7, 0)


func _fire() -> void:
	_shake = 0.22
	var m := _muzzle()
	var fwd := Vector3(0, 0, 1)
	if _tank != null and is_instance_valid(_tank) and _tank.gun != null:
		fwd = -_tank.gun.global_basis.z
		if _tank.has_method("_kick_gun"):
			_tank._kick_gun()
	Effects.flash(_world, m, Color(1.0, 0.85, 0.5, 0.9), 1.0 * _s, 0.12)
	Effects.flash(_world, m + fwd * 0.9 * _s, Color(1.0, 0.6, 0.2, 0.75), 1.8 * _s, 0.22)
	Effects.flash(_world, m + fwd * 0.4, Color(1.0, 0.97, 0.8, 0.9), 1.2 * _s, 0.09)
	Effects.flash(_world, Vector3(m.x, 0.4, m.z) + fwd * 2.5 * _s, Color(0.5, 0.47, 0.42, 0.14), 3.2 * _s, 0.45)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.omni_range = 10.0 * _s
	l.light_energy = 5.0
	_world.add_child(l)
	l.global_position = m + fwd * 0.8
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.25)
	tw.tween_callback(l.queue_free)
	_sfx(SND_GUN, 0.0, 0.8 if data.role == "Light" else 0.7)
	_sfx(SND_BOOM, -8.0, 0.6)


# ------------------------------------------------------------------ audio

func _player(stream: AudioStream, db: float, pitch: float, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	add_child(p)
	return p


func _sfx(stream: AudioStream, db: float, pitch: float) -> void:
	if _exiting or speed > 2.0:
		return
	var p := _player(stream, db, pitch, "Master")
	p.finished.connect(p.queue_free)
	p.play()


# ------------------------------------------------------------------ building

func _build_world() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.name = "View"
	$Root.add_child(box)
	$Root.move_child(box, 0)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.audio_listener_enable_3d = true
	_vp.handle_input_locally = false
	_vp.size = Vector2i(get_viewport().get_visible_rect().size)
	box.add_child(_vp)
	_world = Node3D.new()
	_world.name = "World"
	_vp.add_child(_world)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.0, 0.0, 0.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.6, 0.72)
	_env.ambient_light_energy = 0.02
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.0
	_env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = _env
	_world.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 48.0
	_cam.near = 0.1
	_cam.far = 120.0
	_world.add_child(_cam)
	_cam.make_current()


func _build_tank() -> void:
	_tank = Tank.new()
	_tank.data = data
	_tank.team = 0
	_tank.number_index = GameConfig.PLAYER_NUMBERS.get(data.key(), 0)
	_tank.is_player = true
	_world.add_child(_tank)
	_tank.process_mode = Node.PROCESS_MODE_DISABLED
	_tank.remove_from_group("tanks")
	_tank.collision_layer = 0
	_tank.collision_mask = 0
	if _tank._engine != null:
		_tank._engine.stop()
		_tank._engine.queue_free()
		_tank._engine = null
	_tank.rotation.y = PI # nose toward the camera side (+Z)
	_tank.position = Vector3(0, 0.0, 0)
	# Bounds of everything drawn, in world space (the tank sits at the origin).
	var first := true
	var bb := AABB()
	var stack: Array = [_tank]
	while not stack.is_empty():
		var n = stack.pop_back()
		if not is_instance_valid(n):
			continue
		for ch in n.get_children():
			stack.append(ch)
		if n is VisualInstance3D and not n is Light3D and n.visible:
			var a: AABB = n.global_transform * n.get_aabb()
			if a.size.length() > 60.0:
				continue
			bb = a if first else bb.merge(a)
			first = false
	if not first:
		_aabb = bb
		# Stand it on the floor.
		var lift := -bb.position.y
		if absf(lift) < 3.0:
			_tank.position.y += lift
			_aabb.position.y += lift
	var span := maxf(_aabb.size.z, _aabb.size.x * 1.4)
	_s = clampf(span / 6.2, 0.75, 2.0)


func _build_room() -> void:
	# Floor: dark and a little glossy so the spot and the screen leave a sheen.
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = Color(0.03, 0.032, 0.04)
	_floor_mat.roughness = 0.28
	_floor_mat.metallic = 0.55
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	_mesh(pm, Vector3(0, 0, 0), _floor_mat)
	# Back wall around the screen, and dark side walls/ceiling (only the spot touches them).
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.05, 0.055, 0.065)
	wall.roughness = 0.9
	var bm := BoxMesh.new()
	bm.size = Vector3(80, 30, 0.5)
	_mesh(bm, Vector3(0, 15, SCREEN_Z - 0.4), wall)
	# The screen: an unshaded quad, its frame, and its content.
	_screen_mat = _unshaded(Color.BLACK, false)
	var qm := QuadMesh.new()
	qm.size = Vector2(SCREEN_W, SCREEN_H)
	var cy := SCREEN_Y0 + SCREEN_H * 0.5
	_mesh(qm, Vector3(0, cy, SCREEN_Z), _screen_mat)
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.02, 0.02, 0.025)
	frame.roughness = 0.5
	frame.metallic = 0.6
	for side in [-1.0, 1.0]:
		var fb := BoxMesh.new()
		fb.size = Vector3(0.5, SCREEN_H + 1.0, 0.6)
		_mesh(fb, Vector3(side * (SCREEN_W * 0.5 + 0.25), cy, SCREEN_Z + 0.05), frame)
	var tb := BoxMesh.new()
	tb.size = Vector3(SCREEN_W + 1.0, 0.5, 0.6)
	_mesh(tb, Vector3(0, SCREEN_Y0 + SCREEN_H + 0.25, SCREEN_Z + 0.05), frame)
	# Fake bloom: a soft additive halo just in front of the screen.
	_halo_mat = _unshaded(Color(1, 1, 1, 0), true)
	_halo_mat.albedo_texture = _radial()
	var hm := QuadMesh.new()
	hm.size = Vector2(SCREEN_W * 1.45, SCREEN_H * 1.7)
	_mesh(hm, Vector3(0, cy, SCREEN_Z + 0.4), _halo_mat)
	# Its "reflection" on the glossy floor: a streak fading toward the camera.
	_refl_mat = _unshaded(Color(1, 1, 1, 0), true)
	_refl_mat.albedo_texture = _linear()
	var rm := PlaneMesh.new()
	rm.size = Vector2(SCREEN_W * 0.95, 16.0)
	_mesh(rm, Vector3(0, 0.01, SCREEN_Z + 8.0), _refl_mat)
	# Screen content (stays clear of the lower middle where the tank stands).
	var logo := Sprite3D.new()
	logo.texture = TEX_LOGO
	logo.pixel_size = 5.0 / maxf(TEX_LOGO.get_width(), 1.0)
	logo.shaded = false
	logo.position = Vector3(0, SCREEN_Y0 + SCREEN_H - 2.2, SCREEN_Z + 0.05)
	_world.add_child(logo)
	_screen_text.append(logo)
	var lab := Label3D.new()
	lab.text = "NEW TANK UNLOCKED"
	lab.font_size = 160
	lab.pixel_size = 0.0105
	lab.outline_size = 0
	lab.modulate = Color.WHITE
	lab.shaded = false
	lab.position = Vector3(0, SCREEN_Y0 + SCREEN_H - 4.8, SCREEN_Z + 0.05)
	_world.add_child(lab)
	_screen_text.append(lab)
	var nm := Label3D.new()
	nm.text = data.display_name.to_upper()
	nm.font_size = 110
	nm.pixel_size = 0.0105
	nm.outline_size = 0
	nm.modulate = Color.WHITE
	nm.shaded = false
	nm.position = Vector3(0, SCREEN_Y0 + SCREEN_H - 6.3, SCREEN_Z + 0.05)
	_world.add_child(nm)
	_screen_text.append(nm)
	# Two thin bars framing the text, like a broadcast graphic.
	for y in [SCREEN_Y0 + SCREEN_H - 3.7, SCREEN_Y0 + SCREEN_H - 7.1]:
		var bar := Sprite3D.new()
		bar.texture = _white_px()
		bar.pixel_size = 1.0
		bar.scale = Vector3(SCREEN_W * 0.55, 0.06, 1)
		bar.shaded = false
		bar.position = Vector3(0, y, SCREEN_Z + 0.04)
		_world.add_child(bar)
		_screen_text.append(bar)


func _build_lights() -> void:
	# Tier-coloured light spilling off the screen: rims the floor and the tank's back edges.
	_back_light = OmniLight3D.new()
	_back_light.light_color = _tc.lerp(Color.WHITE, 0.3)
	_back_light.omni_range = 11.0 + 2.0 * _s
	_back_light.omni_attenuation = 1.3
	_back_light.position = Vector3(0, 2.5, _aabb.position.z - 2.5)
	_back_light.light_energy = 0.0
	_world.add_child(_back_light)
	# The overhead spot, a little in front of the tank so the front faces catch it.
	var top := 9.5 * _s + 1.5
	_spot = SpotLight3D.new()
	_spot.position = Vector3(0, top, 2.2 * _s)
	_spot.spot_range = top * 1.8
	_spot.spot_angle = 26.0
	_spot.spot_attenuation = 0.6
	_spot.light_color = Color(1.0, 0.96, 0.88)
	_spot.shadow_enabled = false
	_spot.light_energy = 0.0
	_world.add_child(_spot)
	_spot.look_at(Vector3(0, 0, 0.3 * _s), Vector3.FORWARD)
	_fill = OmniLight3D.new()
	_fill.position = Vector3(1.5 * _s, 2.5 * _s, 8.0 * _s)
	_fill.omni_range = 14.0 * _s
	_fill.light_color = Color(0.85, 0.9, 1.0)
	_fill.light_energy = 0.0
	_world.add_child(_fill)
	# Fixture and lens.
	var fx := StandardMaterial3D.new()
	fx.albedo_color = Color(0.06, 0.06, 0.07)
	fx.metallic = 0.7
	fx.roughness = 0.4
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.75
	cm.height = 0.8
	_mesh(cm, _spot.position + Vector3(0, 0.45, 0), fx)
	_lens_mat = _unshaded(Color(0.08, 0.08, 0.08), false)
	var lm := CylinderMesh.new()
	lm.top_radius = 0.66
	lm.bottom_radius = 0.66
	lm.height = 0.04
	_mesh(lm, _spot.position + Vector3(0, 0.04, 0), _lens_mat)
	# Visible light cone (additive, no shader) from the lens to the floor.
	var floor_c := Vector3(0, 0, 0.3 * _s)
	var dir := floor_c - _spot.position
	var length := dir.length()
	var r_floor := length * tan(deg_to_rad(_spot.spot_angle)) * 0.92
	_cone_mat = _unshaded(Color(1, 1, 1, 0), true)
	_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_mat.albedo_texture = _linear(true)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.6
	cone.bottom_radius = r_floor
	cone.height = length
	cone.radial_segments = 32
	cone.cap_top = false
	cone.cap_bottom = false
	var ci := _mesh(cone, (_spot.position + floor_c) * 0.5, _cone_mat)
	var up := -dir.normalized()
	ci.basis = Basis(Quaternion(Vector3.UP, up))
	# The pool of light on the floor.
	_pool_mat = _unshaded(Color(1, 1, 1, 0), true)
	_pool_mat.albedo_texture = _radial()
	var pl := PlaneMesh.new()
	pl.size = Vector2(r_floor * 2.4, r_floor * 2.4)
	_mesh(pl, floor_c + Vector3(0, 0.015, 0), _pool_mat)
	# Dust motes drifting in the beam (camera-facing quads via the material, not
	# BILLBOARD_PARTICLES).
	_dust = CPUParticles3D.new()
	_dust.amount = 48
	_dust.lifetime = 5.0
	_dust.preprocess = 3.0
	_dust.emitting = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(r_floor * 0.5, top * 0.35, r_floor * 0.5)
	_dust.position = Vector3(0, top * 0.45, 1.0 * _s)
	_dust.direction = Vector3(0, -1, 0)
	_dust.spread = 180.0
	_dust.gravity = Vector3(0, -0.03, 0)
	_dust.initial_velocity_min = 0.02
	_dust.initial_velocity_max = 0.12
	var dm := QuadMesh.new()
	dm.size = Vector2(0.05, 0.05)
	var dmat := _unshaded(Color(1.0, 0.95, 0.85, 0.5), true)
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.albedo_texture = _radial()
	dm.material = dmat
	_dust.mesh = dm
	_world.add_child(_dust)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	# Letterbox bars.
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		b.custom_minimum_size = Vector2(0, 64)
		if top:
			b.offset_bottom = 64
		else:
			b.offset_top = -64
		root.add_child(b)
	_banner = Control.new()
	_banner.name = "Banner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.visible = false
	root.add_child(_banner)
	var v := VBoxContainer.new()
	v.name = "Box"
	v.add_theme_constant_override("separation", 6)
	v.position = Vector2(110, 0)
	v.anchor_top = 0.5
	v.anchor_bottom = 0.5
	v.offset_top = -150
	v.custom_minimum_size = Vector2(700, 0)
	_banner.add_child(v)
	var head := _label("NEW TANK UNLOCKED", 24, _tc.lerp(Color.WHITE, 0.15))
	v.add_child(head)
	var nm := _label(data.display_name.to_upper(), 84, Color.WHITE)
	nm.name = "Name"
	nm.add_theme_constant_override("outline_size", 10)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	v.add_child(nm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var bt := Tiers.badge(data.tier)
	if bt != null:
		var bi := TextureRect.new()
		bi.texture = bt
		bi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bi.custom_minimum_size = Vector2(40, 40)
		row.add_child(bi)
	if Tiers.label(data.tier) != "":
		row.add_child(_label(Tiers.label(data.tier), 28, _tc))
		row.add_child(_label("·", 28, Color(1, 1, 1, 0.6)))
	row.add_child(_label(data.role.to_upper(), 28, Color.WHITE))
	if data.quote.strip_edges() != "":
		var q := _label("\u201C%s\u201D" % data.quote.strip_edges(), 22, Color(1, 1, 1, 0.85))
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.custom_minimum_size = Vector2(640, 0)
		v.add_child(q)
	# Tier stripe left of the text.
	var stripe := ColorRect.new()
	stripe.name = "Stripe"
	stripe.color = _tc
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.anchor_top = 0.5
	stripe.anchor_bottom = 0.5
	stripe.offset_left = 80
	stripe.offset_right = 90
	stripe.offset_top = -150
	stripe.offset_bottom = 120
	_banner.add_child(stripe)
	_continue = Button.new()
	_continue.name = "Continue"
	_continue.text = "CONTINUE"
	_continue.add_theme_font_size_override("font_size", 26)
	_continue.anchor_left = 1.0
	_continue.anchor_right = 1.0
	_continue.anchor_top = 1.0
	_continue.anchor_bottom = 1.0
	_continue.offset_left = -330
	_continue.offset_right = -90
	_continue.offset_top = -150
	_continue.offset_bottom = -92
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.06, 0.1, 0.9)
	st.border_color = _tc
	st.set_border_width_all(3)
	st.set_corner_radius_all(6)
	_continue.add_theme_stylebox_override("normal", st)
	_continue.add_theme_stylebox_override("hover", st)
	_continue.add_theme_stylebox_override("pressed", st)
	_continue.visible = false
	_continue.pressed.connect(finish)
	root.add_child(_continue)
	_skip_hint = _label("CLICK TO SKIP", 16, Color(1, 1, 1, 0.45))
	_skip_hint.anchor_left = 1.0
	_skip_hint.anchor_right = 1.0
	_skip_hint.anchor_top = 1.0
	_skip_hint.anchor_bottom = 1.0
	_skip_hint.offset_left = -240
	_skip_hint.offset_right = -40
	_skip_hint.offset_top = -46
	_skip_hint.offset_bottom = -20
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_skip_hint)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.4)


func _show_banner() -> void:
	if _banner == null:
		return
	_banner.visible = true
	if _skip_hint != null:
		_skip_hint.visible = false
	var box := _banner.get_node("Box") as Control
	var stripe := _banner.get_node("Stripe") as Control
	box.modulate.a = 0.0
	var x := box.position.x
	box.position.x = x - 120
	stripe.scale = Vector2(1, 0)
	stripe.pivot_offset = Vector2(5, 135)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(box, "position:x", x, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	tw.tween_property(stripe, "scale:y", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ helpers

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _mesh(m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(mi)
	mi.position = pos
	return mi


func _unshaded(c: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.no_depth_test = false
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


static var _radial_tex: GradientTexture2D
static var _linear_tex: GradientTexture2D
static var _linear_v_tex: GradientTexture2D
static var _px_tex: ImageTexture


func _radial() -> GradientTexture2D:
	if _radial_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_radial_tex = GradientTexture2D.new()
		_radial_tex.gradient = g
		_radial_tex.fill = GradientTexture2D.FILL_RADIAL
		_radial_tex.fill_from = Vector2(0.5, 0.5)
		_radial_tex.fill_to = Vector2(0.5, 0.0)
		_radial_tex.width = 128
		_radial_tex.height = 128
	return _radial_tex


## Fades along V: bright at v=0 (top of a quad / far end of a floor plane) to clear at v=1.
## vertical=true: for the cone (bright at the lens, softer at the floor).
func _linear(vertical := false) -> GradientTexture2D:
	if vertical and _linear_v_tex != null:
		return _linear_v_tex
	if not vertical and _linear_tex != null:
		return _linear_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0.0 if not vertical else 0.35))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	t.width = 8
	t.height = 128
	if vertical:
		_linear_v_tex = t
	else:
		_linear_tex = t
	return t


func _white_px() -> ImageTexture:
	if _px_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_px_tex = ImageTexture.create_from_image(img)
	return _px_tex
