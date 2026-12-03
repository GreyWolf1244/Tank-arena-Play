class_name AbilityKit
extends Node
## Each tank's two abilities (Daniel's design doc, Dec 3 2026):
##   Power Play  charges up and fires with F.
##   Perk        passive, triggers by itself when its condition is met.
##
##   Strongarm  Relentless: every penetrating hit on an enemy tank earns a Relentless Mark.
##              At 4 marks, F spends them: reload time -50% and armor -10% for 5 s.
##              (Marks don't build while Relentless is running, and reset on death.)
##              Veteran at this: when HP drops to 30%, +15% armor and speed for 8 s,
##              once per life.
##
##   Wasp       Swarm of Angry Bees: charges over time (20 s). F launches an autonomous drone
##              that hunts the enemy you're engaged with (last one you hit, else the one
##              nearest your aim) and shoots down at it, then dives and self-destructs at 10 s.
##              Speed Demon: each penetrating hit with your gun gives a Speed Mark for 5 s:
##              +10% top speed and -10% reload time each, up to 3 (a 4th refreshes the oldest).
##
## Power Plays that charge over time use charge_time; mark-based ones fill `charge` from marks.
## Drone rounds (info.source == "drone") don't earn marks.

const INFO := {
	"strongarm": ["Relentless", "Veteran at this", 0.0],
	"wasp": ["Swarm of Angry Bees", "Speed Demon", 20.0],
}
const DAMAGE_CHARGE := 1.0 / 1000.0 ## time-charged Power Plays: charge per point of damage dealt

const RELENTLESS_MARKS := 4
const RELENTLESS_TIME := 5.0
const RELENTLESS_RELOAD := 0.5
const RELENTLESS_ARMOR := 0.9
const VETERAN_HP := 0.3
const VETERAN_TIME := 8.0
const VETERAN_BONUS := 1.15
const DRONE_TIME := 10.0
const SPEED_MARKS := 3
const SPEED_MARK_TIME := 5.0
const ENGAGED_MEMORY := 8.0

var tank: Tank
var id := ""
var active_name := ""
var passive_name := ""
var charge_time := 10.0 ## seconds to fill from empty (0 = not time-charged)
var charge := 0.0 ## 0..1
var marks := 0

## Seconds left on each running effect (for the HUD).
var active_left := 0.0
var passive_left := 0.0
var passive_cooldown := 0.0
var passive_used := false
var speed_marks: Array[float] = [] ## seconds left on each Speed Mark

var _engaged: Tank
var _engaged_t := 99.0
var _drone: Node3D


func _ready() -> void:
	id = tank.data.display_name.to_lower()
	var info: Array = INFO.get(id, ["Power Play", "Perk", 10.0])
	active_name = info[0]
	passive_name = info[1]
	charge_time = info[2]
	Events.shell_hit.connect(_on_shell_hit)
	tank.destroyed.connect(_on_destroyed)
	tank.respawned.connect(_on_respawned)


func is_ready() -> bool:
	return charge >= 1.0 and active_left <= 0.0


func uses_marks() -> bool:
	return id == "strongarm"


func _physics_process(delta: float) -> void:
	if not tank.alive:
		return
	if charge_time > 0.0:
		charge = minf(charge + delta / charge_time, 1.0)
	elif uses_marks():
		charge = float(marks) / RELENTLESS_MARKS
	_engaged_t += delta
	if tank.intent.ability and is_ready():
		_activate()
	active_left = maxf(active_left - delta, 0.0)
	_tick_passive(delta)
	_apply_modifiers()


# ---------------------------------------------------------------- Power Play

func _activate() -> void:
	charge = 0.0
	match id:
		"strongarm":
			marks = 0
			active_left = RELENTLESS_TIME
			tank.reload_left *= RELENTLESS_RELOAD
			Effects.flash(tank.get_parent(), tank.get_center(), Color(1.0, 0.55, 0.15), 6.0, 0.35)
			Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(1.0, 0.8, 0.4), 2.5, 0.3)
		"wasp":
			active_left = DRONE_TIME
			var d := Drone.new()
			d.owner_tank = tank
			d.target = engaged_target()
			tank.get_parent().add_child(d)
			d.global_position = tank.get_center() + Vector3(0, 2.5, 0) + tank.global_basis.z * 1.5
			_drone = d
			Effects.flash(tank.get_parent(), d.global_position, Color(1.0, 0.8, 0.2), 2.5, 0.3)
	Events.ability_used.emit(tank, active_name)


