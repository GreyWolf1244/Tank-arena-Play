class_name AbilityKit
extends Node
## Each tank's two abilities. The active (F) charges up over time and from damage you deal;
## press F at 100% to fire it. The passive triggers on its own when its condition is met.
##
##   Volt     Phase Dash (dash forward, shells pass through)   | Adrenal Surge (low HP: speed boost)
##   Bastion  Shield Wall (barrier in front, your team's shots pass) | Reactive Plating (3 hits in 5 s: +30% armor)
##   Lancer   Overcharge (instant reload, next shot +50% dmg/pen)    | Steady Lock (zoomed and still: tighter, faster aim)
##   Medic-X  Repair Pulse (heal self and nearby allies)            | Nanite Repair (5 s untouched: regenerate)
##   Inferno  Afterburner (3 s flame cone, ignores armor)           | Last Stand (explodes on death)

const INFO := {
	"volt": ["Phase Dash", "Adrenal Surge", 9.0],
	"bastion": ["Shield Wall", "Reactive Plating", 12.0],
	"lancer": ["Overcharge", "Steady Lock", 10.0],
	"medic-x": ["Repair Pulse", "Nanite Repair", 11.0],
	"inferno": ["Afterburner", "Last Stand", 10.0],
}
const DAMAGE_CHARGE := 1.0 / 1000.0 ## charge gained per point of damage dealt

var tank: Tank
var id := ""
var active_name := ""
var passive_name := ""
var charge_time := 10.0 ## seconds to fill from empty without dealing damage
var charge := 0.0 ## 0..1

## Seconds left on each running effect (for the HUD).
var active_left := 0.0
var passive_left := 0.0
var passive_cooldown := 0.0

var _hit_times: Array[float] = []
var _since_damage := 99.0
var _still_zoomed := 0.0
var _flame_tick := 0.0
var _shield: StaticBody3D
var _last_hp := 0
var _ghost := false


func _ready() -> void:
	id = tank.data.display_name.to_lower()
	var info: Array = INFO.get(id, ["Ability", "Passive", 10.0])
	active_name = info[0]
	passive_name = info[1]
	charge_time = info[2]
	_last_hp = tank.data.max_hp
	Events.shell_hit.connect(_on_shell_hit)
	tank.hp_changed.connect(_on_hp_changed)
	tank.destroyed.connect(_on_destroyed)
	tank.respawned.connect(_on_respawned)


func is_ready() -> bool:
	return charge >= 1.0


func _physics_process(delta: float) -> void:
	if not tank.alive:
		return
	_since_damage += delta
	charge = minf(charge + delta / charge_time, 1.0)
	if tank.intent.ability and is_ready():
		_activate()
	_tick_active(delta)
	_tick_passive(delta)
	_apply_modifiers()


# ---------------------------------------------------------------- active

func _activate() -> void:
	charge = 0.0
	var fx_pos := tank.get_center()
	match id:
		"volt":
			active_left = 1.1
			tank.current_speed = tank.data.forward_speed * 2.4
			Effects.flash(tank.get_parent(), fx_pos, Color(0.4, 0.9, 1.0), 5.0, 0.3)
		"bastion":
			active_left = 6.0
			_spawn_shield()
		"lancer":
			active_left = 0.0
			tank.reload_left = 0.0
			tank.shot_mult = 1.5
			Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(0.8, 0.5, 1.0), 2.5, 0.4)
		"medic-x":
			active_left = 0.6
			for n in tank.get_tree().get_nodes_in_group("tanks"):
				var t := n as Tank
				if t.alive and t.team == tank.team and t.global_position.distance_to(tank.global_position) < 24.0:
					t.heal(int(t.data.max_hp * 0.35))
					Effects.flash(t.get_parent(), t.get_center(), Color(0.4, 1.0, 0.5), 4.0, 0.5)
			Effects.flash(tank.get_parent(), fx_pos, Color(0.4, 1.0, 0.5), 12.0, 0.5)
		"inferno":
			active_left = 3.0
			_flame_tick = 0.0
	Events.ability_used.emit(tank, active_name)


func _tick_active(delta: float) -> void:
	if active_left <= 0.0:
		return
	active_left = maxf(active_left - delta, 0.0)
	match id:
		"volt":
			if active_left > 0.4:
				tank.current_speed = maxf(tank.current_speed, tank.data.forward_speed * 2.0)
		"bastion":
			if active_left <= 0.0 and is_instance_valid(_shield):
				_shield.queue_free()
		"inferno":
			_flame_tick -= delta
			if _flame_tick <= 0.0:
				_flame_tick = 0.15
				_flame()


func _spawn_shield() -> void:
	if is_instance_valid(_shield):
		_shield.queue_free()
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.set_meta("shield_team", tank.team)
	var size := Vector3(7.5, 3.4, 0.5)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.4, 0.85, 1.0, 0.35)
	mi.material_override = mat
	body.add_child(mi)
	tank.get_parent().add_child(body)
	var fwd := -tank.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	body.global_position = tank.global_position + fwd * 6.5 + Vector3(0, size.y * 0.5, 0)
	body.global_basis = Basis.looking_at(fwd, Vector3.UP)
	_shield = body


