extends Node
## Global signal bus. Systems talk through these signals instead of holding references to each other.

## info keys: shooter, target, zone, position, result (ArmorMath.Result or -1 for world), damage, effective, angle, overmatch
signal shell_hit(info: Dictionary)
signal shot_fired(tank: Node)
signal tank_destroyed(tank: Node, killer: Node)
signal tank_respawned(tank: Node)
signal ability_used(tank: Node, ability_name: String)
## A tank got HP back (Pulse's healing pulse or its repair drone). amount = HP actually restored.
signal tank_healed(tank: Node, amount: int, healer: Node)
## Something blew up (missiles, mines, crashing aircraft; power ~0.3 small .. 1 huge). The player camera shakes by distance.
signal explosion(pos: Vector3, power: float)
