class_name Drone
extends Node3D
## Wasp's Power Play, "Swarm of Angry Bees": an autonomous quadcopter. It flies on its own,
## circles above whatever enemy its owner is engaged with and shoots down at it (roofs are
## thin), then dives at the target and self-destructs when its 10 s are up.
## It can't be shot down (yet): it flies above the fight.

const LIFETIME := 10.0
const SPEED := 26.0
const HEIGHT := 6.5 ## above the ground under it
const ORBIT_R := 9.0
const FIRE_EVERY := 1.1 ## one machine-gun burst...
const BURST := 6 ## ...of this many rounds
const BURST_GAP := 0.07
const ROUND_SPEED := 220.0
const BLAST_DAMAGE := 160
const BLAST_RADIUS := 7.0

var owner_tank: Tank
var target: Tank
var _life := 0.0
var _fire_t := 0.6
var _orbit := 0.0
var _vel := Vector3.ZERO
var _rotors: Array[Node3D] = []
var _round := TankData.new()
var _diving := false
var _burst_left := 0
var _burst_t := 0.0


var net_visual := false ## online client copy: shows only, no damage


func _ready() -> void:
	if Net.is_host() and not net_visual:
		Net.track(self, "drone")
	_round.shell_damage = 9
	_round.shell_penetration = 75.0
	_round.shell_caliber = 25.0
	_orbit = randf() * TAU
	_build_model()


func _physics_process(delta: float) -> void:
	_life += delta
	if owner_tank == null or not is_instance_valid(owner_tank) or not owner_tank.alive:
		_explode()
		return
	if target != null and (not is_instance_valid(target) or not target.alive or target.is_hidden_from(owner_tank.team)):
		target = null # gone, or a Ghost that cloaked
	if target == null:
		target = owner_tank.kit.engaged_target()
	if _life >= LIFETIME - 0.8 and target != null:
		_diving = true
	if _life >= LIFETIME:
		_explode()
		return

	var goal: Vector3
	if _diving and target == null:
		_explode() # its target is gone: blow up where it is
		return
	if _diving:
		goal = target.get_center()
		if global_position.distance_to(goal) < 2.5:
			_explode()
			return
	elif target != null:
		_orbit += delta * 0.9
		var c := target.get_center()
		goal = c + Vector3(cos(_orbit) * ORBIT_R, 0, sin(_orbit) * ORBIT_R)
		goal.y = _ground(goal) + HEIGHT
	else:
		# Nothing to fight: hover over the owner's shoulder.
		goal = owner_tank.global_position + owner_tank.global_basis.z * 3.0 + owner_tank.global_basis.x * 2.5
		goal.y = _ground(goal) + HEIGHT - 1.5
	var want := (goal - global_position)
	var spd := SPEED * (1.6 if _diving else 1.0)
	want = want.limit_length(spd)
	_vel = _vel.lerp(want, 1.0 - exp(-4.0 * delta))
	global_position += _vel * delta

	# Face the target (or the way it flies), bank a little with speed.
	var look := (target.get_center() - global_position) if target != null else _vel
	look.y = 0.0
	if look.length() > 0.1:
		var yaw := atan2(-look.x, -look.z)
		rotation = Vector3(-0.25 * clampf(_vel.length() / SPEED, 0.0, 1.0), yaw, 0.0)
	for r in _rotors:
		r.rotate_y(delta * 60.0)

	_fire_t -= delta
	if target != null and not _diving and _fire_t <= 0.0 and _has_los():
		_fire_t = FIRE_EVERY
		_burst_left = BURST
		_burst_t = 0.0
		Sfx.play_at(get_parent(), Sfx.MG_BURST, global_position, -2.0, 1.0, 12.0, 150.0)
	if _burst_left > 0 and target != null:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_burst_t = BURST_GAP
			_burst_left -= 1
			_shoot()


func _ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 40.0, p.z), Vector3(p.x, -2.0, p.z), Tank.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else 0.0


