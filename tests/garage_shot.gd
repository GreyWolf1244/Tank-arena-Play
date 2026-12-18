extends Node
## Dev: garage menu stills (Daniel's menu rework, 2026-12-08). SHOT=clean|neon|neon_wide|
## collection|collection_<key>|mode_online|mode_zone|mode_tdm|progression|progression_mid|ready|xpwindow|xpwindow_ready|mode|shop (comma list;
## default all). Writes user://garage_<shot>.png. progression = the page after the track landed,
## progression_mid = while it fills, ready = Ghost READY TO UNLOCK, xpwindow = the post-match
## window mid-fill, xpwindow_ready = after it filled to READY.
## Uses a scratch profile (Wasp researched 520/800 XP, 7,400 credits, Ripoff in the shop) so
## every panel has something in it (PROFILE=all: every tank owned, for collection_<key>;
## PROFILE=tree: the tree owned and Scatter researching, for the split card with SHOT=progression;
## TREE_TARGET=paradox researches lane B's Paradox instead). Run with a display:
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
	if OS.get_environment("PROFILE") == "sets": # a profile with recorded offer sets
		cfg.set_value("progress", "shop", ["commander", "pulse", "mirage"])
		cfg.set_value("progress", "sets", [{"after": "wasp", "tanks": ["hamr-9", "commander", "pulse"]}, {"after": "hamr-9", "tanks": ["ghost", "mirage"]}])
	if OS.get_environment("PROFILE") == "all": # every tank owned (Collection stills)
		var all: Array = []
		for tp in GameConfig.TANKS:
			all.append((load(tp) as TankData).key())
		cfg.set_value("progress", "owned", all)
		cfg.set_value("progress", "target", "")
		cfg.set_value("progress", "shop", [])
	if OS.get_environment("PROFILE") == "tree": # the whole tree owned, Scatter (branch A) researching: the split card
		var tree: Array = []
		for tp in GameConfig.TANKS:
			var k := (load(tp) as TankData).key()
			if not k in Progression.BRANCH and not k in Progression.LANE_A_MORE and not k in Progression.LANE_B_MORE:
				tree.append(k)
		# TREE_TARGET=paradox: branch B researching instead, Scatter skipped into the shop.
		var tt := OS.get_environment("TREE_TARGET") if OS.get_environment("TREE_TARGET") != "" else "scatter"
		cfg.set_value("progress", "owned", tree)
		cfg.set_value("progress", "target", tt)
		cfg.set_value("progress", "xp", 2400 if tt == "scatter" else 6100)
		cfg.set_value("progress", "shop", [] if tt == "scatter" else ["scatter"])
	cfg.save(Credits.file)
	GameConfig.tank_path = "res://data/tanks/%s.tres" % (OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "hamr-9")
	var want := OS.get_environment("SHOT")
	shots = (want.split(",") if want != "" else ["clean", "neon", "collection", "progression", "progression_mid", "ready", "xpwindow", "xpwindow_ready", "mode", "shop"]) as Array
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
	if cur != "ready": # every shot but READY: Ghost at 1,720 / 3,000
		var st0 := Progression.state()
		st0.xp = 1720
		Progression._save(st0)
		menu._refresh_progress()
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
		"mode_online", "mode_zone", "mode_tdm":
			menu.select_mode(cur.substr(5))
		_ when cur.begins_with("collection_"): # collection_<tank key>: that tank's card
			menu.open_collection()
			menu._collection.pick(cur.substr(11))
		"progression":
			ProgressionPage.anim_speed = 0.0
			menu.open_progression()
		"progression_mid":
			ProgressionPage.anim_speed = 1.0
			menu.open_progression()
		"ready":
			ProgressionPage.anim_speed = 0.0
			var st := Progression.state()
			st.xp = 3000
			Progression._save(st)
			menu._refresh_progress()
			menu.open_progression()
		"xpwindow", "xpwindow_ready":
			var st := Progression.state()
			st.xp = 1720
			Progression._save(st)
			menu._refresh_progress()
			var full := cur == "xpwindow_ready"
			menu.show_xp_window({"total": 1280 if full else 640, "target": "ghost", "xp_before": 1720, "xp": 3000 if full else 2360, "cost": 3000, "ready": full})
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
	var go := f == 30
	match cur:
		"progression_mid":
			var pg: ProgressionPage = menu._progression
			go = pg != null and pg.track() != null and pg.track().total() > 0.0 and pg.track().fill > 0.45 * pg.track().distance_at(pg.goal_progress())
			go = go or f > 600
		"xpwindow":
			var w: XpWindow = menu._xp_window
			go = w != null and is_instance_valid(w) and w.bar_value() > (1720.0 / 3000.0) + 0.5 * (640.0 / 3000.0)
			go = go or f > 600
		"xpwindow_ready":
			var w: XpWindow = menu._xp_window
			go = w != null and is_instance_valid(w) and w.is_ready_shown() and w.t > 3.0
			go = go or f > 900
	if go:
		get_viewport().get_texture().get_image().save_png("user://garage_%s.png" % cur)
		print("GARAGE SHOT ", cur)
		_next()
