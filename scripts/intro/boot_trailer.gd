class_name BootTrailer
extends Node3D
## The opening when the game starts, before the garage menu (Daniel's storyboard, 2026-12-06):
##   0.0  extreme close-up on a tank's side armour in the dark; the GSL logo heats up red hot
##        out of the bare metal, then cools into its real colours
##   4.6  the camera pulls away: the logo is stencilled on the side of the player's tank, which
##        waits in a dark bay behind a single closed garage door
##   7.6  the door rolls up, daylight floods in, and the tank rolls out into the light
##  12.02 the music's drop: white flash, the tank flies off a ramp; on the beats (12.52, 13.02,
##        13.52) the screen blinks black and the camera comes back closer; it lands, drifts to a
##        stop firing, the camera sweeps round to its front
##  16.42 fade (picture and music) into the garage menu
## Music: "Cinematic Action Rock Trailer Intro" by Loka_music (Pixabay), audio/music/boot.ogg.
## The timeline follows the music's playback position so the cuts stay on the beat.
## Skippable (any key, click or tap) once it has been watched through once.

signal finished

const MUSIC := preload("res://audio/music/boot.ogg")
const SND_DOOR := preload("res://audio/sfx_garage_door.ogg")
const TEX_LOGO := preload("res://textures/tanks/emblem_gsl.png")
const TEX_METAL := preload("res://textures/tanks/metal.jpg")
const TEX_CONCRETE := preload("res://textures/concrete.jpg")
const TEX_TITLE_LOGO := preload("res://textures/tanks/emblem_gsl.png")

const T_HEAT := 0.5 ## logo starts to glow
const T_COOL := 2.3 ## hottest; starts cooling
const T_PULL := 4.6 ## camera pulls away
const T_DOOR := 7.6 ## door starts rolling up
const T_ROLL := 9.4 ## tank starts rolling
const T_DROP := 12.02 ## the music's hit: trailer cuts begin
const BEAT := 0.5
const T_FADE := T_DROP + 4.4 ## screen and music start fading into the garage menu
const T_END := T_DROP + 6.3
## Short version (Daniel, 2026-12-06): after the drop it's one continuous ramp jump. On the
## beats while the tank is in the air the screen blinks black and the camera comes back closer;
## it lands, drifts to a stop firing, the camera sweeps round to its front, then everything
## fades into the menu. The longer cut list (_shots) and the title card stay in the file but
## aren't used for now.
const PUNCH_BEATS := [0.5, 1.0, 1.5] ## seconds after the drop (12.52, 13.02, 13.52)
const BLINK := 0.07 ## black blink on each beat
const AIR_SLOW := 0.8 ## the jump runs at 80% speed
const LAND_SPEED := 0.55 ## share of horizontal speed kept on touchdown
const SKID_DECEL := 10.0
const DRIFT_YAW := -0.95

const GARAGE_O := Vector3(0, -420, 0) ## the bay lives far under the arena
const DOOR_Z := -9.0 ## the door, in front of the tank (tanks face -Z)
const DOOR_W := 9.0
const DOOR_H := 5.6
const SLATS := 10
const LOGO_SIZE := Vector2(2.3, 0.72)

## Ramp used by the jump cuts (same spot the end-of-match ramp uses).
const LIP := Vector3(6, 0, 88)
const RAMP_W := 32.0
const RAMP_L := 10.0
const RAMP_H := 3.5
const LIP2 := Vector3(-6, 0, -88) ## mirror ramp on the red side for the head-on crest
const G := 14.0

var can_skip := false
var arena: Arena

var _t := 0.0
var _cam: Camera3D
var _music: AudioStreamPlayer
var _garage: Node3D
var _garage_env: Environment
var _arena_sun: DirectionalLight3D
var _hero: Tank
var _pool := {} ## name -> Tank
var _logo_hot: Sprite3D
var _logo_real: Sprite3D
var _logo_light: OmniLight3D
var _slats: Array[MeshInstance3D] = []
var _day: MeshInstance3D
var _day_mat: StandardMaterial3D
var _door_light: SpotLight3D
var _shaft_mat: StandardMaterial3D
var _ui: CanvasLayer
var _fade: ColorRect
var _flash: ColorRect
var _title: Control
var _title_logo: TextureRect
var _title_label: Label
var _title_sub: Label
var _skip_label: Label
var _shot := -1
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _done := false
var _fired := {}
var _dust: CPUParticles3D
var _smoke: CPUParticles3D
var _fixed_dt := float(OS.get_environment("BOOT_FIXED_DT")) if OS.get_environment("BOOT_FIXED_DT") != "" else 0.0
var _theta := 0.0
var _shots: Array = []
var _started := false
var _begin_ms := 0
var _t0 := 0.0
var _held_at_begin := false # the gate's start click is still down


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 77
	_theta = atan2(RAMP_H, RAMP_L)
	can_skip = IntroCinematic.times_seen_key("boot") >= 1 or OS.get_environment("BOOT_SKIPPABLE") == "1"
	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)
	for c in arena.get_children():
		if c is DirectionalLight3D:
			_arena_sun = c
	arena._ramp(LIP, Vector3(0, 0, 1), RAMP_W, RAMP_L, RAMP_H, Arena.BLUE)
	arena._ramp(LIP2, Vector3(0, 0, -1), RAMP_W, RAMP_L, RAMP_H, Arena.RED)
	_build_garage()
	_build_pool()
	_build_fx()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.far = 900.0
	add_child(_cam)
	_cam.make_current()
	_build_ui()
	_shots = [
		[T_DROP, _shot_ramp_side],
		[T_DROP + BEAT * 4, _shot_charge_low],
		[T_DROP + BEAT * 6, _shot_skid_fire],
		[T_DROP + BEAT * 10, _shot_explosion],
		[T_DROP + BEAT * 12, _shot_track_side],
		[T_DROP + BEAT * 14, _shot_turret_orbit],
		[T_DROP + BEAT * 18, _shot_drift],
		[T_DROP + BEAT * 20, _shot_crest],
		[T_DROP + BEAT * 24, _shot_volley],
		[T_DROP + BEAT * 26, _shot_squad],
		[T_DROP + BEAT * 30, _shot_muzzle],
		[T_DROP + BEAT * 32, _shot_hero_smoke],
	]
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	if AudioServer.get_bus_index("Music") >= 0:
		_music.bus = "Music"
	_music.volume_db = -4.0
	add_child(_music)
	if OS.get_environment("BOOT_T") != "":
		_t = float(OS.get_environment("BOOT_T"))
	_update(0.0)
	if not get_meta("wait", false) and OS.get_environment("BOOT_WAIT") != "1":
		begin()


