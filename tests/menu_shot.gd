extends Node
## Dev: renders the main menu to user://shot_menu.png.
var f := 0
func _ready() -> void:
	if OS.get_environment("TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	add_child(load("res://scenes/menu.tscn").instantiate())
func _process(_d: float) -> void:
	f += 1
	if f == (int(OS.get_environment("MENU_FRAMES")) if OS.get_environment("MENU_FRAMES") != "" else 6):
		get_viewport().get_texture().get_image().save_png("user://shot_menu.png")
		print("MENU SHOT")
		get_tree().quit()
