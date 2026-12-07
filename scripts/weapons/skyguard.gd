class_name Skyguard
extends Node3D
## Duo's Power Play "Death from the sky": the Skyguard attack helicopter, after Daniel's card
## (black with blue and white slashes, 07 on the cabin, the winged emblem, stub wings with
## rocket pods, chin gun, ducted tail fan, skids). Card stats: 800 HP, 120 km/h, climb 40 km/h/s,
## turn 120 deg/s.
##  1. FLYBY: comes in over the arena wall from behind its Duo and crosses the enemy side,
##     scattering cannon rounds among every enemy in reach.
##  2. GUN RUN: turns onto one enemy (a marked one first, else the one Duo is fighting, else
##     the weakest in reach), holds off at a stand-off and hoses it with the machine gun.
##  3. EXIT: climbs out over the wall and is gone.
## Enemies marked by "You can't hide" take 1.5x from its rounds (Shell.marked_bonus).
## It can be shot down: shells that hit its body deal their damage to its 800 HP (Hark's call).
## Hark's numbers: cannon rounds 35 dmg / 340 mm pen, MG rounds 18 dmg / 300 mm pen (pen raised 2026-12-05 so 90%+ of hits go through) at 12 a
## second for 4 s, flyby ~4.5 s, cruise height 26 m.

signal finished

const MAX_HP := 800
const SPEED := 33.3 ## 120 km/h
const CLIMB := 11.1 ## 40 km/h per second, as a vertical speed cap
const TURN := deg_to_rad(120.0)
const HEIGHT := 26.0
const FLYBY_TIME := 4.5
const GUN_TIME := 4.0
const STANDOFF := 38.0
const CANNON_EVERY := 0.16
const MG_EVERY := 1.0 / 12.0
const EXIT_TIME := 6.0

enum Phase { FLYBY, TURN_IN, GUN, EXIT }

var owner_tank: Tank
var team := 0
var focus: Tank ## preferred gun-run target (set by AbilityKit)
var hp := MAX_HP

var _phase := Phase.FLYBY
var _t := 0.0
var _yaw := 0.0
var _vel := Vector3.ZERO
var _fire_t := 0.0
var _target: Tank
var _rotor: Node3D
var _fan: Node3D
var _sound: AudioStreamPlayer3D
var _cannon := TankData.new()
var _mg := TankData.new()
var _body: Area3D
var _dead := false
var _bank := 0.0


var net_visual := false ## online client copy: Net poses it, it never shoots


func _ready() -> void:
	if Net.is_host() and not net_visual:
		Net.track(self, "skyguard")
	_cannon.shell_damage = 35
	_cannon.shell_penetration = 340.0
	_cannon.shell_caliber = 30.0
	_mg.shell_damage = 18
	_mg.shell_penetration = 300.0
	_mg.shell_caliber = 14.0
	add_to_group("aircraft")
	_build_model()
	_body = Area3D.new()
	_body.collision_layer = Tank.LAYER_ARMOR
	_body.collision_mask = 0
	_body.monitoring = false
	_body.set_meta("aircraft", self)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 2.6, 11.0)
	cs.shape = box
	cs.position = Vector3(0, 1.6, 1.5)
	_body.add_child(cs)
	add_child(_body)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = NewsHeli.SND_ROTOR
	_sound.unit_size = 24.0
	_sound.max_distance = 420.0
	_sound.volume_db = 4.0
	add_child(_sound)
	if DisplayServer.get_name() != "headless":
		_sound.play()


## Starts it outside the wall behind `t`, heading across the arena toward the enemies.
func enter_from(t: Tank) -> void:
	var c := _enemy_centroid()
	var toward := c - t.global_position
	toward.y = 0.0
	if toward.length() < 1.0:
		toward = -t.global_basis.z
	toward = toward.normalized()
	var start := t.global_position - toward * 90.0
	start.y = HEIGHT + 8.0
	global_position = start
	_yaw = atan2(-toward.x, -toward.z)
	_vel = toward * SPEED
	rotation = Vector3(0, _yaw, 0)


