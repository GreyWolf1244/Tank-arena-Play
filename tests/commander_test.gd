extends Node3D
## Dev: Commander abilities. Eat This (3-shell volley) and Who needs a bullseye? (6 rockets
## after 3 hits in 7 s) against a Strongarm parked in front. Headless is fine.
##   godot --headless --path . res://tests/commander_test.tscn
var frame := 0
var shooter: Tank
var enemy: Tank
var shells := 0
var rocket_hits := 0
var rocket_dmg := 0
var gun_hits := 0

func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	shooter = Tank.new()
	shooter.data = load("res://data/tanks/commander.tres")
	shooter.team = 0
	shooter.respawn_delay = 0.0
	shooter.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-22, 0.2, 100))
	add_child(shooter)
	enemy = Tank.new()
	enemy.data = load("res://data/tanks/strongarm.tres")
	enemy.team = 1
	enemy.respawn_delay = 999.0
	enemy.transform = Transform3D(Basis(), Vector3(0, 0.2, 100)) # side on
	add_child(enemy)
	Events.ability_used.connect(func(t, n): if t == shooter: print("frame %d: %s" % [frame, n]))
	Events.shot_fired.connect(func(t): if t == shooter: shells += 1)
	Events.shell_hit.connect(func(info):
		if info.shooter != shooter:
			return
		if info.get("source", "") == "rocket":
			rocket_hits += 1
			rocket_dmg += info.damage
		elif info.result == ArmorMath.Result.PENETRATION:
			print("frame %d: gun pen" % frame)
			gun_hits += 1)

func _physics_process(_d: float) -> void:
	frame += 1
	var it := shooter.intent
	it.has_aim = true
	it.aim_point = enemy.get_center()
	enemy.hp = enemy.data.max_hp # keep the target alive
	if frame == 400:
		shooter.kit.charge = 1.0
		print("ready=", shooter.kit.is_ready())
	it.ability = frame == 402
	if frame == 404:
		print("volley loaded=", shooter.kit.volley_loaded)
	it.fire = frame >= 66
	if frame == 900:
		print("shells=%d gun pens=%d rocket hits=%d rocket dmg=%d" % [shells, gun_hits, rocket_hits, rocket_dmg])
		print("COMMANDER TEST DONE")
		get_tree().quit()
