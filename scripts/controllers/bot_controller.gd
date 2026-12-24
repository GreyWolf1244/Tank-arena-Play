class_name BotController
extends Node
## AI driver. Fills the same TankIntent the player's controller does, so bots obey the same
## tank rules (turret lag, aim time, bloom, armor). States:
##   CAPTURE  drive to the center zone and hold it
##   ROAM     flank down a side lane, then head for the zone
##   SUPPORT  shadow a teammate a little behind them
##   FIGHT    engaged with an enemy (Daniel, 2026-12-05: fight like a player, never park):
##            PEEK    roll out from cover to the firing spot, shoot, then duck back
##            HIDE    reloading or outnumbered: back into the nearest spot the enemy can't see
##            STRAFE  quick-firing guns: keep sliding sideways at fighting range
##            PUSH    finish a weak enemy, or drive into a zone we don't own while shooting
##   RETREAT  low HP: break line of sight into cover, wait, then rejoin

enum State { CAPTURE, ROAM, SUPPORT, FIGHT, RETREAT }
const STATE_NAMES := ["CAPTURE", "ROAM", "SUPPORT", "FIGHT", "RETREAT"]
enum Tactic { PEEK, HIDE, STRAFE, PUSH }
const TACTIC_NAMES := ["PEEK", "HIDE", "STRAFE", "PUSH"]
const FOE_MEMORY := 6.0 ## seconds a bot keeps fighting an enemy it has lost sight of

const VIEW_RANGE := 190.0
const RETREAT_HP := 0.3
const WAYPOINT_REACHED := 3.5

var tank: Tank
var arena: Arena
var game: MatchState
var personality := "capture" ## capture, flank, support
var skill := 1.0 ## 1 = normal; lower aims tighter

var state := State.CAPTURE
var target: Tank = null

var _rng := RandomNumberGenerator.new()
var _path := PackedVector3Array()
var _path_i := 0
var _goal := Vector3.INF
var _think := 0.0
var _repath := 0.0
var _last_seen := Vector3.INF
var _last_seen_t := 0.0
var _aim_error := Vector3.ZERO
var _aim_error_t := 0.0
var _stuck_t := 0.0
var _reverse_t := 0.0
var _reverse_steer := 0.0
var _flank_done := false
var _retreat_t := 0.0
var _hold_dir := Vector3.ZERO
var _preferred_range := 50.0
var _angle_offset := 0.0
var _react_t := 0.0 ## delay before the first shot at a newly spotted target
var foe: Tank = null ## the enemy we're fighting, kept a while after it drops out of sight
var _foe_t := 0.0
var tactic := Tactic.STRAFE
var _tactic_t := 0.0 ## time in the current tactic
var _cover := Vector3.INF
var _peek := Vector3.INF ## where we last had a clear shot
var _strafe_dir := 1.0
var _strafe_block := 0.0 ## seconds a strafe has been pushing against something
var _strafe_t := 0.0
var _aggression := 1.0 ## > 1 pushes more, < 1 plays cover more
var _zone_wander := Vector3.INF
var _zone_wander_t := 0.0
var _shots_this_peek := 0
var _shuffle_dir := 1.0 ## in cover: rolling forward (1) or back (-1)
var _shuffle_t := 0.0
var _settle_t := 0.0 ## PEEK: how long we've been all but stopped while settling the aim
var _backoff_t := 0.0 ## PEEK: backing off whatever stopped us
var _reverse_dir := -1.0 ## unstick manoeuvre: -1 backs up, +1 drives forward
var _wd_pos := Vector3.INF ## park watchdog: where we were at the start of the window
var _wd_t := 0.0
var _wd_flip := 1.0
## A cloaked enemy Ghost vanished in front of us: keep firing at where it was for this long
## (Hark's pick), then forget it.
const BLIND_FIRE := 1.2
var _blind_t := 0.0
var _blind_at := Vector3.INF
var _flank_goal := Vector3.INF ## Ghost: where we're sneaking to under the cloak
var _roam := Vector3.INF ## this life's route spot (high ground or a tunnel; Arena.hotspots)
var _reveal_ok := false ## Ghost: cloaked and in place behind a target: fire (and decloak)
## Driving a Mirage hologram (personality "holo", Hark's picks): nothing to lose, so it never
## retreats or hides; it fake-pushes first (MirageHologram.push_point, fanned out to its own
## side), then fights like a light tank that only pushes and strafes.
var _holo: MirageHologram
## Lockdown locked in place: seconds without a living enemy to aim at (3 s = cancel).
var _ld_lost_t := 0.0

# Lanes (2026-12-24, Daniel: bots fought almost only in the centre; real players spread over
# both flanks as much). Each bot gets a lane from Arena.lanes() when the match starts (team of
# 5: about 2 left / 1 centre / 2 right; lights, flankers and snipers take the flanks, heavies the
# centre), advances along it, keeps to it through mid-range fights and falls back to its
# teammates when outnumbered there. Flankers often take a tunnel way in ("via").
const LANE_BAND := 42.0 ## half width (m) of the strip a bot keeps to on its lane
const LANE_SHARE := {"left": 0.4, "centre": 0.2, "right": 0.4}
var lane := "" ## "left" / "centre" / "right" (blue frame), "" = none (holograms, old maps)
var _lane_x := 0.0 ## world x of the lane's line
var _lane_kind := "centre"
var _via := PackedVector3Array() ## this life's tunnel way in (world), driven in order
var _via_i := 0
var _via_hold := PackedFloat32Array() ## seconds to hold each via point (a tunnel post), 0 = drive on
var _post_t := 0.0 ## holding a tunnel post: time left
var _post := Vector3.INF
var _lane_push := 0.0 ## how far past the enemies' depth the lane sweep has pushed
var _rot_ok := true ## this life may rotate in (rolled at respawn)
var _rotated := false ## this life: left an empty flank for the centre fight (through a tunnel)
const LOCK_MIN_RANGE := 20.0


func _ready() -> void:
	_rng.randomize()
	_holo = tank as MirageHologram
	match tank.data.role.to_lower():
		"sniper":
			_preferred_range = 85.0
		"heavy", "heavy modern", "superheavy":
			_preferred_range = 30.0
			_angle_offset = deg_to_rad(25.0) # angle the hull to bounce shots
		"brawler":
			_preferred_range = 18.0
		"heavy/ramming":
			_preferred_range = 24.0 # Ram: close in, the Power Play does the rest (Hark's pick)
			_angle_offset = deg_to_rad(15.0)
		"light":
			_preferred_range = 38.0
		"flanker":
			_preferred_range = 36.0
		"striker", "assault/adaptive":
			_preferred_range = 34.0
			_angle_offset = deg_to_rad(20.0)
		"support":
			_preferred_range = 55.0
		"support/sniper":
			_preferred_range = 80.0
		"suppressor":
			_preferred_range = 26.0 # shotgun: full damage inside 35 m (Hark's pick)
			_angle_offset = deg_to_rad(20.0)
		"medium/temporal":
			_preferred_range = 42.0 # Paradox: a medium gun fight (Hark's pick)
		_:
			_preferred_range = 45.0
	_angle_offset *= 1.0 if _rng.randf() < 0.5 else -1.0
	_aggression = _rng.randf_range(0.8, 1.3) * (1.15 if personality == "capture" else 1.0)
	_strafe_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	Events.shot_fired.connect(func(t): if t == tank: _shots_this_peek += 1)
	tank.respawned.connect(_on_respawned)