func _physics_process(delta: float) -> void:
	if _dead:
		_fall(delta)
		return
	_t += delta
	_rotor.rotate_y(delta * 36.0)
	_fan.rotate_x(delta * 60.0)
	var goal: Vector3
	var speed := SPEED
	match _phase:
		Phase.FLYBY:
			goal = global_position - Vector3(sin(_yaw), 0, cos(_yaw)) * 50.0
			goal.y = HEIGHT
			_fire_t -= delta
			if _fire_t <= 0.0:
				_fire_t = CANNON_EVERY
				var es := _enemies_in(120.0)
				if not es.is_empty():
					_shoot(es[randi() % es.size()], _cannon, 2.2, "skyguard")
			if _t > FLYBY_TIME:
				_phase = Phase.TURN_IN
				_t = 0.0
				_target = _pick_target()
				if _target == null:
					_phase = Phase.EXIT
		Phase.TURN_IN, Phase.GUN:
			if _target == null or not is_instance_valid(_target) or not _target.alive or _target.is_hidden_from(team):
				_target = _pick_target()
				if _target == null:
					_phase = Phase.EXIT
					_t = 0.0
					return
			var tp := _target.global_position
			var away := global_position - tp
			away.y = 0.0
			if away.length() < 1.0:
				away = Vector3.FORWARD
			goal = tp + away.normalized() * STANDOFF
			goal.y = tp.y + HEIGHT * 0.75
			speed = clampf(global_position.distance_to(goal) * 0.8, 4.0, SPEED)
			if _phase == Phase.TURN_IN and (global_position.distance_to(goal) < 25.0 or _t > 4.0):
				_phase = Phase.GUN
				_t = 0.0
			if _phase == Phase.GUN:
				_fire_t -= delta
				if _fire_t <= 0.0:
					_fire_t = MG_EVERY
					_shoot(_target, _mg, 1.0, "skyguard")
				if _t > GUN_TIME:
					_phase = Phase.EXIT
					_t = 0.0
		Phase.EXIT:
			goal = global_position - Vector3(sin(_yaw), 0, cos(_yaw)) * 60.0 + (Vector3(global_position.x, 0, global_position.z).normalized() * 40.0)
			goal.y = global_position.y + 30.0
			speed = SPEED * 1.2
			if _t > EXIT_TIME:
				finished.emit()
				queue_free()
				return
	# Fly: turn toward the goal at the turn rate, climb within the climb cap.
	var to := goal - global_position
	var flat := Vector3(to.x, 0, to.z)
	var turn := 0.0
	if flat.length() > 0.5:
		var want := atan2(-flat.x, -flat.z)
		if _phase == Phase.GUN:
			# Hold the stand-off but keep the nose on the target.
			var tf := _target.global_position - global_position
			want = atan2(-tf.x, -tf.z)
		turn = clampf(wrapf(want - _yaw, -PI, PI), -TURN * delta, TURN * delta)
		_yaw += turn
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var horiz := flat.normalized() * speed if _phase == Phase.GUN else fwd * speed
	if _phase == Phase.GUN and flat.length() < 3.0:
		horiz = Vector3.ZERO
	var vy := clampf(to.y * 1.2, -CLIMB, CLIMB)
	_vel = _vel.lerp(Vector3(horiz.x, vy, horiz.z), 1.0 - exp(-2.5 * delta))
	global_position += _vel * delta
	# Bank into turns, nose down with speed.
	_bank = lerpf(_bank, clampf(turn / maxf(delta, 0.001) / TURN, -1.0, 1.0) * 0.45, 1.0 - exp(-4.0 * delta))
	var pitch := -clampf(Vector2(_vel.x, _vel.z).length() / SPEED, 0.0, 1.0) * 0.18
	rotation = Vector3(pitch, _yaw, _bank)


func _enemy_centroid() -> Vector3:
	var acc := Vector3.ZERO
	var n := 0
	for e in _enemies_in(INF):
		acc += e.global_position
		n += 1
	return acc / n if n > 0 else Vector3.ZERO


