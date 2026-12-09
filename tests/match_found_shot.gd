extends Node
## Dev: MATCH FOUND banner stills (scripts/ui/match_found.gd) over the garage, at fixed times
## of its timeline (seek, no sound). TIMES=0.1,0.3,... (default below), OUT_DIR (default user://).
## Writes matchfound_<t>.png; "out" = 0.2 s into the fade-out. Run with a display:
##   NO_TAG_PROMPT=1 godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/match_found_shot.tscn

var times: Array = []
var banner: MatchFoundBanner
var out_dir := "user://"


func _ready() -> void:
	Credits.file = "user://progress_matchfound_shot.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("player", "tag", "GreyWolf")
	cfg.save(Credits.file)
	var want := OS.get_environment("TIMES")
	times = (want.split(",") if want != "" else ["0.10", "0.22", "0.30", "0.37", "0.45", "0.55", "0.62", "0.68", "0.75", "0.90", "1.10", "1.60", "2.40", "out"]) as Array
	if OS.get_environment("OUT_DIR") != "":
		out_dir = OS.get_environment("OUT_DIR").trim_suffix("/") + "/"
	add_child(load("res://scenes/menu.tscn").instantiate())
	for i in 30:
		await get_tree().process_frame
	banner = MatchFoundBanner.show_on(get_tree(), "TEAM DEATHMATCH", MatchFoundBanner.team_line([[1, "a", 0, 0], [2, "b", 1, 0], [3, "c", 0, 0]], true))
	await get_tree().process_frame
	for tt in times:
		if str(tt) == "out":
			banner.seek(MatchFoundBanner.HOLD)
			banner.close()
			banner.seek(MatchFoundBanner.HOLD + 0.2)
		else:
			banner.seek(float(tt))
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out_dir + "matchfound_%s.png" % str(tt))
		print("shot ", tt)
	print("MATCHFOUND SHOTS DONE")
	get_tree().quit()
