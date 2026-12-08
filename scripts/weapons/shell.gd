class_name Shell
extends Node3D
## A fast tank shell. Each physics frame it ray-casts the distance it travels, so it can't skip
## through thin armor plates. On hitting armor it runs the WoT Blitz armor rules (ArmorMath).

const GRAVITY := 4.0
const MAX_LIFETIME := 3.0
const MAX_RICOCHETS := 1

var shooter: Tank
var velocity := Vector3.ZERO
var damage := 0
var penetration := 0.0
var caliber := 0.0
var source := "" ## "" for the tank's gun, "drone" for a Wasp drone's rounds
var tracer_scale := 1.0
var marked_bonus := false ## Skyguard rounds: 1.5x on enemies marked by "You can't hide"
## Vehement's Overcharge: the armour can't stop it (a ricochet still bounces, and the bounce
## spends the charge), and a penetration sets the target on fire (Burn I).
var overcharged := false
## Enforcer's charged rounds ("Oh. You thought."): a hit that deals damage adds Electric Charge.
var electric := false
## Online client: the host's shell, shown here. It flies and flashes where it lands; the host
## decides what it did.
var ghost := false
## Mirage's holograms fire fake shells: the armour rules run and the hit is reported like any
## other (info.fake = true), so the target sees the hit marker, damage number and shake, but
## nobody loses HP and nothing charges or burns.
var fake := false
var _announced := false

var _life := 0.0
var _ricochets := 0
var _exclude: Array[RID] = []
var _color := Color.WHITE

static var _tracer_meshes := {}
static var _tracer_mats := {}


func setup(p_shooter: Tank, p_velocity: Vector3, d: TankData) -> void:
	shooter = p_shooter
	velocity = p_velocity
	damage = d.shell_damage
	penetration = d.shell_penetration
	caliber = d.shell_caliber
	_exclude = shooter.armor_rids.duplicate()
	_exclude.append(shooter.get_rid())
	_color = Tank.TEAM_COLORS[shooter.team].lerp(Color.WHITE, 0.35)


func _ready() -> void:
	# Shared mesh and material per size/colour: thousands of shells, a handful of resources.
	var mi := MeshInstance3D.new()
	if not _tracer_meshes.has(tracer_scale):
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.14, 2.2) * tracer_scale
		_tracer_meshes[tracer_scale] = bm
	mi.mesh = _tracer_meshes[tracer_scale]
	if not _tracer_mats.has(_color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = _color
		_tracer_mats[_color] = mat
	mi.material_override = _tracer_mats[_color]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, 1.1) # tracer trails behind the tip
	add_child(mi)


func _physics_process(delta: float) -> void:
	if not _announced:
		_announced = true
		if not ghost and Net.is_host():
			Net.shell_spawned(self)
	_life += delta
	if _life > MAX_LIFETIME:
		queue_free()
		return
	velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, _exclude)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		_orient()
	else:
		_handle_hit(hit)


func _orient() -> void:
	var v := velocity.normalized()
	if v.length_squared() > 0.0 and absf(v.y) < 0.999:
		look_at(global_position + v, Vector3.UP)


func _handle_hit(hit: Dictionary) -> void:
	var pos: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var zone := hit.collider as ArmorZone
	var dir := velocity.normalized()
	var info := {
		"shooter": shooter, "target": null, "zone": "", "position": pos,
		"result": -1, "damage": 0, "effective": 0.0, "angle": 0.0, "overmatch": false,
		"source": source, "overcharged": false, "electric": electric, "fake": fake,
	}
	if zone != null and zone.tank != null and zone.tank.alive and zone.tank.team == shooter.team:
		# No friendly fire: the shell passes through teammates.
		_exclude.append(zone.get_rid())
		global_position = pos + dir * 0.05
		return
	if zone == null and hit.collider is Node and hit.collider.has_meta("shield_team") and hit.collider.get_meta("shield_team") == shooter.team:
		# Your own team's shield wall lets your shots through.
		_exclude.append(hit.collider.get_rid())
		global_position = pos + dir * 0.05
		return
	if ghost:
		Effects.flash(get_parent(), pos, Color(1.0, 0.75, 0.4) if zone == null else Color(1.0, 0.55, 0.2), 1.4 if zone == null else 2.0, 0.2)
		queue_free()
		return
	if zone == null and hit.collider is Node and hit.collider.has_meta("aircraft"):
		# An aircraft (Duo's Skyguard): enemies' shells damage it, friendly ones pass through.
		var air: Node = hit.collider.get_meta("aircraft")
		if is_instance_valid(air) and air.team != shooter.team:
			if not fake:
				air.take_hit(damage, shooter)
			Effects.flash(get_parent(), pos, Color(1.0, 0.6, 0.2), 1.4, 0.2)
			queue_free()
			return
		_exclude.append(hit.collider.get_rid())
		global_position = pos + dir * 0.05
		return
	if zone == null or zone.tank == null or not zone.tank.alive:
		# Terrain, cover, or a wreck.
		Effects.flash(get_parent(), pos, Color(1.0, 0.75, 0.4), 1.4, 0.2)
		Events.shell_hit.emit(info)
		queue_free()
		return

	var ev := ArmorMath.evaluate(dir, normal, zone.thickness, penetration, caliber)
	if overcharged and ev.result == ArmorMath.Result.NO_PENETRATION:
		ev.result = ArmorMath.Result.PENETRATION
	info.overcharged = overcharged
	info.target = zone.tank
	info.zone = zone.zone_name
	info.result = ev.result
	info.effective = ev.effective
	info.angle = ev.angle
	info.overmatch = ev.overmatch

	match ev.result:
		ArmorMath.Result.RICOCHET:
			Effects.flash(get_parent(), pos, Color(0.6, 0.85, 1.0), 1.0, 0.15)
			Events.shell_hit.emit(info)
			_ricochets += 1
			overcharged = false
			if _ricochets > MAX_RICOCHETS:
				queue_free()
				return
			velocity = velocity.bounce(normal) * 0.8
			penetration *= 0.75
			_exclude.append(zone.get_rid())
			global_position = pos + normal * 0.05
			_orient()
		ArmorMath.Result.NO_PENETRATION:
			Effects.flash(get_parent(), pos, Color(0.85, 0.85, 0.9), 1.2, 0.18)
			Events.shell_hit.emit(info)
			queue_free()
		_:
			var dmg := ArmorMath.roll_damage(damage)
			if marked_bonus and AbilityKit.is_marked(zone.tank):
				dmg = int(dmg * AbilityKit.MARK_BONUS)
			info.damage = dmg
			Effects.flash(get_parent(), pos, Color(1.0, 0.5, 0.15), 2.4, 0.3)
			if fake:
				Events.shell_hit.emit(info) # looks and reports like a hit; deals nothing
				queue_free()
				return
			zone.tank.apply_hit(dmg, shooter)
			if overcharged and zone.tank.alive:
				Burn.apply(zone.tank, shooter)
			if electric and zone.tank.alive and dmg > 0:
				zone.tank.add_shock(Tank.SHOCK_PER_HIT, shooter)
			Events.shell_hit.emit(info)
			queue_free()
