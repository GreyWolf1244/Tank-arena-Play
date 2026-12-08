extends Node
## Dev: Relentless HUD in a live match (INTRO=0 TEAMINTRO=0 TANK=relentless_tank). Two enemies in
## front of the player; one round fired (AMMO 2 / 3 pips), then EMP Heaven goes off: the
## shockwave, "EMP HEAVEN / 2 ENEMIES HIT", the Power Play ring spent. VIEW=victim instead shows
## the player caught in an enemy's EMP (screen flicker, EMP'D bar and tag).
## Saves user://relentless_hud.png (or relentless_hud_victim.png).
var frame := 0
var main: Node
var picks: Array = []
var victim := OS.get_environment("VIEW") == "victim"


func _ready() -> void:
	OS.set_environment("NO_TAG_PROMPT", "1")
	if OS.get_environment("TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_d: float) -> void:
	frame += 1
	var p: Tank = main.player
	if p == null:
		return
	if frame == 3:
		for n in get_tree().get_nodes_in_group("tanks"):
			if n != p and n.team != p.team and picks.size() < 2:
				picks.append(n)
				var bot := n.get_node_or_null("Bot")
				if bot != null:
					bot.process_mode = Node.PROCESS_MODE_DISABLED
		for n in get_tree().get_nodes_in_group("tanks"):
			if n != p and n.team == p.team:
				var bot := n.get_node_or_null("Bot")
				if bot != null:
					bot.process_mode = Node.PROCESS_MODE_DISABLED # nobody shoots
	var cb: Basis = main.camera.get_viewport().get_camera_3d().global_transform.basis
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var offs := [[19.0, -7.0], [25.0, 7.0]]
	if frame < 30:
		for i in picks.size():
			var t: Tank = picks[i]
			t.global_position = p.global_position + fwd * offs[i][0] + right * offs[i][1]
			t.velocity = Vector3.ZERO
			t.intent.clear()
	if frame == 30:
		p.ammo = 2
		p.reload_left = 0.9
		p.reload_total = 1.5
		if victim:
			p.kit.charge = 0.7
			p.kit.emp_hit(picks[0])
		else:
			p.kit.charge = 1.0
			p.intent.ability = true
	if frame == 31:
		p.intent.ability = false
	if frame == (31 if victim else 33): # the EMP text and flicker run on the real clock; llvmpipe frames are slow
		get_viewport().get_texture().get_image().save_png("user://relentless_hud%s.png" % ("_victim" if victim else ""))
		print("HUD SHOT")
		get_tree().quit()