## Starts the clock and the music (the boot scene calls this after the click-to-start gate).
func begin() -> void:
	if _started:
		return
	_started = true
	_begin_ms = Time.get_ticks_msec()
	_t0 = _t
	_held_at_begin = Input.get_mouse_button_mask() != 0 or get_meta("wait", false)
	print("BOOT: trailer begin (can_skip=%s)" % can_skip)
	if DisplayServer.get_name() != "headless":
		_music.play(_t)


func _process(delta: float) -> void:
	if _done or not _started:
		return
	if _held_at_begin and Time.get_ticks_msec() - _begin_ms > 1500 and Input.get_mouse_button_mask() == 0:
		_held_at_begin = false # a release we never saw (focus change): don't lock skipping forever
	# Follow the music's clock so the cuts land on the beats, but never run ahead of the real time
	# since begin(). In a browser the audio context sits suspended until the start click, so
	# get_time_since_last_mix() read as the whole time the page was open (25 s+) and the trailer
	# jumped straight to its end. Never step backwards.
	if _fixed_dt > 0.0:
		_t += _fixed_dt
	else:
		var wall := _t0 + (Time.get_ticks_msec() - _begin_ms) / 1000.0
		var mt := _t + delta
		if _music.playing:
			mt = _music.get_playback_position() + clampf(AudioServer.get_time_since_last_mix(), 0.0, 0.1) \
				- AudioServer.get_output_latency()
		_t = maxf(_t, minf(mt, wall + 0.1))
	_update(delta)
	if _t >= T_END:
		print("BOOT: trailer finished at t=%.2f" % _t)
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _done or not can_skip or not _started:
		return
	# The click/tap/key that started the trailer (web gate) must never also skip it: wait until
	# everything held at begin() has been let go, and ignore presses in the first 0.4 s.
	var released: bool = (event is InputEventKey and not event.pressed) \
		or (event is InputEventMouseButton and not event.pressed) or (event is InputEventScreenTouch and not event.pressed)
	if released:
		if _held_at_begin and Input.get_mouse_button_mask() == 0:
			_held_at_begin = false
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if press and (_held_at_begin or Time.get_ticks_msec() - _begin_ms < 400):
		get_viewport().set_input_as_handled() # still the start click (or its emulated twin)
		return
	if press:
		get_viewport().set_input_as_handled()
		print("BOOT: trailer skipped at t=%.2f by %s" % [_t, event.get_class()])
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	IntroCinematic.mark_seen_key("boot")
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.parallel().tween_property(_music, "volume_db", -60.0, 0.5)
	tw.tween_callback(func() -> void: finished.emit())


# ---------------------------------------------------------------- timeline

func _update(delta: float) -> void:
	_fade.color.a = 1.0 - smoothstep(0.0, 0.5, _t) if _t < T_FADE else smoothstep(T_FADE, T_END - 0.3, _t)
	if _t >= T_FADE and _music.playing:
		_music.volume_db = lerpf(-4.0, -60.0, pow(clampf((_t - T_FADE) / (T_END - T_FADE), 0.0, 1.0), 0.6))
	if _t < T_DROP:
		_garage_part(_t)
	else:
		if _shot < 0:
			_enter_shot(0)
		_jump_sequence(_t - T_DROP)
	# camera shake
	if _shake > 0.0:
		_cam.h_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.12
		_cam.v_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.12
		_shake = maxf(_shake - maxf(delta, _fixed_dt) * 2.5, 0.0)
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	_flash.color.a = maxf(_flash.color.a - maxf(delta, _fixed_dt) * 3.0, 0.0)
	_skip_label.visible = can_skip and _t > 0.8 and _t < T_FADE


func _enter_shot(i: int) -> void:
	if _shot < 0:
		# Leaving the garage: arena lighting back on, white flash on the hit.
		_garage.visible = false
		_cam.environment = null
		if _arena_sun != null:
			_arena_sun.visible = true
		_flash.color = Color(1, 1, 1, 1.0)
		_shake = 0.6
		_logo_light.visible = false
	_shot = i
	for k in _pool:
		(_pool[k] as Tank).visible = false
	_hero.visible = false
	_dust.emitting = false
	_smoke.emitting = false
	_cam.fov = 50.0


func _once(key: String, f: Callable) -> void:
	if _fired.has(key):
		return
	_fired[key] = true
	f.call()


# ---------------------------------------------------------------- garage part (0 .. drop)