func _on_respawned() -> void:
	_rotated = false
	_rot_ok = _rng.randf() < 0.7
	_plan_via()
	_lane_push = 0.0
	_flank_done = false
	_roam = Vector3.INF
	_retreat_t = 0.0
	_path = PackedVector3Array()
	_goal = Vector3.INF
	target = null
	foe = null
	_cover = Vector3.INF
	tactic = Tactic.STRAFE
	state = State.CAPTURE


## Fresh plan for a match start (MatchReset): forget the cinematic's fight and watchdogs.
func reset_plan() -> void:
	_on_respawned()
	_last_seen = Vector3.INF
	_stuck_t = 0.0
	_reverse_t = 0.0
	_peek = Vector3.INF
	_zone_wander = Vector3.INF
	_wd_pos = Vector3.INF
	_wd_t = 0.0
	_react_t = 0.0
	_foe_t = 0.0
	_blind_t = 0.0
	_blind_at = Vector3.INF
	_flank_goal = Vector3.INF
	_settle_t = 0.0
	_backoff_t = 0.0
	tank.intent.clear()


func _physics_process(delta: float) -> void:
	var it := tank.intent
	if not tank.alive:
		it.clear()
		return
	_park_watchdog(delta)
	_think -= delta
	_repath -= delta
	_foe_t -= delta
	_blind_t -= delta
	_tactic_t += delta
	if _think <= 0.0:
		_think = _rng.randf_range(0.3, 0.55)
		_decide()
	_move(delta)
	_aim_and_fire(delta)
	it.zoom = state == State.FIGHT and absf(tank.current_speed) < 0.6
	it.ability = tank.kit != null and tank.kit.is_ready() and _want_ability()
	if tank.kit != null and tank.kit.id == "lockdown":
		_lockdown_tick(delta)
	if tank.kit != null and tank.kit.id == "paradox":
		_paradox_tick(delta)


const RAM_BOT_RANGE := 60.0 ## Ram: boost at an enemy this close...
const RAM_BOT_CONE := 0.6 ## ...within this many radians of the hull's nose
var _ram_target: Tank ## Ram: who the boost is aimed at (untyped checks: it may be freed)
var ram_charges := 0 ## Ram: boosts this bot started (bot_sim stats)


## Ram: the nearest live, visible enemy within `rng` m and `cone` rad of the nose, in clear view.
func _ram_pick(rng: float, cone: float) -> Tank:
	var best: Tank = null
	var bd := rng
	var eye := tank.get_sight_position()
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == null or t == tank or not t.alive or t.team == tank.team or t.is_hidden_from(tank.team):
			continue
		var d := tank.global_position.distance_to(t.global_position)
		if d > bd or absf(_angle_to(t.global_position)) > cone:
			continue
		if not _has_los(eye, t.get_center()) or not _lane_clear(t):
			continue
		best = t
		bd = d
	return best


## Ram: a hull-wide driving lane to `t` with no wall or cover in it (two low rays from the
## hull's edges; tanks don't count).
func _lane_clear(t: Tank) -> bool:
	var ss := tank.get_world_3d().direct_space_state
	var right := tank.global_basis.x
	right.y = 0.0
	right = right.normalized() * (tank.data.hull_size.x * 0.45)
	for sd: float in [-1.0, 0.0, 1.0]:
		for h: float in [0.4, 1.0]:
			var a := tank.global_position + right * sd + Vector3(0, h, 0)
			var b := t.global_position + right * sd + Vector3(0, h, 0)
			var q := PhysicsRayQueryParameters3D.create(a, b, Tank.LAYER_WORLD)
			if not ss.intersect_ray(q).is_empty():
				return false
	return true


var _ram_stuck := 0.0
var _ram_cd := 0.0 ## Ram: no new boost target for a moment after dropping one


## Ram during Coming through: full throttle at the target (or whoever else is close ahead),
## steering into it. Never parks: with nobody to hit it keeps its normal plan, at boost speed.
func _ram_run(_delta: float) -> bool:
	if tank.kit == null or tank.kit.id != "ram" or not tank.kit.ram_boosting():
		_ram_target = null
		return false
	_ram_cd = maxf(_ram_cd - _delta, 0.0)
	var t = _ram_target
	if (t == null or not is_instance_valid(t) or not t.alive) and _ram_cd <= 0.0:
		_ram_target = _ram_pick(80.0, 1.2)
		t = _ram_target
	if t == null:
		return false
	# Blocked (the lane closed, or wedged on something): drop it and drive the normal plan.
	_ram_stuck = _ram_stuck + _delta if absf(tank.current_speed) < 3.0 else 0.0
	if _ram_stuck > 0.5 or not _lane_clear(t):
		_ram_target = null
		_ram_stuck = 0.0
		_ram_cd = 1.5
		return false
	var it := tank.intent
	var ang := _angle_to(t.global_position)
	it.steer = clampf(-ang / 0.35, -1.0, 1.0)
	it.throttle = 1.0 if absf(ang) < 1.2 else 0.5
	return true


var _rw_press_cd := 0.0
var paradox_rewinds := 0 ## rewinds this bot chose (bot_sim stats)


## Paradox with a timestamp set (Hark's picks): rewind (one fresh press) when it has got badly
## hurt since the stamp (HP under 40% and the stamp would give back at least 25% of max HP), or
## in the last second of the window when the stamp gives back at least 15% (the residue still
## goes off where it was). Otherwise the timestamp just runs out.
func _paradox_tick(delta: float) -> void:
	var k := tank.kit
	_rw_press_cd = maxf(_rw_press_cd - delta, 0.0)
	if k.rw_left <= 0.0 or k.rw_stamp.is_empty() or _rw_press_cd > 0.0:
		return
	if AbilityKit.REWIND_WINDOW - k.rw_left < AbilityKit.REWIND_MIN + 0.1:
		return
	var mx := float(tank.data.max_hp)
	var gain := float(int(k.rw_stamp.hp) - tank.hp) / mx
	var hp_frac := float(tank.hp) / mx
	if (hp_frac < 0.4 and gain >= 0.25) or (k.rw_left < 1.0 and gain >= 0.15):
		tank.intent.ability = true # this frame only: a fresh press
		_rw_press_cd = 0.5
		paradox_rewinds += 1


## Lockdown on its legs (Hark's picks): sit still, aim at the enemy it's fighting (seen or
## remembered, through cover: the pierce round goes through walls), fire as soon as the gun is
## on it; give up (a fresh ability press retracts) after 3 s with nobody to aim at.
func _lockdown_tick(delta: float) -> void:
	var k := tank.kit
	var it := tank.intent
	if not k.is_stabilized():
		_ld_lost_t = 0.0
		return
	it.throttle = 0.0
	it.steer = 0.0
	if k.ld_state != AbilityKit.LD_LOCKED:
		it.fire = false
		return
	var aim_at: Tank = null
	if target != null and target.alive:
		aim_at = target
	elif foe != null and is_instance_valid(foe) and foe.alive and not foe.is_hidden_from(tank.team):
		aim_at = foe
	if aim_at == null:
		_ld_lost_t += delta
		it.fire = false
		if _ld_lost_t >= 3.0:
			it.ability = true
			_ld_lost_t = 0.0
		return
	_ld_lost_t = 0.0
	var from := tank.get_muzzle_position()
	var tp := aim_at.get_center()
	var flight := from.distance_to(tp) / maxf(tank.data.shell_speed * AbilityKit.PIERCE_SPEED, 1.0)
	var aim := tp + aim_at.velocity * flight + Vector3(0, 0.2, 0)
	it.aim_point = aim
	it.has_aim = true
	var off := tank.get_gun_direction().angle_to(aim - from)
	it.fire = tank.reload_left <= 0.0 and off < 0.012 and tank.dispersion < deg_to_rad(tank.data.base_dispersion) * 2.0


