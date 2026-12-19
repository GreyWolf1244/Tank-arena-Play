class_name GuidedMissile
extends Node3D
## Ripoff's Power Play "Controlled Destruction": a big missile called in from high above the
## Ripoff that its driver steers all the way down.
##  - Player: the view switches to the missile's nose camera. Mouse (or WASD / the touch stick)
##    steers (W dives, S climbs), fire detonates early. Every enemy shows a lock icon through walls, for the whole
##    team, until 3 s after the blast (AbilityKit.reveal_until).
##  - Bot: flies itself at its target with a little weave.
## 1000 damage within DIRECT_RADIUS of the blast, falling to 30% at the edge of SPLASH_RADIUS
## (Hark's picks). It blows up on anything it touches, or when its fuel runs out.

signal exploded

const DAMAGE := 1000
const DIRECT_RADIUS := 3.5
const SPLASH_RADIUS := 10.0
const SPEED := 42.0
const BOOST_SPEED := 58.0 ## after the first second, it picks up speed
const TURN_RATE := 1.6 ## rad/s at full stick
const MOUSE_TURN := 0.0035 ## rad per pixel
const MAX_LIFE := 12.0
const SPAWN_HEIGHT := 75.0
const TOUCH_TURN := 0.0045 ## rad per pixel of finger drag (same feel as looking around)

var owner_tank: Tank
var target: Tank ## bots only
## Demolisher's Missile Rain (MissileRain) flies this as the lead of the swarm: `held` while the
## bomb-bay intro plays (no movement, no camera), steerable for `control_time` s after release,
## then it coasts on its course; no early detonation. Damage values are per use.
var rain := false
var held := false
var control_time := INF
var damage := DAMAGE
var direct_radius := DIRECT_RADIUS
var splash_radius := SPLASH_RADIUS
var blast_size := 1.6
var cruise := SPEED ## start speed
var boost := BOOST_SPEED ## speed it picks up after the first second
var source := "guided"
var rain_node: Node ## the MissileRain it leads (HUD reads the swarm)
var last_pos := Vector3.INF ## where it went off
var player_controlled := false
## Online: `remote` = the host flies it for a player on another machine, steered by the nose
## angles their game sends (net_yaw/net_pitch/net_det). `net_visual` = a copy that only shows
## (the client's own missile, or another player's): it never deals damage.
var remote := false
var net_visual := false
var net_yaw := 0.0
var net_pitch := 0.0
var net_got := false
var net_det := false

var _yaw := 0.0
var _pitch := -0.6
var _life := 0.0
var _speed := -1.0
var _trail_t := 0.0
var _cam: Camera3D
var _mouse := Vector2.ZERO
var _detonate := false
var _fire_was_down := true
var _weave := randf() * TAU
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	_build_model()
	if Net.is_host() and not net_visual:
		Net.track(self, "guided")
	if player_controlled:
		_cam = Camera3D.new()
		_cam.fov = 78.0
		_cam.near = 0.3
		_cam.far = 900.0
		_cam.position = Vector3(0, 0.8, -1.4)
		add_child(_cam)
		if not held:
			_cam.make_current()
		GameInput.touch_look = Vector2.ZERO
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sfx.ENGINE
	_sound.pitch_scale = 2.6
	_sound.volume_db = 2.0 if player_controlled else -2.0
	_sound.unit_size = 20.0
	_sound.max_distance = 300.0
	add_child(_sound)
	if DisplayServer.get_name() != "headless":
		_sound.play()
	Sfx.play_at(get_parent(), Sfx.MISSILE_LAUNCH, global_position, 4.0, 0.7, 30.0, 400.0)


## Starts it high above the Ripoff, nose pointing where the driver was aiming.
func launch_from(t: Tank, aim_dir: Vector3) -> void:
	var flat := Vector3(aim_dir.x, 0, aim_dir.z)
	if flat.length() < 0.01:
		flat = -t.global_basis.z
	flat = flat.normalized()
	global_position = t.global_position + Vector3(0, SPAWN_HEIGHT, 0) - flat * 20.0
	_yaw = atan2(-flat.x, -flat.z)
	_pitch = -0.55
	_apply_rotation()


func _unhandled_input(event: InputEvent) -> void:
	if not player_controlled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += event.relative


## Rain intro over: the missile flies and (for the player) its camera takes over.
func release() -> void:
	held = false
	if _cam != null:
		_cam.make_current()
	GameInput.touch_look = Vector2.ZERO


func in_control() -> bool:
	return _life <= control_time


