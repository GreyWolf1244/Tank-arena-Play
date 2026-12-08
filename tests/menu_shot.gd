extends Node
## Dev: renders the main menu to user://shot_menu.png.
var f := 0
func _ready() -> void:
	if OS.get_environment("TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	if OS.get_environment("CREDITS_TICK") != "":
		# Garage credit counter after a match: a scratch profile with 1,250 saved, 250 just earned.
		Credits.file = "user://progress_shot.cfg"
		var cfg := ConfigFile.new()
		cfg.set_value("progress", "credits", 1250)
		cfg.save(Credits.file)
		Credits.pending_tick = int(OS.get_environment("CREDITS_TICK"))
	add_child(load("res://scenes/menu.tscn").instantiate())
func _process(_d: float) -> void:
	f += 1
	if f == (int(OS.get_environment("MENU_FRAMES")) if OS.get_environment("MENU_FRAMES") != "" else 6):
		get_viewport().get_texture().get_image().save_png("user://shot_menu.png")
		print("MENU SHOT")
		get_tree().quit()
