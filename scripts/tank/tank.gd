class_name Tank
extends CharacterBody3D
## A tank. Reads its TankIntent every physics frame (filled by a PlayerController or a bot)
## and handles driving, the lagging turret, accuracy bloom, firing, HP, death and respawn.
##
## Node layout (built in code from TankData):
##   Tank (CharacterBody3D)
##     CollisionShape3D        - body collision for driving
##     Visual                  - placeholder hull meshes (swap for a real model later)
##     Armor_*                 - hull armor plates (ArmorZone)
##     Turret                  - yaw pivot, rotates toward the aim at turret_traverse
##       TurretVisual
##       Armor_turret_*
##       Gun                   - pitch pivot
##         GunVisual
##         Muzzle

signal hp_changed(hp: int, max_hp: int)
signal fired
signal destroyed
signal respawned

const LAYER_WORLD := 1
const LAYER_TANK := 2
const LAYER_ARMOR := 4
const VIS_LAYER_WORLD := 1
const VIS_LAYER_OWN := 2

const TEAM_COLORS: Array[Color] = [Color(0.2, 0.9, 1.0), Color(1.0, 0.36, 0.14)]
const GROUND_CLEARANCE := 0.4
const PLATE_T := 0.1
const GRAVITY := 30.0
const PELLET_JITTER := 0.25 ## deg, extra scatter on each shotgun pellet (Hark's pick)

@export var data: TankData
@export var team := 0
@export var respawn_delay := 4.0
@export var is_player := false
## The name shown in the kill feed and over the tank (a random gamer tag for bots, "YOU"
## for the player). Empty falls back to the node name.
var username := ""
@export var number_index := 0 ## which hull number the model paints on (see gen_tank_textures.py)

var intent := TankIntent.new()
var hp := 0
var alive := true
var current_speed := 0.0
var reload_left := 0.0
var reload_total := 0.01 ## length of the reload in progress (for the HUD)
var ammo := 1 ## rounds left in the clip
var clip_reloading := false
var _volley_left := 0 ## Commander Eat This: shells still to fire in this volley
var _volley_t := 0.0
var _volley_disp := 0.0 ## volley follow-ups keep the first shot's accuracy
var extra_parts: Array[Node3D] = [] ## extra moving visual nodes a model adds (merged like the gun)
var dispersion := 0.0 ## current accuracy cone in radians
var armor_rids: Array[RID] = []
var armor_zones: Array[ArmorZone] = []
var kit: AbilityKit

# Ability modifiers (set every frame by the AbilityKit).
var speed_mult := 1.0
## Extra acceleration on top of speed_mult's (Ram's Coming through: x2.2 in all), and grip:
## above 1 the hull loses less of its turn rate at speed (top speed counts as forward_speed x
## traction for the turn falloff).
var accel_mult := 1.0
var traction := 1.0
## Knockback (Ram's Explosive contact): a shove added on top of the tracks' own velocity that
## dies away (KNOCK_DECAY a second); knock_up lifts the hull once.
var knock_vel := Vector3.ZERO
var knock_up := 0.0
const KNOCK_DECAY := 3.2
var _engine: AudioStreamPlayer3D
var _engine_rev := 0.0
var dispersion_mult := 1.0
var aim_mult := 1.0
var shot_mult := 1.0 ## damage and penetration of the next shot
var damage_mult := 1.0 ## damage of every shot while it lasts (Mirage's The real me)
## Mirage's holograms: every shell this tank fires is fake (Shell.fake: looks and reports like a
## hit, deals nothing).
var fake_shots := false
var reload_mult := 1.0

var turret: Node3D
var gun: Node3D
var muzzle: Marker3D ## gameplay muzzle (shells spawn here): the same in both model settings
## Where the muzzle flash and gun sound play: the drawn barrel's tip (a Meshy model's barrel can
## be shorter than the gameplay barrel). Null = the gameplay muzzle.
var fx_muzzle: Marker3D
var _model_gun: Node3D ## Meshy barrel holder (ModelGun), kept on the model trunnion as the gun pitches
var _model_gun_base := Vector3.ZERO
var _meshy := false ## visuals built from the Meshy model (GameSettings "Detailed" + a model)
var _own_view := false ## set_own_view_layers was called (re-applied after a visual rebuild)
var _ghost_on := false
var visual: Node3D

var _visual_meshes: Array[MeshInstance3D] = []
var _spawn_transform: Transform3D
var _yaw := 0.0
var _up := Vector3.UP
var _gun_turn_rate := 0.0
var _prev_gun_dir := Vector3.FORWARD
var _body_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _track_mat: StandardMaterial3D
var _paint_mat: StandardMaterial3D
var _track_scroll := 0.0
var _paint_color := Color.WHITE
## The intro's staged battle: hits land and show, but nobody loses HP.
var invulnerable := false
var _respawn_timer: SceneTreeTimer ## pending respawn after a death (reset_for_match cancels it)
var _barrel_spin := 0.0 ## Ripoff: rotary barrel speed, rad/s
var _mg_shot := 0
var _spun_up := false
var _barrels: Node3D
var _last_shot_fx_ms := -1000 ## shotgun: last muzzle blast (one per shot)

# Enforcer's statuses, on any tank (Daniel's card 2026-12-07):
## Tread clamp ("Going somewhere?"): seconds left with the tracks locked (no driving or hull
## turning; turret, gun, Power Play and perk still work).
var clamped_left := 0.0
## Electric Charge buildup, 0..SHOCK_MAX. Enforcer's charged rounds add SHOCK_PER_HIT per
## damaging gun hit. At SHOCK_MAX the tank is shocked (stunned_left) and loses
## SHOCK_PP_LOSS of its Power Play charge.
var shock := 0.0
## Seconds left shocked: no driving, no turret or gun movement, no firing, no Power Play.
var stunned_left := 0.0
## Demolisher's Burning sensation (Daniel's doc 2026-12-17): its gun hits build Fire Charge on the
## target; at 100 it clears and Burn II (7%/s, 3 s) starts. Decays 10/s after 4 s without new
## charge (Hark's picks, like Electric Charge).
var fire_charge := 0.0
var _fire_quiet := 0.0
const FIRE_MAX := 100.0
const FIRE_DECAY_WAIT := 4.0
const FIRE_DECAY := 10.0
const BURN2_RATE := 0.07
const BURN2_TIME := 3.0
var _shock_quiet := 0.0 ## seconds since the last Electric Charge landed (decay starts at SHOCK_DECAY_WAIT)
var _shock_fx: Node3D
const SHOCK_MAX := 100.0
const SHOCK_PER_HIT := 40.0 ## Daniel's card
const SHOCK_STUN := 3.0 ## Daniel's card
const SHOCK_PP_LOSS := 0.3 ## Daniel's card: 30% of the current Power Play charge
const SHOCK_DECAY_WAIT := 3.0 ## Daniel's card
const SHOCK_DECAY := 5.0 ## per second (5% of max), Daniel's card

# Ghost's "The Unseen" (Daniel's card 2026-12-07). The cloak itself is timed by the AbilityKit;
# the look lives here. Everything is drawn from the player's seat: a cloaked Ghost on the
# player's team (the player's own, or an ally) shows semi-transparent with a purple tint so you
# know it's cloaked; an enemy Ghost is gone apart from a faint shimmer while it moves (Hark's
# pick). No shaders: copies of the tank's own StandardMaterial3Ds with alpha blending.
## The team whose eyes the screen shows (main sets it to the player's team).
static var view_team := 0
const CLOAK_ALLY_ALPHA := 0.28 ## Hark's pick (Daniel: 25-30%)
const CLOAK_SHIMMER_ALPHA := 0.07 ## Hark's pick: enemy Ghost at full speed, at the brightest
const CLOAK_TINT := Color(0.6, 0.4, 1.0)
const CLOAK_GLOW := Color(0.5, 0.3, 1.0)
const CLOAK_FLICKER := 0.5 ## seconds of flicker when the cloak goes on and when it breaks
const CLOAK_ENGINE_DB := -9.0 ## Hark's pick: the engine runs quieter while cloaked
var _cloaked := false
var _cloak_flicker := 0.0
var _cloak_clock := 0.0
var _cloak_look := -1 ## 0 normal materials, 1 cloak copies (applied), -1 not built yet
var _cloak_copies := {} ## original material -> its cloak copy
var _orig_mats: Array = [] ## material_override of each of _visual_meshes, in order
## Online play (scripts/autoload/net.gd). NONE: offline, or a host-side bot.
## REMOTE: host side of another player's tank: hull follows what their game reports, the turret,
## gun, Power Play and damage run here. PUPPET: client side of every tank but your own: Net
## sets its pose from the host's snapshots. LOCAL: your own tank on a client: you drive it
## here (so it answers at once), the host fires and scores it.
enum NetMode { NONE, REMOTE, PUPPET, LOCAL }
var net_mode := NetMode.NONE
var net_id := -1
var net_human := false ## a person drives this tank (here or over the network)
var life := 0 ## counts respawns, so stale network reports from a past life are ignored
var net_pos := Vector3.ZERO
var net_quat := Quaternion.IDENTITY
var net_speed := 0.0
var net_has := false
## Counts Paradox rewinds (host: REMOTE tank jumped back; its driver's reports from before the
## jump are ignored until they carry the same count, like `life` for respawns).
var warp := 0


