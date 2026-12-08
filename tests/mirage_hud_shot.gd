extends Node
## Dev: Mirage in a live match. VIEW=own (TANK=mirage): the player deploys Holographic Copies;
## the HUD's HOLOGRAMS bar and the two tinted holograms fanning out ahead. VIEW=enemy
## (TANK=strongarm, BOT_TANKS=...,mirage,...): a red Mirage in front of the player deploys; the
## three look the same, and the shot is taken right after a hologram's fake hit lands on the
## player (red flash, damage number, HP bar flicker; real HP unchanged). VIEW=perk: the player's
## The real me (both holograms dispelled by time). Saves user://mirage_hud_<view>.png.
var frame := 0
var main: Node
var view := "own"
var red_mirage: Tank
var fake_at := -1
var hp_before := 0
var shot_done := false


func _ready() -> void:
	view = OS.get_environment("VIEW") if OS.get_environment("VIEW") != "" else "own"
	if OS.get_environment("TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		if main.player != null and info.target == main.player and info.get("fake", false) and info.result == ArmorMath.Result.PENETRATION and fake_at < 0:
			fake_at = frame
			print("fake hit on the player: -%d (hp %d)" % [info.damage, main.player.hp]))


func _process(_d: float) -> void:
	frame += 1
	var p: Tank = main.player
	if p == null or shot_done:
		return
	if frame == 3:
		for t in get_tree().get_nodes_in_group("tanks"):
			if t != p and t.team != p.team and t.data.model == "mirage" and red_mirage == null:
				red_mirage = t
			var bot: Node = t.get_node_or_null("Bot")
			if bot != null:
				bot.process_mode = Node.PROCESS_MODE_DISABLED
				t.intent.clear()
	var cb: Basis = main.camera.get_viewport().get_camera_3d().global_transform.basis
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	if view == "enemy" and red_mirage != null and frame < 30:
		red_mirage.global_position = p.global_position + fwd * 30.0
		red_mirage.velocity = Vector3.ZERO
		red_mirage.look_at(p.global_position, Vector3.UP, true)
		red_mirage._yaw = red_mirage.global_basis.get_euler().y
	if frame == 30:
		hp_before = p.hp
		if view == "own" or view == "perk":
			p.kit.charge = 1.0
			p.kit._activate()
		elif red_mirage != null:
			red_mirage.kit.charge = 1.0
			red_mirage.kit._activate()
	if view == "perk" and frame == 60:
		for h in p.kit.holos:
			h.life_left = 0.01
	var shoot := false
	if view == "own" and frame == 30 + 60:
		shoot = true
	if view == "perk" and frame == 30 + 50:
		shoot = true
	if view == "enemy" and fake_at > 0 and frame >= fake_at + 1 and frame <= fake_at + 3:
		get_viewport().get_texture().get_image().save_png("user://mirage_hud_enemy_f%d.png" % (frame - fake_at))
		var hud: Hud = main.hud
		print("frame +%d fake age %.2f s flash %.2f" % [frame - fake_at, Time.get_ticks_msec() / 1000.0 - float(hud._fake_hit[1]), hud._hit_flash])
		shoot = frame == fake_at + 3
	if frame == 30 + 600:
		shoot = true
		print("no fake hit on the player in time")
	if shoot:
		get_viewport().get_texture().get_image().save_png("user://mirage_hud_%s.png" % view)
		print("HUD SHOT ", view, " player hp ", p.hp, " (before ", hp_before, ")")
		shot_done = true
		get_tree().quit()