func _garage_part(t: float) -> void:
	_cam.environment = _garage_env
	if _arena_sun != null:
		_arena_sun.visible = false
	_garage.visible = true
	_hero.visible = true
	# Logo heat: white-yellow, through orange to dull red, while the real colours come through.
	var heat := smoothstep(T_HEAT, T_HEAT + 1.0, t) * (1.0 - smoothstep(T_COOL, T_PULL - 0.3, t))
	var cool := clampf((t - T_COOL) / (T_PULL - 0.3 - T_COOL), 0.0, 1.0)
	# Rising: dull red to glowing orange-red; cooling: back down through red to a dark ember.
	var rise := smoothstep(T_HEAT, T_COOL, t)
	var hot_col := Color(0.7, 0.04, 0.02).lerp(Color(1.0, 0.32, 0.05), rise)
	hot_col = hot_col.lerp(Color(0.85, 0.08, 0.02), smoothstep(0.0, 0.6, cool)).lerp(Color(0.35, 0.02, 0.01), smoothstep(0.6, 1.0, cool))
	_logo_hot.modulate = Color(hot_col.r, hot_col.g, hot_col.b, heat)
	_logo_real.modulate.a = smoothstep(T_COOL + 0.6, T_PULL + 0.2, t)
	_logo_light.light_energy = heat * (2.2 - cool * 1.4)
	_logo_light.light_color = Color(1.0, 0.55, 0.2).lerp(Color(1.0, 0.15, 0.05), cool)
	if t > T_HEAT + 0.2 and t < T_COOL:
		_shake = maxf(_shake, 0.04) # heat shimmer
	# Door: slats roll up one after another from the bottom, daylight floods in.
	var open := smoothstep(T_DOOR, T_DOOR + 2.6, t)
	_once_door(t)
	for i in _slats.size():
		var s := _slats[i]
		var k := clampf(open * 1.5 - float(i) / SLATS * 0.5, 0.0, 1.0)
		var y0 := (i + 0.5) * DOOR_H / SLATS
		s.position.y = lerpf(y0, DOOR_H + 0.4 + i * 0.05, k)
		s.visible = s.position.y < DOOR_H + 0.35
	var light := smoothstep(T_DOOR + 0.2, T_DOOR + 2.4, t)
	_door_light.light_energy = light * 9.0
	_day_mat.albedo_color = Color(1.0, 0.95, 0.85) * (0.15 + light * 1.6)
	_shaft_mat.albedo_color.a = light * 0.12
	# Hero: idling, then rolling out through the door.
	var roll := maxf(t - T_ROLL, 0.0)
	var z := -0.5 * 2.2 * roll * roll # accelerates at 2.2 m/s²
	var rock := 0.01 * sin(t * 9.0) * (1.0 - smoothstep(T_ROLL, T_ROLL + 0.5, t))
	_hero.global_transform = Transform3D(Basis.from_euler(Vector3(-0.025 * smoothstep(T_ROLL, T_ROLL + 0.4, t) + rock, 0, 0)), GARAGE_O + Vector3(0, 0.0, z))
	_hero.turret.rotation.y = 0.0
	# Camera.
	var logo := _logo_real.global_position
	var close_pos := logo + Vector3(1.35, 0.05, 0.55)
	var close_look := logo + Vector3(0, 0, 0.12)
	if t < T_PULL:
		var drift := t / T_PULL
		_cam.fov = 40.0
		_place(close_pos + Vector3(0.12, 0.02, -0.3) * drift, close_look + Vector3(0, 0, -0.18) * drift)
	elif t < T_ROLL:
		# Pull away and swing behind the tank's right rear quarter, door ahead.
		var k := smoothstep(T_PULL, T_DOOR + 0.8, t)
		var far_pos := GARAGE_O + Vector3(5.2, 2.6, 7.5)
		var far_look := GARAGE_O + Vector3(-0.3, 1.6, DOOR_Z + 1.0)
		var mid := close_pos.lerp(far_pos, k) + Vector3(1.8, 0.4, 0) * sin(k * PI)
		_cam.fov = lerpf(40.0, 55.0, k)
		_place(mid, close_look.lerp(far_look, smoothstep(0.0, 0.7, k)))
	else:
		# Low behind the tank as it rolls into the light.
		var k := smoothstep(T_ROLL, T_ROLL + 1.2, t)
		var pos := (GARAGE_O + Vector3(5.2, 2.6, 7.5)).lerp(GARAGE_O + Vector3(2.4, 0.9, 6.0), k)
		pos.z += minf(z * 0.55, 0.0)
		var look := _hero.global_position + Vector3(0, 1.4, -4.0)
		_cam.fov = 55.0
		_place(pos, look)
		if t > T_DROP - 0.6:
			_shake = maxf(_shake, 0.15)


func _once_door(t: float) -> void:
	if t >= T_DOOR and not _fired.has("door"):
		_fired["door"] = true
		var p := AudioStreamPlayer.new()
		p.stream = SND_DOOR
		p.volume_db = -6.0
		add_child(p)
		if DisplayServer.get_name() != "headless":
			p.play()
		p.finished.connect(p.queue_free)


func _place(pos: Vector3, look: Vector3) -> void:
	_cam.global_position = pos
	if not pos.is_equal_approx(look):
		_cam.look_at(look, Vector3.UP)


# ---------------------------------------------------------------- the jump (short version)

var _blink: ColorRect
var _cam_stage := -1
var _land_lt := -1.0
var _land_pos := Vector3.ZERO
var _land_v := 0.0
var _sweep_from := Vector3.ZERO


## Time since the lip in jump time for drop-relative time lt.
func _tl(lt: float) -> float:
	return lt * AIR_SLOW - 0.45


func _air_time() -> float:
	var vy := 22.0 * sin(_theta)
	return (vy + sqrt(vy * vy + 2.0 * G * RAMP_H)) / G


