extends Node3D
## Dev: Ripoff. Chain gun belt (20 rounds, 0.3 s, 7 s reload), Fast as what? (below 80% HP,
## 3 hits), and Controlled Destruction flown by the bot autopilot into a Strongarm, then a
## player-flown missile with no input (it should dive into the ground). Headless is fine.
var frame := 0
var shooter: Tank
var enemy: Tank
var shots := 0
var pens := 0
var guided_dmg := 0
var log_fast := false

func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	shooter = Tank.new()
	shooter.data = load("res://data/tanks/ripoff.tres")
	shooter.team = 0
	shooter.respawn_delay = 0.0
	shooter.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-22, 0.2, 100))
	add_child(shooter)
	enemy = Tank.new()
	enemy.data = load("res://data/tanks/strongarm.tres")
	enemy.team = 1
	enemy.respawn_delay = 999.0
	enemy.transform = Transform3D(Basis(), Vector3(0, 0.2, 100))
	add_child(enemy)
	Events.ability_used.connect(func(t, n): if t == shooter: print("frame %d: %s" % [frame, n]))
	Events.shot_fired.connect(func(t): if t == shooter: shots += 1)
	Events.shell_hit.connect(func(info):
		if info.shooter != shooter:
			return
		if info.get("source", "") == "guided":
			guided_dmg += info.damage
			print("frame %d: guided hit %d dmg, enemy hp %d" % [frame, info.damage, enemy.hp])
		elif info.result == ArmorMath.Result.PENETRATION:
			pens += 1)

func _physics_process(_d: float) -> void:
	frame += 1
	var it := shooter.intent
	it.has_aim = true
	it.aim_point = enemy.get_center()
	if frame < 700:
		enemy.hp = enemy.data.max_hp
	it.fire = frame >= 60 and frame < 600
	if frame == 60 + 180:
		print("after 3 s: shots=%d ammo=%d reloading=%s" % [shots, shooter.ammo, shooter.clip_reloading])
	if frame == 300:
		shooter.hp = 700 # below 80%: Fast as what? should trigger on the next 3 hits
	if frame == 600:
		print("10 s of fire: shots=%d pens=%d charge=%.2f speed_mult=%.2f" % [shots, pens, shooter.kit.charge, shooter.speed_mult])
	if frame == 640:
		shooter.kit.charge = 1.0
		shooter.is_player = false
	it.ability = frame == 642
	if frame == 644:
		print("guiding=%s reveal blue=%s" % [shooter.kit.is_guiding(), AbilityKit.revealed_for(0)])
	if frame == 1100:
		print("guided damage=%d enemy alive=%s guiding=%s reveal blue=%s" % [guided_dmg, enemy.alive, shooter.kit.is_guiding(), AbilityKit.revealed_for(0)])
	if frame == 1400:
		print("reveal blue 5 s later=%s" % AbilityKit.revealed_for(0))
		var gm := GuidedMissile.new()
		gm.owner_tank = shooter
		gm.player_controlled = true
		add_child(gm)
		gm.launch_from(shooter, Vector3(1, 0, 0))
		gm.exploded.connect(func(): print("frame %d: player missile exploded at y<=%.1f" % [frame, gm.global_position.y]))
	if frame in [1430, 1480] and OS.get_environment("SHOTS") != "":
		get_viewport().get_texture().get_image().save_png("user://ripoff_missile_%d.png" % frame)
	if frame == 2300:
		print("RIPOFF TEST DONE")
		get_tree().quit()
