class_name StickyMine
extends Node3D
## Vehement's Power Play "Go boom" (Daniel's doc 2026-12-07): a sticky mine lobbed out of the
## gun. It sticks to the first thing it hits (a wall, the floor, an enemy tank; on a tank it
## rides along, on the turret it turns with the turret), arms for FUSE seconds with faster and
## faster beeps, then explodes: 400 to anything within DIRECT_RANGE of the blast, falling off
## to 30% at RADIUS (Hark's picks), and the tank it's stuck to always takes the full 400.
## Enemies only, like everything else in the game: allies and Vehement itself take nothing and
## the mine flies through teammates. It ignores armour (it's an HE charge on the hull).

signal exploded

const DAMAGE := 400
const RADIUS := 8.0 ## m from the tank's hull surface, Hark's pick
const DIRECT_RANGE := 2.0 ## m: full damage this close
const EDGE := 0.3 ## share of DAMAGE at RADIUS
const FUSE := 1.0 ## seconds stuck before it blows (doc: "for a second")
const SPEED := 55.0 ## launch speed, m/s
const GRAVITY := 16.0
const MAX_FLIGHT := 4.0

var owner_tank: Tank
var team := 0
var velocity := Vector3.ZERO
var stuck := false
var stuck_tank: Tank ## the enemy it's riding on, if any
var _stuck_node: Node3D
var _local := Transform3D.IDENTITY
var _life := 0.0
var _fuse := 0.0
var _beeps := 0
var _trail_t := 0.0
var _exclude: Array[RID] = []
var _light_mat: StandardMaterial3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _body: Node3D
var _done := false


## Fires the mine from `t`'s muzzle toward `aim` on a low ballistic arc (or straight along
## the barrel, a little raised, when the point is out of reach).
func launch(t: Tank, aim: Vector3) -> void:
	owner_tank = t
	team = t.team
	_exclude = t.armor_rids.duplicate()
	_exclude.append(t.get_rid())
	var from := t.get_muzzle_position()
	global_position = from
	velocity = ballistic(from, aim, SPEED, GRAVITY)
	if velocity == Vector3.ZERO:
		velocity = (t.get_gun_direction() + Vector3(0, 0.12, 0)).normalized() * SPEED


## Low-arc launch velocity from `from` to hit `to`, or ZERO if it's out of range.
static func ballistic(from: Vector3, to: Vector3, v: float, g: float) -> Vector3:
	var d := to - from
	var flat := Vector3(d.x, 0, d.z)
	var x := flat.length()
	if x < 0.5:
		return Vector3.ZERO
	var y := d.y
	var disc := v * v * v * v - g * (g * x * x + 2.0 * y * v * v)
	if disc < 0.0:
		return Vector3.ZERO
	var ang := atan((v * v - sqrt(disc)) / (g * x))
	return flat.normalized() * cos(ang) * v + Vector3.UP * sin(ang) * v


var net_visual := false ## online client copy: Net poses it, it does nothing


func _ready() -> void:
	_build_model()
	if Net.is_host() and not net_visual:
		Net.track(self, "mine")


func _physics_process(delta: float) -> void:
	if _done:
		return
	_life += delta
	if not stuck:
		_fly(delta)
		return
	# Ride along with whatever it's stuck to.
	if _stuck_node != null:
		if is_instance_valid(_stuck_node):
			global_transform = _stuck_node.global_transform * _local
		else:
			_stuck_node = null
	_fuse += delta
	# Beeps at 0, 0.4, 0.7, 0.88 s; the light blinks with them.
	var beep_at := [0.0, 0.4, 0.7, 0.88]
	if _beeps < beep_at.size() and _fuse >= beep_at[_beeps]:
		_beeps += 1
		Sfx.play_at(get_parent(), Sfx.MINE_BEEP, global_position, 0.0, 1.0 + _beeps * 0.06, 10.0, 90.0)
	var since: float = _fuse - beep_at[maxi(_beeps - 1, 0)]
	var blink := exp(-since * 14.0)
	_light_mat.emission_energy_multiplier = 1.0 + 5.0 * blink
	_halo.scale = Vector3.ONE * (0.6 + 0.9 * blink + _fuse * 0.5)
	_halo_mat.albedo_color.a = 0.25 + 0.5 * blink
	if _fuse >= FUSE:
		explode()


func _fly(delta: float) -> void:
	if _life > MAX_FLIGHT:
		explode()
		return
	velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, _exclude)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		_body.rotate_object_local(Vector3.RIGHT, delta * 14.0)
		_trail_t -= delta
		if _trail_t <= 0.0:
			_trail_t = 0.03
			Effects.flash(get_parent(), global_position, Color(1.0, 0.55, 0.2, 0.55), 0.7, 0.25)
		return
	var col: Object = hit.collider
	var zone := col as ArmorZone
	var passthrough := false
	if zone != null and zone.tank != null and zone.tank.team == team:
		passthrough = true # teammates (alive or wrecked): no friendly fire, fly on through
	elif zone == null and col is Node and (col.has_meta("aircraft") or (col.has_meta("shield_team") and col.get_meta("shield_team") == team)):
		passthrough = true
	if passthrough:
		_exclude.append(hit.rid)
		global_position = hit.position + velocity.normalized() * 0.05
		return
	if zone != null and zone.absorbs:
		zone = null # a Titan's wall: it sticks there like on any wall, not to the hull
	_stick(hit.position, hit.normal, zone)


