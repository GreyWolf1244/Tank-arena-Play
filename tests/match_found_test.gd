extends Node
## Headless: MATCH FOUND (scripts/ui/match_found.gd) without a relay.
##   1. team_line text for bots on / humans only.
##   2. Dev preview: up on layer 110, `held` fires at HOLD, then it fades and frees itself.
##   3. Offline PLAY from the garage (Zone) never puts it up (Net stays idle).
##   4. Client side, faked messages: "go" -> state found, banner up, lobby pop-up hidden; "end"
##      during it -> back to the lobby pop-up with the reason, banner gone.
##   5. Client side: "go", the host's plan ("st") only after the hold -> the match loads at once;
##      the banner covers the scene change and is gone once main.tscn is in.
## Prints PASS/FAIL and "MATCHFOUND TEST DONE pass=N fail=M".
##   NO_TAG_PROMPT=1 UNLOCKCINE=0 godot --headless --path . res://tests/match_found_test.tscn

var n_pass := 0
var n_fail := 0


func ok(what: String, cond: bool, detail := "") -> void:
	if cond:
		n_pass += 1
		print("PASS ", what, ("  " + detail) if detail != "" else "")
	else:
		n_fail += 1
		print("FAIL ", what, ("  " + detail) if detail != "" else "")


func _ready() -> void:
	if get_parent() != get_tree().root or name != "MFHarness":
		var h := Node.new()
		h.set_script(get_script())
		h.name = "MFHarness"
		h.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(h)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Credits.file = "user://progress_matchfound_test.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("player", "tag", "GreyWolf")
	cfg.save(Credits.file)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _run() -> void:
	var tree := get_tree()
	# 1
	var r3 := [[1, "a", 0, 0], [2, "b", 1, 0], [3, "c", 0, 0]]
	ok("team line, bots on", MatchFoundBanner.team_line(r3, true) == "5 v 5  ·  3 PLAYERS  ·  7 BOTS", MatchFoundBanner.team_line(r3, true))
	ok("team line, humans only", MatchFoundBanner.team_line(r3, false) == "2 v 1  ·  HUMANS ONLY", MatchFoundBanner.team_line(r3, false))
	# 2
	var b := MatchFoundBanner.show_on(tree, "ZONE CONTROL", "5 v 5")
	b.preview = true
	var held := [false]
	b.held.connect(func() -> void: held[0] = true)
	await _frames(2)
	ok("banner on the root above the loading screen", b.get_parent() == tree.root and b.layer > 100 and MatchFoundBanner.active == b)
	ok("banner blocks clicks under it", (b.get_child(0) as Control).mouse_filter == Control.MOUSE_FILTER_STOP)
	await _secs(MatchFoundBanner.HOLD * 0.5)
	ok("not held at half time", not held[0])
	await _secs(MatchFoundBanner.HOLD * 0.5 + 0.3)
	ok("held after HOLD", held[0])
	await _secs(MatchFoundBanner.OUT + 0.3)
	ok("preview faded and freed", not is_instance_valid(b) and MatchFoundBanner.active == null)
	# 3: offline PLAY from the garage
	var menu: MainMenu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await _frames(5)
	menu.select_mode(GameConfig.MODE_ZONE)
	await _secs(0.4)
	ok("offline mode picked", not GameConfig.play_online and GameConfig.mode == GameConfig.MODE_ZONE)
	# 4: fake the lobby -> "go" -> "end" (no relay: Net._send is a no-op without a socket)
	var lobby := OnlineLobby.new()
	menu.add_child(lobby)
	await _frames(2)
	Net.state = "lobby"
	Net.my_id = 2
	Net.host_id = 1
	Net.roster = [[1, "HostWolf", 0, 0], [2, "GreyWolf", 1, 0]]
	Net.bots = true
	Net.changed.emit()
	await _frames(2)
	ok("lobby pop-up shows the lobby", lobby.visible and lobby._page == "lobby")
	Net._on_msg({"t": "go", "bots": true, "roster": Net.roster})
	await _frames(2)
	ok("go -> found, banner up", Net.state == "found" and MatchFoundBanner.active != null)
	ok("lobby pop-up hidden under it", not lobby.visible)
	ok("banner line from the roster", MatchFoundBanner.active != null and MatchFoundBanner.active.info == "5 v 5  ·  2 PLAYERS  ·  8 BOTS", MatchFoundBanner.active.info if MatchFoundBanner.active != null else "")
	var fb := MatchFoundBanner.active
	Net._on_msg({"t": "end", "why": "The host left."})
	await _secs(MatchFoundBanner.OUT + 0.5)
	ok("end during it -> lobby pop-up back with the reason", Net.state == "idle" and Net.failed and lobby.visible and lobby._page == "status", "state=%s page=%s" % [Net.state, lobby._page])
	ok("banner gone after the fall-through", not is_instance_valid(fb))
	lobby.queue_free()
	menu.queue_free()
	Net.leave()
	Net.failed = false
	await _frames(2)
	# 5: client, plan arrives after the hold
	Net.state = "lobby"
	Net.my_id = 2
	Net.host_id = 1
	Net.roster = [[1, "HostWolf", 0, 0], [2, "GreyWolf", 1, 0]]
	Net.bots = false
	Net._on_msg({"t": "go", "bots": false, "roster": Net.roster})
	await _secs(MatchFoundBanner.HOLD + 0.5)
	ok("held without a plan: still waiting", Net.state == "found" and Net._found_held)
	var plan := [[0, 0, 0, "HostWolf", 1, 2, 0, ""], [1, 1, 0, "GreyWolf", 2, 2, 0, ""]]
	var cb := MatchFoundBanner.active
	Net._on_msg({"t": "st", "plan": plan, "mode": GameConfig.MODE_TDM})
	ok("late plan -> loading at once", Net.state == "loading" and Net.plan.size() == 2)
	ok("banner still covers the scene change", is_instance_valid(cb) and cb._out_t < 0.0)
	var waited := 0.0
	while is_instance_valid(cb) and waited < 20.0:
		await _secs(0.25)
		waited += 0.25
	ok("banner gone once the match scene is in", not is_instance_valid(cb) and tree.current_scene != null and tree.current_scene.scene_file_path == "res://scenes/main.tscn", "waited %.1f s" % waited)
	Net.leave()
	tree.paused = false
	_offline(tree)


## Offline TDM from the garage: the match loads with no banner at any point.
func _offline(tree: SceneTree) -> void:
	tree.change_scene_to_file("res://scenes/menu.tscn")
	await _frames(10)
	var menu := tree.current_scene as MainMenu
	menu.select_mode(GameConfig.MODE_TDM)
	await _secs(0.4)
	menu._play_pressed()
	var seen := false
	for i in 120:
		await tree.process_frame
		if MatchFoundBanner.active != null:
			seen = true
	ok("offline PLAY: no MATCH FOUND", not seen and Net.state == "idle" and tree.current_scene != null and tree.current_scene.scene_file_path == "res://scenes/main.tscn")
	print("MATCHFOUND TEST DONE pass=%d fail=%d" % [n_pass, n_fail])
	tree.quit()
