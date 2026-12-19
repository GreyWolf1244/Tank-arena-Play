class_name Missile
extends Node3D
## HAMR-9's Power Play missile. It leaves its pod on a straight line angled up toward the
## target, levels off above it, turns over and dives straight down, exploding on impact.
## It homes on the target the whole way, so a tank hiding behind a wall still gets hit
## from above ("Lost you... Psych!").

signal killed ## the blast destroyed a tank (Strike Master)

const DAMAGE := 300
const SPLASH_RADIUS := 6.0
const DIRECT_RADIUS := 3.5
const CLIMB_SPEED := 55.0
const DIVE_SPEED := 75.0
const MAX_LIFE := 9.0

var owner_tank: Tank
var target: Tank
var side := 1.0
var delay := 0.0 ## launch stagger
var spread := Vector3.ZERO ## offset so the three land a little apart
## Commander rockets reuse this: a direct, flatter homing flight, smaller and weaker.
var direct := false
var damage := DAMAGE
var splash := SPLASH_RADIUS
var direct_radius := DIRECT_RADIUS
var source := "missile"
var model_scale := 1.0
## Scatter's Hit the nail on the head: leave the pod straight up before curving over.
var pop_up := false
## No target (Scatter, nobody about): dive on this point instead.
var aim_fallback := Vector3.INF
## Scatter's rockets: a tank whose armour the rocket itself struck takes the full damage, wherever
## on its hull it landed (big tanks are more than direct_radius from their centre at the edges).
var full_on_contact := false
var _struck: Tank
var _walled: Tank ## a Titan whose Hold the Line wall this missile burst on (it soaks the blast)

## Demolisher's Missile Rain swarm: drop out of the bomb bay (`fall_time` s of free fall), then
## fly in formation on `follow` (the lead GuidedMissile) at `follow_offset` in its space. When the
## lead goes off, dive onto MissileRain's impact point + spread.
var follow: Node3D
var follow_offset := Vector3.ZERO
var fall_time := 0.0
var rain_impact := Vector3.INF
var life_max := MAX_LIFE

enum Phase { WAIT, CLIMB, TURN, DIVE, FALL, FOLLOW }
var _phase := Phase.WAIT
var _vel := Vector3.ZERO
var _apex := Vector3.ZERO
var _last_target_pos := Vector3.ZERO
var _life := 0.0
var _trail_t := 0.0
var _turn_t := 0.0


var net_visual := false ## online client copy: shows only, no damage


func _ready() -> void:
	if Net.is_host() and not net_visual:
		Net.track(self, "rocket" if direct else "missile")
	_build_model()
	scale = Vector3.ONE * model_scale
	visible = delay <= 0.0
	if target != null:
		_last_target_pos = target.get_center()
	elif aim_fallback != Vector3.INF:
		_last_target_pos = aim_fallback


## Start in the bomb bay (dropping) or straight in formation (bots: no intro).
func start_rain(lead: Node3D, offset: Vector3, fall: float, vel: Vector3) -> void:
	follow = lead
	follow_offset = offset
	fall_time = fall
	_vel = vel
	_phase = Phase.FALL if fall > 0.0 else Phase.FOLLOW
	delay = 0.0
	visible = true
	life_max = 24.0


func _tick_rain(delta: float) -> bool:
	if _phase == Phase.FALL:
		fall_time -= delta
		_vel += Vector3(0, -24.0, 0) * delta
		_vel = _vel.lerp(Vector3(_vel.x, _vel.y, _vel.z) * 0.98, delta)
		if fall_time <= 0.0:
			_phase = Phase.FOLLOW
	elif _phase == Phase.FOLLOW:
		var lead_ok := follow != null and is_instance_valid(follow) and not follow.is_queued_for_deletion()
		if lead_ok and follow.get("held") == true:
			_vel += Vector3(0, -24.0, 0) * delta # the lead is still in the bay: keep falling
		elif lead_ok:
			var want: Vector3 = follow.global_transform * follow_offset
			var lv: Vector3 = -follow.global_basis.z * maxf(float(follow.get("_speed")), 0.0)
			_vel = _vel.lerp(lv + (want - global_position) * 2.2, 1.0 - exp(-4.0 * delta))
		else:
			# The lead went off: dive on where it hit, spread around it.
			var at := rain_impact if rain_impact != Vector3.INF else global_position + _vel.normalized() * 30.0
			target = null
			_last_target_pos = at
			_phase = Phase.DIVE
			direct = true
			return false
	else:
		return false
	var from := global_position
	var to := from + _vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, owner_tank.armor_rids if owner_tank != null and is_instance_valid(owner_tank) else [])
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and _life > 0.4:
		if hit.collider is ArmorZone:
			_struck = (hit.collider as ArmorZone).tank
			_walled = _struck if (hit.collider as ArmorZone).absorbs else null
			if _walled != null:
				_struck = null
		_explode(hit.position)
		return true
	global_position = to
	if _vel.length() > 0.1:
		look_at(global_position + _vel, Vector3.UP if absf(_vel.normalized().y) < 0.99 else Vector3.FORWARD)
	_trail_t -= delta
	if _trail_t <= 0.0 and _phase == Phase.FOLLOW and _life > 0.9:
		_trail_t = 0.045
		Effects.flash(get_parent(), global_position - _vel.normalized() * 0.9, Color(0.68, 0.5, 0.95, 0.45), 0.9, 0.5)
	return true