func _stick(pos: Vector3, normal: Vector3, zone: ArmorZone) -> void:
	stuck = true
	var up := normal.normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	global_transform = Transform3D(Basis(x, up, x.cross(up).normalized()), pos + up * 0.06)
	_body.rotation = Vector3.ZERO
	if zone != null and zone.tank != null:
		stuck_tank = zone.tank
		_stuck_node = zone # rides on the hull, or on the turret for turret plates
		_local = zone.global_transform.affine_inverse() * global_transform
	Sfx.play_at(get_parent(), Sfx.MINE_STICK, pos, 2.0, 0.9, 14.0, 140.0)
	Effects.flash(get_parent(), pos, Color(1.0, 0.7, 0.3, 0.8), 1.2, 0.15)


## Distance from `p` to the tank's hull box (0 inside), so a big tank is hurt by a blast
## at its far end too.
static func distance_to_tank(t: Tank, p: Vector3) -> float:
	var l := t.to_local(p)
	var s := t.data.hull_size
	var top := Tank.GROUND_CLEARANCE + s.y + t.data.turret_size.y
	var c := Vector3(clampf(l.x, -s.x * 0.5, s.x * 0.5), clampf(l.y, 0.0, top), clampf(l.z, -s.z * 0.5, s.z * 0.5))
	return l.distance_to(c)


## Damage a tank `d` m from the blast takes.
static func damage_at(d: float) -> int:
	if d <= DIRECT_RANGE:
		return DAMAGE
	if d > RADIUS:
		return 0
	return int(round(DAMAGE * lerpf(1.0, EDGE, (d - DIRECT_RANGE) / (RADIUS - DIRECT_RANGE))))


## Relentless's EMP Heaven: the fuse dies and the mine drops off as a dud.
func fizzle() -> void:
	if _done:
		return
	_done = true
	Effects.flash(get_parent(), global_position, Color(0.5, 0.8, 1.0), 1.8, 0.25)
	queue_free()


func is_live() -> bool:
	return not _done and not is_queued_for_deletion()


func explode() -> void:
	if _done:
		return
	_done = true
	var at := global_position
	var parent := get_parent()
	PowerPlayFx.mine_blast(parent, at, RADIUS)
	if owner_tank != null and is_instance_valid(owner_tank):
		for n in get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == team:
				continue
			var d := distance_to_tank(t, at)
			var dmg := DAMAGE if t == stuck_tank else damage_at(d)
			if dmg <= 0:
				continue
			if AbilityKit.titan_splash_block(t, at, owner_tank, dmg, "mine", "mine"):
				continue
			t.apply_hit(dmg, owner_tank)
			Events.shell_hit.emit({
				"shooter": owner_tank, "target": t, "zone": "mine", "position": t.get_center(),
				"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
				"overmatch": false, "source": "mine", "overcharged": false,
			})
	exploded.emit()
	queue_free()


func _build_model() -> void:
	_body = Node3D.new()
	_body.scale = Vector3.ONE * 1.25
	add_child(_body)
	var dark := MeshUtil.material(Color(0.12, 0.12, 0.11), 0.0, 0.5, 0.7)
	var band := MeshUtil.material(Color(1.0, 0.48, 0.08), 1.2, 0.5, 0.2)
	_light_mat = MeshUtil.material(Color(1.0, 0.25, 0.1), 2.0, 0.3, 0.0)
	var puck := CylinderMesh.new()
	puck.top_radius = 0.3
	puck.bottom_radius = 0.36
	puck.height = 0.18
	puck.radial_segments = 14
	_part(puck, Vector3(0, 0.09, 0), dark)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.365
	ring.bottom_radius = 0.365
	ring.height = 0.05
	ring.radial_segments = 14
	_part(ring, Vector3(0, 0.07, 0), band)
	var cap := SphereMesh.new()
	cap.radius = 0.1
	cap.height = 0.14
	cap.radial_segments = 10
	cap.rings = 5
	_part(cap, Vector3(0, 0.2, 0), _light_mat)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var claw := BoxMesh.new()
		claw.size = Vector3(0.08, 0.06, 0.2)
		var mi := _part(claw, Vector3(sin(a) * 0.36, 0.02, cos(a) * 0.36), dark)
		mi.rotation.y = a
	_halo = MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.5
	hs.height = 1.0
	hs.radial_segments = 10
	hs.rings = 5
	_halo.mesh = hs
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.albedo_color = Color(1.0, 0.35, 0.1, 0.3)
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = Vector3(0, 0.2, 0)
	_halo.scale = Vector3.ONE * 0.6
	add_child(_halo)


func _part(mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)
	return mi
