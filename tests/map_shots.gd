extends Node3D
## Dev: stills of the empty arena for map work. SHOTS_OUT = directory (default user://).
## Each view: [name, camera pos, look-at, fov] or [name, "top"] for the top-down layout.
##   DISPLAY=:99 GODOT --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/map_shots.tscn
## MAP_VIEWS=name1,name2 picks some.
var VIEWS := [
	["map_overview", Vector3(-118, 50, -150), Vector3(10, 0, -10), 55.0],
	["map_overview2", Vector3(-70, 34, -125), Vector3(20, 0, 0), 62.0],
	["map_tunnel", Vector3(-24, 3.0, -4), Vector3(-70, 2.6, 2), 62.0],
	["map_ramp", Vector3(30, 11, 88), Vector3(44, 5, 20), 60.0],
	["map_overpass", Vector3(-12, 18, -70), Vector3(-46, 6, 10), 60.0],
	["map_deck", Vector3(-8, 16, -60), Vector3(-47, 4, -112), 60.0],
	["map_ground", Vector3(70, 3.0, 20), Vector3(0, 2.0, -40), 66.0],
	["map_centre", Vector3(-38, 22, 52), Vector3(0, 2.0, 0), 58.0],
	["map_centre2", Vector3(30, 9, -40), Vector3(0, 3.0, 0), 64.0],
	["map_topdown", "top"],
]
var frame := 0
var view := 0
var cam := Camera3D.new()
var out := "user://"
var arena_size := 340.0

func _ready() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		out = OS.get_environment("SHOTS_OUT").trim_suffix("/") + "/"
	var arena: Arena = GameConfig.make_arena(OS.get_environment("MAP"))
	add_child(arena)
	# A map may bring its own set of stills (camera_spots "shots").
	if arena.camera_spots().has("shots") and OS.get_environment("MAP_VIEWS") == "":
		VIEWS = arena.camera_spots().shots
	if OS.get_environment("MAP_VIEWS") != "":
		var keep := OS.get_environment("MAP_VIEWS").split(",")
		var all: Array = VIEWS + (arena.camera_spots().get("shots", []) as Array)
		VIEWS = all.filter(func(v): return keep.has(v[0]))
	arena_size = arena.field_size
	cam.far = 2500.0
	add_child(cam)
	cam.make_current()
	_view(0)

func _view(i: int) -> void:
	var v: Array = VIEWS[i]
	if v[1] is String:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = arena_size + 20.0
		cam.look_at_from_position(Vector3(0, 300, 0), Vector3.ZERO, Vector3(0, 0, -1))
		for we in find_children("*", "WorldEnvironment", true, false):
			we.environment.fog_enabled = false
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = v[3]
		cam.look_at_from_position(v[1], v[2], Vector3.UP)

func _process(_d: float) -> void:
	frame += 1
	if frame % 6 == 0:
		var img := get_viewport().get_texture().get_image()
		if VIEWS[view][1] is String:
			var s := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width() - s) / 2, (img.get_height() - s) / 2, s, s))
		img.save_png(out + "%s.png" % VIEWS[view][0])
		print("SHOT ", out, VIEWS[view][0])
		view += 1
		if view >= VIEWS.size():
			get_tree().quit()
			return
		_view(view)