# ---------------------------------------------------------------- decisions

func _decide() -> void:
	if lane == "" and _holo == null and arena != null and not arena.lanes().is_empty():
		_assign_lane()
	# A Ghost we were fighting just cloaked: it's gone. Shoot where it was for a moment, then
	# lose it (no tracking an invisible tank through memory).
	for t in [target, foe]:
		if t != null and is_instance_valid(t) and t.is_hidden_from(tank.team):
			if _blind_t <= 0.0 and t.global_position.distance_to(tank.global_position) < VIEW_RANGE:
				_blind_t = BLIND_FIRE
				_blind_at = (_last_seen if _last_seen != Vector3.INF else t.global_position) + Vector3(0, 1.0, 0)
			if foe == t:
				foe = null
			target = null
			_last_seen = Vector3.INF
	var prev := target
	target = _pick_target()
	if target != null and target != prev and target != foe:
		_react_t = _rng.randf_range(0.45, 1.0)
	if target != null:
		_last_seen = target.global_position
		_last_seen_t = 4.0
		if foe != target:
			foe = target
			_cover = Vector3.INF
		_foe_t = FOE_MEMORY
		_peek = tank.global_position
	elif foe != null and (not foe.alive or _foe_t <= 0.0):
		foe = null
	var hp_frac := float(tank.hp) / float(tank.data.max_hp)
	if _holo == null and hp_frac < RETREAT_HP and _retreat_t < 10.0 and (foe != null or state == State.RETREAT):
		if state != State.RETREAT:
			_cover = Vector3.INF
		state = State.RETREAT
	elif foe != null and not _far_route() and not _off_lane_foe() and _post_t <= 0.0:
		state = State.FIGHT
		_pick_tactic(hp_frac)
	else:
		match personality:
			"flank":
				state = State.CAPTURE if _flank_done else State.ROAM
			"support":
				state = State.SUPPORT if _support_buddy() != null else State.CAPTURE
			_:
				# Most lives start by taking a route over the high ground or through a tunnel
				# (the 2026-12-23 map), then head for the zone / the hunt.
				state = State.CAPTURE if _flank_done else State.ROAM


func _pick_target() -> Tank:
	var best: Tank = null
	var best_score := INF
	var eye := tank.get_sight_position()
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == tank or not t.alive or t.team == tank.team or t.is_hidden_from(tank.team):
			continue
		var d := eye.distance_to(t.get_center())
		if d > VIEW_RANGE:
			continue
		if not _has_los(eye, t.get_center() + Vector3(0, 0.4, 0)):
			continue
		# Prefer close, damaged targets; stick with the current one.
		var s := d * (0.6 + 0.4 * float(t.hp) / float(t.data.max_hp))
		if t == target:
			s *= 0.6
		if lane != "" and game != null and game.is_tdm() and absf(t.global_position.x - _lane_x) > LANE_BAND + 10.0:
			s *= 2.4 if _lane_kind == "flank" else 1.6 # eyes on its own lane first
		if s < best_score:
			best_score = s
			best = t
	return best


## How to fight right now. Re-checked every think tick; a few tactics hold for a minimum time
## so the bot doesn't dither.
func _pick_tactic(hp_frac: float) -> void:
	var prev := tactic
	if _holo != null:
		# Fake push: close in on them, then circle at fighting range.
		var d := tank.global_position.distance_to(foe.global_position)
		tactic = Tactic.PUSH if d > _preferred_range * 1.1 else Tactic.STRAFE
		if tactic != prev:
			_tactic_t = 0.0
		return
	var mag := tank.data.magazine_size > 1
	var long_reload := tank.clip_reloading or (not mag and tank.reload_left > 0.9)
	var ready_soon := not tank.clip_reloading and tank.reload_left < 0.5
	var seen := _visible_enemies()
	var foe_frac := float(foe.hp) / float(foe.data.max_hp)
	var zone_push := false
	if game != null and not game.is_tdm():
		var in_zone := game.is_in_zone(tank.global_position)
		var dz := _flat(tank.global_position).length()
		# The zone matters more than any one duel: if we don't own it, get in and fight there.
		zone_push = not in_zone and dz < 90.0 and game.zone_owner != tank.team and _aggression * hp_frac > 0.45
	if zone_push:
		tactic = Tactic.PUSH
	elif foe_frac < 0.3 * _aggression or (seen <= 1 and hp_frac > 0.7 and foe_frac < 0.55 and _aggression > 1.05):
		tactic = Tactic.PUSH # smell blood
	elif long_reload and (hp_frac < 0.9 or seen >= 2):
		tactic = Tactic.HIDE
	elif mag and not tank.clip_reloading:
		tactic = Tactic.STRAFE # quick-firing guns keep moving and keep shooting
	elif tactic == Tactic.HIDE and (ready_soon or _tactic_t > 5.0):
		tactic = Tactic.PEEK
	elif tactic == Tactic.PEEK and _shots_this_peek > 0 and tank.reload_left > 0.5:
		tactic = Tactic.HIDE # shot fired: duck back
	elif tactic != Tactic.HIDE and tactic != Tactic.PEEK:
		tactic = Tactic.STRAFE if seen >= 2 or _rng.randf() < 0.35 else Tactic.PEEK
	if tactic != prev:
		_tactic_t = 0.0
		if tactic == Tactic.HIDE:
			_cover = Vector3.INF
		if tactic == Tactic.PEEK:
			_shots_this_peek = 0


func _visible_enemies() -> int:
	var n := 0
	var eye := tank.get_sight_position()
	for e in get_tree().get_nodes_in_group("tanks"):
		var t := e as Tank
		if t.alive and t.team != tank.team and not t.is_hidden_from(tank.team) and eye.distance_to(t.get_center()) < 120.0 and _has_los(eye, t.get_center() + Vector3(0, 0.4, 0)):
			n += 1
	return n


## A nearby spot the enemy can't see (walls, decks, containers), preferring close spots that
## don't walk toward the enemy. Falls back to INF when there's nothing within reach.
func _find_cover(from_p: Vector3, min_r := 7.0, max_r := 22.0) -> Vector3:
	var me := tank.global_position
	var foe_eye := from_p + Vector3(0, 1.6, 0)
	var best := Vector3.INF
	var best_s := INF
	var away := (me - _flat(from_p)).normalized()
	var base_a := _rng.randf() * TAU
	for ri in 3:
		var r := lerpf(min_r, max_r, ri / 2.0)
		for k in 10:
			var a := base_a + k * TAU / 10.0
			var c := me + Vector3(cos(a), 0, sin(a)) * r
			if absf(c.x) > (arena.field_size if arena != null else Arena.DEFAULT_SIZE) * 0.5 - 6.0 or absf(c.z) > (arena.field_size if arena != null else Arena.DEFAULT_SIZE) * 0.5 - 6.0:
				continue
			if not arena.is_walkable(c):
				continue
			if _has_los(foe_eye, c + Vector3(0, 1.4, 0)):
				continue
			var toward := Vector3(cos(a), 0, sin(a)).dot(away)
			var sc := r * (1.4 - 0.6 * toward)
			if game != null and not game.is_tdm():
				sc += c.length() * 0.15 # stay near the zone
			if sc < best_s:
				best_s = sc
				best = c
	# A tunnel mouth near by is good cover on a flank: inside, a few metres back from the mouth
	# on the threat's side, unless a teammate already holds it (no stacking up in tunnels).
	if arena != null and lane != "":
		for tn in arena.tunnels():
			var tc: Vector3 = tn[0]
			if _flat(me).distance_to(tc) > max_r + 26.0:
				continue
			for sgn: float in [1.0, -1.0]:
				var c := tc + Vector3(sgn * (float(tn[1]) - 4.0), 0, _rng.randf_range(-1.0, 1.0) * float(tn[2]) * 0.6)
				if _ally_near(c, 9.0) or _has_los(foe_eye, c + Vector3(0, 1.4, 0)):
					continue
				var sc2 := _flat(me).distance_to(c) * (0.75 if _lane_kind == "flank" else 1.1)
				if sc2 < best_s:
					best_s = sc2
					best = c
	return best