func _enemies_in(r: float) -> Array[Tank]:
	var out: Array[Tank] = []
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.alive and t.team != team and not t.is_hidden_from(team) and Vector2(t.global_position.x - global_position.x, t.global_position.z - global_position.z).length() < r:
			out.append(t)
	return out


func _pick_target() -> Tank:
	if focus != null and is_instance_valid(focus) and focus.alive and not focus.is_hidden_from(team):
		return focus
	var best: Tank = null
	var best_s := INF
	for t in _enemies_in(160.0):
		var s := float(t.hp) - (600.0 if AbilityKit.is_marked(t) else 0.0)
		if s < best_s:
			best_s = s
			best = t
	return best


func _shoot(t: Tank, round: TankData, spread_deg: float, src: String) -> void:
	if owner_tank == null or not is_instance_valid(owner_tank):
		return
	var from := global_transform * Vector3(0, 0.4, -4.6)
	var aim := t.get_center() + Vector3(0, 0.5, 0) + t.velocity * 0.25
	var dir := Tank.random_in_cone((aim - from).normalized(), deg_to_rad(spread_deg))
	var s := Shell.new()
	s.setup(owner_tank, dir * 380.0, round)
	s.source = src
	s.marked_bonus = true
	s.tracer_scale = 0.6
	get_parent().add_child(s)
	s.global_position = from
	Effects.flash(get_parent(), from, Color(1.0, 0.8, 0.3), 0.8, 0.05)
	Sfx.play_at(get_parent(), Sfx.MG_BURST if round == _mg else Sfx.CHAINGUN, from, -6.0, 1.3 if round == _mg else 1.4, 14.0, 200.0)


## Relentless's EMP Heaven hit its Duo: the Skyguard breaks off and leaves (no more firing).
func leave() -> void:
	if _dead or _phase == Phase.EXIT:
		return
	_phase = Phase.EXIT
	_t = 0.0


## A shell hit its body (Shell calls this).
func take_hit(dmg: int, by: Node) -> void:
	if _dead or (by is Tank and (by as Tank).team == team):
		return
	hp -= dmg
	Effects.flash(get_parent(), global_position + Vector3(0, 1.5, 0), Color(1.0, 0.6, 0.2), 1.6, 0.2)
	if hp <= 0:
		_dead = true
		_t = 0.0
		Effects.flash(get_parent(), global_position, Color(1.0, 0.5, 0.15), 7.0, 0.5)
		Sfx.play_at(get_parent(), Sfx.EXPLOSION, global_position, 4.0, 0.9, 30.0, 400.0)
		if by is Tank:
			Events.ability_used.emit(by, "Skyguard down!")


func _fall(delta: float) -> void:
	_t += delta
	_vel.y -= 14.0 * delta
	global_position += _vel * delta
	rotate_y(delta * 3.5)
	_rotor.rotate_y(delta * 12.0)
	if fmod(_t, 0.08) < delta:
		Effects.flash(get_parent(), global_position + Vector3(0, 1.5, 0), Color(0.25, 0.24, 0.23, 0.6), 2.0, 0.9)
	if global_position.y < 0.5 or _t > 5.0:
		Effects.flash(get_parent(), global_position, Color(1.0, 0.5, 0.15), 8.0, 0.6)
		Sfx.play_at(get_parent(), Sfx.EXPLOSION, global_position, 5.0, 0.8, 30.0, 400.0)
		Events.explosion.emit(global_position, 0.8)
		finished.emit()
		queue_free()


# ---------------------------------------------------------------- model

