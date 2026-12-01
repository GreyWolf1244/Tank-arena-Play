class_name ArmorMath
extends RefCounted
## WoT Blitz style armor rules:
## - effective armor = thickness / cos(impact angle)
## - ricochet above 70 degrees, unless the shell overmatches (caliber > 3x thickness)
## - penetration rolls +-5%, damage rolls +-25%

const RICOCHET_ANGLE := 70.0
const OVERMATCH_RATIO := 3.0
const PEN_ROLL := 0.05
const DAMAGE_ROLL := 0.25

enum Result { PENETRATION, NO_PENETRATION, RICOCHET }


static func impact_angle_deg(shell_dir: Vector3, surface_normal: Vector3) -> float:
	var c := clampf(absf(shell_dir.normalized().dot(surface_normal.normalized())), 0.0, 1.0)
	return rad_to_deg(acos(c))


static func effective_armor(thickness: float, angle_deg: float) -> float:
	return thickness / maxf(cos(deg_to_rad(minf(angle_deg, 89.0))), 0.0175)


static func evaluate(shell_dir: Vector3, normal: Vector3, thickness: float, penetration: float, caliber: float, roll := true) -> Dictionary:
	var angle := impact_angle_deg(shell_dir, normal)
	var overmatch := caliber > thickness * OVERMATCH_RATIO
	var eff := effective_armor(thickness, angle)
	var pen := penetration
	if roll:
		pen *= randf_range(1.0 - PEN_ROLL, 1.0 + PEN_ROLL)
	var result := Result.PENETRATION
	if angle > RICOCHET_ANGLE and not overmatch:
		result = Result.RICOCHET
	elif pen < eff:
		result = Result.NO_PENETRATION
	return {
		"result": result,
		"angle": angle,
		"effective": eff,
		"penetration": pen,
		"overmatch": overmatch,
	}


static func roll_damage(damage: int) -> int:
	return int(round(damage * randf_range(1.0 - DAMAGE_ROLL, 1.0 + DAMAGE_ROLL)))
