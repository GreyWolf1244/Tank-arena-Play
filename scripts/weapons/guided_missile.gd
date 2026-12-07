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

var owner_tank: Tank
var target: Tank ## bots only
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
var _speed := SPEED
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
		_cam.make_current()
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


func _physics_process(delta: float) -> void:
	_life += delta
	if _life > MAX_LIFE:
		_explode(global_position)
		return
	if _life > 1.0:
		_speed = move_toward(_speed, BOOST_SPEED, delta * 12.0)
	if player_controlled:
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
		Effects.flash(get_parent(), global_position + global_basis.z * 1.6, Color(0.8, 0.78, 0.75, 0.5), 1.3, 0.7)
		Effects.flash(get_parent(), global_position + global_basis.z * 1.3, Color(1.0, 0.6, 0.2), 0.7, 0.08)


func _steer_player(delta: float) -> void:
	var stick := Vector2.ZERO
	if GameInput.touch_mode:
		stick = Vector2(GameInput.touch_move.x, -GameInput.touch_move.y)
		_detonate = _detonate or GameInput.touch_fire and not _fire_was_down
		_fire_was_down = GameInput.touch_fire
	else:
		stick = Vector2(Input.get_axis("turn_left", "turn_right"), Input.get_axis("move_back", "move_forward"))
		var down := Input.is_action_pressed("fire")
		if down and not _fire_was_down and _life > 0.5:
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
	Effects.flash(get_parent(), at, Color(1.0, 0.5, 0.12), 13.0, 0.75)
	Effects.flash(get_parent(), at, Color(1.0, 0.92, 0.7), 6.0, 0.35)
	Effects.flash(get_parent(), at + Vector3(0, 3, 0), Color(0.3, 0.28, 0.26, 0.6), 9.0, 1.4)
	Sfx.play_at(get_parent(), Sfx.EXPLOSION, at, 8.0, 0.75, 40.0, 500.0)
	Events.explosion.emit(at, 1.0)
	if owner_tank != null and is_instance_valid(owner_tank) and not net_visual:
		for n in get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == owner_tank.team:
				continue
			var d := t.get_center().distance_to(at)
			if d > SPLASH_RADIUS:
				continue
			var k := 1.0 if d <= DIRECT_RADIUS else lerpf(1.0, 0.3, (d - DIRECT_RADIUS) / (SPLASH_RADIUS - DIRECT_RADIUS))
			var dmg := int(DAMAGE * k)
			t.apply_hit(dmg, owner_tank)
			Events.shell_hit.emit({
				"shooter": owner_tank, "target": t, "zone": "missile", "position": t.get_center(),
				"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
				"overmatch": false, "source": "guided",
			})
	exploded.emit()
	queue_free()


func _build_model() -> void:
	var black := MeshUtil.material(Color(0.1, 0.1, 0.11), 0.0, 0.4, 0.5)
	var orange := MeshUtil.material(Color(0.93, 0.32, 0.1), 0.0, 0.5, 0.2)
	var white := MeshUtil.material(Color(0.88, 0.88, 0.86), 0.0, 0.45, 0.2)
	var flame := MeshUtil.material(Color(1.0, 0.65, 0.25), 4.0)
	var body := CylinderMesh.new()
	body.top_radius = 0.32
	body.bottom_radius = 0.32
	body.height = 3.2
	body.radial_segments = 10
	_part(body, Vector3.ZERO, black, Vector3(PI * 0.5, 0, 0))
	var band := CylinderMesh.new()
	band.top_radius = 0.33
	band.bottom_radius = 0.33
	band.height = 0.4
	band.radial_segments = 10
	_part(band, Vector3(0, 0, -0.9), orange, Vector3(PI * 0.5, 0, 0))
	_part(band, Vector3(0, 0, 0.3), white, Vector3(PI * 0.5, 0, 0))
	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.32
	nose.height = 0.9
	nose.radial_segments = 10
	_part(nose, Vector3(0, 0, -2.05), orange, Vector3(-PI * 0.5, 0, 0))
	for k in 4:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.05, 0.6, 0.7)
		var a := k * PI * 0.5
		_part(fin, Vector3(cos(a), sin(a), 0) * 0.5 + Vector3(0, 0, 1.25), black, Vector3(0, 0, a))
	var glow := CylinderMesh.new()
	glow.top_radius = 0.22
	glow.bottom_radius = 0.3
	glow.height = 0.3
	glow.radial_segments = 8
	_part(glow, Vector3(0, 0, 1.7), flame, Vector3(PI * 0.5, 0, 0))


func _part(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