func _ready() -> void:
	if data == null:
		data = TankData.new()
	if data.model == "mimic" and not data.resource_local_to_scene:
		# Mimic: Adaptability (Heavy) changes max HP on this tank only, so it gets its own copy.
		data = data.duplicate()
		data.resource_local_to_scene = true
	collision_layer = LAYER_TANK
	collision_mask = LAYER_WORLD | LAYER_TANK
	floor_snap_length = 0.9
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(40.0)
	_build()
	# "Tank models" setting: real tanks with a Meshy model switch look live (not holograms).
	if has_model_choice() and get_script() != null and (get_script() as Script).get_global_name() == &"Tank":
		Events.tank_models_changed.connect(_on_tank_models_changed)
	hp = data.max_hp
	ammo = data.magazine_size
	dispersion = deg_to_rad(data.base_dispersion)
	_spawn_transform = global_transform
	_prev_gun_dir = -gun.global_basis.z
	_yaw = global_basis.get_euler().y
	add_to_group("tanks")
	kit = AbilityKit.new()
	kit.name = "AbilityKit"
	kit.tank = self
	add_child(kit)
	if DisplayServer.get_name() != "headless":
		_engine = Sfx.make_engine(self, is_player)


# ---------------------------------------------------------------- per frame

func _physics_process(delta: float) -> void:
	if _model_gun != null:
		_sync_model_gun()
	if _track_mat != null and absf(current_speed) > 0.05:
		_track_scroll = fmod(_track_scroll + current_speed * delta * _track_mat.uv1_scale.z, 1.0)
		_track_mat.uv1_offset = Vector3(0, -_track_scroll, -_track_scroll)
	_update_engine(delta)
	if _cloaked or _cloak_flicker > 0.0:
		_update_cloak(delta)
	if data.model == "ripoff":
		_update_barrels(delta)
	if net_mode == NetMode.PUPPET:
		return # Net poses it from the host's snapshots
	if alive:
		_tick_status(delta)
		if net_mode == NetMode.REMOTE:
			_net_follow(delta)
			if data.model == "ram":
				_check_ram_remote()
		else:
			_drive(delta)
		if stunned_left <= 0.0:
			_aim_turret(delta)
		else:
			_gun_turn_rate = 0.0
		_update_dispersion(delta)
		reload_left = maxf(reload_left - delta, 0.0)
		if net_mode == NetMode.LOCAL:
			return # the host fires it; reload and ammo come back in snapshots
		if clip_reloading and reload_left <= 0.0:
			_finish_clip()
		var gun_blocked := (kit != null and kit.blocks_gun()) or stunned_left > 0.0
		if stunned_left > 0.0:
			pass # shocked: nothing fires (a volley in progress waits)
		elif _volley_left > 0:
			_volley_t -= delta
			if _volley_t <= 0.0:
				_volley_left -= 1
				_volley_t = 0.12
				dispersion = _volley_disp
				_launch_shell()
		elif intent.fire and reload_left <= 0.0 and not gun_blocked:
			_fire()
	else:
		current_speed = move_toward(current_speed, 0.0, 20.0 * delta)
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()


## REMOTE (host): glide the hull to where the driver's game says it is.
func _net_follow(delta: float) -> void:
	if not net_has:
		return
	var k := 1.0 - exp(-18.0 * delta)
	if global_position.distance_to(net_pos) > 8.0:
		k = 1.0
	var q := global_basis.get_rotation_quaternion().slerp(net_quat, k)
	global_transform = Transform3D(Basis(q), global_position.lerp(net_pos, k))
	_yaw = global_basis.get_euler().y
	_up = global_basis.y
	current_speed = net_speed
	velocity = -global_basis.z * current_speed


## Engine loop: idles low, revs up with speed and throttle, fades out when the tank dies.
func _update_engine(delta: float) -> void:
	if _engine == null:
		return
	if not alive:
		if _engine.playing:
			_engine.volume_db = move_toward(_engine.volume_db, -60.0, 60.0 * delta)
			if _engine.volume_db <= -59.0:
				_engine.stop()
		return
	if not _engine.playing:
		_engine.play(randf() * 2.0)
	var spd := absf(current_speed) / maxf(data.forward_speed, 0.01)
	var push := 0.35 * absf(intent.throttle) + 0.25 * absf(intent.steer)
	_engine_rev = lerpf(_engine_rev, clampf(spd + push, 0.0, 1.3), 1.0 - exp(-3.0 * delta))
	var light := data.role == "Light" or data.role == "Flanker"
	_engine.pitch_scale = (0.78 if not light else 0.92) + 0.55 * _engine_rev
	_engine.volume_db = lerpf(-14.0, -3.0, clampf(_engine_rev, 0.0, 1.0)) + (2.0 if is_player else 0.0) \
		+ (CLOAK_ENGINE_DB if _cloaked else 0.0)


# ---------------------------------------------------------------- driving feel
## Drift physics (Daniel, 2026-12-23): every speed has a target and the real value eases
## toward it, current + (target - current) x k each tick with k = 1 - exp(-rate x dt) (his
## "(target - speed) / 4" made frame-rate independent). Worked in the hull's own frame:
## forward speed eases toward the throttle's target (top speed from TankData, unchanged);
## sideways speed eases toward zero at the grip rate. When the hull turns, the old velocity
## keeps its world direction for a moment, so part of it becomes sideways speed. Grip drops
## when the tank is fast AND turning hard (more on light hulls, less on heavy), so the tank
## slides out through the turn and bites again when the steering eases off.
## All the tuning lives here.
const ACCEL_EASE := 2.6 ## forward ease rate = this x TankData.acceleration / top speed (x2.6 pull off the line, 0-90% ~12% quicker)
const ACCEL_FLOOR := 0.5 ## plus at least this x acceleration (m/s^2) so the last bit is reached, not approached forever
const COAST_EASE := 1.4 ## throttle off: ease rate x this
const BRAKE_EASE := 2.0 ## throttle against the motion: ease rate x this
const GRIP := 13.0 ## sideways ease rate (1/s) with full grip
const GRIP_MIN := 2.2 ## sideways ease rate at the deepest slide
const DRIFT_DROP := 0.8 ## how much of GRIP a flat-out hard turn takes away (0..1)
const DRIFT_SPEED := Vector2(0.45, 0.95) ## the drop fades in between these fractions of top speed
const GRIP_RECOVER := 7.0 ## how fast grip comes back / goes (1/s)
const BOT_DRIFT := 0.45 ## bots keep this share of the drift (they have to hold their paths)
const CLASS_DRIFT := {"light": 1.2, "medium": 1.0, "assault": 1.0, "support": 0.95, "heavy": 0.75}
const SLIDE_FX_MIN := 2.2 ## sideways m/s before the tracks throw dust and leave skid marks
var lat_speed := 0.0 ## sideways speed in the hull frame (+ = to the right)
var grip_now := GRIP
var surface_grip := 1.0 ## grip multiplier of the ground under the tracks (Arena.grip_at)
var slide := 0.0 ## 0..1 how hard the tank is sliding (dust, skid marks, sound)
var _skid_t := 0.0


## How readily this hull slides (1 = medium): class, bots, Ram's thrusters (traction).
func drift_factor() -> float:
	var f: float = CLASS_DRIFT.get(data.role_class, 1.0)
	if not (is_player or net_human):
		f *= BOT_DRIFT
	return f / maxf(traction, 1.0)


func _drive(delta: float) -> void:
	var fwd_old := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right_old := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var plan := fwd_old * current_speed + right_old * lat_speed # where the tracks were carrying it
	if is_immobilized():
		# Clamped or shocked: the tracks are locked. Stop hard, no hull turning.
		current_speed = move_toward(current_speed, 0.0, 45.0 * delta)
		lat_speed = move_toward(lat_speed, 0.0, 45.0 * delta)
		slide = 0.0
		velocity.x = fwd_old.x * current_speed + right_old.x * lat_speed
		velocity.z = fwd_old.z * current_speed + right_old.z * lat_speed
		_apply_gravity(delta)
		_apply_knock(delta)
		move_and_slide()
		_tilt_to_ground(delta)
		return

	# Turning slows a little at top speed so heavy tanks feel heavy.
	var top := maxf(data.forward_speed, 0.01)
	var ratio := absf(current_speed) / top
	var turn_scale := 1.0 - 0.3 * minf(absf(current_speed) / (top * maxf(traction, 1.0)), 1.0)
	_yaw -= intent.steer * deg_to_rad(data.hull_turn_rate) * turn_scale * delta
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	# The momentum keeps its world direction: re-read it in the turned hull's frame.
	current_speed = plan.dot(fwd)
	lat_speed = plan.dot(right)

	# Forward: ease toward the throttle's target.
	var target := 0.0
	if intent.throttle > 0.0:
		target = intent.throttle * data.forward_speed * speed_mult
	elif intent.throttle < 0.0:
		target = intent.throttle * data.reverse_speed * speed_mult
	var rate := ACCEL_EASE * data.acceleration / top * accel_mult
	var floor_step := ACCEL_FLOOR * data.acceleration * maxf(speed_mult, 1.0) * accel_mult
	if is_zero_approx(target):
		rate *= COAST_EASE
		floor_step *= COAST_EASE
	elif signf(target) != signf(current_speed) and absf(current_speed) > 0.3:
		rate *= BRAKE_EASE
		floor_step *= BRAKE_EASE
	var eased := current_speed + (target - current_speed) * (1.0 - exp(-rate * delta))
	current_speed = move_toward(current_speed, target, maxf(absf(eased - current_speed), floor_step * delta))

	# Sideways: ease toward zero at the grip rate; grip drops fast + turning hard.
	var fast := smoothstep(DRIFT_SPEED.x, DRIFT_SPEED.y, ratio)
	var want_grip := GRIP * (1.0 - clampf(DRIFT_DROP * drift_factor(), 0.0, 0.95) * fast * absf(intent.steer))
	if speed_mult <= 0.05:
		want_grip = GRIP * 2.0 # locked down (Lockdown legs, Enforcer): no sliding about
	want_grip = maxf(want_grip, GRIP_MIN)
	# The surface: Frostgate's river ice holds x0.75 (Ram's thrusters still bite: traction).
	surface_grip = 1.0
	if is_on_floor() and Arena.active != null and is_instance_valid(Arena.active):
		surface_grip = minf(1.0, Arena.active.grip_at(global_position) * maxf(traction, 1.0))
	want_grip *= surface_grip
	grip_now += (want_grip - grip_now) * (1.0 - exp(-GRIP_RECOVER * delta))
	lat_speed += (0.0 - lat_speed) * (1.0 - exp(-grip_now * delta))
	slide = clampf((absf(lat_speed) - SLIDE_FX_MIN) / 4.0, 0.0, 1.0) if is_on_floor() else 0.0

	velocity.x = fwd.x * current_speed + right.x * lat_speed
	velocity.z = fwd.z * current_speed + right.z * lat_speed
	_apply_gravity(delta)
	_apply_knock(delta)
	move_and_slide()
	_tilt_to_ground(delta)
	if slide > 0.0:
		_slide_fx(delta)

	# Bumping into something bleeds off speed instead of grinding at full throttle (both ways:
	# a slide into a wall stops against it).
	if get_slide_collision_count() > 0:
		_check_ram(fwd * current_speed + right * lat_speed)
		var real := get_real_velocity()
		var rf := real.dot(fwd)
		if absf(rf) < absf(current_speed):
			current_speed = lerpf(current_speed, rf, 0.5)
		var rl := real.dot(right)
		if absf(rl) < absf(lat_speed):
			lat_speed = lerpf(lat_speed, rl, 0.7)