## The hero's pose: the ramp and the flight, then the touchdown and a drift to a stop.
func _jump_pose(lt: float) -> Transform3D:
	var land_lt := (_air_time() + 0.45) / AIR_SLOW
	if lt < land_lt:
		var tr := _ramp_pose(LIP, -1.0, _tl(lt), 0.0, 22.0)
		tr.origin.x = -2.0
		return tr
	var landed := _ramp_pose(LIP, -1.0, _air_time(), 0.0, 22.0)
	var since := lt - land_lt
	var v0 := 22.0 * cos(_theta) * LAND_SPEED
	var stop := v0 / SKID_DECEL
	var s := minf(since, stop)
	var dist := v0 * s - 0.5 * SKID_DECEL * s * s
	var yaw := DRIFT_YAW * smoothstep(0.0, stop * 0.9, since)
	var travel := Vector3(-sin(yaw * 0.3), 0, -cos(yaw * 0.3))
	var pos := Vector3(-2.0, 0.0, landed.origin.z) + travel * dist
	var land_pitch := _theta - _air_time() * 0.42
	var pitch := land_pitch * exp(-since * 9.0) - 0.06 * sin(clampf(since * 6.0, 0.0, PI)) * exp(-since * 2.0)
	var dip := -0.22 * sin(clampf(since * 7.0, 0.0, PI)) * exp(-since * 3.0)
	var roll := 0.06 * sin(clampf(since * 3.0, 0.0, PI)) * (1.0 - s / stop)
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), pos + Vector3(0, dip, 0))


func _jump_sequence(lt: float) -> void:
	var tk := _show_hero()
	tk.global_transform = _jump_pose(lt)
	var land_lt := (_air_time() + 0.45) / AIR_SLOW
	var since := lt - land_lt
	# The gun stays on the line of travel while the hull swings round, then fires mid-drift.
	tk.turret.rotation.y = lerpf(-tk.rotation.y * 0.85, -0.2, smoothstep(0.95, 1.9, since))
	var c := tk.global_position + Vector3(0, 1.2, 0)
	# Which camera: wide, then one step closer on each beat (behind a black blink).
	var stage := 0
	for b in PUNCH_BEATS:
		if lt >= b + BLINK:
			stage += 1
	_blink.visible = false
	for b in PUNCH_BEATS:
		if lt >= b and lt < b + BLINK:
			_blink.visible = true
	var offsets := [Vector3(-16.0, 0.4, -12.0), Vector3(-10.0, 0.0, -5.0), Vector3(-6.5, -0.6, -2.0), Vector3(-4.6, -0.4, -3.4)]
	var pos: Vector3
	if stage < 3:
		pos = c + offsets[stage]
		if stage == 0:
			pos = Vector3(-18.0, 1.6, 76.0)
	elif since < 0.0:
		pos = c + offsets[3]
		_sweep_from = pos - c
	else:
		# Sweep round to the tank's front-left quarter as it drifts to a stop.
		var fwd := -tk.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP)
		var goal := fwd * 7.0 + right * 2.0 + Vector3(0, 0.3, 0)
		var k := smoothstep(0.0, 2.0, since)
		var a0 := atan2(_sweep_from.x, _sweep_from.z)
		var a1 := atan2(goal.x, goal.z)
		var da := wrapf(a1 - a0, -PI, PI)
		var a := a0 + da * k
		var r := lerpf(Vector2(_sweep_from.x, _sweep_from.z).length(), Vector2(goal.x, goal.z).length(), k)
		var h := lerpf(_sweep_from.y, goal.y, k)
		pos = c + Vector3(sin(a) * r, h, cos(a) * r)
	pos.y = maxf(pos.y, 0.45)
	if OS.get_environment("BOOT_DEBUG") == "1":
		print("cam ", snappedf(lt, 0.01), " ", pos, " tank ", tk.global_position)
	_cam.fov = 50.0 if stage == 0 else 56.0
	_place(pos, c)
	if since >= 0.0:
		_once("land", func() -> void:
			_shake = 0.45
			_dust.emitting = true)
		_dust.global_position = tk.global_position
		var v0 := 22.0 * cos(_theta) * LAND_SPEED
		_dust.emitting = since < v0 / SKID_DECEL
	if since >= 0.7:
		_once("drift_fire", func() -> void: _fire(tk, 1.1))


# ---------------------------------------------------------------- the longer trailer cuts (unused for now)

## Ramp jump from the side, low: the hero hits the lip at 0.5 s and flies.
func _shot_ramp_side(lt: float) -> void:
	var tk := _show_hero()
	var tr := _ramp_pose(LIP, -1.0, lt * 0.8 - 0.45, 0.0, 22.0)
	tr.origin.x = -2.0
	tk.global_transform = tr
	_cam.fov = 42.0
	_place(Vector3(-18.0, 1.6, 76.0), tk.global_position + Vector3(0, 1.0, 0))
	if lt > 0.95:
		_once("land1", func() -> void: _shake = 0.25)


## Low in front: a tank charges straight at the camera and passes just beside it.
func _shot_charge_low(lt: float) -> void:
	var tk: Tank = _show("wasp_b")
	var start := Vector3(104, 0, 86)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(-0.03, PI * 0.5, 0)), start + Vector3(-1, 0, 0) * (lt * 26.0))
	_cam.fov = 58.0
	_place(Vector3(76.0, 0.7, 88.8), tk.global_position + Vector3(0, 1.0, 0))
	_shake = maxf(_shake, 0.08 + 0.4 * smoothstep(0.5, 0.95, lt))


## Sliding sideways to a stop, turret already on target, then the gun fires on the beat.
func _shot_skid_fire(lt: float) -> void:
	var tk := _show_hero()
	var v0 := 18.0
	var stop := 1.1
	var s := minf(lt, stop)
	var dist := v0 * s - 0.5 * (v0 / stop) * s * s
	var travel := Vector3(-1, 0, 0)
	var yaw := lerpf(-PI * 0.5, -PI * 0.5 + 0.95, smoothstep(0.0, stop, lt))
	var p := Vector3(14, 0, 62) + travel * dist
	var roll := 0.06 * (1.0 - smoothstep(0.0, stop, lt))
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, yaw, roll)), p)
	tk.turret.rotation.y = lerpf(0.9, -0.95 + PI * 0.5 - PI * 0.5, smoothstep(0.2, 1.2, lt))
	_dust.global_position = p
	_dust.emitting = lt < stop
	_cam.fov = 44.0
	_place(Vector3(-4.0, 1.6, 51.0), p + Vector3(0, 1.2, 0))
	if lt >= BEAT * 3:
		_once("skidfire", func() -> void: _fire(tk, 1.0))


