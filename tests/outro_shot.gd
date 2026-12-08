extends Node
## Dev: end-of-match cinematic. Builds a match, hands the player 7 kills, ends it and saves
## frames (with a display) at cinematic times in SHOTS (default "0.6,1.8,2.4,3.2,4.4,5.5,7.2,8.8").
## Run with --fixed-fps 15 so frames are evenly spaced even under llvmpipe.
##   LOSE=1 for the defeat banner, MODE=tdm for KILLS instead of SCORE.
var main: Node
var frame := 0
var end_t := -1.0
var shots: Array = []
var done := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameConfig.show_loading = false
	get_tree().root.add_child.call_deferred(load("res://tests/return_watch.gd").new())
	if OS.get_environment("TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	if OS.get_environment("MODE") == "tdm":
		GameConfig.mode = GameConfig.MODE_TDM
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var s := OS.get_environment("SHOTS")
	for v in (s if s != "" else "0.6,1.8,2.4,3.2,4.4,5.5,7.2,8.8").split(","):
		shots.append(v.to_float())

func _process(_d: float) -> void:
	frame += 1
	if not is_instance_valid(main):
		if LoadingScreen.returning == null:
			print("OUTRO BACK IN GARAGE frame=", frame, " scene=", get_tree().current_scene.name if get_tree().current_scene else "-")
			get_tree().quit()
		return
	var g: MatchState = main.game
	if frame % 60 == 0:
		print("frame ", frame, " over=", g.over, " outro=", main.has_node("Outro"), " ms=", Time.get_ticks_msec())
	if frame == 4:
		var crew := main.get_node_or_null("Callouts") as Callouts
		if crew != null:
			crew.spoke.connect(func(cat, len): print("VOICE %s (%.2f s) frame=%d outro=%s music_bus=%.1f dB" % [cat, len, frame, main.has_node("Outro"), Music.bus_db()]))
	if frame == 5:
		g.stats[main.player] = {"kills": 7, "zone": 24.0, "damage": 2840, "assists": 3}
		if OS.get_environment("LOSE") == "1":
			g.score[1] = 100.0
		else:
			g.score[0] = 100.0
	var outro := main.get_node_or_null("Outro") as EndCinematic
	if outro != null:
		var t: float = outro._t
		for st in shots:
			if t >= st and not done.has(st):
				done[st] = true
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("user://outro_%04d.png" % int(st * 100))
				if st == shots[1]:
					for tk in outro._tanks:
						print("  tank ", tk.name, " ", tk.global_position, " vis=", tk.is_visible_in_tree())
					print("  banner ", outro._banner.global_position if outro._banner else null, " fwd+z=", outro._banner.global_basis.z if outro._banner else null)
					print("  cam ", outro._cam.global_position, " looks ", -outro._cam.global_basis.z, " current=", outro._cam.current)
					for c in main.arena.get_children():
						if c is StaticBody3D and c.position.distance_to(EndCinematic.LIP) < 1.0:
							for m in c.get_children():
								if m is MeshInstance3D:
									print("  ramp aabb ", m.global_transform * m.get_aabb())
									break
				print("  music bus %.1f dB" % Music.bus_db())
				print("OUTRO t=%.2f mvp=%s skid=%.1f stop=%s cam=%s" % [t, outro._mvp.name if outro._mvp else "-", outro._skid_v, outro._stop_t, Vector3i(outro._cam.global_position)])
	if LoadingScreen.returning != null and not has_meta("left"):
		set_meta("left", frame)
		print("OUTRO LEAVING frame=", frame)
	if has_meta("left") and LoadingScreen.returning == null:
		print("OUTRO BACK IN GARAGE frame=", frame, " scene=", get_tree().current_scene.name if get_tree().current_scene else "-")
		get_tree().quit()
	if frame > 1500:
		print("OUTRO TIMEOUT")
		get_tree().quit()