func _physics_process(delta: float) -> void:
	_life += delta
	if _life > life_max:
		_explode(global_position)
		return
	if (_phase == Phase.FALL or _phase == Phase.FOLLOW) and not net_visual and _tick_rain(delta):
		return
	if target != null and is_instance_valid(target) and target.alive \
			and not (owner_tank != null and is_instance_valid(owner_tank) and target.is_hidden_from(owner_tank.team)):
		_last_target_pos = target.get_center() # a cloaked Ghost: fly on to where it was
	var aim := _last_target_pos + spread

	match _phase:
		Phase.WAIT:
			delay -= delta
			if delay <= 0.0:
				visible = true
				_phase = Phase.DIVE if direct else Phase.CLIMB
				var dist := Vector2(aim.x - global_position.x, aim.z - global_position.z).length()
				_apex = aim + Vector3(0, clampf(dist * 0.45, 16.0, 42.0), 0)
				_vel = (_apex - global_position).normalized() * CLIMB_SPEED * 0.5
				if pop_up:
					_vel = Vector3.UP * CLIMB_SPEED * 0.8 # out of the tube straight up
				if direct:
					# Pop up out of the pod, then home straight in.
					_vel = ((aim - global_position).normalized() + Vector3(0, 0.35, 0)).normalized() * DIVE_SPEED * 0.6
				Sfx.play_at(get_parent(), Sfx.MISSILE_LAUNCH, global_position, 0.0, randf_range(0.95, 1.1), 14.0, 220.0)
				Effects.flash(get_parent(), global_position, Color(0.85, 0.45, 1.0), 1.6, 0.2)
			return
		Phase.CLIMB:
			# Straight line up toward the point above the (moving) target.
			_apex.x = aim.x
			_apex.z = aim.z
			var to_apex := _apex - global_position
			_vel = _vel.lerp(to_apex.normalized() * CLIMB_SPEED, 1.0 - exp((-1.0 if pop_up and _life < 0.45 else -3.0) * delta))
			if to_apex.length() < 4.0 or Vector2(to_apex.x, to_apex.z).length() < 3.0:
				_phase = Phase.TURN
		Phase.TURN:
			# Nose over: swing the velocity to straight down within a fraction of a second.
			_turn_t += delta
			var down := (aim - global_position).normalized() * DIVE_SPEED
			_vel = _vel.lerp(down, 1.0 - exp(-9.0 * delta))
			if _turn_t > 0.35:
				_phase = Phase.DIVE
		Phase.DIVE:
			var dir := (aim - global_position).normalized()
			_vel = _vel.lerp(dir * DIVE_SPEED, 1.0 - exp((-9.0 if direct else -8.0) * delta))

	var from := global_position
	var to := from + _vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, owner_tank.armor_rids if owner_tank != null and is_instance_valid(owner_tank) else [])
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		if _phase == Phase.CLIMB and not (hit.collider is ArmorZone):
			# Cover in the way on the way up: pull up over it.
			_vel.y = absf(_vel.y) + 25.0
			to = from + _vel * delta
		else:
			if hit.collider is ArmorZone:
				_struck = (hit.collider as ArmorZone).tank
				_walled = _struck if (hit.collider as ArmorZone).absorbs else null
				if _walled != null:
					_struck = null
			_explode(hit.position)
			return
	global_position = to
	if direct and global_position.distance_to(aim) < 1.2:
		_explode(global_position)
		return
	if not direct and _phase == Phase.DIVE and global_position.y < aim.y - 0.5:
		_explode(global_position)
		return
	if _vel.length() > 0.1:
		look_at(global_position + _vel, Vector3.UP if absf(_vel.normalized().y) < 0.99 else Vector3.FORWARD)
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.035
		Effects.flash(get_parent(), global_position - _vel.normalized() * 0.9, Color(0.68, 0.5, 0.95, 0.45), 0.9, 0.5)


func _explode(at: Vector3) -> void:
	if is_queued_for_deletion():
		return
	var big := not direct or source == "rain"
	ExplosionFx.spawn(get_parent(), at, (0.8 if big else 0.5) * clampf(model_scale, 0.7, 1.3))
	Sfx.play_at(get_parent(), Sfx.EXPLOSION, at, 3.0 if big else -3.0, randf_range(0.9, 1.05) if big else randf_range(1.15, 1.35), 22.0, 300.0)
	Events.explosion.emit(at, 0.55 if big else 0.3)
	if owner_tank != null and is_instance_valid(owner_tank) and not net_visual:
		for n in get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == owner_tank.team:
				continue
			if t == _walled:
				# Burst on a Titan's Hold the Line wall: the wall soaks it.
				if t.kit != null:
					t.kit.absorb_hit(damage, owner_tank)
				Events.shell_hit.emit({
					"shooter": owner_tank, "target": t, "zone": "wall", "position": at,
					"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "effective": 0.0, "angle": 0.0,
					"overmatch": false, "source": source, "absorbed": true, "nominal": damage,
				})
				continue
			var d := t.get_center().distance_to(at)
			if d > splash and not (full_on_contact and t == _struck):
				continue
			var dmg := damage if d <= direct_radius else int(damage * (1.0 - (d - direct_radius) / (splash - direct_radius)) * 0.6)
			if full_on_contact and t == _struck:
				dmg = damage
			if dmg <= 0:
				continue
			if AbilityKit.titan_splash_block(t, global_position if t == _struck else at, owner_tank, dmg, "missile", source):
				continue
			t.apply_hit(dmg, owner_tank)
			Events.shell_hit.emit({
				"shooter": owner_tank, "target": t, "zone": "missile", "position": t.get_center(),
				"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
				"overmatch": false, "source": source,
			})
			if not t.alive:
				killed.emit()
	queue_free()


func _build_model() -> void:
	var m := MissileModel.new()
	m.length = 1.8
	add_child(m)


func _part(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