## TDM flanker: the enemy it's shooting is off in another lane and not close. It keeps driving
## its own lane (shooting on the move) instead of turning the fight toward the centre.
func _off_lane_foe() -> bool:
	if lane == "" or _lane_kind != "flank" or foe == null or game == null or not game.is_tdm():
		return false
	if absf(foe.global_position.x - _lane_x) < LANE_BAND + 12.0:
		return false
	return tank.global_position.distance_to(foe.global_position) > maxf(_preferred_range * 1.1, 45.0)


func _ally_near(p: Vector3, r: float) -> bool:
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t != tank and t.alive and t.team == tank.team and _flat(t.global_position).distance_to(_flat(p)) < r:
			return true
	return false


## Picks this bot's lane: its role's lane if the team still has room there, else the emptiest.
## Shares per team of five (LANE_SHARE): about 2 left / 1 centre / 2 right; a human teammate
## counts as centre.
func _assign_lane() -> void:
	var lanes: Array = arena.lanes()
	var counts := {}
	var team_n := 0
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.team != tank.team or t is MirageHologram:
			continue
		team_n += 1
		var b := t.get_node_or_null("Bot") as BotController
		if b == null:
			counts["centre"] = int(counts.get("centre", 0)) + 1
		elif b != self and b.lane != "":
			counts[b.lane] = int(counts.get(b.lane, 0)) + 1
	var role := tank.data.role.to_lower()
	var want := ""
	if role.contains("heavy") or role.contains("assault") or role.contains("striker"):
		want = "centre"
	elif role.contains("light") or role.contains("flank") or role.contains("sniper") or role.contains("brawler"):
		want = "left" if _rng.randf() < 0.5 else "right"
	var best := ""
	var best_room := -INF
	for l in lanes:
		var nm: String = l.name
		var share := float(l.get("share", LANE_SHARE.get(nm, 1.0 / lanes.size()))) # a map may set its own
		var room := share * maxi(team_n, 5) - float(counts.get(nm, 0))
		if nm == want and room >= 0.5:
			best = nm
			break
		room += _rng.randf() * 0.1
		if room > best_room:
			best_room = room
			best = nm
	_set_lane(best)


func _set_lane(nm: String) -> void:
	var own := 1.0 if tank.team == 0 else -1.0
	for l in arena.lanes():
		if l.name == nm:
			lane = nm
			_lane_x = float(l.x) * (1.0 if arena.mirror_sym else own)
			_lane_kind = String(l.kind)
	_plan_via()


## This life's way in: a flanker often takes one of its lane's tunnel routes (lights and
## flankers more often), everyone else drives straight.
func _plan_via() -> void:
	_via = PackedVector3Array()
	_via_hold = PackedFloat32Array()
	_via_i = 0
	_post_t = 0.0
	if lane == "" or arena == null or _holo != null:
		return
	var own := 1.0 if tank.team == 0 else -1.0
	for l in arena.lanes():
		if l.name != lane or not l.has("via"):
			continue
		var role := tank.data.role.to_lower()
		var p := 0.92 if role.contains("light") or role.contains("flank") else 0.8
		if role.contains("sniper") or _rng.randf() > p:
			return
		var routes: Array = l.via
		var r: Array = routes[_rng.randi() % routes.size()]
		for q in r:
			var v: Vector3 = q[0] if q is Array else q
			_via.append(arena.frame_point(v, tank.team)) # keeps its height (decks, the ice)
			_via_hold.append(float(q[1]) if q is Array else 0.0)


## Flanker whose lane is empty while the fight is in the centre: rotate in through the nearest
## tunnel that crosses from its flank to the centre (Arena.tunnels: the skyway tunnels on the
## stadium), the way players swing over. Once per life; then it hunts like a centre tank.
func _rotate_in(enemy: Vector3) -> bool:
	if _lane_kind != "flank" or arena == null or absf(enemy.x - _lane_x) < LANE_BAND + 15.0:
		return false
	var me := _flat(tank.global_position)
	var best: Array = []
	var best_d := INF
	for tn in arena.tunnels():
		var c: Vector3 = tn[0]
		# A tunnel between this flank and the centre: on our side, inward of the lane.
		if signf(c.x) != signf(_lane_x) or absf(c.x) >= absf(_lane_x):
			continue
		var d := me.distance_to(c)
		if d < best_d and d < 110.0:
			best_d = d
			best = tn
	_rotated = true
	if best.is_empty():
		return false
	var c2: Vector3 = best[0]
	var hx: float = best[1]
	var sx := signf(c2.x)
	_via = PackedVector3Array([c2 + Vector3(sx * (hx + 12.0), 0, 0), c2, c2 - Vector3(sx * (hx + 9.0), 0, 0)])
	_via_hold = PackedFloat32Array([0.0, 10.0, 0.0])
	_via_i = 0
	return true


## Zone Control: a flanker heading for the zone comes in through the tunnel on its side
## (the skyway tunnels open onto the hub). Called when its route is done.
func _zone_via() -> void:
	if lane == "" or _lane_kind != "flank" or arena == null or _rng.randf() > 0.6:
		return
	for tn in arena.tunnels():
		var c: Vector3 = tn[0]
		if signf(c.x) == signf(_lane_x) and absf(c.x) < absf(_lane_x) and absf(c.z) < 30.0:
			var sx := signf(c.x)
			var hx: float = tn[1]
			_via = PackedVector3Array([c + Vector3(sx * (hx + 14.0), 0, 0), c, c - Vector3(sx * (hx + 6.0), 0, 0)])
			_via_hold = PackedFloat32Array([0.0, 5.0, 0.0])
			_via_i = 0
			return


## Drives the tunnel way in, point by point (skipping points already behind). False when done.
func _via_run() -> bool:
	if _via_i >= _via.size() or _holo != null:
		return false
	var me := _flat(tank.global_position)
	if _post_t > 0.0:
		# Holding a tunnel post: nose toward the threat (or out of the nearer mouth), rolling a
		# few metres to and fro inside (never parked). Hurt badly: give it up.
		var dt := get_physics_process_delta_time()
		_post_t -= dt
		var threat := foe.global_position if foe != null and foe.alive else (_last_seen if _last_seen != Vector3.INF else Vector3(0, 0, 0))
		_cover = _post
		_shuffle(threat, dt, _angle_offset)
		if _post_t <= 0.0 or float(tank.hp) < float(tank.data.max_hp) * 0.4:
			_post_t = 0.0
			_via_i += 1
		return true
	if me.distance_to(_flat(_via[_via_i])) < 7.0:
		var hold := _via_hold[_via_i] if _via_i < _via_hold.size() else 0.0
		if hold > 0.0 and not _ally_near(_flat(_via[_via_i]), 9.0):
			_post = me
			_post_t = hold
			return _via_run()
		_via_i += 1
		return _via_run()
	if _via_i == 0 and _via.size() > 1 and me.distance_to(_flat(_via[1])) < me.distance_to(_flat(_via[0])) * 0.6:
		_via_i = 1 # already past the first point
	_go(_via[_via_i], 1.0)
	return true