## Flame cone along the gun: hurts enemies in range directly (fire ignores armor).
func _flame() -> void:
	var origin := tank.get_muzzle_position()
	var dir := tank.get_gun_direction()
	for d: float in [3.0, 7.0, 11.0, 15.0]:
		Effects.flash(tank.get_parent(), origin + dir * d, Color(1.0, 0.45 + d * 0.02, 0.1), 1.2 + d * 0.18, 0.18)
	var space := tank.get_world_3d().direct_space_state
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team:
			continue
		var to := t.get_center() - origin
		if to.length() > 19.0 or dir.angle_to(to) > deg_to_rad(28.0):
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, t.get_center(), Tank.LAYER_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		t.apply_hit(38, tank)
		_on_damage_dealt(38)


# ---------------------------------------------------------------- passive

func _tick_passive(delta: float) -> void:
	passive_cooldown = maxf(passive_cooldown - delta, 0.0)
	passive_left = maxf(passive_left - delta, 0.0)
	match id:
		"volt":
			if passive_cooldown <= 0.0 and tank.hp < tank.data.max_hp * 0.3:
				passive_left = 4.0
				passive_cooldown = 30.0
		"bastion":
			var now := Time.get_ticks_msec() / 1000.0
			while not _hit_times.is_empty() and now - _hit_times[0] > 5.0:
				_hit_times.pop_front()
			if passive_cooldown <= 0.0 and _hit_times.size() >= 3:
				passive_left = 6.0
				passive_cooldown = 20.0
				_hit_times.clear()
		"lancer":
			if tank.intent.zoom and absf(tank.current_speed) < 0.6:
				_still_zoomed += delta
			else:
				_still_zoomed = 0.0
			if _still_zoomed > 1.5:
				passive_left = 0.2
		"medic-x":
			if _since_damage > 5.0 and tank.hp < tank.data.max_hp:
				passive_left = 0.2
				tank.heal(maxi(1, int(tank.data.max_hp * 0.025 * delta + 0.5)))


func _apply_modifiers() -> void:
	var speed := 1.0
	var disp := 1.0
	var aim := 1.0
	var armor := 1.0
	if id == "volt":
		if active_left > 0.0:
			speed *= 2.0
		if passive_left > 0.0:
			speed *= 1.4
		var ghost := active_left > 0.0
		if ghost != _ghost:
			_ghost = ghost
			tank.set_ghost(ghost)
	if id == "bastion" and passive_left > 0.0:
		armor = 1.3
	if id == "lancer" and passive_left > 0.0:
		disp = 0.6
		aim = 1.8
	tank.speed_mult = speed
	tank.dispersion_mult = disp
	tank.aim_mult = aim
	if id == "bastion":
		for z in tank.armor_zones:
			if z.base_thickness < 0.0:
				z.base_thickness = z.thickness
			z.thickness = z.base_thickness * armor


# ---------------------------------------------------------------- events

func _on_shell_hit(info: Dictionary) -> void:
	if info.target == tank:
		_hit_times.append(Time.get_ticks_msec() / 1000.0)
	elif info.shooter == tank and info.target != null and info.result == ArmorMath.Result.PENETRATION:
		_on_damage_dealt(info.damage)


func _on_damage_dealt(amount: int) -> void:
	charge = minf(charge + amount * DAMAGE_CHARGE, 1.0)


func _on_hp_changed(hp: int, _max_hp: int) -> void:
	if hp < _last_hp:
		_since_damage = 0.0
	_last_hp = hp


func _on_destroyed() -> void:
	active_left = 0.0
	passive_left = 0.0
	_ghost = false
	tank.set_ghost(false)
	if is_instance_valid(_shield):
		_shield.queue_free()
	if id == "inferno":
		_last_stand()


## Inferno's death blast: heavy damage to enemies close by, falling off with distance.
func _last_stand() -> void:
	var c := tank.get_center()
	Effects.flash(tank.get_parent(), c, Color(1.0, 0.5, 0.1), 16.0, 0.7)
	Effects.flash(tank.get_parent(), c, Color(1.0, 0.9, 0.5), 8.0, 0.4)
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team:
			continue
		var d := t.get_center().distance_to(c)
		if d < 14.0:
			t.apply_hit(int(380.0 * (1.0 - d / 14.0) + 80.0), tank)


func _on_respawned() -> void:
	_hit_times.clear()
	_since_damage = 99.0
	_last_hp = tank.data.max_hp


func get_passive_status() -> String:
	if passive_left > 0.0:
		return "ACTIVE"
	if passive_cooldown > 0.0:
		return "%ds" % int(ceil(passive_cooldown))
	return "armed"
