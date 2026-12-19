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
## Lockdown's "Locked and loaded" round: always penetrates (even where the armour maths says
## ricochet), and passes through walls, cover, wrecks, enemy shield walls and aircraft (a flash
## where it goes through) until it meets its first enemy tank. A Mirage hologram on its line
## shatters and the round flies on.
var pierce := false
const PIERCE_COLOR := Color(1.0, 0.3, 0.2)
## Scatter's "Explosive ammo" (Daniel's doc): a round that would ricochet off armour explodes
## instead, a small blast that hurts every enemy tank near it (Hark's picks: EXPLO_DAMAGE within
## EXPLO_FULL m of a hull, down to EXPLO_EDGE x at EXPLO_RADIUS m; enemies only). The blast hits
## report with source "explosive" (they charge nothing).
var explosive := false
const EXPLO_DAMAGE := 60
const EXPLO_RADIUS := 4.0
const EXPLO_FULL := 1.0
const EXPLO_EDGE := 0.3
## Distance falloff (Scatter's pellets): TankData.falloff_*; 0 start = none.
var falloff_start := 0.0
var falloff_end := 0.0
var falloff_min := 1.0
var _flown := 0.0
var _announced := false

var _life := 0.0
var _ricochets := 0
var _exclude: Array[RID] = []
var _color := Color.WHITE

static var _tracer_meshes := {}
static var _tracer_mats := {}
static var _pierce_mesh: BoxMesh
static var _pierce_mat: StandardMaterial3D
static var _pierce_core: StandardMaterial3D


func setup(p_shooter: Tank, p_velocity: Vector3, d: TankData) -> void:
	shooter = p_shooter
	velocity = p_velocity
	damage = d.shell_damage
	penetration = d.shell_penetration
	caliber = d.shell_caliber
	falloff_start = d.falloff_start
	falloff_end = d.falloff_end
	falloff_min = d.falloff_min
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
	if pierce:
		# A glowing halo round the tracer and a long fading tail, so the round reads as special.
		if _pierce_mesh == null:
			_pierce_mesh = BoxMesh.new()
			_pierce_mesh.size = Vector3(0.6, 0.6, 5.0)
			_pierce_mat = StandardMaterial3D.new()
			_pierce_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_pierce_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_pierce_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_pierce_mat.albedo_color = Color(1.0, 0.3, 0.18, 0.55)
			_pierce_core = StandardMaterial3D.new()
			_pierce_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_pierce_core.albedo_color = Color(1.0, 0.92, 0.85)
		var halo := MeshInstance3D.new()
		halo.mesh = _pierce_mesh
		halo.material_override = _pierce_mat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = Vector3(0, 0, 2.6)
		add_child(halo)
		mi.material_override = _pierce_core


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
		_flown += from.distance_to(to)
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
		"source": source, "overcharged": false, "electric": electric, "fake": fake, "pierce": pierce,
		"nominal": damage,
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
	if pierce and _pierce_through(hit, zone, pos, dir):
		return
	if ghost:
		Effects.flash(get_parent(), pos, Color(1.0, 0.75, 0.4) if zone == null else Color(1.0, 0.55, 0.2), 1.4 if zone == null else 2.0, 0.2)
		queue_free()
		return
	if zone != null and zone.absorbs and zone.tank != null and zone.tank.alive:
		# A Titan's Hold the Line wall: it soaks the shell, nothing reaches the hull. Reported as a
		# blocked hit on the Titan (info.absorbed) so the shooter sees it stopped.
		info.target = zone.tank
		info.zone = "wall"
		info.result = ArmorMath.Result.NO_PENETRATION
		info.effective = zone.thickness
		info.absorbed = true
		Effects.flash(get_parent(), pos, Color(0.45, 0.95, 1.0), 2.2, 0.25)
		Effects.flash(get_parent(), pos - dir * 0.2, Color(1.0, 1.0, 1.0, 0.8), 1.0, 0.12)
		if not fake and zone.tank.kit != null:
			zone.tank.kit.absorb_hit(damage, shooter)
		Events.shell_hit.emit(info)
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

	_flown += global_position.distance_to(pos)
	var fall := falloff_at(_flown)
	var ev := ArmorMath.evaluate(dir, normal, zone.thickness, penetration * maxf(fall, 0.7) if fall < 1.0 else penetration, caliber)
	if overcharged and ev.result == ArmorMath.Result.NO_PENETRATION:
		ev.result = ArmorMath.Result.PENETRATION
	if pierce:
		ev.result = ArmorMath.Result.PENETRATION # guaranteed, ricochet angles too
	info.overcharged = overcharged
	info.target = zone.tank
	info.zone = zone.zone_name
	info.result = ev.result
	info.effective = ev.effective
	info.angle = ev.angle
	info.overmatch = ev.overmatch

	if ev.result == ArmorMath.Result.PENETRATION and zone.tank.kit != null \
			and zone.tank.kit.titan_blocks(pos - dir * 10.0, zone.zone_name):
		# A Titan in Hold the Line: its front and sides can't be hurt. Reported as blocked.
		info.result = ArmorMath.Result.NO_PENETRATION
		info.shielded = true
		Effects.flash(get_parent(), pos, Color(0.45, 0.95, 1.0), 1.8, 0.2)
		Events.shell_hit.emit(info)
		queue_free()
		return
	if explosive and ev.result == ArmorMath.Result.RICOCHET and not ghost:
		# Explosive ammo: no bounce, a small blast right here.
		info.exploded = true
		Events.shell_hit.emit(info)
		explode_at(pos)
		queue_free()
		return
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
			var dmg := damage if pierce else ArmorMath.roll_damage(damage) # the pierce round is flat
			if fall < 1.0:
				dmg = maxi(int(round(dmg * fall)), 1)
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


