extends Node
## Dev: frames of the team intro under a display (Xvfb). Runs it as PLAY does with the
## broadcast intro off (INTRO=0) and saves the frame at each time in SHOTS (team intro seconds,
## default: heli, smoke+strobe, walkout, the four banner shots, finale) to OUT_DIR, printing how
## much of each banner's text box the tank covers. QUIT_AT stops early. TANK=<id> picks yours. With --write-movie the
## whole thing is recorded; set TEAMINTRO_FIXED_DT=0.0666667 with --fixed-fps 15 so the
## timeline and the music both step one frame at a time.
##   DISPLAY=:99 godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 15 res://tests/team_intro_shot.tscn
var main: Node
var shots: Array = []
var out_dir := OS.get_environment("OUT_DIR") if OS.get_environment("OUT_DIR") != "" else "/workspace/work/team_intro_shots"
var quit_at := float(OS.get_environment("QUIT_AT")) if OS.get_environment("QUIT_AT") != "" else 999.0
var f := 0
var started_frame := -1


func _ready() -> void:
	OS.set_environment("NO_TAG_PROMPT", "1")
	OS.set_environment("INTRO", "0")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var s := OS.get_environment("SHOTS")
	for v in (s if s != "" else "2.5,7.4,8.95,9.9,11.2,14.2,18.6,24.6,28.0,29.6,30.9,32.5,33.4").split(","):
		shots.append(v.to_float())
	if OS.get_environment("TANK") != "": # the player's tank (tank 5, the finale)
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	GameConfig.show_loading = true
	main = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)


func _process(_d: float) -> void:
	f += 1
	var team := main.get_node_or_null("TeamIntro") as TeamIntro
	if team == null:
		if started_frame >= 0 and f > started_frame + 30:
			print("SHOT RUN DONE")
			get_tree().quit()
		return
	if started_frame < 0:
		started_frame = f
		print("TEAMINTRO_FRAME_START ", f)
		team.finished.connect(func(): print("TEAMINTRO_FRAME_END ", f))
	if not shots.is_empty() and team._t >= shots[0]:
		var at: float = shots.pop_front()
		await RenderingServer.frame_post_draw
		var path := "%s/t%05.2f.png" % [out_dir, at]
		get_viewport().get_texture().get_image().save_png(path)
		var cov := team.banner_cover()
		print("SHOT %.2f (t=%.2f) -> %s  banners %s" % [at, team._t, path, cov])
	if team._t >= quit_at:
		get_tree().quit()
