extends Node
## Dev: progression stills (needs a display). SHOT=locked|research|offer|shop|results,
## OUT=path. Uses user://progress_shot_prog.cfg, never the real profile.
##   locked   fresh profile, Ghost on the pad (LOCKED - needs ...)
##   research fresh profile with 520 XP, Wasp on the pad (RESEARCHING bar)
##   offer    Wasp just unlocked on the Progression page: the offer popup over it
##   ready    Wasp READY TO UNLOCK: the Progression page
##   shop     Commander, Pulse, Vehement in the shop, 7,200 credits (Vehement too dear)
##   results  a match ended with OUTRO=0: results screen with the +XP line
var f := 0
var shot := ""
var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	shot = OS.get_environment("SHOT")
	Credits.file = "user://progress_shot_prog.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	var cfg := ConfigFile.new()
	cfg.set_value("player", "tag", "GreyWolf")
	cfg.save(Credits.file)
	Progression.set_unlock_all(0)
	match shot:
		"locked":
			GameConfig.tank_path = "res://data/tanks/strongarm.tres"
		"research":
			Progression.add_xp(520)
		"offer":
			Credits._save_total(1500)
			Progression.add_xp(900)
			Progression.unlock_ready()
			Progression.just_unlocked.clear()
		"ready":
			Progression.add_xp(900)
			ProgressionPage.anim_speed = 0.0
		"shop":
			Credits._save_total(7200)
			Progression._save({"owned": ["strongarm", "wasp", "hamr-9"], "target": "ghost", "xp": 1240, "shop": ["commander", "pulse", "vehement"], "offer": []})
		"results":
			Progression.add_xp(300)
	if shot == "results":
		GameConfig.tank_path = "res://data/tanks/strongarm.tres"
		main = load("res://scenes/main.tscn").instantiate()
		add_child(main)
		return
	add_child(load("res://scenes/menu.tscn").instantiate())


func _process(_d: float) -> void:
	f += 1
	var menu := get_node_or_null("MainMenu")
	if menu == null:
		for c in get_children():
			if c is MainMenu:
				menu = c
	if f == 3 and menu != null:
		match shot:
			"locked":
				menu._select_tank(9) # Ghost
			"research":
				menu._select_tank(1) # Wasp
			"shop":
				menu.open_shop()
			"ready":
				menu.open_progression()
			"offer":
				menu.open_progression()
				menu._open_offer("WASP UNLOCKED!")
	if shot == "results" and f == 20 and main != null:
		main.game._stat(main.player).kills = 4
		main.game._stat(main.player).damage = 1830
		main.game._stat(main.player).zone = 48.0
		main.game.score[0] = 100.0
		main.game.score[1] = 71.0
		main.game._end()
	var at := 40 if shot == "results" else 12
	if f == at:
		var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://shot_prog.png"
		get_viewport().get_texture().get_image().save_png(out)
		print("PROG SHOT ", shot, " -> ", out)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
		get_tree().quit()