func _has_los() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, -0.3, 0), target.get_center() + Vector3(0, 0.6, 0), Tank.LAYER_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _shoot() -> void:
	var from := global_position + Vector3(0, -0.3, 0)
	var aim := target.get_center() + Vector3(0, 0.6, 0)
	var dir := Tank.random_in_cone(aim - from, deg_to_rad(1.2))
	var s := Shell.new()
	s.setup(owner_tank, dir * ROUND_SPEED, _round)
	s.source = "drone"
	s.tracer_scale = 0.5
	get_parent().add_child(s)
	s.global_position = from
	Effects.flash(get_parent(), from, Color(1.0, 0.8, 0.2), 0.5, 0.05)


## Relentless's EMP Heaven: the drone's electronics die and it drops out of the sky without
## going off (no blast damage).
func fizzle() -> void:
	if is_queued_for_deletion():
		return
	Effects.flash(get_parent(), global_position, Color(0.5, 0.8, 1.0), 2.4, 0.3)
	Sfx.play_at(get_parent(), Sfx.SHOCK_ZAP, global_position, -4.0, 1.3, 10.0, 120.0)
	queue_free()


func _explode() -> void:
	if is_queued_for_deletion():
		return
	var c := global_position
	ExplosionFx.spawn(get_parent(), c, 0.5)
	Sfx.play_at(get_parent(), Sfx.CANNON_LIGHT, c, 2.0, 0.7, 18.0)
	if owner_tank != null and is_instance_valid(owner_tank) and not net_visual:
		for n in get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == owner_tank.team:
				continue
			var d := t.get_center().distance_to(c)
			if d < BLAST_RADIUS:
				var dmg := int(BLAST_DAMAGE * (1.0 - 0.6 * d / BLAST_RADIUS))
				if AbilityKit.titan_splash_block(t, c, owner_tank, dmg, "drone", "drone"):
					continue
				t.apply_hit(dmg, owner_tank)
				Events.shell_hit.emit({
					"shooter": owner_tank, "target": t, "zone": "drone", "position": t.get_center(),
					"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
					"overmatch": false, "source": "drone",
				})
	queue_free()


func _build_model() -> void:
	var black := MeshUtil.material(Color(0.07, 0.07, 0.08), 0.0, 0.5, 0.5)
	var yellow := MeshUtil.material(Color(0.95, 0.7, 0.08), 0.0, 0.45, 0.3)
	var glow := MeshUtil.material(Tank.TEAM_COLORS[owner_tank.team] if owner_tank else Color.CYAN, 4.0)
	var blade := MeshUtil.material(Color(0.1, 0.1, 0.1, 0.55), 0.0, 0.5, 0.0)
	blade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(Vector3(0.7, 0.22, 0.9), Vector3.ZERO, black)
	_box(Vector3(0.5, 0.1, 0.6), Vector3(0, 0.15, 0), yellow)
	_box(Vector3(0.3, 0.12, 0.05), Vector3(0, -0.02, -0.46), glow)
	_box(Vector3(0.12, 0.12, 0.12), Vector3(0, -0.2, -0.3), black) # gun pod
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var tip := Vector3(sx * 0.75, 0.05, sz * 0.7)
			var arm := _box(Vector3(0.08, 0.06, 1.05), tip * 0.5, black)
			arm.rotation.y = atan2(tip.x, tip.z)
			var motor := CylinderMesh.new()
			motor.top_radius = 0.09
			motor.bottom_radius = 0.1
			motor.height = 0.14
			motor.radial_segments = 8
			var mm := MeshInstance3D.new()
			mm.mesh = motor
			mm.material_override = yellow
			mm.position = tip
			add_child(mm)
			var rotor := Node3D.new()
			rotor.position = tip + Vector3(0, 0.09, 0)
			add_child(rotor)
			var disk := CylinderMesh.new()
			disk.top_radius = 0.38
			disk.bottom_radius = 0.38
			disk.height = 0.01
			disk.radial_segments = 16
			var dm := MeshInstance3D.new()
			dm.mesh = disk
			dm.material_override = blade
			rotor.add_child(dm)
			var bar := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.74, 0.015, 0.06)
			bar.mesh = bb
			bar.material_override = black
			rotor.add_child(bar)
			_rotors.append(rotor)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