## Telephoto: a red tank takes a hit and goes up.
func _shot_explosion(lt: float) -> void:
	var tk: Tank = _show("cmd_r")
	var p := Vector3(94, 0, -95) + Vector3(1, 0, 0) * (lt * 6.0)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, -PI * 0.5 + 0.3, 0)), p)
	_cam.fov = 26.0
	_place(Vector3(70, 2.2, -90), p + Vector3(0, 1.2, 0))
	if lt >= 0.18:
		_once("boom", func() -> void:
			_explode(tk.global_position + Vector3(0, 1.3, 0))
			_shake = 0.5)
	if lt > 0.25:
		tk.global_transform.basis = Basis.from_euler(Vector3(0.08 * sin(lt * 30.0) * exp(-lt * 4.0), -PI * 0.5 + 0.3, 0.05))


## Tracking alongside a fast tank, camera at track height.
func _shot_track_side(lt: float) -> void:
	var tk: Tank = _show("ripoff_b")
	var p := Vector3(-24, 0, 96) + Vector3(1, 0, 0) * (lt * 22.0)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(-0.02, -PI * 0.5, 0)), p)
	_cam.fov = 48.0
	_place(p + Vector3(-2.5, 0.8, -4.6), p + Vector3(2.0, 0.9, 0))
	_shake = maxf(_shake, 0.12)


## Slow orbit round the hero's turret as it traverses onto a target and fires.
func _shot_turret_orbit(lt: float) -> void:
	var tk := _show_hero()
	var c := Vector3(-18, 0, 70)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, 0.3, 0)), c)
	tk.turret.rotation.y = lerpf(-0.9, 0.35, smoothstep(0.0, 1.1, lt))
	var a := 0.4 + lt * 0.35
	_cam.fov = 46.0
	_place(c + Vector3(sin(a) * 7.5, 2.2, cos(a) * 7.5), c + Vector3(0, 1.8, 0))
	if lt >= BEAT * 3:
		_once("orbitfire", func() -> void: _fire(tk, 0.8))


## A light tank drifting through a turn, dust flying.
func _shot_drift(lt: float) -> void:
	var tk: Tank = _show("wasp_r")
	var c := Vector3(-92, 0, -90)
	var a := -0.4 + lt * 1.6
	var p := c + Vector3(cos(a), 0, sin(a)) * 8.0
	var heading := a + PI * 0.5 # travel tangent
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, -heading + 0.55, 0.05)), p)
	_dust.global_position = p
	_dust.emitting = true
	_cam.fov = 52.0
	_place(c + Vector3(8, 1.0, 13), p + Vector3(0, 0.8, 0))


## Head-on: cresting the red ramp toward the camera, gun firing at the top.
func _shot_crest(lt: float) -> void:
	var tk := _show_hero()
	tk.global_transform = _ramp_pose(LIP2, 1.0, lt * 0.75 - 0.55, 0.0, 22.0)
	tk.turret.rotation.y = 0.0
	_cam.fov = 40.0
	_place(Vector3(14.0, 5.5, -70.0), tk.global_position + Vector3(0, 1.4, 0))
	if lt >= BEAT * 2:
		_once("crestfire", func() -> void: _fire(tk, 1.2))


## Three quick shots from a heavy (Commander's volley).
func _shot_volley(lt: float) -> void:
	var tk: Tank = _show("cmd_b")
	var p := Vector3(82, 0, -92)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, PI + 0.5, 0)), p)
	tk.turret.rotation.y = -0.4
	_cam.fov = 38.0
	_place(p + Vector3(-6.5, 1.4, -6.0), p + Vector3(0, 1.8, 2))
	for i in 3:
		if lt >= i * BEAT * 0.5:
			_once("vol%d" % i, func() -> void: _fire(tk, 0.7))


## The squad, line abreast, flying off the ramp together toward a low camera.
func _shot_squad(lt: float) -> void:
	var names := ["hero", "wasp_b", "cmd_b", "ripoff_b", "duo_b"]
	var xs := [0.0, -7.0, 7.0, -14.0, 14.0]
	var lag := [0.0, 0.08, 0.08, 0.16, 0.16]
	for i in names.size():
		var tk: Tank = _hero if names[i] == "hero" else _show(names[i])
		tk.visible = true
		var tr := _ramp_pose(LIP, -1.0, lt * 0.85 - 0.75 - lag[i], 0.0, 22.0)
		tr.origin.x = LIP.x + xs[i] * 0.95
		tk.global_transform = tr
	_cam.fov = 50.0
	_place(Vector3(LIP.x + 1.0, 1.3, 61.0), Vector3(LIP.x, 3.6, 86.0))
	_shake = maxf(_shake, 0.1)


## Close on the muzzle: the shot.
func _shot_muzzle(lt: float) -> void:
	var tk: Tank = _show("hamr_r")
	var p := Vector3(10, 0, -40)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, 0.6, 0)), p)
	tk.turret.rotation.y = 0.0
	var m := tk.get_muzzle_position()
	var dir := tk.get_gun_direction()
	var side := dir.cross(Vector3.UP).normalized()
	_cam.fov = 50.0
	_place(m - dir * 3.6 + side * 1.6 + Vector3(0, 0.5, 0), m + dir * 2.0)
	if lt >= BEAT:
		_once("muzzle", func() -> void: _fire(tk, 1.0))