func _build_model() -> void:
	var black := MeshUtil.material(Color(0.07, 0.075, 0.085), 0.0, 0.42, 0.4)
	var blue := MeshUtil.material(Color(0.14, 0.32, 0.88), 0.0, 0.45, 0.3)
	var white := MeshUtil.material(Color(0.88, 0.89, 0.9), 0.0, 0.5, 0.1)
	var glass := MeshUtil.material(Color(0.05, 0.09, 0.14), 0.0, 0.08, 0.6)
	var metal := MeshUtil.material(Color(0.25, 0.26, 0.28), 0.0, 0.4, 0.8)
	var oct := func(w: float, h: float, cy: float, z: float) -> PackedVector3Array:
		var hw := w * 0.5
		var hh := h * 0.5
		var c := minf(hw, hh) * 0.55
		return MeshUtil.ring(PackedVector2Array([
			Vector2(-hw + c, hh), Vector2(hw - c, hh), Vector2(hw, hh - c), Vector2(hw, -hh + c * 0.6),
			Vector2(hw - c * 0.6, -hh), Vector2(-hw + c * 0.6, -hh), Vector2(-hw, -hh + c * 0.6), Vector2(-hw, hh - c)]),
			Vector3.RIGHT, Vector3.UP, Vector3(0, cy, z))
	# Narrow attack-heli body: sharp nose, stepped tandem canopy, broad engine section, boom.
	_mesh(MeshUtil.loft([oct.call(0.5, 0.5, 0.9, -5.2), oct.call(1.2, 1.1, 1.0, -4.4), oct.call(1.6, 1.6, 1.2, -3.0),
		oct.call(1.9, 2.0, 1.35, -0.8), oct.call(1.9, 2.0, 1.4, 1.2), oct.call(1.1, 1.1, 1.7, 3.0)]), black)
	_mesh(MeshUtil.loft([oct.call(0.9, 0.5, 1.75, -4.2), oct.call(1.2, 0.9, 2.05, -3.2), oct.call(1.3, 1.0, 2.35, -1.6), oct.call(1.0, 0.6, 2.4, -0.9)]), glass)
	_mesh(MeshUtil.loft([oct.call(1.1, 1.1, 1.7, 3.0), oct.call(0.6, 0.6, 1.9, 8.2)]), black)
	# Blue and white slashes and the 07.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.04, 1.6, 0.5), Vector3(side * 0.97, 1.35, -2.2), blue, Vector3(deg_to_rad(-30), 0, 0))
		_box(Vector3(0.04, 1.6, 0.3), Vector3(side * 0.97, 1.35, -1.6), white, Vector3(deg_to_rad(-30), 0, 0))
		_box(Vector3(0.04, 1.4, 0.6), Vector3(side * 0.97, 1.4, 1.0), blue, Vector3(deg_to_rad(30), 0, 0))
		_box(Vector3(0.04, 0.9, 0.4), Vector3(side * 0.55, 1.75, 4.6), white, Vector3(deg_to_rad(30), 0, 0))
		_box(Vector3(0.04, 0.8, 0.4), Vector3(side * 0.45, 1.85, 6.0), blue, Vector3(deg_to_rad(30), 0, 0))
		var num := Label3D.new()
		num.text = "07"
		num.font_size = 160
		num.outline_size = 0
		num.pixel_size = 0.005
		num.modulate = Color(0.92, 0.92, 0.92)
		num.double_sided = false
		num.position = Vector3(side * 0.98, 1.3, -0.2)
		num.rotation.y = side * PI * 0.5
		add_child(num)
		var em := QuadMesh.new()
		em.size = Vector2(1.4, 0.7)
		var emm := StandardMaterial3D.new()
		emm.albedo_texture = preload("res://textures/tanks/emblem_skyguard.png")
		emm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		emm.alpha_scissor_threshold = 0.4
		_mesh(em, emm, Vector3(side * 0.98, 1.9, 1.6), Vector3(0, side * PI * 0.5, 0))
		# Stub wing with a rocket pod and a missile rail.
		_box(Vector3(1.6, 0.12, 0.9), Vector3(side * 1.7, 1.0, -0.3), black, Vector3(0, 0, side * deg_to_rad(-6)))
		var pod := CylinderMesh.new()
		pod.top_radius = 0.3
		pod.bottom_radius = 0.3
		pod.height = 1.5
		pod.radial_segments = 8
		_mesh(pod, blue, Vector3(side * 2.2, 0.7, -0.4), Vector3(PI * 0.5, 0, 0))
		for k in 4:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.09
			tube.bottom_radius = 0.09
			tube.height = 0.06
			tube.radial_segments = 6
			_mesh(tube, black, Vector3(side * 2.2 + (k % 2 - 0.5) * 0.24, 0.7 + (k / 2 - 0.5) * 0.24, -1.16), Vector3(PI * 0.5, 0, 0))
		_box(Vector3(0.18, 0.18, 1.6), Vector3(side * 1.45, 0.75, -0.3), metal)
	# Engine intakes and the main rotor.
	_box(Vector3(1.3, 0.6, 2.4), Vector3(0, 2.6, 0.5), black)
	_box(Vector3(1.32, 0.1, 0.5), Vector3(0, 2.92, -0.2), blue)
	_box(Vector3(0.3, 0.5, 0.3), Vector3(0, 3.1, 0.2), black)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 3.4, 0.2)
	add_child(_rotor)
	for k in 4:
		var a := k * TAU / 4.0
		_box(Vector3(0.34, 0.05, 5.4), Vector3(sin(a), 0, cos(a)) * 2.9, black, Vector3(0, a, 0), _rotor)
	var disc := CylinderMesh.new()
	disc.top_radius = 5.6
	disc.bottom_radius = 5.6
	disc.height = 0.02
	disc.radial_segments = 32
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.1, 0.1, 0.12, 0.2)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(disc, dmat, Vector3(0, 3.4, 0.2))
	# Ducted tail fan, fin and stabiliser.
	var duct := CylinderMesh.new()
	duct.top_radius = 0.95
	duct.bottom_radius = 0.95
	duct.height = 0.38
	duct.radial_segments = 16
	_mesh(duct, black, Vector3(0, 2.2, 8.8), Vector3(0, 0, PI * 0.5))
	var hole := CylinderMesh.new()
	hole.top_radius = 0.75
	hole.bottom_radius = 0.75
	hole.height = 0.42
	hole.radial_segments = 16
	_mesh(hole, metal, Vector3(0, 2.2, 8.8), Vector3(0, 0, PI * 0.5))
	_fan = Node3D.new()
	_fan.position = Vector3(0.22, 2.2, 8.8)
	add_child(_fan)
	for k in 7:
		_box(Vector3(0.05, 0.7, 0.12), Vector3(0, 0.36, 0).rotated(Vector3.RIGHT, k * TAU / 7.0), white, Vector3(k * TAU / 7.0, 0, 0), _fan)
	_box(Vector3(0.16, 2.0, 1.0), Vector3(0, 3.3, 9.1), blue, Vector3(deg_to_rad(-20), 0, 0))
	_box(Vector3(0.18, 0.8, 0.3), Vector3(0, 3.6, 9.0), white, Vector3(deg_to_rad(-20), 0, 0))
	_box(Vector3(2.4, 0.08, 0.55), Vector3(0, 1.9, 7.2), black)
	# Chin gun turret and the nose sensor.
	var ball := SphereMesh.new()
	ball.radius = 0.32
	ball.height = 0.64
	_mesh(ball, black, Vector3(0, 0.35, -3.9))
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.05
	barrel.bottom_radius = 0.07
	barrel.height = 1.2
	_mesh(barrel, metal, Vector3(0, 0.3, -4.5), Vector3(PI * 0.5, 0, 0))
	var lens := CylinderMesh.new()
	lens.top_radius = 0.14
	lens.bottom_radius = 0.18
	lens.height = 0.2
	_mesh(lens, MeshUtil.material(Color(0.3, 0.7, 1.0), 2.5), Vector3(0, 0.75, -5.1), Vector3(PI * 0.5, 0, 0))
	# Skids.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.12, 0.1, 4.2), Vector3(side * 1.05, -0.1, -0.6), black)
		for z: float in [-1.8, 0.6]:
			_box(Vector3(0.1, 0.6, 0.14), Vector3(side * 0.92, 0.2, z), black, Vector3(0, 0, side * deg_to_rad(-22)))
	# Nav lights in the team colour.
	_box(Vector3(0.14, 0.14, 0.14), Vector3(0, 0.2, 9.3), MeshUtil.material(Tank.TEAM_COLORS[team], 3.5))


func _mesh(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, pos, rot, parent)
