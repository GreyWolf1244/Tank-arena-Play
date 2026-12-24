class_name CameraFx
extends RefCounted
## The player camera's dynamics (Hark's picks, 2026-12-07). TankCamera asks for three things
## each frame: `lag` (a world-space nudge of the pivot), `offset()` (a small local transform
## put on the camera after the steady rig) and `fov_add`. Everything is springs and decays,
## so it stays smooth; there is no roll anywhere (Daniel turned camera bank off).
## `scale` = 1 as tuned, 0 = off. In the gunner sight everything shrinks to SCOPE_SCALE.

# --- recoil kick when you fire (strength k per gun, see kick_for()) -----------------------
const KICK_PITCH := 2.4 ## degrees the view tips up at k = 1 (Vehement)
const KICK_BACK := 0.5 ## metres the camera shoves back at k = 1
const KICK_W := 13.0 ## spring rate (1/s) of the kick; ~0.15 s to the peak, settled by ~0.5 s
const KICK_TRAUMA := 0.42 ## shake added per shot at k = 1
const MINIGUN_SCALE := 0.33 ## per-round kick on rapid-fire guns (Ripoff: 0.08 s a round)
const MINIGUN_TRAUMA_CAP := 0.3 ## a held burst buzzes but never builds past this

# --- shake ----------------------------------------------------------------------------------
const SHAKE_YAW := 1.3 ## degrees at full trauma (shake = trauma^2)
const SHAKE_PITCH := 1.0
const SHAKE_POS := 0.12 ## metres
const SHAKE_FREQ := 16.0 ## noise speed
const TRAUMA_DECAY := 1.5 ## per second
const HIT_TRAUMA := 0.55 ## a 600 damage penetration; scaled by damage, min 0.12
const BOUNCE_TRAUMA := 0.12 ## a shell that bounced off you
const BLAST_RADIUS := 55.0 ## explosions further away than this don't shake
const BLAST_TRAUMA := 0.6 ## a power-1 blast right next to you; falls off as (1 - d/R)^2

# --- motion ---------------------------------------------------------------------------------
const SPEED_FOV := 8.0 ## extra degrees of FOV at top speed (starts at 30% speed; 6 before drift, 2026-12-23)
const FOV_TAU := 0.35
const LAG_TAU := 0.22 ## how far behind the "smoothed" velocity runs
const LAG_GAIN := 0.15 ## metres of lag per m/s of velocity change
const LAG_MAX := 0.6
const LAND_MIN_VY := 4.0 ## falling slower than this (m/s) is no bump
const LAND_DIP := 0.32 ## metres the camera dips on a hard landing
const LAND_PITCH := 1.1 ## degrees it nods down
const LAND_W := 9.0

const SCOPE_SCALE := 0.15 ## the gunner sight stays steady: shake, kick and bump at 15%

var scale := 1.0
var lag := Vector3.ZERO
var fov_add := 0.0
var trauma := 0.0

var _tank: Tank
var _t := 0.0
var _noise := FastNoiseLite.new()
var _kick := 0.0
var _kick_v := 0.0
var _bump := 0.0
var _bump_v := 0.0
var _smooth_v := Vector3.ZERO
var _was_floor := true
var _fall_vy := 0.0
var _zoomed := false
var _primed := false


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = 7


func connect_signals(cam: Node) -> void:
	var tc := cam as TankCamera
	_tank = tc.target
	if _tank != null:
		_tank.fired.connect(_on_fired)
	Events.shell_hit.connect(_on_hit)
	Events.explosion.connect(_on_explosion)
	Events.tank_destroyed.connect(_on_destroyed)


## How hard each gun kicks (0..1). Heavier shells kick harder; rapid fire kicks per round.
static func kick_for(d: TankData) -> float:
	var k := pow(clampf(float(d.shell_damage) / 600.0, 0.05, 1.0), 0.6)
	if d.magazine_size >= 20 and d.reload_time < 0.15:
		k *= MINIGUN_SCALE
	return k


## Settles everything (a cinematic handing over: no shake or kick left over from it).
func reset() -> void:
	trauma = 0.0
	lag = Vector3.ZERO
	fov_add = 0.0
	_kick = 0.0
	_kick_v = 0.0
	_bump = 0.0
	_bump_v = 0.0
	_smooth_v = Vector3.ZERO
	_was_floor = true
	_fall_vy = 0.0
	_primed = false


func add_trauma(a: float, cap := 1.0) -> void:
	if a <= 0.0:
		return
	trauma = maxf(trauma, minf(trauma + a, cap))


func _on_fired() -> void:
	if _tank == null or _tank.data == null:
		return
	var k := kick_for(_tank.data)
	# Critically damped impulse: peak = v0 / (w e), so v0 = k w e gives a peak of k.
	_kick_v += k * KICK_W * 2.718
	var rapid := _tank.data.magazine_size >= 20 and _tank.data.reload_time < 0.15
	add_trauma(KICK_TRAUMA * k * (1.6 if rapid else 1.0), MINIGUN_TRAUMA_CAP if rapid else 1.0)


