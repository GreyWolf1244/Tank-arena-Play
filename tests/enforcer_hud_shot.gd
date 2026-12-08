extends Node
## Dev: Enforcer HUD in a live match (INTRO=0 TEAMINTRO=0 TANK=enforcer). Two enemies placed in
## front of the player: one clamped, one with Electric Charge then shocked; the player has
## charged rounds and some Electric Charge of its own. Saves user://enforcer_hud.png.
var frame := 0
var main: Node
var picks: Array = []
func _ready() -> void:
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
			if n != p and n.team != p.team and picks.size() < 3:
				picks.append(n)
				n.set_physics_process(n == picks[0] or true)
				var bot := n.get_node_or_null("Bot")
				if bot != null:
					bot.process_mode = Node.PROCESS_MODE_DISABLED
	var cb: Basis = main.camera.get_viewport().get_camera_3d().global_transform.basis
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var offs := [[18.0, -6.0], [24.0, 6.5], [60.0, 0.0]]
	if frame < 30:
		for i in picks.size():
			var t: Tank = picks[i]
			t.global_position = p.global_position + fwd * offs[i][0] + right * offs[i][1]
			t.velocity = Vector3.ZERO
			t.intent.clear()
	if frame == 30:
		var cl := TreadClamp.new()
		main.arena.add_child(cl)
		cl._latch(picks[0], picks[0].get_center())
		picks[2].add_shock(40.0, p)
		picks[2].add_shock(40.0, p)
		picks[1].add_shock(100.0, p)
		p.add_shock(40.0, picks[1])
	if frame > 30:
		p.kit.passive_left = 3.2
	if frame == 52:
		get_viewport().get_texture().get_image().save_png("user://enforcer_hud.png")
		print("HUD SHOT")
		get_tree().quit()
