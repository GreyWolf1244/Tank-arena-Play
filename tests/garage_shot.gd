extends Node
## Dev: garage menu stills (Daniel's menu rework, 2026-12-08). SHOT=clean|neon|neon_wide|
## collection|progression|mode|shop (comma list; default all). Writes user://garage_<shot>.png.
## Uses a scratch profile (Wasp researched 520/800 XP, 7,400 credits, Ripoff in the shop) so
## every panel has something in it. Run with a display:
##   NO_TAG_PROMPT=1 godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/garage_shot.tscn

var shots: Array = []
var menu: MainMenu
var f := 0
var cur := ""


func _ready() -> void:
	Credits.file = "user://progress_garage_shot.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "credits", 7400)
	cfg.set_value("progress", "owned", ["strongarm", "wasp", "hamr-9"])
	cfg.set_value("progress", "target", "ghost")
	cfg.set_value("progress", "xp", 1720)
	cfg.set_value("progress", "shop", ["mirage", "vehement"])
	cfg.set_value("progress", "offer", [])
	cfg.set_value("player", "tag", "GreyWolf")
	cfg.save(Credits.file)
	GameConfig.tank_path = "res://data/tanks/hamr-9.tres"
	var want := OS.get_environment("SHOT")
	shots = (want.split(",") if want != "" else ["clean", "neon", "collection", "progression", "mode", "shop"]) as Array
	menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	_next()


func _next() -> void:
	if shots.is_empty():
		print("GARAGE SHOTS DONE")
		get_tree().quit()
		return
	cur = shots.pop_front()
	f = 0
	if menu.has_method("close_panels"):
		menu.close_panels()
	var g := menu._garage
	g.hold_camera = false
	match cur:
		"neon":
			g.hold_camera = true
			var p := g.neon_sign.global_position
			g.camera.look_at_from_position(p + Vector3(3.0, -1.2, 11.0), p + Vector3(0, -0.2, 0), Vector3.UP)
		"neon_wide":
			g.hold_camera = true
			g.camera.look_at_from_position(Vector3(2.0, 2.6, 3.0), g.neon_sign.global_position + Vector3(1.5, -1.5, 0), Vector3.UP)
		"collection":
			menu.open_collection()
		"progression":
			menu.open_progression()
		"mode":
			menu.open_mode_menu()
		"shop":
			menu.open_shop()


func _process(_d: float) -> void:
	if cur == "":
		return
	f += 1
	if cur == "mode" and f == 20:
		menu._hover_mode(1) # hover ZONE CONTROL: its description shows
	if f == 30:
		get_viewport().get_texture().get_image().save_png("user://garage_%s.png" % cur)
		print("GARAGE SHOT ", cur)
		_next()
