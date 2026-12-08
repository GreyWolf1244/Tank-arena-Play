extends Node
## Dev: Ghost in a live match (INTRO=0 TEAMINTRO=0). VIEW=own (TANK=ghost): the player cloaks;
## shows the HUD's CLOAKED timer and the see-through own tank. VIEW=enemy (TANK=strongarm,
## BOT_TANKS=...,ghost,...): two red tanks set up in front of the player, the Ghost among them
## cloaked: no plate or name tag over it. Saves user://ghost_hud_<view>.png.
var frame := 0
var main: Node
var picks: Array = []
var view := "own"
func _ready() -> void:
	view = OS.get_environment("VIEW") if OS.get_environment("VIEW") != "" else "own"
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
		var ghost: Tank = null
		var other: Tank = null
		for n in get_tree().get_nodes_in_group("tanks"):
			if n != p and n.team != p.team:
				if n.data.model == "ghost" and ghost == null:
					ghost = n
				elif other == null:
					other = n
		picks = [other, ghost] if ghost != null else [other]
		# Every bot stands down, so nobody shoots the cloak off before the shot.
		for t in get_tree().get_nodes_in_group("tanks"):
			var bot: Node = t.get_node_or_null("Bot")
			if bot != null:
				bot.process_mode = Node.PROCESS_MODE_DISABLED
				t.intent.clear()
	var cb: Basis = main.camera.get_viewport().get_camera_3d().global_transform.basis
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var offs := [[22.0, -7.0], [15.0, 3.5]]
	if frame < 30:
		for i in picks.size():
			var t: Tank = picks[i]
			t.global_position = p.global_position + fwd * offs[i][0] + right * offs[i][1]
			t.velocity = Vector3.ZERO
			t.intent.clear()
	if frame == 29:
		get_viewport().get_texture().get_image().save_png("user://ghost_hud_%s_before.png" % view)
	if frame == 30:
		if view == "own":
			p.kit.charge = 1.0
			p.kit._activate()
		elif picks.size() > 1:
			picks[1].kit.charge = 1.0
			picks[1].kit._activate()
	if frame == 30 + 69 and picks.size() > 1:
		var gg: Tank = picks[1]
		print("ghost at ", gg.global_position, " cloaked ", gg.is_cloaked(), " look ", gg._cloak_look, " drawn ", gg._visual_meshes.filter(func(m): return m.visible).size(), " paused ", get_tree().paused, " pm ", gg.process_mode, " can_process ", gg.can_process())
	if frame == 30 + 70:
		get_viewport().get_texture().get_image().save_png("user://ghost_hud_%s.png" % view)
		print("HUD SHOT ", view)
		get_tree().quit()
