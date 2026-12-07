extends Node
## Stills of the online screens (needs a display: Xvfb). Env:
##   SHOT=choose   the ONLINE page (mode cards, Quick Match, rooms)
##   SHOT=waking   status page against a relay that isn't there ("Server waking up...")
##   SHOT=host     joins Quick Match first (so it hosts), waits for NET_WAIT players, saves the
##                 lobby, then quits (headless tests/net_test.tscn clients fill the lobby)
##   SHOT=client   joins someone else's lobby: saves the lobby, then (once the host starts)
##                 a frame from the match ~MATCH_T s in; a bot drives your tank (NET_TEST_BOT=1)
##   OUT=dir       where the PNGs go (default user://)
## Relay from NET_RELAY / OVERMATCH_RELAY like the game.

var shot := OS.get_environment("SHOT")
var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://"
var wait_n := int(OS.get_environment("NET_WAIT")) if OS.get_environment("NET_WAIT") != "" else 3
var match_t := float(OS.get_environment("MATCH_T")) if OS.get_environment("MATCH_T") != "" else 6.0
var menu: MainMenu
var lobby: OnlineLobby
var t := 0.0
var t_lobby := -1.0
var t_match := -1.0
var saved := {}
var opened := false


func _ready() -> void:
	if get_parent() != get_tree().root or name != "OnlineShot":
		var h := Node.new()
		h.set_script(get_script())
		h.name = "OnlineShot"
		h.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(h)
		set_process(false)
		# The menu scene the harness lives over.
		get_tree().change_scene_to_file.call_deferred("res://scenes/menu.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameConfig.tank_path = "res://data/tanks/%s.tres" % (OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "relentless_tank")


func _save(tag: String) -> void:
	if saved.has(tag):
		return
	saved[tag] = true
	var p := out.path_join("online_%s.png" % tag)
	get_viewport().get_texture().get_image().save_png(p)
	print("ONLINE SHOT ", p)


var _dbg := 0.0


func _process(delta: float) -> void:
	t += delta
	if t - _dbg > 3.0:
		_dbg = t
		print("ONLINE SHOT dbg t=%.1f state=%s t_match=%.1f fps=%d" % [t, Net.state, t_match, Engine.get_frames_per_second()])
	if t > 140.0:
		print("ONLINE SHOT timeout")
		get_tree().quit(1)
		return
	if not opened:
		menu = get_tree().current_scene as MainMenu
		if menu == null or t < 2.0:
			return
		opened = true
		lobby = menu.open_online()
		if shot == "choose":
			return
		lobby._pick_mode(GameConfig.MODE_TDM)
		lobby._go("")
		print("ONLINE SHOT joining at t=%.1f" % t)
		return
	if shot == "choose":
		if t > 3.5:
			_save("choose")
			get_tree().quit()
		return
	if shot == "waking":
		if t > 9.5:
			_save("waking")
			get_tree().quit()
		return
	if Net.state == "lobby" and not saved.has("roster%d" % Net.roster.size()):
		saved["roster%d" % Net.roster.size()] = true
		print("ONLINE SHOT lobby roster=", Net.roster, " host=", Net.am_lobby_host())
	if Net.state == "lobby":
		var need := wait_n if shot == "host" else 2
		if Net.roster.size() >= need:
			if t_lobby < 0.0:
				t_lobby = t
			elif t - t_lobby > 1.2:
				_save("lobby_" + shot)
				if shot == "host":
					Net.leave()
					get_tree().quit()
	# Real seconds: on llvmpipe the match runs ~1 fps and the engine clamps the frame time.
	var rt := Time.get_ticks_msec() / 1000.0
	if Net.state == "match":
		if t_match < 0.0:
			t_match = rt
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # past "click to deploy"
		elif rt - t_match > match_t:
			_save("match_" + shot)
		if t_match > 0.0 and rt - t_match > match_t * 2.0:
			_save("match_%s_2" % shot)
			Net.leave()
			get_tree().quit()