## Last push-in on the hero rolling out of smoke as the music winds down.
func _shot_hero_smoke(lt: float) -> void:
	var tk := _show_hero()
	var p := Vector3(0, 0, 66) + Vector3(0, 0, -1) * (lt * 3.0)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(0, 0, 0)), p)
	tk.turret.rotation.y = 0.0
	_smoke.global_position = p + Vector3(0, 0.5, 3.0)
	_smoke.emitting = true
	_cam.fov = lerpf(40.0, 32.0, clampf(lt / 3.0, 0.0, 1.0))
	_place(p + Vector3(5.5, 1.0, -12.0), p + Vector3(0, 1.6, 0))


## A tank going over a ramp. `along` is the direction of travel on z (-1 or +1); `tl` is time
## since the tank left the lip (negative = still on the run-up / ramp).
func _ramp_pose(lip: Vector3, along: float, tl: float, yaw_extra: float, speed: float) -> Transform3D:
	var yaw := (0.0 if along < 0.0 else PI) + yaw_extra
	var dir := Vector3(0, 0, along)
	var pos: Vector3
	var pitch := 0.0
	var climb := RAMP_L / cos(_theta) / speed
	if tl < -climb:
		var d := (-tl - climb) * speed
		pos = lip - dir * (RAMP_L + d)
	elif tl < 0.0:
		var f := (tl + climb) / climb
		pos = lip - dir * RAMP_L * (1.0 - f) + Vector3(0, RAMP_H * f, 0)
		pitch = _theta
	else:
		var vh := speed * cos(_theta)
		var vy := speed * sin(_theta)
		var y := maxf(RAMP_H + vy * tl - 0.5 * G * tl * tl, 0.0)
		pos = lip + dir * (vh * tl) + Vector3(0, y, 0)
		pitch = _theta - tl * 0.42
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), pos)


func _show(n: String) -> Tank:
	var tk: Tank = _pool[n]
	tk.visible = true
	return tk


func _show_hero() -> Tank:
	_hero.visible = true
	return _hero


func _fire(tk: Tank, size: float) -> void:
	var m := tk.get_muzzle_position()
	var dir := tk.get_gun_direction()
	Effects.flash(self, m + dir * 0.4, Color(1.0, 0.8, 0.35, 0.95), 2.2 * size, 0.18)
	Effects.flash(self, m + dir * 1.2, Color(1.0, 0.55, 0.2, 0.7), 1.4 * size, 0.25)
	tk._kick_gun()
	_shake = maxf(_shake, 0.35 * size)
	if DisplayServer.get_name() != "headless":
		Sfx.play_at(self, Sfx.CANNON, _cam.global_position + _cam.global_basis.z * -4.0, -2.0, 1.0, 18.0, 400.0)


func _explode(pos: Vector3) -> void:
	Effects.flash(self, pos, Color(1.0, 0.85, 0.45, 1.0), 6.0, 0.35)
	Effects.flash(self, pos + Vector3(0, 1.0, 0), Color(1.0, 0.4, 0.1, 0.85), 9.0, 0.6)
	Effects.flash(self, pos + Vector3(0.6, 2.0, 0), Color(0.25, 0.2, 0.18, 0.7), 8.0, 1.1)
	_smoke.global_position = pos
	_smoke.emitting = true
	if DisplayServer.get_name() != "headless":
		Sfx.play_at(self, Sfx.EXPLOSION, _cam.global_position + _cam.global_basis.z * -6.0, 0.0, 0.9, 18.0, 400.0)


# ---------------------------------------------------------------- title

func _title_part(lt: float) -> void:
	if not _title.visible:
		_title.visible = true
		_flash.color = Color(1, 1, 1, 1)
		_shake = 0.0
		_garage.visible = false
		for k in _pool:
			(_pool[k] as Tank).visible = false
		_hero.visible = false
	# The logo slams in, the title punches in under it.
	var k := clampf(lt / 0.22, 0.0, 1.0)
	var s := lerpf(2.4, 1.0, 1.0 - pow(1.0 - k, 3.0))
	_title_logo.scale = Vector2.ONE * s
	_title_logo.modulate.a = k
	var k2 := clampf((lt - 0.25) / 0.2, 0.0, 1.0)
	_title_label.scale = Vector2.ONE * lerpf(1.6, 1.0, 1.0 - pow(1.0 - k2, 3.0))
	_title_label.modulate.a = k2
	_title_sub.modulate.a = smoothstep(0.7, 1.3, lt)
	_title.modulate.a = 1.0 - smoothstep(3.7, 4.5, lt)


# ---------------------------------------------------------------- building