func _physics_process(delta: float) -> void:
	if held:
		return
	_life += delta
	if _life > MAX_LIFE:
		_explode(global_position)
		return
	if _speed < 0.0:
		_speed = cruise
	if _life > 1.0:
		_speed = move_toward(_speed, boost, delta * 12.0)
	if not in_control():
		_pitch = move_toward(_pitch, -1.05, 0.3 * delta) # lost control: noses over onto its course
		_mouse = Vector2.ZERO
		GameInput.touch_look = Vector2.ZERO
	elif player_controlled:
		_steer_player(delta)
	elif remote:
		if net_got:
			_yaw = net_yaw
			_pitch = net_pitch
		if net_det and _life > 0.3:
			_detonate = true
	else:
		_steer_bot(delta)
	_pitch = clampf(_pitch, -1.5, 0.35)
	_apply_rotation()
	var vel := -global_basis.z * _speed
	var from := global_position
	var to := from + vel * delta
	var exclude := []
	if owner_tank != null and is_instance_valid(owner_tank):
		exclude = owner_tank.armor_rids
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, exclude)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_explode(hit.position)
		return
	if to.y < -1.0 or _detonate:
		_explode(to)
		return
	global_position = to
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.03
		Effects.flash(get_parent(), global_position + global_basis.z * 2.6, Color(0.68, 0.5, 0.95, 0.45), 1.4, 0.7)
		Effects.flash(get_parent(), global_position + global_basis.z * 2.4, Color(0.95, 0.5, 1.0), 0.7, 0.08)


func _steer_player(delta: float) -> void:
	var stick := Vector2.ZERO
	if GameInput.touch_mode:
		# Drag to steer, like looking around (Daniel, 2026-12-17); the stick does nothing.
		_mouse += GameInput.touch_look * (TOUCH_TURN / MOUSE_TURN)
		GameInput.touch_look = Vector2.ZERO
		if not rain:
			_detonate = _detonate or GameInput.touch_fire and not _fire_was_down
		_fire_was_down = GameInput.touch_fire
	else:
		stick = Vector2(Input.get_axis("turn_left", "turn_right"), Input.get_axis("move_back", "move_forward"))
		var down := Input.is_action_pressed("fire")
		if down and not _fire_was_down and _life > 0.5 and not rain:
			_detonate = true
		_fire_was_down = down
	_yaw -= stick.x * TURN_RATE * delta + _mouse.x * MOUSE_TURN
	_pitch -= stick.y * TURN_RATE * delta + _mouse.y * MOUSE_TURN
	_mouse = Vector2.ZERO


func _steer_bot(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive \
			or (owner_tank != null and is_instance_valid(owner_tank) and target.is_hidden_from(owner_tank.team)):
		target = _nearest_enemy()
	if target == null:
		_pitch = move_toward(_pitch, -1.2, delta)
		return
	_weave += delta * 2.3
	var aim := target.get_center() + Vector3(sin(_weave) * 2.0, 0, cos(_weave * 0.7) * 2.0) * clampf(global_position.distance_to(target.get_center()) / 60.0, 0.0, 1.0)
	var d := (aim - global_position).normalized()
	var want_yaw := atan2(-d.x, -d.z)
	var want_pitch := asin(clampf(d.y, -1.0, 1.0))
	_yaw += clampf(wrapf(want_yaw - _yaw, -PI, PI), -TURN_RATE * delta, TURN_RATE * delta)
	_pitch += clampf(want_pitch - _pitch, -TURN_RATE * delta, TURN_RATE * delta)


func _nearest_enemy() -> Tank:
	var best: Tank = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or owner_tank == null or t.team == owner_tank.team or t.is_hidden_from(owner_tank.team):
			continue
		var dd := t.global_position.distance_to(global_position)
		if dd < best_d:
			best_d = dd
			best = t
	return best


func _apply_rotation() -> void:
	rotation = Vector3(_pitch, _yaw, 0)


func _explode(at: Vector3) -> void:
	if is_queued_for_deletion():
		return
	last_pos = at
	ExplosionFx.spawn(get_parent(), at, blast_size)
	Sfx.play_at(get_parent(), Sfx.EXPLOSION, at, 8.0, 0.75, 40.0, 500.0)
	Events.explosion.emit(at, 1.0)
	if owner_tank != null and is_instance_valid(owner_tank) and not net_visual:
		for n in get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == owner_tank.team:
				continue
			var d := t.get_center().distance_to(at)
			if d > splash_radius:
				continue
			var k := 1.0 if d <= direct_radius else lerpf(1.0, 0.3, (d - direct_radius) / (splash_radius - direct_radius))
			var dmg := int(damage * k)
			if AbilityKit.titan_splash_block(t, at, owner_tank, dmg, "missile", source):
				continue
			t.apply_hit(dmg, owner_tank)
			Events.shell_hit.emit({
				"shooter": owner_tank, "target": t, "zone": "missile", "position": t.get_center(),
				"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
				"overmatch": false, "source": source,
			})
	exploded.emit()
	queue_free()


func _build_model() -> void:
	var m := MissileModel.new()
	m.length = 4.6
	m.flame_scale = 1.3
	add_child(m)


func _part(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
