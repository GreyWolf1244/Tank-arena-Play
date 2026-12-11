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

enum Phase { WAIT, CLIMB, TURN, DIVE }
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


func _physics_process(delta: float) -> void:
	_life += delta
	if _life > MAX_LIFE:
		_explode(global_position)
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
				Effects.flash(get_parent(), global_position, Color(1.0, 0.6, 0.2), 1.6, 0.2)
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
		Effects.flash(get_parent(), global_position - _vel.normalized() * 0.8, Color(0.75, 0.72, 0.7, 0.5), 0.9, 0.5)


func _explode(at: Vector3) -> void:
	if is_queued_for_deletion():
		return
	var big := not direct
	Effects.flash(get_parent(), at, Color(1.0, 0.55, 0.15), 7.0 if big else 4.0, 0.5 if big else 0.35)
	Effects.flash(get_parent(), at, Color(1.0, 0.95, 0.75), 3.0 if big else 1.8, 0.25)
	Sfx.play_at(get_parent(), Sfx.EXPLOSION, at, 3.0 if big else -3.0, randf_range(0.9, 1.05) if big else randf_range(1.15, 1.35), 22.0, 300.0)
	Events.explosion.emit(at, 0.55 if big else 0.3)
	if owner_tank != null and is_instance_valid(owner_tank) and not net_visual:
		for n in get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == owner_tank.team:
				continue
			var d := t.get_center().distance_to(at)
			if d > splash and not (full_on_contact and t == _struck):
				continue
			var dmg := damage if d <= direct_radius else int(damage * (1.0 - (d - direct_radius) / (splash - direct_radius)) * 0.6)
			if full_on_contact and t == _struck:
				dmg = damage
			if dmg <= 0:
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
	var white := MeshUtil.material(Color(0.88, 0.88, 0.86), 0.0, 0.45, 0.3)
	var red := MeshUtil.material(Color(0.86, 0.2, 0.1), 0.0, 0.5, 0.2)
	var flame := MeshUtil.material(Color(1.0, 0.65, 0.25), 4.0)
	var body := CylinderMesh.new()
	body.top_radius = 0.11
	body.bottom_radius = 0.11
	body.height = 1.3
	body.radial_segments = 8
	_part(body, Vector3.ZERO, white, Vector3(PI * 0.5, 0, 0))
	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.11
	nose.height = 0.35
	nose.radial_segments = 8
	_part(nose, Vector3(0, 0, -0.82), red, Vector3(-PI * 0.5, 0, 0))
	for k in 4:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.36, 0.02, 0.24)
		var f := _part(fin, Vector3(0, 0, 0.55), red, Vector3(0, 0, PI * 0.5 * k))
		f.rotation.z = PI * 0.5 * k
	var glow := SphereMesh.new()
	glow.radius = 0.16
	glow.height = 0.4
	glow.radial_segments = 8
	glow.rings = 4
	_part(glow, Vector3(0, 0, 0.75), flame)


func _part(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