func _on_hit(info: Dictionary) -> void:
	if _tank == null or not is_instance_valid(_tank) or info.get("target") != _tank or not _tank.alive:
		return
	var dmg := int(info.get("damage", 0))
	var res: int = info.get("result", -1)
	if res == ArmorMath.Result.PENETRATION and dmg > 0:
		add_trauma(maxf(HIT_TRAUMA * dmg / 600.0, 0.12))
	elif res >= 0:
		add_trauma(BOUNCE_TRAUMA)


func _on_explosion(pos: Vector3, power: float) -> void:
	if _tank == null or not is_instance_valid(_tank):
		return
	var d := _tank.global_position.distance_to(pos)
	var f := clampf(1.0 - d / BLAST_RADIUS, 0.0, 1.0)
	add_trauma(BLAST_TRAUMA * power * f * f)


func _on_destroyed(victim: Node, _killer: Node) -> void:
	if victim is Tank and victim != _tank:
		_on_explosion((victim as Tank).global_position, 0.7)


func update(delta: float, tank: Tank, zoomed: bool) -> void:
	_zoomed = zoomed
	if delta <= 0.0 or tank == null:
		return
	_t += delta
	trauma = maxf(trauma - TRAUMA_DECAY * delta, 0.0)
	# Springs (semi-implicit Euler, sub-stepped so a slow frame can't blow them up).
	var steps := maxi(1, ceili(delta / 0.01))
	var h := delta / steps
	for i in steps:
		_kick_v += (-KICK_W * KICK_W * _kick - 2.0 * KICK_W * _kick_v) * h
		_kick += _kick_v * h
		_bump_v += (-LAND_W * LAND_W * _bump - 2.0 * LAND_W * _bump_v) * h
		_bump += _bump_v * h
	# Lag: the smoothed velocity trails the real one, so accelerating leaves the camera a
	# little behind, braking lets it drift forward and turning swings it to the outside.
	var v := tank.velocity
	v.y = 0.0
	if not _primed or not tank.alive:
		_smooth_v = v
		_primed = true
	_smooth_v = _smooth_v.lerp(v, 1.0 - exp(-delta / LAG_TAU))
	var want := ((_smooth_v - v) * LAG_GAIN).limit_length(LAG_MAX) * scale
	if zoomed:
		want = Vector3.ZERO
	lag = lag.lerp(want, 1.0 - exp(-delta * 12.0))
	# Speed FOV.
	var top := maxf(tank.data.forward_speed, 0.01) if tank.data else 15.0
	var sp := clampf((absf(tank.current_speed) / top - 0.3) / 0.7, 0.0, 1.0)
	var fov_want := SPEED_FOV * sp * sp * (3.0 - 2.0 * sp) * scale
	fov_add = lerpf(fov_add, 0.0 if zoomed else fov_want, 1.0 - exp(-delta / FOV_TAU))
	# Landing off a ramp.
	var on_floor := tank.is_on_floor()
	if not on_floor:
		_fall_vy = minf(_fall_vy, tank.velocity.y)
	elif not _was_floor:
		var hard := clampf((-_fall_vy - LAND_MIN_VY) / 14.0, 0.0, 1.0)
		if hard > 0.0:
			_bump_v += hard * LAND_W * 2.718
			add_trauma(0.18 * hard)
		_fall_vy = 0.0
	_was_floor = on_floor


## Local offset for the camera: kick (pitch up + back), landing dip, shake. No roll.
func offset() -> Transform3D:
	if scale <= 0.0:
		return Transform3D.IDENTITY
	var m := scale * (SCOPE_SCALE if _zoomed else 1.0)
	var s := trauma * trauma * m
	var n1 := _noise.get_noise_2d(_t * SHAKE_FREQ, 0.0)
	var n2 := _noise.get_noise_2d(_t * SHAKE_FREQ, 37.0)
	var n3 := _noise.get_noise_2d(_t * SHAKE_FREQ, 91.0)
	var n4 := _noise.get_noise_2d(_t * SHAKE_FREQ, 143.0)
	var p := deg_to_rad(KICK_PITCH * _kick * m - LAND_PITCH * _bump * m + SHAKE_PITCH * s * n1)
	var y := deg_to_rad(SHAKE_YAW * s * n2)
	var pos := Vector3(SHAKE_POS * s * n3, SHAKE_POS * s * n4 - LAND_DIP * _bump * m, KICK_BACK * _kick * m)
	return Transform3D(Basis.from_euler(Vector3(p, y, 0.0)), pos)


## Current sizes for tests: kick (0..1+), bump, trauma.
func debug() -> Dictionary:
	return {"kick": _kick, "bump": _bump, "trauma": trauma, "lag": lag.length(), "fov_add": fov_add}