## Sliding: dust off the tracks and short skid marks on the ground (cheap, pooled in Effects).
func _slide_fx(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	_skid_t -= delta
	if _skid_t > 0.0:
		return
	_skid_t = 0.06
	Effects.skid(get_parent(), self, slide)


## Knockback: the shove rides on top of the tracks and fades; the lift is used once.
func _apply_knock(delta: float) -> void:
	if knock_up > 0.0:
		velocity.y = knock_up
		knock_up = 0.0
	if knock_vel.length_squared() < 0.01:
		knock_vel = Vector3.ZERO
		return
	velocity.x += knock_vel.x
	velocity.z += knock_vel.z
	knock_vel = knock_vel * exp(-KNOCK_DECAY * delta)


## Shove this tank (Ram's Explosive contact). Online, a player's own tank is driven on their
## screen, so the host forwards the shove to them (Net.knock).
func knock(v: Vector3) -> void:
	knock_vel += Vector3(v.x, 0.0, v.z)
	knock_up = maxf(knock_up, v.y)
	if net_mode == NetMode.REMOTE and Net.is_host():
		Net.knock(self, v)


## Ramming (Daniel, 2026-12-17): driving into an enemy tank hurts it, by how fast this tank was
## closing on it and how big this tank is next to it (Hark's picks): damage = RAM_K x closing
## speed (m/s) squared x sqrt(this hull's volume / theirs), only above RAM_MIN_SPEED, once per
## RAM_COOLDOWN per tank pair, enemies only. A Vehement at top speed (12.5 m/s) into a Wasp does
## about 300; a Wasp crawling into a Vehement does next to nothing. The tank being hit deals
## nothing back unless it is driving into the rammer too.
const RAM_K := 1.0
const RAM_MIN_SPEED := 4.0
const RAM_COOLDOWN := 1.0
const RAM_MAX := 600
var _ram_last := {} ## other tank instance id -> engine second of the last ram
static var ram_total := 0 ## all ram damage dealt this session (tests)


func hull_volume() -> float:
	var s := data.hull_size
	return maxf(s.x * s.y * s.z, 1.0)


func _check_ram(vel: Vector3) -> void:
	if net_mode == NetMode.PUPPET or net_mode == NetMode.LOCAL or not alive:
		return
	if self is MirageHologram:
		return # holograms' bumps are fake like their shells
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider() as Tank
		if other == null or not other.alive or other.team == team or other is MirageHologram:
			continue
		var to_other := other.global_position - global_position
		to_other.y = 0.0
		if to_other.length() < 0.01:
			continue
		to_other = to_other.normalized()
		var closing := (vel - other.velocity).dot(to_other)
		if closing < RAM_MIN_SPEED:
			continue
		var now := Time.get_ticks_msec() / 1000.0
		var key := other.get_instance_id()
		if now - float(_ram_last.get(key, -99.0)) < RAM_COOLDOWN:
			continue
		_ram_last[key] = now
		_ram_hit(other, col.get_position(), closing)


## A ram that counted (closing fast enough, cooldown clear): the damage, its flash and sound,
## then the rammer's kit (Ram's Explosive contact). A Ram in Coming through takes no ram damage.
func _ram_hit(other: Tank, at: Vector3, closing: float) -> void:
	var dmg := mini(int(RAM_K * closing * closing * sqrt(hull_volume() / other.hull_volume())), RAM_MAX)
	if other.kit != null and other.kit.ram_boosting():
		dmg = 0 # Coming through: the Ram shrugs off being rammed
	if dmg > 0 and AbilityKit.titan_splash_block(other, global_position, self, dmg, "ram", "ram"):
		dmg = 0 # a Titan in Hold the Line rammed from the front or a side
	if dmg > 0:
		var before := other.hp
		other.apply_hit(dmg, self)
		ram_total += before - other.hp
		Effects.flash(get_parent(), at, Color(1.0, 0.75, 0.4), 2.0 + dmg / 150.0, 0.25)
		Sfx.play_at(get_parent(), Sfx.HIT_BLOCKED[randi() % 2], at, 4.0, 0.7, 20.0, 220.0)
		Events.explosion.emit(at, clampf(dmg / 600.0, 0.1, 0.6))
		Events.shell_hit.emit({
			"shooter": self, "target": other, "zone": "ram", "position": at,
			"result": ArmorMath.Result.PENETRATION, "damage": before - other.hp, "effective": 0.0, "angle": 0.0,
			"overmatch": false, "source": "ram",
		})
	if kit != null:
		kit.on_ram(other, at, closing)


## Host: a Ram driven by an online player is posed from their snapshots (no move_and_slide, so
## no slide collisions). It rams by contact instead: an enemy hull touching its front half
## while it closes on it fast enough.
func _check_ram_remote() -> void:
	if not alive or not Net.is_host():
		return
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for n in get_tree().get_nodes_in_group("tanks"):
		var other := n as Tank
		if other == null or other == self or not other.alive or other.team == team or other is MirageHologram:
			continue
		var to := other.global_position - global_position
		to.y = 0.0
		var reach := data.hull_size.z * 0.5 + maxf(other.data.hull_size.x, other.data.hull_size.z) * 0.5 + 0.4
		if to.length() > reach or to.length() < 0.01:
			continue
		var dir := to.normalized()
		if dir.dot(fwd) < 0.55:
			continue # only the prow rams
		var lateral := absf(to.dot(fwd.cross(Vector3.UP)))
		if lateral > data.hull_size.x * 0.5 + other.data.hull_size.x * 0.5:
			continue
		var closing := (velocity - other.velocity).dot(dir)
		if closing < RAM_MIN_SPEED:
			continue
		var now := Time.get_ticks_msec() / 1000.0
		var key := other.get_instance_id()
		if now - float(_ram_last.get(key, -99.0)) < RAM_COOLDOWN:
			continue
		_ram_last[key] = now
		_ram_hit(other, global_position + dir * (data.hull_size.z * 0.5) + Vector3(0, 0.9, 0), closing)


## Lean the hull with ramps and slopes; yaw stays under the driver's control.
## The lean comes from the ground under the hull (rays at the nose, tail and both sides), not
## from the physics contact normal: at the foot and the crest of a ramp the box touches the
## ground and the ramp at once and the contact normal flipped between them every frame, which
## shook the hull back and forth (the ramp glitch, 2026-12-23). The rays give one normal that
## turns smoothly as the nose climbs and the tail follows.
const TILT_RATE := 9.0 ## 1/s
const TILT_MAX := deg_to_rad(32.0)
var _ray_q: PhysicsRayQueryParameters3D


func ground_normal() -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return get_floor_normal() if is_on_floor() else Vector3.UP
	if _ray_q == null:
		_ray_q = PhysicsRayQueryParameters3D.new()
		_ray_q.collision_mask = LAYER_WORLD
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var hz := data.hull_size.z * 0.45
	var hx := data.hull_size.x * 0.45
	var p := global_position
	var hf := _ground_y(space, p + fwd * hz)
	var hb := _ground_y(space, p - fwd * hz)
	var hr := _ground_y(space, p + right * hx)
	var hl := _ground_y(space, p - right * hx)
	if is_nan(hf) or is_nan(hb):
		hf = 0.0; hb = 0.0
	if is_nan(hr) or is_nan(hl):
		hr = 0.0; hl = 0.0
	var f := fwd * (2.0 * hz) + Vector3.UP * (hf - hb)
	var r := right * (2.0 * hx) + Vector3.UP * (hr - hl)
	var n := r.cross(f).normalized()
	if n.y < cos(TILT_MAX):
		n = Vector3.UP.slerp(n, TILT_MAX / maxf(acos(clampf(n.y, -1.0, 1.0)), 0.001)).normalized()
	return n


## Height of the ground below a point near the hull (NAN when nothing is there).
func _ground_y(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	_ray_q.from = at + Vector3(0, 1.6, 0)
	_ray_q.to = at - Vector3(0, 2.5, 0)
	var hit := space.intersect_ray(_ray_q)
	if hit.is_empty():
		return NAN
	return float(hit.position.y)


func _tilt_to_ground(delta: float) -> void:
	var target_up := ground_normal() if (is_on_floor() or _near_ground()) else Vector3.UP
	_up = _up.lerp(target_up, 1.0 - exp(-TILT_RATE * delta)).normalized()
	var back := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var right := _up.cross(back).normalized()
	back = right.cross(_up).normalized()
	global_basis = Basis(right, _up, back)


## Airborne for a frame over a crest still counts as on the ground (no flick to level).
func _near_ground() -> bool:
	return velocity.y > -6.0 and test_move(global_transform, Vector3(0, -0.35, 0))


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta


func _aim_turret(delta: float) -> void:
	var traverse := deg_to_rad(data.turret_traverse)
	if intent.has_aim:
		# Yaw: turret swings toward the aim point at its traverse speed (this is the "lag").
		var local := to_local(intent.aim_point) - turret.position
		if Vector2(local.x, local.z).length() > 0.5:
			var target_yaw := atan2(-local.x, -local.z)
			var diff := angle_difference(turret.rotation.y, target_yaw)
			turret.rotation.y += clampf(diff, -traverse * delta, traverse * delta)
		# Pitch: gun elevates within its limits.
		var gl := turret.to_local(intent.aim_point) - gun.position
		var pitch := atan2(gl.y, Vector2(gl.x, gl.z).length())
		pitch = clampf(pitch, -deg_to_rad(data.gun_depression), deg_to_rad(data.gun_elevation))
		gun.rotation.x = move_toward(gun.rotation.x, pitch, traverse * 0.8 * delta)
	# How fast the barrel is swinging in the world (hull turning counts too) drives accuracy bloom.
	var gun_dir := -gun.global_basis.z
	_gun_turn_rate = _prev_gun_dir.angle_to(gun_dir) / maxf(delta, 0.0001)
	_prev_gun_dir = gun_dir


func _update_dispersion(delta: float) -> void:
	var base := deg_to_rad(data.base_dispersion)
	var speed_ratio := absf(current_speed) / maxf(data.forward_speed, 0.01)
	var turn_ratio := clampf(_gun_turn_rate / maxf(deg_to_rad(data.turret_traverse), 0.01), 0.0, 2.0)
	var target := base * (1.0 + data.move_bloom * speed_ratio + data.traverse_bloom * turn_ratio)
	target = minf(target, base * 6.0) * dispersion_mult
	if target > dispersion:
		dispersion = lerpf(dispersion, target, 1.0 - exp(-12.0 * delta))
	else:
		# Closes to ~95% of fully aimed in aim_time seconds.
		dispersion = lerpf(dispersion, target, 1.0 - exp(-delta * 3.0 * aim_mult / maxf(data.aim_time, 0.1)))


## Magazine guns: refill the clip (Strike Master calls this to skip the reload).
func refill_clip() -> void:
	ammo = data.magazine_size
	clip_reloading = false
	reload_left = 0.0


func _finish_clip() -> void:
	ammo = data.magazine_size
	clip_reloading = false
	if data.magazine_size > 1:
		Sfx.play_at(get_parent(), Sfx.CLIP_RELOAD, muzzle.global_position, 0.0 if is_player else -4.0, 1.0, 8.0, 60.0)


func _fire() -> void:
	ammo -= 1
	if ammo <= 0 and data.magazine_size > 1:
		clip_reloading = true
		reload_left = data.clip_reload * reload_mult
	else:
		ammo = maxi(ammo, 0) if data.magazine_size > 1 else 1
		reload_left = data.reload_time * reload_mult
	reload_total = maxf(reload_left, 0.01)
	if kit != null:
		kit.notify_fired() # Ghost: firing breaks the cloak
		_volley_left = kit.take_volley()
		_volley_t = 0.12
		_volley_disp = dispersion
	_launch_shell()


func _launch_shell() -> void:
	if data.pellets > 1:
		_launch_pellets()
		return
	var dir := random_in_cone(-gun.global_basis.z, dispersion)
	var shell := Shell.new()
	shell.setup(self, dir * data.shell_speed, data)
	if shot_mult != 1.0:
		shell.damage = int(shell.damage * shot_mult)
		shell.penetration *= shot_mult
		shot_mult = 1.0
	if damage_mult != 1.0:
		shell.damage = int(round(shell.damage * damage_mult))
	if fake_shots:
		shell.fake = true
	var pierce := kit != null and kit.take_pierce()
	if pierce:
		# Lockdown's "Locked and loaded" round: x2.5 flat damage, always penetrates, flies faster
		# and through walls (Shell.pierce).
		shell.pierce = true
		shell.damage = int(round(data.shell_damage * AbilityKit.PIERCE_DAMAGE))
		shell.velocity *= AbilityKit.PIERCE_SPEED
		shell.tracer_scale = 1.8
		shell._color = Shell.PIERCE_COLOR
	if kit != null and kit.charged_rounds():
		# Enforcer's "Oh. You thought.": this round carries Electric Charge.
		shell.electric = true
		shell._color = Color(0.45, 0.75, 1.0)
	var heavy := data.model == "vehement"
	if heavy:
		shell.tracer_scale = 1.5
		if kit != null and kit.take_overcharge():
			# Overcharge: guaranteed penetration (ricochets still bounce) and Burn I on a pen.
			shell.overcharged = true
			shell._color = Color(1.0, 0.5, 0.1)
	get_parent().add_child(shell)
	shell.global_position = muzzle.global_position
	shot_fx()
	if pierce:
		pierce_fx()


## Shotgun (Scatter, Daniel's doc: "fires five grouped projectiles"): one pellet down the aim
## line and the rest on a fixed ring pellet_spread degrees round it (turned at random each shot),
## the whole group thrown off by the current dispersion, plus a little scatter per pellet
## (Hark's picks). Each pellet is its own Shell with full shell_damage, distance falloff and, for
## Scatter, Explosive ammo (a would-be ricochet explodes instead).
func _launch_pellets() -> void:
	var fwd := -gun.global_basis.z
	var centre := random_in_cone(fwd, dispersion)
	var side := centre.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = centre.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(centre).normalized()
	var spin := randf() * TAU
	var ring := maxi(data.pellets - 1, 1)
	var spread := deg_to_rad(data.pellet_spread)
	for i in data.pellets:
		var dir := centre
		if i > 0:
			var a := spin + TAU * (i - 1) / ring
			dir = (centre + (side * cos(a) + up * sin(a)) * tan(spread)).normalized()
		dir = random_in_cone(dir, deg_to_rad(PELLET_JITTER))
		var shell := Shell.new()
		shell.setup(self, dir * data.shell_speed, data)
		if shot_mult != 1.0:
			shell.damage = int(shell.damage * shot_mult)
			shell.penetration *= shot_mult
		if damage_mult != 1.0:
			shell.damage = int(round(shell.damage * damage_mult))
		if fake_shots:
			shell.fake = true
		shell.explosive = data.model == "scatter"
		shell.tracer_scale = 0.8
		shell._color = Color(1.0, 0.82, 0.35) if not fake_shots else shell._color
		get_parent().add_child(shell)
		shell.global_position = muzzle.global_position + (dir - fwd) * 0.6
	shot_mult = 1.0
	shot_fx()


## Lockdown's pierce round leaving the gun: a fat red-white fireball down the barrel line, a dust
## ring off the stabilized hull and a deep layered boom (the cannon and an explosion, pitched down).
func pierce_fx() -> void:
	if not is_inside_tree():
		return
	var fwd := -gun.global_basis.z
	var mp := fx_muzzle_position()
	Effects.flash(get_parent(), mp + fwd * 1.6, Color(1.0, 0.35, 0.2, 0.95), 4.6, 0.3)
	Effects.flash(get_parent(), mp + fwd * 0.5, Color(1.0, 0.9, 0.8), 2.6, 0.14)
	Effects.flash(get_parent(), mp + fwd * 4.0, Color(1.0, 0.3, 0.15, 0.6), 3.0, 0.35)
	Effects.flash(get_parent(), global_position + Vector3(0, 0.3, 0), Color(0.75, 0.68, 0.56, 0.35), 9.0, 0.6)
	Sfx.play_at(get_parent(), Sfx.CANNON, mp, 6.0 if is_player else 3.0, 0.62, 32.0, 400.0)
	Sfx.play_at(get_parent(), Sfx.EXPLOSION, mp, 1.0 if is_player else -2.0, 0.5, 26.0, 340.0)


## Muzzle flash, sound and recoil for one shot (clients call it when the host's shell shows up).
func shot_fx() -> void:
	if data.pellets > 1:
		# One blast per shot, not per pellet (an online client gets one call per pellet).
		var now := Time.get_ticks_msec()
		if now - _last_shot_fx_ms < 120:
			return
		_last_shot_fx_ms = now
	var heavy := data.model == "vehement"
	dispersion = maxf(dispersion, deg_to_rad(data.base_dispersion) * 3.0)
	Effects.flash(get_parent(), fx_muzzle_position(), Color(1.0, 0.85, 0.5), 1.2, 0.12)
	if heavy:
		# The biggest gun in the game: a fat fireball, a dust ring and a deep, layered boom.
		var fwd := -gun.global_basis.z
		Effects.flash(get_parent(), fx_muzzle_position() + fwd * 1.2, Color(1.0, 0.6, 0.2, 0.9), 3.6, 0.22)
		Effects.flash(get_parent(), fx_muzzle_position() + fwd * 0.4, Color(1.0, 0.95, 0.75), 2.0, 0.1)
		Effects.flash(get_parent(), global_position + Vector3(0, 0.4, 0) + fwd * 4.0, Color(0.75, 0.68, 0.56, 0.35), 7.0, 0.5)
		Sfx.play_at(get_parent(), Sfx.CANNON, fx_muzzle_position(), 6.0 if is_player else 3.0, 0.72, 30.0, 360.0)
		Sfx.play_at(get_parent(), Sfx.EXPLOSION, fx_muzzle_position(), 0.0 if is_player else -3.0, 0.55, 24.0, 300.0)
	elif data.model == "hamr":
		Sfx.play_at(get_parent(), Sfx.CANNON_LIGHT, fx_muzzle_position(), 1.0 if is_player else -1.0, 0.8, 18.0)
		spin_drum()
	elif data.model == "ripoff":
		# Minigun: 0.08 s a round. One sound every other round keeps the web audio voices down.
		_mg_shot += 1
		if _mg_shot % 2 == 0:
			Sfx.play_at(get_parent(), Sfx.CHAINGUN, fx_muzzle_position(), 0.0 if is_player else -3.0, randf_range(1.15, 1.3), 16.0, 220.0)
		_barrel_spin = maxf(_barrel_spin, 30.0)
		_spun_up = true
	elif data.model == "scatter":
		# Shotgun: a wide flash cloud round the fat muzzle and a deep double boom.
		var fwd := -gun.global_basis.z
		Effects.flash(get_parent(), fx_muzzle_position() + fwd * 0.8, Color(1.0, 0.75, 0.35, 0.9), 2.8, 0.16)
		Effects.flash(get_parent(), fx_muzzle_position() + fwd * 2.2, Color(1.0, 0.6, 0.25, 0.6), 2.2, 0.2)
		Effects.flash(get_parent(), fx_muzzle_position() + fwd * 0.3, Color(1.0, 0.95, 0.8), 1.6, 0.08)
		Sfx.play_at(get_parent(), Sfx.CANNON, fx_muzzle_position(), 4.0 if is_player else 2.0, 0.82, 26.0, 300.0)
		Sfx.play_at(get_parent(), Sfx.CANNON_LIGHT, fx_muzzle_position(), 0.0 if is_player else -3.0, 0.7, 16.0, 200.0)
	elif data.model == "mirage":
		# Chain gun, 0.3 s a round: an autocannon thump per round and a flash at each of the
		# two muzzle ports.
		var fwd := -gun.global_basis.z
		var rgt := gun.global_basis.x
		for px: float in [-0.14, 0.14]:
			Effects.flash(get_parent(), fx_muzzle_position() + rgt * px + fwd * 0.25, Color(1.0, 0.8, 0.45), 0.8, 0.07)
		Sfx.play_at(get_parent(), Sfx.CHAINGUN, fx_muzzle_position(), 1.0 if is_player else -2.0, randf_range(0.86, 0.94), 18.0, 240.0)
	elif data.role == "Light" or data.role == "Flanker":
		Sfx.play_at(get_parent(), Sfx.CANNON_LIGHT, fx_muzzle_position(), 2.0 if is_player else 0.0, 1.0, 20.0)
	else:
		Sfx.play_at(get_parent(), Sfx.CANNON, fx_muzzle_position(), 3.0 if is_player else 1.0, 1.0, 22.0)
	if data.model != "ripoff":
		_kick_gun()
	fired.emit()
	Events.shot_fired.emit(self)


## Ripoff's rotary chain gun: the barrels keep turning while the trigger is held with rounds
## in the belt, then wind down with a whine.
func _update_barrels(delta: float) -> void:
	if _barrels == null:
		_barrels = gun.get_node_or_null("GunVisual/Barrels") as Node3D
		if _barrels == null:
			return
	var firing := alive and intent.fire and not clip_reloading and (kit == null or not kit.blocks_gun())
	if firing:
		_barrel_spin = move_toward(_barrel_spin, 30.0, delta * 80.0)
	else:
		if _spun_up:
			_spun_up = false
			Sfx.play_at(get_parent(), Sfx.CHAINGUN_SPINDOWN, muzzle.global_position, -4.0 if is_player else -9.0, 1.0, 8.0, 80.0)
		_barrel_spin = move_toward(_barrel_spin, 0.0, delta * 14.0)
	_barrels.rotation.z += _barrel_spin * delta


## Meshy barrel: the gun pitches about the gameplay pivot (the code model's, identical in both
## looks); this keeps the drawn barrel turning about its own trunnion instead.
func set_model_gun(node: Node3D, base: Vector3) -> void:
	_model_gun = node
	_model_gun_base = base
	_sync_model_gun()


func _sync_model_gun() -> void:
	if not is_instance_valid(_model_gun):
		_model_gun = null
		return
	_model_gun.position = _model_gun_base.rotated(Vector3.RIGHT, -gun.rotation.x)


## Rotary drum (HAMR-9): a quick half turn brings the next barrel to the top after a shot.
## The code model's drum is GunVisual/Drum, the Meshy model's GunVisual/ModelGun/Drum.
func spin_drum() -> void:
	var drum := gun.get_node_or_null("GunVisual/Drum") as Node3D
	if drum == null:
		drum = gun.get_node_or_null("GunVisual/ModelGun/Drum") as Node3D
	if drum == null:
		return
	var tw := drum.create_tween()
	tw.tween_interval(0.06)
	tw.tween_property(drum, "rotation:z", drum.rotation.z + PI, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	Sfx.play_at(get_parent(), Sfx.DRUM_SPIN, muzzle.global_position, -6.0 if is_player else -10.0, 1.4, 6.0, 50.0)


func _kick_gun() -> void:
	var gv := gun.get_node_or_null("GunVisual") as Node3D
	if gv == null:
		return
	var tw := create_tween()
	if data.model == "vehement":
		# Big recoil: the barrel slams back 0.8 m, the turret shoves back and the hull rocks.
		tw.tween_property(gv, "position:z", 0.8, 0.05)
		tw.tween_property(gv, "position:z", 0.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		var tv := turret.get_node_or_null("TurretVisual") as Node3D
		if tv != null:
			var tt := create_tween()
			tt.tween_property(tv, "position:z", 0.14, 0.06)
			tt.tween_property(tv, "position:z", 0.0, 0.45).set_ease(Tween.EASE_OUT)
		# Rock the hull away from the barrel (Visual only; armour stays put).
		var bl := global_basis.inverse() * -gun.global_basis.z
		var away := Vector3(bl.x, 0.0, bl.z).normalized() # barrel direction, tank-local
		var rock := Vector3(-away.z, 0.0, away.x) * 0.045 # nose (or that side) lifts
		var th := create_tween()
		th.tween_property(visual, "rotation", Vector3(rock.x, 0.0, rock.z), 0.07).set_ease(Tween.EASE_OUT)
		th.tween_property(visual, "rotation", Vector3.ZERO, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		return
	var kick := 0.14 if data.model == "mirage" else (0.5 if data.model == "scatter" else 0.35) # chain gun: a short jab per round; shotgun: a hard shove
	tw.tween_property(gv, "position:z", kick, 0.04)
	tw.tween_property(gv, "position:z", 0.0, 0.2 if data.model == "mirage" else 0.35).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- Enforcer statuses (clamp, Electric Charge)

func is_stunned() -> bool:
	return stunned_left > 0.0


## Tracks locked: clamped by a tread clamp, shocked, or Lockdown on its stabilizer legs.
func is_immobilized() -> bool:
	return clamped_left > 0.0 or stunned_left > 0.0 or (kit != null and kit.is_stabilized())


## Tread clamp: lock the tracks for `duration` s (a new clamp restarts the time).
func clamp_tracks(duration: float, by: Node = null) -> void:
	if not alive:
		return
	clamped_left = maxf(clamped_left, duration)
	Events.tank_clamped.emit(self, by)


## Electric Charge. Returns true when this charge set off the shock. While shocked the tank
## takes no new charge (Hark's pick: no re-stun chain; after the stun it starts again from 0).
func add_shock(amount: float, by: Node = null) -> bool:
	if not alive or invulnerable or stunned_left > 0.0 or amount <= 0.0:
		return false
	shock = minf(shock + amount, SHOCK_MAX)
	_shock_quiet = 0.0
	if shock < SHOCK_MAX:
		return false
	stunned_left = SHOCK_STUN
	current_speed = 0.0
	lat_speed = 0.0
	_volley_left = 0
	if kit != null:
		kit.drain_charge(SHOCK_PP_LOSS)
	_start_shock_fx()
	Sfx.play_at(get_parent(), Sfx.SHOCK_ZAP, get_center(), 4.0, 1.0, 20.0, 220.0)
	Effects.flash(get_parent(), get_center() + Vector3(0, 0.6, 0), Color(0.5, 0.8, 1.0), 5.0, 0.35)
	Effects.floating_text(get_parent(), get_center() + Vector3(0, 2.2, 0), "SHOCKED", Color(0.5, 0.8, 1.0), 110)
	Events.tank_shocked.emit(self, by)
	return true


## Adds Fire Charge; at 100 it clears and sets Burn II. Returns true when it ignited.
func add_fire_charge(amount: float, by: Node = null) -> bool:
	if not alive or invulnerable or amount <= 0.0:
		return false
	fire_charge = minf(fire_charge + amount, FIRE_MAX)
	_fire_quiet = 0.0
	if fire_charge < FIRE_MAX:
		return false
	fire_charge = 0.0
	Burn.apply(self, by, BURN2_RATE, BURN2_TIME, "BURN II")
	Effects.flash(get_parent(), get_center() + Vector3(0, 0.6, 0), Color(1.0, 0.4, 0.1), 5.0, 0.35)
	Sfx.play_at(get_parent(), Sfx.BURN_FIRE, get_center(), 2.0, 1.0, 18.0, 200.0)
	return true


func _tick_status(delta: float) -> void:
	if fire_charge > 0.0:
		_fire_quiet += delta
		if _fire_quiet >= FIRE_DECAY_WAIT:
			fire_charge = maxf(fire_charge - FIRE_DECAY * delta, 0.0)
	clamped_left = maxf(clamped_left - delta, 0.0)
	if stunned_left > 0.0:
		stunned_left -= delta
		if stunned_left <= 0.0:
			stunned_left = 0.0
			shock = 0.0 # Daniel's card: the buildup resets after the shock
			_shock_quiet = 0.0
			_stop_shock_fx()
	elif shock > 0.0:
		_shock_quiet += delta
		if _shock_quiet >= SHOCK_DECAY_WAIT:
			shock = maxf(shock - SHOCK_DECAY * delta, 0.0)


## Clamp, Electric Charge and shock all gone (death, respawn, match reset).
func clear_status() -> void:
	clamped_left = 0.0
	stunned_left = 0.0
	shock = 0.0
	_shock_quiet = 0.0
	fire_charge = 0.0
	_fire_quiet = 0.0
	_stop_shock_fx()
	var c := get_node_or_null(TreadClamp.NODE_NAME)
	if c != null:
		remove_child(c)
		c.queue_free()


## Sparks and arcs all over the hull and turret while shocked.
func _start_shock_fx() -> void:
	_stop_shock_fx()
	var s := data.hull_size
	var ts := data.turret_size
	var fx := ElectricArcs.new()
	fx.name = "Shock"
	fx.boxes = [
		AABB(Vector3(-s.x * 0.5, 0.2, -s.z * 0.5), Vector3(s.x, s.y + 0.4, s.z)),
		AABB(Vector3(-ts.x * 0.5, GROUND_CLEARANCE + s.y, data.turret_offset_z - ts.z * 0.5), Vector3(ts.x, ts.y + 0.3, ts.z)),
	]
	fx.bolts = 14
	fx.segments = 7
	fx.width = 0.1
	fx.light_energy = 3.0
	fx.life = SHOCK_STUN + 0.1
	add_child(fx)
	_shock_fx = fx


func _stop_shock_fx() -> void:
	if _shock_fx != null and is_instance_valid(_shock_fx):
		if _shock_fx.get_parent() != null:
			_shock_fx.get_parent().remove_child(_shock_fx)
		_shock_fx.queue_free()
	_shock_fx = null


# ---------------------------------------------------------------- damage, death, respawn

## `from` (where the hit came from) and `zone` let a Titan's Hold the Line refuse hits on its
## front and sides (AbilityKit.titan_blocks); callers that don't know them leave them out.
func apply_hit(damage: int, attacker: Node, from := Vector3.INF, zone := "") -> void:
	if not alive or invulnerable:
		return
	if kit != null and (from != Vector3.INF or zone != "") and kit.titan_blocks(from, zone):
		return
	damage = scaled_damage(damage)
	var before := hp
	hp = maxi(hp - damage, 0)
	hp_changed.emit(hp, data.max_hp)
	if before > hp:
		Events.tank_damaged.emit(self, before - hp, attacker)
	if hp <= 0:
		_die(attacker)


## Damage this tank actually takes from a hit of `damage` (Titan's Hold the Line: allies near a
## Titan with its walls out take 35% less). Shell reports use it so the numbers match.
func scaled_damage(damage: int) -> int:
	if damage <= 0 or AbilityKit.titans.is_empty():
		return damage
	return maxi(int(round(damage * AbilityKit.titan_damage_mult(self))), 1)


## Gives HP back, never past max HP. Returns how much was actually restored.
func heal(amount: int, healer: Node = null) -> int:
	if not alive or amount <= 0:
		return 0
	var before := hp
	hp = mini(hp + amount, data.max_hp)
	var got := hp - before
	if got > 0:
		hp_changed.emit(hp, data.max_hp)
		Events.tank_healed.emit(self, got, healer)
	return got


func _die(killer: Node) -> void:
	alive = false
	_volley_left = 0
	clear_status()
	intent.clear()
	wreck_visual()
	var center := global_position + Vector3(0, data.hull_size.y, 0)
	ExplosionFx.spawn(get_parent(), center, 1.1, ExplosionFx.WRECK)
	Sfx.play_at(get_parent(), Sfx.CANNON, center, 4.0, 0.55, 26.0, 320.0)
	destroyed.emit()
	Events.tank_destroyed.emit(self, killer)
	if respawn_delay > 0.0 and net_mode != NetMode.PUPPET and net_mode != NetMode.LOCAL:
		# Paused with the match (cinematics pause it), so no respawn lands mid-cinematic.
		_respawn_timer = get_tree().create_timer(respawn_delay, false)
		_respawn_timer.timeout.connect(_respawn)


## Burnt-out look only (no events): _die uses it, and cinematics use it on staged props.
func wreck_visual() -> void:
	_body_mat.albedo_color = Color(0.1, 0.1, 0.12) if data.model == "" else Color(0.22, 0.2, 0.19)
	if _paint_mat != null:
		_paint_mat.albedo_color = _paint_color * 0.25
	_trim_mat.emission_enabled = false
	_trim_mat.albedo_color = Color(0.15, 0.15, 0.18)
	_accent_mat.emission_enabled = false


## Puts the tank back at its spawn, full and fresh, without the respawn events (used when the
## intro's staged battle hands over to the real match).
func reset_for_match() -> void:
	if _respawn_timer != null and _respawn_timer.timeout.is_connected(_respawn):
		_respawn_timer.timeout.disconnect(_respawn)
	_respawn_timer = null
	global_transform = _spawn_transform
	_yaw = _spawn_transform.basis.get_euler().y
	_up = Vector3.UP
	velocity = Vector3.ZERO
	current_speed = 0.0
	lat_speed = 0.0
	turret.rotation = Vector3.ZERO
	gun.rotation = Vector3.ZERO
	reload_left = 0.0
	ammo = data.magazine_size
	clip_reloading = false
	_volley_left = 0
	hp = data.max_hp
	alive = true
	life += 1
	invulnerable = false
	intent.clear()
	_apply_colors()
	set_ghost(false)
	visible = true
	shot_mult = 1.0
	_barrel_spin = 0.0
	_spun_up = false
	_engine_rev = 0.0
	dispersion = deg_to_rad(data.base_dispersion)
	clear_status()
	if kit != null:
		kit._on_destroyed()
		kit._on_respawned()
	hp_changed.emit(hp, data.max_hp)


func _respawn() -> void:
	_respawn_timer = null
	global_transform = _spawn_transform
	_yaw = _spawn_transform.basis.get_euler().y
	_up = Vector3.UP
	velocity = Vector3.ZERO
	current_speed = 0.0
	lat_speed = 0.0
	turret.rotation = Vector3.ZERO
	gun.rotation = Vector3.ZERO
	reload_left = 0.0
	ammo = data.magazine_size
	clip_reloading = false
	hp = data.max_hp
	alive = true
	life += 1
	_apply_colors()
	net_has = false
	_engine_rev = 0.0
	dispersion = deg_to_rad(data.base_dispersion) * 2.0
	clear_status()
	hp_changed.emit(hp, data.max_hp)
	respawned.emit()
	Events.tank_respawned.emit(self)


# ---------------------------------------------------------------- queries for camera / HUD / AI

func get_camera_height() -> float:
	return GROUND_CLEARANCE + data.hull_size.y + data.turret_size.y + 1.0


## Where the first-person gunner sight sits (front of the turret roof).
func get_sight_position() -> Vector3:
	return turret.to_global(Vector3(0.0, data.turret_size.y + 0.35, gun.position.z + 0.2))


func get_muzzle_position() -> Vector3:
	return muzzle.global_position


## Muzzle flash / gun sound position: the drawn barrel's tip (gameplay uses get_muzzle_position).
func fx_muzzle_position() -> Vector3:
	if fx_muzzle != null and is_instance_valid(fx_muzzle) and fx_muzzle.is_inside_tree():
		return fx_muzzle.global_position
	return muzzle.global_position


## True when this tank can show either look (it has a Meshy model besides its code model).
func has_model_choice() -> bool:
	return MeshyModel.available(data)


## Frees the tank's visual nodes and builds them again for the current "Tank models" setting.
## Gameplay is untouched: collision, ArmorZones, turret / gun pivots and their aim, the muzzle,
## HP, the kit. Re-applies wreck, ghost, own-view and cloak state.
func rebuild_visuals() -> void:
	if visual == null or turret == null or gun == null:
		return
	fx_muzzle = null
	_model_gun = null
	var old: Array = [visual, turret.get_node_or_null("TurretVisual"), gun.get_node_or_null("GunVisual")]
	for p in extra_parts:
		old.append(p)
	for n in old:
		if n != null and is_instance_valid(n):
			var nd := n as Node
			if nd.get_parent() != null:
				nd.get_parent().remove_child(nd)
			nd.queue_free()
	extra_parts.clear()
	_visual_meshes.clear()
	_orig_mats.clear()
	_cloak_copies.clear()
	_cloak_look = -1
	_paint_mat = null
	_track_mat = null
	_build_visuals()
	if not alive:
		wreck_visual()
	if _ghost_on:
		set_ghost(true)
	if _own_view:
		set_own_view_layers()
	if _cloaked:
		_update_cloak(0.0)


func _on_tank_models_changed(_value: String) -> void:
	if GameSettings.use_meshy(data) != _meshy:
		rebuild_visuals()


func get_gun_direction() -> Vector3:
	return -gun.global_basis.z


func get_center() -> Vector3:
	return global_position + Vector3(0, GROUND_CLEARANCE + data.hull_size.y * 0.5, 0)


## Brightens the tank's lights (abilities running).
func set_glow(mult: float) -> void:
	if _trim_mat == null or not alive:
		return
	var e := (3.5 if data.model != "" or _meshy else 3.0) * mult
	if not is_equal_approx(_trim_mat.emission_energy_multiplier, e):
		_trim_mat.emission_energy_multiplier = e


## Phase effect: shells pass through and the tank turns see-through.
func set_ghost(on: bool) -> void:
	_ghost_on = on
	for z in armor_zones:
		z.collision_layer = 0 if on else LAYER_ARMOR
	for mi in _visual_meshes:
		mi.transparency = 0.65 if on else 0.0


# ---------------------------------------------------------------- Ghost cloak (look only)

func is_cloaked() -> bool:
	return _cloaked


## True when a tank on `viewer_team` can't see this one (an enemy Ghost under The Unseen).
## Bots, the HUD's plates and markers, and every auto-targeting weapon check this.
func is_hidden_from(viewer_team: int) -> bool:
	return _cloaked and alive and viewer_team != team


## Cloak on or off (AbilityKit calls it). `flicker` plays the flicker in/out.
func set_cloaked(on: bool, flicker := true) -> void:
	_cloaked = on
	_cloak_flicker = CLOAK_FLICKER if flicker else 0.0
	if not on and not flicker:
		_set_cloak_look(0)


func _update_cloak(delta: float) -> void:
	_cloak_clock += delta
	var look := 1 if _cloaked else 0
	if _cloak_flicker > 0.0:
		_cloak_flicker = maxf(_cloak_flicker - delta, 0.0)
		# Hard flicker: the tank blinks between solid and cloaked, faster toward the end.
		var k := 1.0 - _cloak_flicker / CLOAK_FLICKER
		var rate := lerpf(14.0, 30.0, k)
		look = 1 if fmod(_cloak_clock * rate, 2.0) < 1.0 else 0
		if _cloak_flicker <= 0.0:
			look = 1 if _cloaked else 0
	_set_cloak_look(look)
	if _cloak_look != 1:
		return
	var ally := team == view_team
	var a := CLOAK_ALLY_ALPHA * (0.88 + 0.12 * sin(_cloak_clock * 5.0))
	if not ally:
		# Enemy view: only a faint heat-haze shimmer while it moves, nothing at a standstill.
		var spd := clampf(absf(current_speed) / maxf(data.forward_speed, 0.01), 0.0, 1.0)
		var wob := 0.5 + 0.5 * sin(_cloak_clock * 23.0) * sin(_cloak_clock * 7.3 + 1.0)
		a = CLOAK_SHIMMER_ALPHA * spd * wob
		if _cloak_flicker > 0.0:
			a = 0.35 # the flicker itself is meant to be seen
	var show := a > 0.004
	for i in _visual_meshes.size():
		var mi := _visual_meshes[i]
		var decal: bool = _orig_mats[i] is BaseMaterial3D and (_orig_mats[i] as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mi.visible = show and not decal
	for c in _cloak_copies.values():
		var m := c as StandardMaterial3D
		m.albedo_color.a = a


## 0: the tank's own materials. 1: the cloak copies (alpha set by _update_cloak).
func _set_cloak_look(look: int) -> void:
	if look == _cloak_look:
		return
	if _orig_mats.size() != _visual_meshes.size():
		_orig_mats.clear()
		for mi in _visual_meshes:
			_orig_mats.append(mi.material_override)
	for i in _visual_meshes.size():
		var mi := _visual_meshes[i]
		if look == 1:
			mi.material_override = _cloak_copy(_orig_mats[i])
		else:
			mi.material_override = _orig_mats[i]
			mi.visible = true
	_cloak_look = look


func _cloak_copy(m: Material) -> Material:
	if m == null or not (m is StandardMaterial3D):
		return m
	if _cloak_copies.has(m):
		return _cloak_copies[m]
	var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
	if c.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		c.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS # nearest surface only: a clean see-through shell
	var a := c.albedo_color
	c.albedo_color = Color(lerpf(a.r, CLOAK_TINT.r, 0.45), lerpf(a.g, CLOAK_TINT.g, 0.45), lerpf(a.b, CLOAK_TINT.b, 0.45), CLOAK_ALLY_ALPHA)
	if not c.emission_enabled:
		c.emission_enabled = true
		c.emission = CLOAK_GLOW
		c.emission_energy_multiplier = 0.45
	c.metallic_specular = 0.8
	_cloak_copies[m] = c
	return c


## Hides this tank from the first-person sight camera (used for the player's own tank).
func set_own_view_layers() -> void:
	_own_view = true
	for mi in _visual_meshes:
		mi.layers = VIS_LAYER_OWN


static func random_in_cone(dir: Vector3, angle: float) -> Vector3:
	var d := dir.normalized()
	if angle <= 0.0:
		return d
	var r := angle * sqrt(randf())
	var theta := randf() * TAU
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT
	var b := Basis.looking_at(d, up)
	var local := Vector3(sin(r) * cos(theta), sin(r) * sin(theta), -cos(r))
	return (b * local).normalized()


# ---------------------------------------------------------------- building the placeholder model + armor

func _build() -> void:
	var s := data.hull_size
	var ts := data.turret_size
	var y0 := GROUND_CLEARANCE
	var y1 := y0 + s.y
	var hz := s.z * 0.5

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(s.x, y1, s.z)
	col.shape = box
	col.position = Vector3(0, y1 * 0.5, 0)
	add_child(col)

	# Gameplay first (armour, turret, gun pivot, muzzle): identical whatever the model setting,
	# so online host and clients agree. The look is built after by _build_visuals().
	var run := s.y * 0.7
	var ym := y0 + s.y * 0.5
	# Hull armor. Profile edges: 0 lower front, 1 glacis, 2 roof, 3 rear, 4 bottom (none).
	var armor_profile := PackedVector2Array([
		Vector2(-hz, 0.05), Vector2(-hz, ym), Vector2(-hz + run, y1),
		Vector2(hz, y1), Vector2(hz, 0.05),
	])
	_armor_from_profile(self, armor_profile, s.x, [
		["hull_lower", data.armor_hull_lower], ["hull_front", data.armor_hull_front],
		["hull_roof", data.armor_hull_roof], ["hull_rear", data.armor_hull_rear], ["", 0.0],
	], data.armor_hull_side, "hull_side")

	# Turret.
	turret = Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, y1, data.turret_offset_z)
	add_child(turret)
	var thz := ts.z * 0.5
	var slope := ts.y * 0.45
	_armor_from_profile(turret, _turret_profile(), ts.x, [
		["turret_front", data.armor_turret_front], ["turret_roof", data.armor_turret_roof],
		["turret_rear", data.armor_turret_rear], ["turret_rear", data.armor_turret_rear], ["", 0.0],
	], data.armor_turret_side, "turret_side")

	# Gun.
	gun = Node3D.new()
	gun.name = "Gun"
	gun.position = data.gun_pivot if data.gun_pivot != Vector3.ZERO else Vector3(0, ts.y * 0.45, -thz + slope * 0.4)
	turret.add_child(gun)
	muzzle = Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0, -data.barrel_length - 0.2) + data.muzzle_offset
	gun.add_child(muzzle)

	_build_visuals()


func _turret_profile() -> PackedVector2Array:
	var ts := data.turret_size
	var thz := ts.z * 0.5
	var slope := ts.y * 0.45
	return PackedVector2Array([
		Vector2(-thz, 0.0), Vector2(-thz + slope, ts.y), Vector2(thz - 0.15, ts.y),
		Vector2(thz, ts.y * 0.45), Vector2(thz, 0.0),
	])


## The tank's look: hull Visual, TurretVisual, GunVisual and the model on them (Meshy model when
## the "Tank models" setting is Detailed and the tank has one, else its code-built model).
## Only visual nodes: rebuild_visuals() frees and rebuilds them while the tank plays on.
func _build_visuals() -> void:
	var s := data.hull_size
	var ts := data.turret_size
	var y0 := GROUND_CLEARANCE
	var y1 := y0 + s.y
	var hz := s.z * 0.5
	var run := s.y * 0.7
	var ym := y0 + s.y * 0.5
	_meshy = GameSettings.use_meshy(data)
	var detailed := data.model != "" or _meshy

	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	move_child(visual, mini(1, get_child_count() - 1))
	if not detailed:
		_body_mat = MeshUtil.material(data.body_color, 0.0, 0.35, 0.35)
		_dark_mat = MeshUtil.material(Color(0.07, 0.08, 0.11), 0.0, 0.7, 0.2)
		_trim_mat = MeshUtil.material(TEAM_COLORS[team], 3.0)
		_accent_mat = MeshUtil.material(Color(1.0, 1.0, 0.95), 4.0)
		_placeholder_hull(s, y0, y1, hz, run, ym)

	var tvis := Node3D.new()
	tvis.name = "TurretVisual"
	turret.add_child(tvis)
	turret.move_child(tvis, 0)
	if not detailed:
		_add_mesh(tvis, MeshUtil.extrude_profile(_turret_profile(), ts.x), Vector3.ZERO, _body_mat)
		for side: float in [-1.0, 1.0]:
			_add_box(tvis, Vector3(0.05, 0.08, ts.z * 0.7), Vector3(side * (ts.x * 0.5 + 0.01), ts.y * 0.6, 0.1), _trim_mat)
		_add_box(tvis, Vector3(ts.x * 0.35, 0.18, 0.35), Vector3(ts.x * 0.18, ts.y + 0.09, 0.15), _dark_mat) # commander sight
		_add_box(tvis, Vector3(0.12, 0.08, 0.12), Vector3(ts.x * 0.18, ts.y + 0.22, 0.0), _accent_mat)

	var gvis := Node3D.new()
	gvis.name = "GunVisual"
	gun.add_child(gvis)
	gun.move_child(gvis, 0)
	if not detailed:
		_placeholder_gun(gvis, ts)

	var model_meshes: Array = []
	if detailed:
		var mats: Dictionary = {}
		if _meshy:
			mats = MeshyModel.build(self, visual, tvis, gvis)
			model_meshes = mats.meshes
		else:
			match data.model:
				"strongarm":
					mats = StrongarmModel.build(self, visual, tvis, gvis)
				"wasp":
					mats = WaspModel.build(self, visual, tvis, gvis)
				"hamr":
					mats = HamrModel.build(self, visual, tvis, gvis)
				"commander":
					mats = CommanderModel.build(self, visual, tvis, gvis)
				"ripoff":
					mats = RipoffModel.build(self, visual, tvis, gvis)
				"duo":
					mats = DuoModel.build(self, visual, tvis, gvis)
				"pulse":
					mats = PulseModel.build(self, visual, tvis, gvis)
				"vehement":
					mats = VehementModel.build(self, visual, tvis, gvis)
				"enforcer":
					mats = EnforcerModel.build(self, visual, tvis, gvis)
				"ghost":
					mats = GhostModel.build(self, visual, tvis, gvis)
				"relentless_tank":
					mats = RelentlessTankModel.build(self, visual, tvis, gvis)
				"mirage":
					mats = MirageModel.build(self, visual, tvis, gvis)
				"lockdown":
					mats = LockdownModel.build(self, visual, tvis, gvis)
				"scatter":
					mats = ScatterModel.build(self, visual, tvis, gvis)
				"paradox":
					mats = ParadoxModel.build(self, visual, tvis, gvis)
				"demolisher":
					mats = DemolisherModel.build(self, visual, tvis, gvis)
				"titan":
					mats = TitanModel.build(self, visual, tvis, gvis)
				"mimic":
					mats = MimicModel.build(self, visual, tvis, gvis)
				"ram":
					mats = RamModel.build(self, visual, tvis, gvis)
		_body_mat = mats.body
		_trim_mat = mats.trim
		_accent_mat = mats.accent
		_track_mat = mats.get("track")
		_paint_mat = mats.get("paint")
		if _paint_mat != null:
			_paint_color = _paint_mat.albedo_color
	_apply_colors()

	# One draw call per material for each moving part (hull, turret, gun).
	var merged: Array[MeshInstance3D] = []
	var parts: Array[Node3D] = [visual, tvis, gvis]
	parts.append_array(extra_parts)
	for part: Node3D in parts:
		var mine: Array = _visual_meshes.filter(func(m: MeshInstance3D) -> bool: return m.get_parent() == part)
		merged.append_array(MeshUtil.merge_meshes(part, mine, [_paint_mat, _body_mat, _trim_mat, _accent_mat, _track_mat]))
	_visual_meshes = merged
	for mm: Variant in model_meshes: # artist model parts: already one mesh each, kept as they are
		_visual_meshes.append(mm)
	# Small details (decals, tail lights) aren't visible from far away: skip drawing them.
	for mi in merged:
		var m := mi.material_override as BaseMaterial3D
		if m != null and (m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or m == _accent_mat):
			mi.visibility_range_end = 90.0


func _placeholder_hull(s: Vector3, y0: float, y1: float, hz: float, run: float, ym: float) -> void:
	var hull_profile := PackedVector2Array([
		Vector2(-hz, y0), Vector2(-hz, ym), Vector2(-hz + run, y1),
		Vector2(hz, y1), Vector2(hz, y0),
	])
	_add_mesh(visual, MeshUtil.extrude_profile(hull_profile, s.x * 0.96), Vector3.ZERO, _body_mat)
	var tw := 0.55
	var th := y0 + s.y * 0.3
	for side: float in [-1.0, 1.0]:
		var tx := side * (s.x * 0.5 - tw * 0.5)
		_add_box(visual, Vector3(tw, th, s.z * 1.02), Vector3(tx, th * 0.5, 0), _dark_mat)
		_add_box(visual, Vector3(0.05, 0.1, s.z * 0.9), Vector3(side * (s.x * 0.5 + 0.01), th * 0.55, 0), _trim_mat)
		_add_box(visual, Vector3(0.08, 0.06, s.z - run - 0.2), Vector3(side * s.x * 0.47, y1 + 0.02, run * 0.5 + 0.1), _trim_mat)
	for side: float in [-1.0, 1.0]:
		_add_box(visual, Vector3(0.35, 0.12, 0.06), Vector3(side * s.x * 0.3, ym - 0.12, -hz - 0.02), _accent_mat)
	_add_box(visual, Vector3(s.x * 0.5, 0.08, s.z * 0.22), Vector3(0, y1 + 0.03, hz - s.z * 0.15), _dark_mat)
	_add_box(visual, Vector3(s.x * 0.5, 0.15, 0.06), Vector3(0, y1 - 0.2, hz + 0.02), _trim_mat)


func _placeholder_gun(gvis: Node3D, ts: Vector3) -> void:
	_add_box(gvis, Vector3(ts.x * 0.4, ts.y * 0.55, 0.5), Vector3(0, 0, -0.15), _dark_mat) # mantlet
	var barrel := CylinderMesh.new()
	barrel.top_radius = data.barrel_radius
	barrel.bottom_radius = data.barrel_radius * 1.15
	barrel.height = data.barrel_length
	barrel.radial_segments = 10
	barrel.rings = 1
	_add_mesh(gvis, barrel, Vector3(0, 0, -data.barrel_length * 0.5), _dark_mat, Vector3(-PI * 0.5, 0, 0))
	var ring := CylinderMesh.new()
	ring.top_radius = data.barrel_radius * 1.6
	ring.bottom_radius = data.barrel_radius * 1.6
	ring.height = 0.3
	ring.radial_segments = 10
	ring.rings = 1
	_add_mesh(gvis, ring, Vector3(0, 0, -data.barrel_length + 0.15), _trim_mat, Vector3(-PI * 0.5, 0, 0))


func _apply_colors() -> void:
	if _meshy:
		_body_mat.albedo_color = Color(1, 1, 1) # artist texture as painted
	else:
		_body_mat.albedo_color = data.body_color if data.model == "" else Color(0.88, 0.88, 0.88)
	if _paint_mat != null:
		_paint_mat.albedo_color = _paint_color
	_trim_mat.albedo_color = TEAM_COLORS[team]
	_trim_mat.emission_enabled = true
	_trim_mat.emission = TEAM_COLORS[team]
	_accent_mat.emission_enabled = true


## Builds one armor plate per profile edge, plus two side plates shaped like the profile.
## zones[i] = [zone_name, thickness_mm] for the edge from point i to point i+1.
func _armor_from_profile(parent: Node3D, profile: PackedVector2Array, width: float, zones: Array, side_thickness: float, side_name: String) -> void:
	var n := profile.size()
	for i in n:
		var zone_name: String = zones[i][0]
		var thickness: float = zones[i][1]
		if zone_name == "" or thickness <= 0.0:
			continue
		var p := profile[i]
		var q := profile[(i + 1) % n]
		var d := q - p
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, PLATE_T, d.length())
		var mid := (p + q) * 0.5
		_add_plate(parent, zone_name, shape, Vector3(0, mid.y, mid.x), Vector3(-atan2(d.y, d.x), 0, 0), thickness)
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for p in profile:
			pts.append(Vector3(side * (width * 0.5 - PLATE_T * 0.5), p.y, p.x))
			pts.append(Vector3(side * (width * 0.5 + PLATE_T * 0.5), p.y, p.x))
		var cs := ConvexPolygonShape3D.new()
		cs.points = pts
		_add_plate(parent, side_name, cs, Vector3.ZERO, Vector3.ZERO, side_thickness)


func _add_plate(parent: Node3D, zone_name: String, shape: Shape3D, pos: Vector3, rot: Vector3, thickness: float) -> void:
	var a := ArmorZone.new()
	a.name = "Armor_" + zone_name
	a.zone_name = zone_name
	a.thickness = thickness
	a.tank = self
	a.collision_layer = LAYER_ARMOR
	a.collision_mask = 0
	a.monitoring = false
	a.position = pos
	a.rotation = rot
	var c := CollisionShape3D.new()
	c.shape = shape
	a.add_child(c)
	parent.add_child(a)
	armor_rids.append(a.get_rid())
	armor_zones.append(a)


## Public so model builders (scripts/tank/models/) can add parts that get merged and
## hidden/ghosted with the rest of the tank.
func add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return _add_box(parent, size, pos, mat)


func add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return _add_mesh(parent, mesh, pos, mat, rot)


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, pos, mat)


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	_visual_meshes.append(mi)
	return mi


## Name for the kill feed and name tags.
func tag() -> String:
	return username if username != "" else String(name)
