extends Node
## Headless check: builds the arena, puts a shooter in front of each target angle, fires,
## and prints what the armor model decided. Run:
##   godot --headless --path . res://tests/smoke_test.tscn

var frame := 0
var results: Array = []
var arena: Node3D
var shooter: Tank
var targets: Array[Tank] = []


func _ready() -> void:
	arena = GameConfig.make_arena(OS.get_environment("MAP"))
	add_child(arena)
	shooter = _tank("res://data/tanks/strongarm.tres", 0, Vector3(0, 0.2, 111), 0.0)
	# Front-on, angled, side-on, rear-facing targets in a line 40 m ahead.
	var yaws := [180.0, 150.0, 90.0, 0.0]
	for i in yaws.size():
		targets.append(_tank("res://data/tanks/strongarm.tres", 1, Vector3(-24 + i * 16, 0.2, 95), yaws[i]))
	Events.shell_hit.connect(func(info): results.append(info))
	print("ArmorMath: 100mm @0deg eff=", ArmorMath.effective_armor(100, 0), " @60deg eff=", ArmorMath.effective_armor(100, 60))
	print("Ricochet test 75deg: ", ArmorMath.evaluate(Vector3(0, 0, -1), Vector3(sin(deg_to_rad(75)), 0, cos(deg_to_rad(75))), 100, 300, 90, false))
	print("Overmatch test 75deg on 20mm with 90mm shell: ", ArmorMath.evaluate(Vector3(0, 0, -1), Vector3(sin(deg_to_rad(75)), 0, cos(deg_to_rad(75))), 20, 300, 90, false))


func _tank(path: String, team: int, pos: Vector3, yaw: float) -> Tank:
	var t := Tank.new()
	t.data = load(path)
	t.team = team
	t.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	t.respawn_delay = 0.0
	arena.add_child(t)
	return t


func _physics_process(_delta: float) -> void:
	frame += 1
	var idx := (frame - 30) / 120
	if frame >= 30 and idx < targets.size():
		var t := targets[idx]
		shooter.intent.has_aim = true
		shooter.intent.aim_point = t.get_center() + Vector3(0, 0.3, 0)
		shooter.intent.fire = (frame - 30) % 120 == 100
		shooter.reload_left = 0.0 if shooter.intent.fire else shooter.reload_left
		shooter.dispersion = 0.0
	if frame == 30 + 120 * targets.size() + 30:
		for r in results:
			var tgt = r.target
			print("hit target#", targets.find(tgt), " zone=", r.zone, " result=", r.result, " angle=", snappedf(r.angle, 0.1), " eff=", snappedf(r.effective, 0.1), " dmg=", r.damage)
		print("shooter turret yaw=", shooter.turret.rotation_degrees.y, " on_floor=", shooter.is_on_floor(), " y=", shooter.global_position.y)
		print("target hp: ", targets.map(func(t): return t.hp))
		print("SMOKE TEST DONE, results=", results.size())
		get_tree().quit()
