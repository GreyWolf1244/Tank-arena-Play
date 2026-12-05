extends Node3D
## Dev: Duo. Gun hits mark the target (You can't hide), 3 kills arm Death from the sky, and the
## Skyguard flies its flyby, gun run and exit against three Strongarms. Then a second Skyguard
## is shot down. Headless is fine. SHOTS=1 with a display saves a few frames of the heli.
var frame := 0
var duo: Tank
var enemies: Array[Tank] = []
var sky_dmg := {"flyby": 0, "gun": 0}
var marked_seen := false
var sky_res := {0: 0, 1: 0, 2: 0} ## Skyguard rounds that struck armour: pen / no pen / ricochet
var heli: Skyguard

func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	duo = Tank.new()
	duo.data = load("res://data/tanks/duo.tres")
	duo.team = 0
	duo.respawn_delay = 0.0
	duo.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.2, 100))
	add_child(duo)
	for i in 3:
		var e := Tank.new()
		var kinds: PackedStringArray = OS.get_environment("ENEMIES").split(",") if OS.get_environment("ENEMIES") != "" else PackedStringArray(["strongarm", "strongarm", "strongarm"])
		e.data = load("res://data/tanks/%s.tres" % kinds[i % kinds.size()])
		e.team = 1
		e.respawn_delay = 999.0
		e.transform = Transform3D(Basis(), Vector3(10 + i * 9, 0.2, 92 + i * 8))
		add_child(e)
		enemies.append(e)
	Events.ability_used.connect(func(t, n): if t == duo: print("frame %d: %s" % [frame, n]))
	Events.shell_hit.connect(func(info):
		if info.shooter != duo or info.target == null:
			return
		if info.get("source", "") == "skyguard" and info.result >= 0:
			sky_res[info.result] += 1
		if info.get("source", "") == "skyguard" and info.damage > 0:
			sky_dmg["gun" if heli != null and heli._phase >= Skyguard.Phase.GUN else "flyby"] += info.damage
		elif info.get("source", "") == "":
			print("frame %d: gun hit result=%d, marked=%s" % [frame, info.result, AbilityKit.is_marked(info.target)]))

func _physics_process(_d: float) -> void:
	frame += 1
	var it := duo.intent
	it.has_aim = true
	it.aim_point = enemies[0].get_center()
	it.fire = frame > 60 and frame < 200
	for e in enemies:
		e.hp = maxi(e.hp, 400)
	if frame == 210:
		duo.kit.marks = 2
		Events.tank_destroyed.emit(enemies[2], duo) # a third kill
		print("kills=%d ready=%s" % [duo.kit.marks, duo.kit.is_ready()])
	it.ability = frame == 212
	if frame == 214:
		heli = duo.kit.skyguard
		print("skyguard up=%s at %s" % [duo.kit.skyguard_up(), heli.global_position if heli else "-"])
	if heli != null and is_instance_valid(heli) and frame % 60 == 0:
		print("t=%.1f phase=%d pos=%s target=%s" % [frame / 60.0, heli._phase, heli.global_position.round(), heli._target.name if heli._target else "-"])
	if OS.get_environment("SHOTS") != "" and frame == 2:
		var c := Camera3D.new()
		c.name = "ShotCam"
		add_child(c)
		c.make_current()
	if OS.get_environment("SHOTS") != "" and heli != null and is_instance_valid(heli):
		var c: Camera3D = get_node("ShotCam")
		var hp := heli.global_position
		c.global_position = hp + Vector3(9, -2, -14).rotated(Vector3.UP, heli.rotation.y)
		c.look_at(hp + Vector3(0, 1.5, 0))
	if frame in [330, 420, 560] and OS.get_environment("SHOTS") != "":
		get_viewport().get_texture().get_image().save_png("user://duo_heli_%d.png" % frame)
	if frame == 1300:
		print("skyguard damage flyby=%d gun=%d  up=%s" % [sky_dmg.flyby, sky_dmg.gun, duo.kit.skyguard_up()])
		var tot: int = sky_res[0] + sky_res[1] + sky_res[2]
		print("skyguard armour hits=%d pen=%d nopen=%d rico=%d  pen rate=%.0f%%" % [tot, sky_res[0], sky_res[1], sky_res[2], 100.0 * sky_res[0] / maxf(tot, 1)])
		var h := Skyguard.new()
		h.owner_tank = duo
		h.team = 0
		add_child(h)
		h.enter_from(duo)
		h.take_hit(500, enemies[0])
		h.take_hit(400, enemies[0])
		h.take_hit(300, duo) # friendly: ignored
		print("shot down: dead=%s hp=%d" % [h._dead, h.hp])
	if frame == 1700:
		print("DUO TEST DONE")
		get_tree().quit()