## Team deathmatch on a lane: at the nearest enemy on this lane (kept inside the lane's strip);
## with none there, down the lane to the enemies' depth and on past it; back to the nearest
## teammate when the lane is lost (2+ more enemies than friends near).
func _lane_hunt() -> Vector3:
	var me := tank.global_position
	var own := 1.0 if tank.team == 0 else -1.0
	var best := Vector3.INF
	var best_d := INF
	var near_any := Vector3.INF
	var near_any_d := INF
	var foes := 0
	var friends := 0
	var mate := Vector3.INF
	var mate_d := INF
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t == tank:
			continue
		var p := t.global_position
		var d := p.distance_to(me)
		if t.team == tank.team:
			if t is MirageHologram:
				continue
			if d < 60.0 and absf(p.x - _lane_x) < LANE_BAND + 10.0:
				friends += 1
			if d < mate_d and (p.z - me.z) * own > -5.0:
				mate_d = d
				mate = p
			continue
		if t.is_hidden_from(tank.team):
			continue
		if d < near_any_d:
			near_any_d = d
			near_any = p
		if absf(p.x - _lane_x) < LANE_BAND + 15.0:
			if d < 90.0:
				foes += 1
			if d < best_d:
				best_d = d
				best = p
	if _rotated:
		return _hunt_spot()
	if best_d > 100.0 and near_any != Vector3.INF and _rot_ok and _rotate_in(near_any):
		return _via[_via_i] if _via_i < _via.size() else near_any
	if foes >= friends + 3 and mate != Vector3.INF and mate_d > 25.0 and mate_d < 140.0:
		return mate # outnumbered on the lane: regroup on a teammate (behind us)
	if best != Vector3.INF:
		_lane_push = 0.0
		return Vector3(clampf(best.x, _lane_x - LANE_BAND, _lane_x + LANE_BAND), 0, best.z)
	var lim := _hz() * 0.85
	var z := near_any.z if near_any != Vector3.INF else 0.0
	z -= own * _lane_push
	if absf(me.z - z) < 14.0 and absf(me.x - _lane_x) < LANE_BAND:
		_lane_push += 30.0 # the lane is empty here: sweep on down it
	if _lane_push > lim * 2.2:
		_lane_push = 0.0
		return _hunt_spot() # swept the whole lane: go find someone
	return Vector3(_lane_x, 0, clampf(z, -lim, lim))


func _has_los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD)
	return tank.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _support_buddy() -> Tank:
	var best: Tank = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == tank or not t.alive or t.team != tank.team or t is MirageHologram:
			continue
		var d := tank.global_position.distance_to(t.global_position)
		if d < best_d:
			best_d = d
			best = t
	return best


func _hz() -> float:
	return arena.home_z if arena != null else 146.0


func _home() -> Vector3:
	return Vector3(0, 0, _hz() if tank.team == 0 else -_hz())


func _enemy_home() -> Vector3:
	return Vector3(0, 0, -_hz() if tank.team == 0 else _hz())


# ---------------------------------------------------------------- movement

func _move(delta: float) -> void:
	var it := tank.intent
	if tank.kit != null and tank.kit.is_stabilized():
		it.throttle = 0.0 # Lockdown on its legs: held in place on purpose
		it.steer = 0.0
		_reverse_t = 0.0
		return
	if _reverse_t > 0.0:
		_reverse_t -= delta
		it.throttle = _reverse_dir
		it.steer = _reverse_steer
		if _reverse_t <= 0.0:
			_repath = 0.0
		return
	if _ram_run(delta):
		return
	if _heal_run(delta):
		return
	if _cloak_run(delta):
		return
	if _holo != null and state != State.FIGHT and _holo.push_point != Vector3.INF:
		# Fake push: out to its own side and forward first, then the usual plan.
		if _flat(tank.global_position).distance_to(_holo.push_point) < 8.0:
			_holo.push_point = Vector3.INF
		else:
			_go(_holo.push_point, 1.0)
			_check_stuck(delta)
			return
	match state:
		State.CAPTURE:
			if game != null and game.is_tdm():
				# No zone: go hunting along this bot's lane (or the nearest enemy).
				if _via_run():
					return
				_go(_lane_hunt() if lane != "" else _hunt_spot(), 1.0)
				_check_stuck(delta)
				return
			if _via_run():
				return
			var zp := _zone_spot()
			if game != null and game.is_in_zone(tank.global_position):
				# Don't park in the zone: keep sliding between spots inside it.
				_zone_wander_t -= delta
				if _zone_wander == Vector3.INF or _zone_wander_t <= 0.0 or _flat(tank.global_position).distance_to(_zone_wander) < 3.0:
					var a := _rng.randf() * TAU
					_zone_wander = Vector3(cos(a), 0, sin(a)) * (arena.zone_radius if arena != null else 14.0) * _rng.randf_range(0.2, 0.75)
					_zone_wander_t = _rng.randf_range(2.5, 4.5)
				_steer_to(_zone_wander, 0.55)
			else:
				_go(zp, 1.0)
		State.ROAM:
			if _via_run():
				return
			var spot := _roam_spot()
			if spot == Vector3.INF or tank.global_position.distance_to(spot) < 9.0:
				_flank_done = true
				if game != null and not game.is_tdm():
					_zone_via()
			else:
				_go(spot, 1.0)
		State.SUPPORT:
			var buddy := _support_buddy()
			if buddy == null:
				_hold(_enemy_home())
			else:
				var back := (_home() - buddy.global_position).normalized()
				var spot := buddy.global_position + back * 14.0
				if tank.global_position.distance_to(spot) < 6.0:
					_hold(buddy.global_position - back * 40.0)
				else:
					_go(spot, 0.9)
		State.FIGHT:
			_fight_move()
		State.RETREAT:
			_retreat_t += delta
			# Break line of sight into cover; head home only if there's none near.
			var threat := foe.global_position if foe != null and foe.alive else _last_seen
			if _cover == Vector3.INF and threat != Vector3.INF:
				_cover = _find_cover(threat, 10.0, 30.0)
			if _cover != Vector3.INF and _flat(tank.global_position).distance_to(_cover) > 5.0:
				_go(_cover, 1.0)
			elif _cover != Vector3.INF:
				# In cover: face the threat and shuffle back and forth instead of parking.
				_shuffle(threat if threat != Vector3.INF else _enemy_home(), delta)
			else:
				_go(_home(), 1.0)
	_check_stuck(delta)


func _fight_move() -> void:
	if foe == null:
		return
	var fp := foe.global_position
	var d := tank.global_position.distance_to(fp)
	match tactic:
		Tactic.PUSH:
			var goal := fp
			if game != null and not game.is_tdm() and not game.is_in_zone(tank.global_position):
				goal = _zone_spot()
			elif lane != "" and _lane_kind == "flank" and d > _preferred_range * 0.7:
				# Mid-range: close in without leaving the lane (the fight stays on the flank).
				goal = Vector3(clampf(fp.x, _lane_x - LANE_BAND, _lane_x + LANE_BAND), 0, fp.z)
			if d < _preferred_range * 0.4 and goal == fp:
				_strafe(fp, d) # close enough: circle them instead of ramming
			else:
				_go(goal, 1.0)
		Tactic.HIDE:
			if _cover == Vector3.INF:
				_cover = _find_cover(fp)
			if _cover == Vector3.INF:
				_strafe(fp, d) # nowhere to hide: at least be hard to hit
			elif _flat(tank.global_position).distance_to(_cover) > 5.0:
				_go(_cover, 1.0)
			else:
				# Nose toward them, shuffling a few metres to and fro (never parked), ready to
				# roll out. Matters most for slow-firing guns (Vehement's 8 s reload).
				_shuffle(fp, get_physics_process_delta_time(), _angle_offset)
		Tactic.PEEK:
			var spot := _peek if _peek != Vector3.INF else fp
			var dt := get_physics_process_delta_time()
			_settle_t = _settle_t + dt if absf(tank.current_speed) < 0.5 else 0.0
			if _settle_t >= 2.5:
				_settle_t = 0.0
				_backoff_t = 1.3
			if _backoff_t > 0.0:
				# Settled against something and not rolling (slow hulls can't turn away in
				# time): back off it for a moment, still facing them.
				_backoff_t -= dt
				_face(fp, _angle_offset)
				tank.intent.throttle = -0.7
			elif target != null and tank.reload_left <= 0.3:
				# In the open with a shot: slow right down to settle the aim, but keep rolling.
				_face(fp, _angle_offset)
				tank.intent.throttle = 0.15 if d > _preferred_range * 0.6 else -0.2
			elif target != null:
				_strafe(fp, d)
			else:
				_go(spot if _flat(tank.global_position).distance_to(spot) > 3.0 else fp, 0.9)
		_:
			_strafe(fp, d)