## The enemy this tank is fighting: the last one it hit (recently), else the one nearest
## its aim point, else the nearest it can see.
func engaged_target() -> Tank:
	if _engaged != null and is_instance_valid(_engaged) and _engaged.alive and _engaged_t < ENGAGED_MEMORY:
		return _engaged
	var space := tank.get_world_3d().direct_space_state
	var best: Tank = null
	var best_score := INF
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team:
			continue
		var d := t.global_position.distance_to(tank.global_position)
		if d > 120.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(tank.get_center() + Vector3(0, 1.5, 0), t.get_center(), Tank.LAYER_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		var score := d
		if tank.intent.has_aim:
			score = minf(score, t.global_position.distance_to(tank.intent.aim_point) * 0.5)
		if score < best_score:
			best_score = score
			best = t
	return best


# ---------------------------------------------------------------- Perk

func _tick_passive(delta: float) -> void:
	passive_cooldown = maxf(passive_cooldown - delta, 0.0)
	passive_left = maxf(passive_left - delta, 0.0)
	match id:
		"strongarm":
			if not passive_used and tank.hp <= tank.data.max_hp * VETERAN_HP:
				passive_used = true
				passive_left = VETERAN_TIME
				Effects.flash(tank.get_parent(), tank.get_center(), Color(0.95, 0.85, 0.3), 5.0, 0.4)
				Events.ability_used.emit(tank, passive_name)
		"wasp":
			for i in range(speed_marks.size() - 1, -1, -1):
				speed_marks[i] -= delta
				if speed_marks[i] <= 0.0:
					speed_marks.remove_at(i)
			passive_left = speed_marks.max() if not speed_marks.is_empty() else 0.0


func _apply_modifiers() -> void:
	var speed := 1.0
	var armor := 1.0
	var reload := 1.0
	var glow := 1.0
	if id == "strongarm":
		if active_left > 0.0:
			reload *= RELENTLESS_RELOAD
			armor *= RELENTLESS_ARMOR
			glow = 2.2
		if passive_left > 0.0:
			armor *= VETERAN_BONUS
			speed *= VETERAN_BONUS
	if id == "wasp":
		var n := speed_marks.size()
		speed *= 1.0 + 0.1 * n
		reload *= 1.0 - 0.1 * n
		glow = 1.0 + 0.4 * n
	tank.speed_mult = speed
	tank.reload_mult = reload
	tank.set_glow(glow)
	for z in tank.armor_zones:
		if z.base_thickness < 0.0:
			z.base_thickness = z.thickness
		z.thickness = z.base_thickness * armor


# ---------------------------------------------------------------- events

func _on_shell_hit(info: Dictionary) -> void:
	if info.shooter != tank or info.target == null or not (info.target is Tank):
		return
	var t := info.target as Tank
	if t.team == tank.team:
		return
	var from_gun: bool = info.get("source", "") == ""
	if from_gun:
		_engaged = t
		_engaged_t = 0.0
	if info.result != ArmorMath.Result.PENETRATION or not from_gun:
		return
	if id == "wasp":
		if speed_marks.size() < SPEED_MARKS:
			speed_marks.append(SPEED_MARK_TIME)
		else:
			var oldest := 0
			for i in speed_marks.size():
				if speed_marks[i] < speed_marks[oldest]:
					oldest = i
			speed_marks[oldest] = SPEED_MARK_TIME
		return
	if uses_marks():
		if active_left <= 0.0:
			marks = mini(marks + 1, RELENTLESS_MARKS)
	elif charge_time > 0.0:
		charge = minf(charge + info.damage * DAMAGE_CHARGE, 1.0)


func _on_destroyed() -> void:
	active_left = 0.0
	passive_left = 0.0
	marks = 0
	charge = 0.0
	speed_marks.clear()
	_apply_modifiers()


func _on_respawned() -> void:
	passive_used = false
	marks = 0
	charge = 0.0


## Short status for the HUD's Power Play line ("2/4 MARKS", "READY", "3.2 s").
func get_active_status() -> String:
	if active_left > 0.0:
		return "%.1f s" % active_left
	if is_ready():
		return "READY"
	if uses_marks():
		return "%d/%d MARKS" % [marks, RELENTLESS_MARKS]
	return "%d%%" % int(charge * 100.0)


func get_passive_status() -> String:
	if id == "wasp":
		return "%d/%d MARKS" % [speed_marks.size(), SPEED_MARKS] + ("  %.0f s" % ceil(passive_left) if passive_left > 0.0 else "")
	if passive_left > 0.0:
		return "ACTIVE %.0f s" % ceil(passive_left)
	if id == "strongarm":
		return "used" if passive_used else "at 30% HP"
	if id == "wasp":
		return "%d/%d MARKS" % [speed_marks.size(), SPEED_MARKS] + ("  %.0f s" % ceil(passive_left) if passive_left > 0.0 else "")
	if passive_cooldown > 0.0:
		return "%ds" % int(ceil(passive_cooldown))
	return "armed"