func _build_garage() -> void:
	_garage = Node3D.new()
	_garage.name = "BootGarage"
	add_child(_garage)
	_garage.global_position = GARAGE_O
	_garage_env = Environment.new()
	_garage_env.background_mode = Environment.BG_COLOR
	_garage_env.background_color = Color(0, 0, 0)
	_garage_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_garage_env.ambient_light_color = Color(0.35, 0.45, 0.6)
	_garage_env.ambient_light_energy = 0.1
	_garage_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_garage_env.tonemap_exposure = 0.95
	var concrete := MeshUtil.material(Color(0.3, 0.31, 0.33), 0.0, 0.8, 0.05)
	concrete.albedo_texture = TEX_CONCRETE
	concrete.uv1_scale = Vector3(4, 4, 4)
	concrete.uv1_triplanar = true
	var metal := MeshUtil.material(Color(0.17, 0.18, 0.2), 0.0, 0.6, 0.5)
	var frame := MeshUtil.material(Color(0.95, 0.72, 0.15), 0.0, 0.6, 0.3)
	var slat_mat := MeshUtil.material(Color(0.36, 0.38, 0.4), 0.0, 0.45, 0.7)
	slat_mat.albedo_texture = TEX_METAL
	slat_mat.uv1_triplanar = true
	var hw := 7.0 # bay half width
	_gbox(Vector3(hw * 2, 0.4, 26), Vector3(0, -0.2, 3), concrete)
	_gbox(Vector3(hw * 2, 0.5, 26), Vector3(0, 7.5, 3), metal)
	for x in [-hw, hw]:
		_gbox(Vector3(0.5, 8, 26), Vector3(x, 3.75, 3), metal)
	_gbox(Vector3(hw * 2, 8, 0.5), Vector3(0, 3.75, 16), metal)
	# Front wall with the door opening, a yellow frame round it.
	var side_w := hw - DOOR_W * 0.5
	for sx in [-1.0, 1.0]:
		_gbox(Vector3(side_w, 8, 0.5), Vector3(sx * (DOOR_W * 0.5 + side_w * 0.5), 3.75, DOOR_Z), metal)
		_gbox(Vector3(0.3, DOOR_H, 0.6), Vector3(sx * (DOOR_W * 0.5 + 0.15), DOOR_H * 0.5, DOOR_Z + 0.05), frame)
	_gbox(Vector3(hw * 2, 8 - DOOR_H, 0.5), Vector3(0, DOOR_H + (8 - DOOR_H) * 0.5, DOOR_Z), metal)
	_gbox(Vector3(DOOR_W + 0.6, 0.3, 0.6), Vector3(0, DOOR_H + 0.15, DOOR_Z + 0.05), frame)
	for i in SLATS:
		var s := _gbox(Vector3(DOOR_W, DOOR_H / SLATS - 0.04, 0.16), Vector3(0, (i + 0.5) * DOOR_H / SLATS, DOOR_Z - 0.1), slat_mat)
		_slats.append(s)
	# Hazard strips on the floor in front of the door, cyan guide lines either side of the tank.
	var cyan := MeshUtil.material(Color(0.25, 0.85, 1.0), 1.4)
	for sx in [-1.0, 1.0]:
		_gbox(Vector3(0.12, 0.03, 18), Vector3(sx * 2.9, 0.02, 4.0), cyan)
		_gbox(Vector3(0.12, 0.12, 14), Vector3(sx * (hw - 0.3), 6.2, 4.0), cyan)
	_gbox(Vector3(DOOR_W, 0.03, 0.4), Vector3(0, 0.02, DOOR_Z + 0.9), frame)
	# Daylight outside the door: a bright backdrop and a long floor out into it.
	_day_mat = StandardMaterial3D.new()
	_day_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_day_mat.albedo_color = Color(0.2, 0.2, 0.2)
	_day = MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(60, 30, 0.2)
	_day.mesh = dm
	_day.material_override = _day_mat
	_day.position = Vector3(0, 8, DOOR_Z - 22)
	_garage.add_child(_day)
	_gbox(Vector3(60, 0.4, 24), Vector3(0, -0.2, DOOR_Z - 12), concrete)
	_door_light = SpotLight3D.new()
	_door_light.position = Vector3(0, 4.5, DOOR_Z - 8)
	_door_light.rotation = Vector3(-0.28, 0, 0)
	_door_light.rotation.y = PI # point back into the bay (+Z)
	_door_light.spot_range = 30.0
	_door_light.spot_angle = 40.0
	_door_light.light_color = Color(1.0, 0.92, 0.78)
	_door_light.light_energy = 0.0
	_garage.add_child(_door_light)
	_shaft_mat = StandardMaterial3D.new()
	_shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shaft_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shaft_mat.albedo_color = Color(1.0, 0.88, 0.65, 0.0)
	_shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(DOOR_W, DOOR_H * 0.9, 12)
	shaft.mesh = sm
	shaft.material_override = _shaft_mat
	shaft.position = Vector3(0, DOOR_H * 0.45, DOOR_Z + 6.2)
	_garage.add_child(shaft)
	# Dim work lights in the bay.
	for z in [-4.0, 4.0, 10.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 6.5, z)
		l.omni_range = 9.0
		l.light_energy = 0.55
		l.light_color = Color(0.5, 0.7, 1.0)
		_garage.add_child(l)
	var key := SpotLight3D.new()
	key.position = Vector3(4.5, 6.8, 2.0)
	key.rotation = Vector3(-1.05, 0.9, 0)
	key.spot_range = 14.0
	key.spot_angle = 38.0
	key.light_energy = 1.6
	key.light_color = Color(0.85, 0.9, 1.0)
	_garage.add_child(key)