## In cover: roll forward and back along the hull, up to 3 m either side of the cover spot,
## turning the nose toward `threat`. Flips at the ends, every 3 s, or when blocked.
func _shuffle(threat: Vector3, delta: float, offset := 0.0) -> void:
	_shuffle_t += delta
	var fwd := _flat(-tank.global_basis.z).normalized()
	var off := _flat(tank.global_position - _cover).dot(fwd)
	if (_shuffle_dir > 0.0 and off > 3.0) or (_shuffle_dir < 0.0 and off < -3.0) or _shuffle_t > 3.0 \
			or (_shuffle_t > 0.8 and absf(tank.current_speed) < 0.4):
		_shuffle_dir = -_shuffle_dir
		_shuffle_t = 0.0
	_face(threat, offset)
	tank.intent.throttle = 0.5 * _shuffle_dir


## Slide sideways round the enemy at fighting range, flipping direction every few seconds or
## when the way is blocked.
func _strafe(fp: Vector3, d: float) -> void:
	_strafe_t -= get_physics_process_delta_time()
	if _strafe_t <= 0.0:
		_strafe_t = _rng.randf_range(1.8, 3.6)
		if _rng.randf() < 0.6:
			_strafe_dir = -_strafe_dir
	var to := _flat(fp - tank.global_position)
	var radial := to.normalized()
	var side := radial.cross(Vector3.UP) * _strafe_dir
	var range_fix := clampf((d - _preferred_range) / 20.0, -0.8, 0.8)
	var dir := (side + radial * range_fix).normalized()
	var p := _flat(tank.global_position) + dir * 10.0
	if arena != null and not arena.is_walkable(p):
		_strafe_dir = -_strafe_dir
		_strafe_t = _rng.randf_range(1.5, 2.5)
		p = _flat(tank.global_position) + (radial * range_fix - side).normalized() * 10.0
	# Loaded with a target in sight but the aim bloomed from driving: ease off (never stop) so
	# the cone settles enough to take the shot (2026-12-23: strafing flat out on the bigger map
	# kept fast guns from ever firing).
	var speed := 0.85
	if _holo == null and target != null and target.alive and tank.reload_left <= 0.0 \
			and tank.dispersion > deg_to_rad(tank.data.base_dispersion) * 2.4:
		speed = 0.35
	# The new side is behind the hull (just flipped): back up into it instead of pivoting on
	# the spot, and flip again when something (a teammate's hull) blocks the slide, so a
	# strafing tank never sits still (2026-12-24: a hologram next to its Mirage pivoted back and
	# forth for seconds).
	var ang := _angle_to(p)
	if absf(ang) > 2.1:
		var back := ang - signf(ang) * PI
		tank.intent.steer = clampf(-back / 0.45, -1.0, 1.0)
		tank.intent.throttle = -speed * 0.8
	else:
		_steer_to(p, speed)
	if tank.get_slide_collision_count() > 0 and absf(tank.current_speed) < 0.8:
		_strafe_block += get_physics_process_delta_time()
		if _strafe_block > 0.5:
			_strafe_dir = -_strafe_dir
			_strafe_t = _rng.randf_range(1.5, 2.5)
			_strafe_block = 0.0
	else:
		_strafe_block = 0.0


## Path to a point, re-planning when the goal moves or every couple of seconds.
func _go(goal: Vector3, speed: float) -> void:
	if _goal == Vector3.INF or _goal.distance_to(goal) > 6.0 or _repath <= 0.0 or _path_i >= _path.size():
		_goal = goal
		_path = arena.find_path(tank.global_position, goal)
		_path_i = 0
		_repath = _rng.randf_range(2.0, 3.0)
	while _path_i < _path.size() and _flat(tank.global_position).distance_to(_path[_path_i]) < WAYPOINT_REACHED:
		_path_i += 1
	if _path_i >= _path.size():
		_hold(goal + (goal - tank.global_position))
		return
	_steer_to(_path[_path_i], speed)


func _steer_to(p: Vector3, speed: float) -> void:
	var it := tank.intent
	var ang := _angle_to(p)
	it.steer = clampf(-ang / 0.45, -1.0, 1.0)
	var a := absf(ang)
	# Holograms roll on through a hard turn instead of pivoting on the spot (a pivot plus a
	# strafe flip could leave one nearly still for seconds).
	it.throttle = speed * (1.0 if a < 0.5 else (0.4 if a < 1.3 else (0.3 if _holo != null else 0.0)))


## Stop and turn the hull toward a point (optionally angled).
func _hold(look_at_p: Vector3, offset := 0.0) -> void:
	_face(look_at_p, offset)
	tank.intent.throttle = 0.0


func _face(p: Vector3, offset := 0.0) -> void:
	var ang := _angle_to(p) + offset
	tank.intent.steer = clampf(-ang / 0.35, -1.0, 1.0) if absf(ang) > 0.08 else 0.0


## Signed hull angle to a point; positive means it is to the left.
func _angle_to(p: Vector3) -> float:
	var to := p - tank.global_position
	to.y = 0.0
	var fwd := -tank.global_basis.z
	fwd.y = 0.0
	if to.length_squared() < 0.01:
		return 0.0
	return fwd.signed_angle_to(to.normalized(), Vector3.UP)


## Last line against parking (Daniel: bots never park): if we've moved less than 0.8 m in
## 1.6 s for any reason (wedged, turning in place, holding), break out: back up, and forward
## the next time, with a random steer. Not while a Ripoff flies its missile (it sits still
## by design).
func _park_watchdog(delta: float) -> void:
	_wd_t += delta
	if _wd_t < 1.6:
		return
	var p := _flat(tank.global_position)
	if _wd_pos != Vector3.INF and p.distance_to(_wd_pos) < 0.8 and _reverse_t <= 0.2 \
			and not (tank.kit != null and tank.kit.in_missile_view()) and not tank.is_immobilized():
		_wd_flip = -_wd_flip
		_reverse_dir = -1.0 if _wd_flip > 0.0 else 1.0
		_reverse_t = _rng.randf_range(1.2, 1.6)
		_reverse_steer = (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.5, 1.0)
	_wd_pos = p
	_wd_t = 0.0


func _check_stuck(delta: float) -> void:
	if tank.is_immobilized():
		_stuck_t = 0.0 # clamped or shocked: not stuck on anything, just wait it out
		return
	var it := tank.intent
	if absf(it.throttle) > 0.3 and absf(tank.current_speed) < 1.0:
		_stuck_t += delta
	else:
		_stuck_t = maxf(_stuck_t - delta, 0.0)
	if _stuck_t > 1.4:
		_stuck_t = 0.0
		_reverse_t = _rng.randf_range(0.8, 1.4)
		_reverse_steer = _rng.randf_range(-1.0, 1.0)
		_reverse_dir = -1.0


