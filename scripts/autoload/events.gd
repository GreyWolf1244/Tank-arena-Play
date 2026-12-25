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
## Enforcer's tread clamp latched on `tank` (by = the Enforcer).
signal tank_clamped(tank: Node, by: Node)
## Electric Charge reached 100 on `tank`: it's shocked (stunned) for 3 s.
signal tank_shocked(tank: Node, by: Node)
## A tank lost HP to `attacker` (gun, missiles, mines, burn...). amount = HP actually taken.
signal tank_damaged(tank: Node, amount: int, attacker: Node)
## Relentless's EMP Heaven caught `tank` (by = the Relentless). stopped = what it shut down
## ("cloak", "drone", ... comma-separated; empty when no Power Play was running).
signal tank_emped(tank: Node, by: Node, stopped: String)
## The "Tank models" setting changed (GameSettings: "detailed" or "classic"). Tanks with a
## Meshy model rebuild their look; pages showing tank art refresh.
signal tank_models_changed(value: String)