func _gbox(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	_garage.add_child(mi)
	return mi


func _make_tank(path: String, team: int, number: int, is_player := false) -> Tank:
	var tk := Tank.new()
	tk.data = load(path)
	tk.team = team
	tk.number_index = number
	tk.is_player = is_player
	add_child(tk)
	tk.process_mode = Node.PROCESS_MODE_DISABLED
	tk.remove_from_group("tanks")
	if tk._engine != null:
		tk._engine.stop()
		tk._engine.queue_free()
		tk._engine = null
	tk.visible = false
	return tk


func _build_pool() -> void:
	var hero_path := GameConfig.tank_path
	var hero_name: String = (load(hero_path) as TankData).display_name.to_lower()
	_hero = _make_tank(hero_path, 0, GameConfig.PLAYER_NUMBERS.get(hero_name, 0), true)
	_pool["wasp_b"] = _make_tank("res://data/tanks/wasp.tres", 0, 3)
	_pool["cmd_b"] = _make_tank("res://data/tanks/commander.tres", 0, 4)
	_pool["ripoff_b"] = _make_tank("res://data/tanks/ripoff.tres", 0, 5)
	_pool["duo_b"] = _make_tank("res://data/tanks/duo.tres", 0, 6)
	_pool["cmd_r"] = _make_tank("res://data/tanks/commander.tres", 1, 7)
	_pool["wasp_r"] = _make_tank("res://data/tanks/wasp.tres", 1, 8)
	_pool["hamr_r"] = _make_tank("res://data/tanks/hamr-9.tres", 1, 9)
	# The stencil: a flat applique plate on the hero's right side with the GSL logo on it.
	var side := _hull_side(_hero)
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.06, LOGO_SIZE.y + 0.3, LOGO_SIZE.x + 0.4)
	plate.mesh = pm
	var pmat := MeshUtil.material(_hero.data.body_color.darkened(0.35), 0.0, 0.5, 0.6)
	pmat.albedo_texture = TEX_METAL
	pmat.uv1_triplanar = true
	plate.material_override = pmat
	_hero.add_child(plate)
	plate.position = Vector3(side.x + 0.04, side.y, side.z)
	_logo_real = Sprite3D.new()
	_logo_real.texture = TEX_LOGO
	_logo_real.shaded = true
	_logo_real.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_logo_real.pixel_size = LOGO_SIZE.x / TEX_LOGO.get_width()
	_logo_real.modulate = Color(1, 1, 1, 0)
	_logo_real.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_hero.add_child(_logo_real)
	_logo_real.position = plate.position + Vector3(0.04, 0, 0)
	_logo_real.rotation.y = PI * 0.5 # face +X, reads front-to-back
	_logo_hot = _logo_real.duplicate() as Sprite3D
	_logo_hot.shaded = false
	_logo_hot.modulate = Color(2.5, 2.0, 1.2, 0.0)
	_hero.add_child(_logo_hot)
	_logo_hot.position = plate.position + Vector3(0.05, 0, 0)
	_logo_light = OmniLight3D.new()
	_logo_light.omni_range = 2.6
	_logo_light.light_energy = 0.0
	_hero.add_child(_logo_light)
	_logo_light.position = plate.position + Vector3(0.5, 0, 0)
	_hero.visible = true


## Point on the right side of the hull, mid-length, for the stencil plate.
func _hull_side(tk: Tank) -> Vector3:
	var best := 1.9
	var ys: Array[float] = []
	for mi in tk.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or (tk.turret != null and tk.turret.is_ancestor_of(m)):
			continue
		var xf: Transform3D = tk.global_transform.affine_inverse() * m.global_transform
		for v in m.mesh.get_faces():
			var w: Vector3 = xf * v
			if absf(w.z) < 1.0 and w.y > 0.6 and w.y < tk.turret.position.y:
				ys.append(w.y)
				if w.x > best:
					best = w.x
	var y := clampf((0.6 + tk.turret.position.y) * 0.5, 0.85, 1.25)
	return Vector3(best, y, 0.0)


func _build_fx() -> void:
	_dust = CPUParticles3D.new()
	_dust.amount = 40
	_dust.lifetime = 0.9
	_dust.emitting = false
	_dust.local_coords = false
	var dm := QuadMesh.new()
	dm.size = Vector2(1.6, 1.6)
	var mat := PowerPlayFx.smoke_material()
	mat.albedo_color = Color(0.72, 0.66, 0.56, 0.5)
	dm.material = mat
	_dust.mesh = dm
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(1.6, 0.1, 2.0)
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 60.0
	_dust.initial_velocity_min = 1.0
	_dust.initial_velocity_max = 3.0
	_dust.gravity = Vector3(0, 0.3, 0)
	_dust.scale_amount_min = 0.8
	_dust.scale_amount_max = 2.2
	add_child(_dust)
	_smoke = _dust.duplicate() as CPUParticles3D
	_smoke.amount = 50
	_smoke.lifetime = 2.2
	var sm := QuadMesh.new()
	sm.size = Vector2(3.0, 3.0)
	var smat := PowerPlayFx.smoke_material()
	smat.albedo_color = Color(0.28, 0.27, 0.27, 0.55)
	sm.material = smat
	_smoke.mesh = sm
	_smoke.emission_box_extents = Vector3(3.5, 0.5, 2.5)
	_smoke.gravity = Vector3(0, 0.8, 0)
	add_child(_smoke)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 50
	add_child(_ui)
	_blink = ColorRect.new()
	_blink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blink.color = Color(0, 0, 0, 1)
	_blink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blink.visible = false
	_ui.add_child(_blink)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_flash)
	_title = Control.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.visible = false
	_ui.add_child(_title)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.025, 0.035)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	vb.custom_minimum_size = Vector2(900, 520)
	vb.position = Vector2(-450, -260)
	_title.add_child(vb)
	_title_logo = TextureRect.new()
	_title_logo.texture = TEX_TITLE_LOGO
	_title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_logo.custom_minimum_size = Vector2(0, 190)
	vb.add_child(_title_logo)
	_title_label = Label.new()
	_title_label.text = "OVERMATCH"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 104)
	_title_label.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	_title_label.add_theme_constant_override("outline_size", 10)
	_title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	vb.add_child(_title_label)
	_title_sub = Label.new()
	_title_sub.text = "GSL  ·  TANK ARENA"
	_title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_sub.add_theme_font_size_override("font_size", 24)
	_title_sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	vb.add_child(_title_sub)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	_skip_label = Label.new()
	_skip_label.text = "Press any key to skip"
	_skip_label.anchor_left = 1.0
	_skip_label.anchor_right = 1.0
	_skip_label.anchor_top = 1.0
	_skip_label.anchor_bottom = 1.0
	_skip_label.offset_left = -260
	_skip_label.offset_top = -48
	_skip_label.add_theme_font_size_override("font_size", 16)
	_skip_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_skip_label.visible = false
	_ui.add_child(_skip_label)