## On the way to this life's route spot with the enemy still far off: keep driving the
## route (shooting on the move) instead of stopping for a long-range duel.
func _far_route() -> bool:
	if _via_i < _via.size() and foe != null and _holo == null:
		return tank.global_position.distance_to(foe.global_position) > maxf(_preferred_range * 1.3, 55.0)
	if _flank_done or personality == "support" or foe == null or _holo != null:
		return false
	if _roam_spot() == Vector3.INF:
		return false
	return tank.global_position.distance_to(foe.global_position) > maxf(_preferred_range * 1.5, 60.0)


## This life's route spot: a deck, balcony, terrace or tunnel from Arena.hotspots, picked
## fresh each life, never deep in the enemy base. Capture bots skip it now and then (straight
## to the zone); flankers always take one. INF = no route, go straight on.
func _roam_spot() -> Vector3:
	if _roam != Vector3.INF:
		return _roam
	if arena == null or not arena.has_method("hotspots") or _holo != null:
		_flank_done = true # holograms fake a push, then hunt like they always did
		return Vector3.INF
	if personality != "flank" and _rng.randf() < 0.2:
		_flank_done = true
		return Vector3.INF
	var own := 1.0 if tank.team == 0 else -1.0
	var sniper := tank.data.role.to_lower().contains("sniper")
	var picks: Array = []
	for h in arena.hotspots():
		var p: Vector3 = h.pos
		if p.z * own < -70.0:
			continue # deep in their half
		if sniper and h.kind != "high":
			continue # snipers want height
		if lane != "" and absf(p.x - _lane_x) > LANE_BAND + 4.0:
			continue # on this bot's lane
		picks.append(p)
	if picks.is_empty():
		_flank_done = true
		return Vector3.INF
	_roam = picks[_rng.randi() % picks.size()]
	return _roam


func _zone_spot() -> Vector3:
	# Each bot picks its own spot inside the zone so they don't pile up.
	var id := float(tank.get_instance_id() % 997)
	var a := id * 2.39996
	var r := (arena.zone_radius if arena != null else 14.0) * (0.25 + 0.4 * fmod(id * 0.618, 1.0))
	var zc := arena.zone_center if arena != null else Vector3.ZERO
	var zy := arena.zone_height if arena != null else 0.0
	var spot := zc + Vector3(cos(a) * r, zy, sin(a) * r)
	# Something solid on the zone (Frostgate's generator housing): turn to an open spot.
	for k in 6:
		if arena == null or arena.is_walkable(spot):
			break
		a += 1.05
		spot = zc + Vector3(cos(a) * r, zy, sin(a) * r)
	return spot


## Team deathmatch target: the nearest living enemy, or mid field when none is up.
func _hunt_spot() -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.alive and t.team != tank.team and not t.is_hidden_from(tank.team):
			var d := t.global_position.distance_squared_to(tank.global_position)
			if d < best_d:
				best_d = d
				best = t.global_position
	return best


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)


# ---------------------------------------------------------------- aiming and shooting

func _aim_and_fire(delta: float) -> void:
	var it := tank.intent
	it.fire = false
	if target != null and target.alive:
		var tp := target.get_center()
		var dist := tank.get_muzzle_position().distance_to(tp)
		var lead := target.velocity * (dist / maxf(tank.data.shell_speed, 1.0))
		_aim_error_t -= delta
		if _aim_error_t <= 0.0:
			_aim_error_t = _rng.randf_range(0.8, 1.5)
			var spread := (0.35 + dist * 0.012) * skill
			_aim_error = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1, 1)) * spread
		it.aim_point = tp + lead + _aim_error + Vector3(0, 0.2, 0)
		it.has_aim = true
		_react_t -= delta
		it.fire = _react_t <= 0.0 and _can_fire()
		if tank.kit != null and tank.kit.is_cloaked() and not _reveal_ok:
			it.fire = false # Ghost: hold fire under the cloak until it's in place
	elif _blind_t > 0.0 and _blind_at != Vector3.INF:
		# Blind fire at the spot an enemy Ghost vanished from.
		it.aim_point = _blind_at
		it.has_aim = true
		it.fire = tank.reload_left <= 0.0 and tank.dispersion < deg_to_rad(tank.data.base_dispersion) * 4.0 \
			and tank.get_gun_direction().angle_to(_blind_at - tank.get_muzzle_position()) < 0.06
	else:
		var look: Vector3
		if foe != null and foe.alive and state != State.CAPTURE:
			look = _last_seen if _last_seen != Vector3.INF else foe.get_center() # pre-aim where we last saw them
		elif _last_seen != Vector3.INF and _last_seen_t > 0.0:
			_last_seen_t -= delta
			look = _last_seen
		elif state == State.CAPTURE or state == State.SUPPORT:
			look = _enemy_home()
		else:
			look = tank.global_position - tank.global_basis.z * 40.0
		it.aim_point = look + Vector3(0, 1.5, 0)
		it.has_aim = true


## Shoot only when loaded, reasonably aimed, and the barrel's line actually meets an enemy.
func _can_fire() -> bool:
	if tank.reload_left > 0.0:
		return false
	var limit := 2.6 if absf(tank.current_speed) < 3.0 else 3.4 # take snap shots on the move
	if tank.dispersion > deg_to_rad(tank.data.base_dispersion) * limit:
		return false
	var origin := tank.get_muzzle_position()
	var exclude := tank.armor_rids.duplicate()
	exclude.append(tank.get_rid())
	var q := PhysicsRayQueryParameters3D.create(origin, origin + tank.get_gun_direction() * 250.0, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, exclude)
	q.collide_with_areas = true
	var hit := tank.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var zone := hit.collider as ArmorZone
	return zone != null and zone.tank != null and zone.tank.alive and zone.tank.team != tank.team \
		and not zone.tank.is_hidden_from(tank.team)


