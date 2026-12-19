class_name Sfx
extends RefCounted
## One-shot positional sounds (cannon shots, drone bursts, explosions) and the looping
## engine sound each tank carries. Files and their sources are listed in audio/SOURCES.md.
## Everything is AudioStreamPlayer3D on the Master bus, so you hear where a shot came from.

const CANNON := preload("res://audio/cannon_heavy.ogg")
const CANNON_LIGHT := preload("res://audio/cannon_light.ogg")
const MG_BURST := preload("res://audio/mg_burst.ogg")
const ENGINE := preload("res://audio/engine_loop.ogg")
const MISSILE_LAUNCH := preload("res://audio/missile_launch.ogg")
const EXPLOSION := preload("res://audio/explosion.ogg")
const CLIP_RELOAD := preload("res://audio/clip_reload.ogg")
const DRUM_SPIN := preload("res://audio/drum_spin.ogg")
const CHAINGUN := preload("res://audio/chaingun_shot.ogg")
const CHAINGUN_SPINDOWN := preload("res://audio/chaingun_spindown.ogg")
const HEAL_PULSE := preload("res://audio/heal_pulse.ogg")
const CANISTER_RISE := preload("res://audio/canister_rise.ogg")
const MINE_STICK := preload("res://audio/mine_stick.ogg")
const MINE_BEEP := preload("res://audio/mine_beep.ogg")
const MINE_BLAST := preload("res://audio/mine_blast.ogg")
const BURN_FIRE := preload("res://audio/burn_fire.ogg")
const CLAMP_FIRE := preload("res://audio/clamp_fire.ogg")
const CLAMP_LATCH := preload("res://audio/clamp_latch.ogg")
const SHOCK_ZAP := preload("res://audio/shock_zap.ogg")
const GHOST_CLOAK := preload("res://audio/ghost_cloak.ogg")
const GHOST_DECLOAK := preload("res://audio/ghost_decloak.ogg")
const EMP_BLAST := preload("res://audio/emp_blast.ogg")
const PARADOX_REWIND := preload("res://audio/paradox_rewind.ogg")
const HIT_BLOCKED := [preload("res://audio/hit_blocked_1.ogg"), preload("res://audio/hit_blocked_2.ogg")]
const HIT_PEN := preload("res://audio/hit_pen.ogg")
const HIT_RICOCHET := preload("res://audio/hit_ricochet.ogg")
## Sources with their own blast sound: no armour hit sound on top.
const HIT_SILENT_SOURCES := ["guided", "explosive", "mine", "residue", "rocket", "rain", "ram", "ram_blast"]
static var _hit_last := {} ## shooter id -> msec of its last hit sound (rapid-fire throttle)

const MAX_VOICES := 24 ## web audio gets crackly with too many players at once
## Live one-shot players, oldest first. A counter used to track this, but a player freed with
## its parent (match reset, a cinematic ending) never sent `finished`, so the count leaked
## until every new shot was dropped (Daniel, 2026-12-15: gunshots going silent mid-match).
## Now dead players are pruned on every call, and when all voices are busy the oldest one is
## cut so the newest shot always plays.
static var _live: Array = []


static func _prune() -> void:
	var keep: Array = []
	for p in _live:
		if is_instance_valid(p) and p.is_inside_tree() and p.playing:
			keep.append(p)
	_live = keep


static func play_at(parent: Node, stream: AudioStream, pos: Vector3, volume_db := 0.0, pitch := 1.0, unit_size := 18.0, max_dist := 260.0) -> void:
	if parent == null or not parent.is_inside_tree() or stream == null or DisplayServer.get_name() == "headless":
		return
	_prune()
	while _live.size() >= MAX_VOICES:
		var old = _live.pop_front()
		if is_instance_valid(old):
			old.stop()
			old.queue_free()
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.unit_size = unit_size
	p.max_distance = max_dist
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	parent.add_child(p)
	p.global_position = pos
	_live.append(p)
	p.finished.connect(p.queue_free)
	p.play()

## Armour hit sounds (Daniel's picks, 2026-12-15): a metal thunk for a blocked shell (two
## takes, picked at random), a steel hammer impact for a penetration, a ringing ricochet.
## Rapid-fire guns (reload under 0.5 s, or the nail/drone/aps/RWS rounds) play quieter and
## at most every 0.12 s per shooter so a minigun doesn't machine-gun the mix.
static func play_hit(parent: Node, info: Dictionary) -> void:
	var res: int = info.get("result", -1)
	if res < 0 or info.get("target") == null:
		return
	var src: String = info.get("source", "")
	if src in HIT_SILENT_SOURCES or info.get("exploded", false):
		return
	var shooter = info.get("shooter")
	var rapid := src != ""
	if is_instance_valid(shooter) and shooter.get("data") != null and src == "":
		rapid = shooter.data.reload_time < 0.5
	var now := Time.get_ticks_msec()
	if rapid:
		var key: int = shooter.get_instance_id() if is_instance_valid(shooter) else 0
		if now - int(_hit_last.get(key, -100000)) < 120:
			return
		_hit_last[key] = now
	var vol := -7.0 if rapid else 0.0
	var pitch := 1.15 if rapid else 1.0
	var pos: Vector3 = info.position
	match res:
		ArmorMath.Result.PENETRATION:
			play_at(parent, HIT_PEN, pos, vol + 1.0, pitch, 20.0)
		ArmorMath.Result.RICOCHET:
			play_at(parent, HIT_RICOCHET, pos, vol - 1.0, pitch, 20.0)
		ArmorMath.Result.NO_PENETRATION:
			play_at(parent, HIT_BLOCKED.pick_random(), pos, vol, pitch, 20.0)


## The engine loop for one tank: pitch and volume follow how fast it goes and how hard it's
## pushed. The player's own engine is a little louder and closer-sounding.
static func make_engine(tank: Node3D, is_player: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var s: AudioStream = ENGINE.duplicate()
	s.set("loop", true)
	p.stream = s
	p.unit_size = 10.0 if is_player else 6.0
	p.max_distance = 120.0 if is_player else 70.0
	p.volume_db = -8.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.position = Vector3(0, 1.0, 1.5)
	tank.add_child(p)
	return p