## Pierce round: true when it goes on through what it hit (the caller returns). Walls, cover,
## the ground, wrecks, enemy shield walls and aircraft: a flash and on. A Mirage hologram:
## shattered, and on. The first living enemy tank stops it (false: the usual armour path).
func _pierce_through(hit: Dictionary, zone: ArmorZone, pos: Vector3, dir: Vector3) -> bool:
	var through := false
	if zone == null:
		through = true
	elif zone.tank == null or not zone.tank.alive:
		through = true # a wreck
	elif zone.absorbs:
		through = true # a Titan's wall: the pierce round goes through it like any shield wall
	elif zone.tank is MirageHologram:
		through = true
		if not ghost and not fake and not (zone.tank as MirageHologram).gone:
			(zone.tank as MirageHologram).vanish("shot")
	if not through:
		return false
	_exclude.append(hit.collider.get_rid())
	if zone != null and zone.tank != null and not zone.absorbs:
		for rid in zone.tank.armor_rids: # the whole hull, not plate by plate
			_exclude.append(rid)
	Effects.flash(get_parent(), pos, Color(1.0, 0.4, 0.25), 2.2, 0.25)
	Effects.flash(get_parent(), pos + dir * 0.6, Color(1.0, 0.85, 0.7, 0.8), 1.2, 0.12)
	global_position = pos + dir * 0.05
	return true


## Damage share at `d` m flown (1 = full).
func falloff_at(d: float) -> float:
	if falloff_start <= 0.0 or falloff_end <= falloff_start or d <= falloff_start:
		return 1.0
	return lerpf(1.0, falloff_min, clampf((d - falloff_start) / (falloff_end - falloff_start), 0.0, 1.0))


## Explosive ammo blast at `at`: damages enemy tanks near it (fake shells only show it).
func explode_at(at: Vector3) -> void:
	var parent := get_parent()
	PowerPlayFx.scatter_blast(parent, at, EXPLO_RADIUS)
	if fake or shooter == null or not is_instance_valid(shooter):
		return
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == null or not t.alive or t.team == shooter.team:
			continue
		var dd := StickyMine.distance_to_tank(t, at)
		var dmg := explo_damage_at(dd)
		if dmg <= 0:
			continue
		if AbilityKit.titan_splash_block(t, at, shooter, dmg, "blast", "explosive"):
			continue
		t.apply_hit(dmg, shooter)
		Events.shell_hit.emit({
			"shooter": shooter, "target": t, "zone": "blast", "position": t.get_center(),
			"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
			"overmatch": false, "source": "explosive",
		})


## Explosive ammo damage at `d` m from a hull (0 inside).
static func explo_damage_at(d: float) -> int:
	if d <= EXPLO_FULL:
		return EXPLO_DAMAGE
	if d > EXPLO_RADIUS:
		return 0
	return int(round(EXPLO_DAMAGE * lerpf(1.0, EXPLO_EDGE, (d - EXPLO_FULL) / (EXPLO_RADIUS - EXPLO_FULL))))