## When each tank's active is worth spending.
func _want_ability() -> bool:
	var hp_frac := float(tank.hp) / float(tank.data.max_hp)
	var d := INF
	if target != null:
		d = tank.global_position.distance_to(target.global_position)
	match tank.kit.id:
		"strongarm":
			# Spend the marks when there's something to shoot at.
			return target != null and d < 140.0
		"wasp":
			return target != null and d < 110.0
		"commander":
			# Load the volley when there's a target in range and the gun is nearly ready.
			return target != null and d < 130.0 and tank.reload_left < 0.6
		"hamr-9":
			return true # missiles fly over cover: fire as soon as they're ready
		"ripoff":
			return true # the guided missile finds its own way
		"demolisher":
			return target != null or (foe != null and is_instance_valid(foe) and foe.alive) # the swarm finds its way
		"duo":
			return true # the Skyguard finds its own targets
		"mimic":
			# Adaptability (Hark's pick): adapt when an enemy hit landed in the last 3 s and HP is
			# under 70% (the copy of whoever is hurting it), or under 35% whatever hit it last. It
			# keeps driving and fighting meanwhile (no parking).
			if tank.kit._clock - tank.kit.hit_taken_t < 3.0 and hp_frac < 0.7:
				return true
			return hp_frac < 0.35 and (target != null or tank.kit._clock - tank.kit.hit_taken_t < 6.0)
		"ram":
			# Coming through (Hark's pick): an enemy within RAM_BOT_RANGE, roughly ahead of the
			# hull and in clear view: boost and drive into it (_ram_run).
			var rt := _ram_pick(RAM_BOT_RANGE, RAM_BOT_CONE)
			if rt != null:
				_ram_target = rt
				ram_charges += 1
				return true
			return false
		"titan":
			# Hold the Line (Hark's pick): fold the walls out when taking fire in a fight, or with
			# an enemy in view within 120 m. It still drives (at 40%), so no parking.
			var tf: Tank = target if target != null else foe
			if tf == null or not is_instance_valid(tf) or not tf.alive:
				return false
			if tank.kit._clock - tank.kit.hit_taken_t < 2.5:
				return true
			return target != null and d < 120.0
		"vehement":
			# Lob the sticky mine at whoever we're fighting when it can reach them; it sticks
			# and the 8 m blast catches them even if it lands short.
			return target != null and d < 85.0
		"enforcer":
			# Clamp whoever we're fighting when it's in range and not already clamped; best on
			# a tank that's moving (pinning a flanker or a runner) or close.
			if target == null or d > TreadClamp.RANGE * 0.8 or target.is_immobilized():
				return false
			if not _has_los(tank.get_muzzle_position(), target.get_center()):
				return false
			return target.velocity.length() > 2.0 or d < 45.0
		"ghost":
			# The Unseen (Hark's pick): cloak to slip away and heal when hurt in a fight, or to
			# sneak round the side of whoever we're fighting.
			if foe == null and target == null:
				return false
			if hp_frac < 0.55:
				return true
			return target != null and d > 30.0 and d < 120.0 and tank.reload_left > 0.4
		"relentless_tank":
			# EMP Heaven (Hark's pick): when it catches 2+ enemies, or any enemy in range that has
			# a Power Play running (stop it) or one charged and ready (burn 15% and lock it out).
			var n := 0
			for e in tank.kit.enemies():
				if e.get_center().distance_to(tank.get_center()) > AbilityKit.EMP_RADIUS * 0.92:
					continue
				n += 1
				if e.kit != null and (e.kit.pp_active() or e.kit.is_ready()):
					return true
			return n >= 2
		"lockdown":
			# Locked and loaded (Hark's pick): with an enemy we're fighting (seen or remembered)
			# 20-200 m out, the gun nearly loaded and HP above 30%. Never otherwise (no parking).
			# The design said 60-200 m, but bot_sim fights in this arena are mostly 10-40 m and
			# a 60 m floor meant Lockdown bots almost never deployed (0 in 300 s).
			var f: Tank = target if target != null else foe
			if f == null or not is_instance_valid(f) or not f.alive or f.is_hidden_from(tank.team):
				return false
			var fd := tank.global_position.distance_to(f.global_position)
			return fd >= LOCK_MIN_RANGE and fd <= 200.0 and tank.reload_left < 1.0 and hp_frac > 0.3
		"paradox":
			# Rewind (Hark's pick): set the timestamp while healthy and a fight is on or close
			# (a target, or an enemy we remember), so there's a good state to come back to.
			if hp_frac < 0.7:
				return false
			return (target != null and d < 160.0) or (foe != null and is_instance_valid(foe) and foe.alive)
		"scatter":
			# Hit the nail on the head (Hark's pick): the rockets dive over cover, so fire when
			# there's an enemy we're fighting (seen or remembered) within rocket range, or two or
			# more enemies about.
			var f2: Tank = target if target != null else foe
			if f2 != null and is_instance_valid(f2) and f2.alive and not f2.is_hidden_from(tank.team) \
					and tank.global_position.distance_to(f2.global_position) < AbilityKit.NAIL_RANGE * 0.9:
				return true
			var near := 0
			for e in tank.kit.enemies():
				if e.global_position.distance_to(tank.global_position) < 120.0:
					near += 1
			return near >= 2
		"mirage":
			# Holographic Copies (Hark's pick): in a fight with a target in range (the copies
			# split the enemy's fire), or hurt with an enemy about (cover to slip away under).
			if target != null and d < 110.0:
				return true
			return hp_frac < 0.5 and foe != null
		"pulse":
			# Only when the pulse would really help: 400+ HP of healing to hand out, or a
			# teammate in range is in trouble.
			if tank.kit.heal_value() >= 400:
				return true
			for a in tank.kit.allies_in_heal_range():
				if float(a.hp) / float(a.data.max_hp) < 0.4:
					return true
			return false
	return false


## Ghost under The Unseen (Hark's pick): don't fire (it would break the cloak). Hurt: break off
## to cover away from the last enemy and heal. Healthy: swing round to the enemy's flank or
## rear, about 22 m out, so the reveal shot lands on a side. Returns false when not cloaked.
func _cloak_run(delta: float) -> bool:
	_reveal_ok = false
	if tank.kit == null or not tank.kit.is_cloaked():
		_flank_goal = Vector3.INF
		return false
	var threat: Tank = null
	var best := INF
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.alive and t.team != tank.team:
			var dd := t.global_position.distance_to(tank.global_position)
			if dd < best and _has_los(tank.get_sight_position(), t.get_center()):
				best = dd
				threat = t
	var hp_frac := float(tank.hp) / float(tank.data.max_hp)
	if threat == null:
		threat = foe if foe != null and is_instance_valid(foe) and foe.alive else null
	if threat == null:
		return false
	if hp_frac < 0.6:
		if _cover == Vector3.INF or _flat(tank.global_position).distance_to(_cover) < 4.0:
			_cover = _find_cover(threat.global_position, 14.0, 34.0)
		_go(_cover if _cover != Vector3.INF else _home(), 1.0)
	else:
		if _flank_goal == Vector3.INF or _flat(tank.global_position).distance_to(_flank_goal) < 5.0 \
				or _flank_goal.distance_to(_flat(threat.global_position)) > 32.0:
			var back := _flat(threat.global_basis.z).normalized() # behind the threat
			var side := back.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var spot := _flat(threat.global_position) + (back * 0.8 + side * 0.6).normalized() * 22.0
			if arena != null and not arena.is_walkable(spot):
				spot = _flat(threat.global_position) + (side - back * 0.3).normalized() * 22.0
			_flank_goal = spot
		_go(_flank_goal, 1.0)
		# Close behind them with the gun loaded: drop the cloak by firing.
		if best < 30.0 and tank.reload_left <= 0.0:
			var to := _flat(tank.global_position - threat.global_position).normalized()
			if to.dot(_flat(-threat.global_basis.z).normalized()) < 0.3:
				target = threat
				foe = threat
				_react_t = 0.0
				_reveal_ok = true
	_check_stuck(delta)
	return true


## Pulse with its Power Play ready: drive toward a hurt teammate who's out of pulse range.
## Returns false when there's nobody worth the trip (the normal state machine moves us then).
func _heal_run(delta: float) -> bool:
	if tank.kit == null or tank.kit.id != "pulse" or not tank.kit.is_ready():
		return false
	if state == State.FIGHT or state == State.RETREAT:
		return false
	var best: Tank = null
	var best_s := INF
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == tank or not t.alive or t.team != tank.team or t is MirageHologram:
			continue
		var missing := t.data.max_hp - t.hp
		var d := tank.global_position.distance_to(t.global_position)
		if missing < 350 or d < AbilityKit.HEAL_RADIUS * 0.6 or d > 100.0:
			continue
		var sc := d / float(missing)
		if sc < best_s:
			best_s = sc
			best = t
	if best == null:
		return false
	_go(best.global_position, 1.0)
	_check_stuck(delta)
	return true


func get_state_name() -> String:
	if state == State.FIGHT:
		return "FIGHT/" + TACTIC_NAMES[tactic]
	return STATE_NAMES[state]
