extends Node3D
## Dev: HAMR-9 lock-on + missiles. Player-style lock (aim, click) on an enemy behind a wall;
## prints the target's HP before and after. Renders user://missile_N.png when not headless.
var frame := 0
var shooter: Tank
var enemy: Tank
var cam := Camera3D.new()
var shots := 0

func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var data: TankData = load("res://data/tanks/hamr-9.tres")
	shooter = Tank.new()
	shooter.data = data
	shooter.team = 0
	shooter.is_player = true
	shooter.number_index = 6
	shooter.respawn_delay = 0.0
	shooter.transform = Transform3D(Basis(), Vector3(0, 0, 96))
	add_child(shooter)
	enemy = Tank.new()
	enemy.data = load("res://data/tanks/strongarm.tres")
	enemy.team = 1
	enemy.respawn_delay = 0.0
	enemy.transform = Transform3D(Basis(), Vector3(0, 0, 50))
	add_child(enemy)
	add_child(cam)
	cam.fov = 60.0
	cam.look_at_from_position(Vector3(14, 6, 100), Vector3(0, 8, 72), Vector3.UP)
	cam.make_current()

func _physics_process(_d: float) -> void:
	frame += 1
	var it := shooter.intent
	it.has_aim = true
	it.aim_point = enemy.get_center()
	if frame == 10:
		shooter.kit.marks = AbilityKit.STRIKE_MARKS
		print("HP before ", enemy.hp, " ready=", shooter.kit.is_ready())
	it.ability = frame == 12
	it.fire = frame >= 16 and frame <= 18
	if frame == 14:
		print("targeting=", shooter.kit.targeting, " locked=", shooter.kit.locked != null)
	if frame == 20:
		print("missiles launched, targeting=", shooter.kit.targeting, " marks=", shooter.kit.marks)
	if frame == 400:
		print("HP after ", enemy.hp, " alive=", enemy.alive, " ammo=", shooter.ammo)
		print("MISSILE TEST DONE")
		get_tree().quit()

func _process(_d: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var at := [40, 70, 95, 120]
	if shots < at.size() and frame >= at[shots]:
		get_viewport().get_texture().get_image().save_png("user://missile_%d.png" % shots)
		shots += 1
