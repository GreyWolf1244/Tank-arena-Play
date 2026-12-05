class_name BotController
extends Node
## AI driver. Fills the same TankIntent the player's controller does, so bots obey the same
## tank rules (turret lag, aim time, bloom, armor). States:
##   CAPTURE  drive to the center zone and hold it
##   ROAM     flank down a side lane, then head for the zone
##   SUPPORT  shadow a teammate a little behind them
##   FIGHT    an enemy is in sight: keep a preferred range, face the hull at it, shoot
##   RETREAT  low HP: fall back toward base while still shooting

enum State { CAPTURE, ROAM, SUPPORT, FIGHT, RETREAT }
const STATE_NAMES := ["CAPTURE", "ROAM", "SUPPORT", "FIGHT", "RETREAT"]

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


func _ready() -> void:
	_rng.randomize()
	match tank.data.role.to_lower():
		"sniper":
			_preferred_range = 85.0
		"heavy":
			_preferred_range = 30.0
			_angle_offset = deg_to_rad(25.0) # angle the hull to bounce shots
		"brawler":
			_preferred_range = 18.0
		"light":
			_preferred_range = 38.0
		"striker":
			_preferred_range = 34.0
			_angle_offset = deg_to_rad(20.0)
		"support":
			_preferred_range = 55.0
		_:
			_preferred_range = 45.0
	_angle_offset *= 1.0 if _rng.randf() < 0.5 else -1.0
	tank.respawned.connect(_on_respawned)


func _on_respawned() -> void:
	_flank_done = false
	_retreat_t = 0.0
	_path = PackedVector3Array()
	_goal = Vector3.INF
	target = null
	state = State.CAPTURE


func _physics_process(delta: float) -> void:
	var it := tank.intent
	if not tank.alive:
		it.clear()
		return
	_think -= delta
	_repath -= delta
	if _think <= 0.0:
		_think = _rng.randf_range(0.3, 0.55)
		_decide()
	_move(delta)
	_aim_and_fire(delta)
	it.zoom = state == State.FIGHT and absf(tank.current_speed) < 0.6
	it.ability = tank.kit != null and tank.kit.is_ready() and _want_ability()


# ---------------------------------------------------------------- decisions

func _decide() -> void:
	var prev := target
	target = _pick_target()
	if target != null and target != prev:
		_react_t = _rng.randf_range(0.6, 1.3)
	if target != null:
		_last_seen = target.global_position
		_last_seen_t = 4.0
	var hp_frac := float(tank.hp) / float(tank.data.max_hp)
	if hp_frac < RETREAT_HP and _retreat_t < 10.0 and (target != null or state == State.RETREAT):
		state = State.RETREAT
	elif target != null:
		state = State.FIGHT
	else:
		match personality:
			"flank":
				state = State.CAPTURE if _flank_done else State.ROAM
			"support":
				state = State.SUPPORT if _support_buddy() != null else State.CAPTURE
			_:
				state = State.CAPTURE


func _pick_target() -> Tank:
	var best: Tank = null
	var best_score := INF
	var eye := tank.get_sight_position()
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == tank or not t.alive or t.team == tank.team:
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
		if s < best_score:
			best_score = s
			best = t
	return best


func _has_los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD)
	return tank.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _support_buddy() -> Tank:
	var best: Tank = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == tank or not t.alive or t.team != tank.team:
			continue
		var d := tank.global_position.distance_to(t.global_position)
		if d < best_d:
			best_d = d
			best = t
	return best


func _home() -> Vector3:
	return Vector3(0, 0, Arena.HOME_Z if tank.team == 0 else -Arena.HOME_Z)


func _enemy_home() -> Vector3:
	return Vector3(0, 0, -Arena.HOME_Z if tank.team == 0 else Arena.HOME_Z)


# ---------------------------------------------------------------- movement

func _move(delta: float) -> void:
	var it := tank.intent
	if _reverse_t > 0.0:
		_reverse_t -= delta
		it.throttle = -1.0
		it.steer = _reverse_steer
		if _reverse_t <= 0.0:
			_repath = 0.0
		return
	match state:
		State.CAPTURE:
			if game != null and game.is_tdm():
				# No zone: go hunting. Head for the nearest enemy (or mid field).
				_go(_hunt_spot(), 1.0)
				_check_stuck(delta)
				return
			var zp := _zone_spot()
			if game != null and game.is_in_zone(tank.global_position) and tank.global_position.distance_to(zp) < Arena.ZONE_RADIUS * 0.8:
				_hold(_enemy_home())
			else:
				_go(zp, 1.0)
		State.ROAM:
			var side := 1.0 if (tank.get_instance_id() % 2) == 0 else -1.0
			var lane := Vector3(side * Arena.FLANK_X, 0, 0)
			if tank.global_position.distance_to(lane) < 10.0:
				_flank_done = true
			_go(lane, 1.0)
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
			_go(_home(), 1.0)
	_check_stuck(delta)


func _fight_move() -> void:
	if target == null:
		return
	var d := tank.global_position.distance_to(target.global_position)
	if d > _preferred_range * 1.15:
		_go(target.global_position, 0.9)
	elif d < _preferred_range * 0.55:
		# Back off while keeping the front toward them.
		_face(target.global_position, _angle_offset)
		tank.intent.throttle = -0.7
	else:
		_hold(target.global_position, _angle_offset)


## Path to a point, re-planning when the goal moves or every couple of seconds.
func _go(goal: Vector3, speed: float) -> void:
	goal.y = 0.0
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
	it.throttle = speed * (1.0 if a < 0.5 else (0.4 if a < 1.3 else 0.0))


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


func _check_stuck(delta: float) -> void:
	var it := tank.intent
	if absf(it.throttle) > 0.3 and absf(tank.current_speed) < 1.0:
		_stuck_t += delta
	else:
		_stuck_t = maxf(_stuck_t - delta, 0.0)
	if _stuck_t > 1.4:
		_stuck_t = 0.0
		_reverse_t = _rng.randf_range(0.8, 1.4)
		_reverse_steer = _rng.randf_range(-1.0, 1.0)


func _zone_spot() -> Vector3:
	# Each bot picks its own spot inside the zone so they don't pile up.
	var id := float(tank.get_instance_id() % 997)
	var a := id * 2.39996
	var r := Arena.ZONE_RADIUS * (0.25 + 0.4 * fmod(id * 0.618, 1.0))
	return Vector3(cos(a) * r, 0, sin(a) * r)


## Team deathmatch target: the nearest living enemy, or mid field when none is up.
func _hunt_spot() -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.alive and t.team != tank.team:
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
	else:
		var look: Vector3
		if _last_seen != Vector3.INF and _last_seen_t > 0.0:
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
	if tank.dispersion > deg_to_rad(tank.data.base_dispersion) * 2.6:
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
	return zone != null and zone.tank != null and zone.tank.alive and zone.tank.team != tank.team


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
		"duo":
			return true # the Skyguard finds its own targets
	return false


func get_state_name() -> String:
	return STATE_NAMES[state]
