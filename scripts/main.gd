extends Node3D
## 5v5 zone control: the player plus four bot teammates (blue, +Z) against five bots (red, -Z).
## Bots use the same tank code as the player through TankIntent.

## 5v5: the player plus four bot teammates (blue, +Z) against five bots (red, -Z). The player's
## tank and the mode come from the main menu (GameConfig). Bots cycle through the tank list.
const TEAM_NAMES := ["Blue", "Red"]

var arena: Arena
var game: MatchState
var player: Tank
var camera: TankCamera
var hud: Hud
var _names := Usernames.new()


func _ready() -> void:
	arena = GameConfig.make_arena(GameConfig.take_map(Net.online(), GameConfig.show_loading))
	arena.name = "Arena"
	arena.auto_build = false
	add_child(arena)
	var steps: Array = arena.build_steps()
	if Net.online():
		# Online: everyone builds the same tank list the host sent (Net.plan).
		steps.append([_setup_match, "DEPLOYING SQUADS"])
		for e in Net.plan:
			steps.append([_spawn_net.bind(e), "DEPLOYING SQUADS"])
	else:
		steps.append([_setup_player, "DEPLOYING YOUR TANK"])
		for i in 9:
			steps.append([_setup_bot.bind(i), "DEPLOYING SQUADS"])
	steps.append([_setup_ui, "LINKING HUD"])

	if not GameConfig.show_loading:
		for st in steps:
			st[0].call()
		if Net.online():
			await _online_start(null)
			return
		if OS.get_environment("TEAMINTRO") == "1": # tests: the team intro without the loading screen
			await get_tree().process_frame
			await _run_team_intro()
		_add_quality()
		_warm_up_shaders()
		return
	GameConfig.show_loading = false
	Music.play("loading", 0.4)
	# Behind the loading screen: one step per frame, so the screen keeps drawing and the bar
	# moves instead of the window freezing. The match stays paused until it's all ready.
	get_tree().paused = true
	var pdata: TankData = load(GameConfig.tank_path) if ResourceLoader.exists(GameConfig.tank_path) else load(GameConfig.TANKS[0])
	var loading := LoadingScreen.new()
	loading.setup(pdata, GameConfig.mode_title(GameConfig.mode), "DEPLOYING", arena.display_name)
	add_child(loading)
	await get_tree().process_frame
	await get_tree().process_frame
	for i in steps.size():
		loading.set_progress(float(i) / steps.size() * 0.94, steps[i][1])
		await get_tree().process_frame
		steps[i][0].call()
	loading.set_progress(0.97, "ARMING SYSTEMS")
	await _warm_up_shaders()
	loading.set_progress(1.0, "READY")
	await loading.wait_full()
	if Net.online():
		await _online_start(loading)
		return
	var team_intro := OS.get_environment("TEAMINTRO") != "0"
	if OS.get_environment("INTRO") != "0":
		# The broadcast intro runs with the match paused, then hands over (scripts/intro).
		Music.stop(0.5)
		var intro := IntroCinematic.new()
		intro.name = "Intro"
		intro.main = self
		intro.arena = arena
		intro.player = player
		intro.hand_over = not team_intro
		add_child(intro)
		loading.close()
		await intro.finished
	elif not team_intro:
		get_tree().paused = false
		loading.close()
		Music.stop(2.5)
		_add_quality()
		return
	if team_intro:
		await _run_team_intro(loading if is_instance_valid(loading) else null)
	_add_quality()


## The team introduction (scripts/intro/team_intro.gd): every match, after the broadcast
## intro (or straight after loading when that's skipped or off). It can't be skipped.
func _run_team_intro(loading: LoadingScreen = null) -> void:
	Music.stop(0.4)
	var team := TeamIntro.new()
	team.name = "TeamIntro"
	team.main = self
	team.arena = arena
	team.player = player
	add_child(team)
	if loading != null and is_instance_valid(loading) and not loading.is_queued_for_deletion():
		loading.close()
	await team.finished


func _setup_match() -> void:
	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.mode
	add_child(game)


## Online (Hark's pick): no broadcast intro, since its staged battle can't be kept in step
## across machines. Everyone waits on the loading screen until all players have loaded, then
## the match starts at once. The end-of-match cinematic plays on each machine by itself.
func _online_start(loading: LoadingScreen) -> void:
	get_tree().paused = true
	Net.match_built(self)
	if loading != null:
		loading.set_progress(1.0, "WAITING FOR PLAYERS")
	await Net.wait_begin()
	get_tree().paused = false
	if loading != null:
		loading.close()
		Music.stop(2.5)
	_add_quality()


## One tank of the online plan: [nid, team, tank, tag, peer, slot, number, role].
func _spawn_net(e: Array) -> void:
	var nid := int(e[0])
	var team := int(e[1])
	var ti := clampi(int(e[2]), 0, GameConfig.TANKS.size() - 1)
	var data: TankData = load(GameConfig.TANKS[ti])
	var peer := int(e[4])
	var mine := peer == Net.my_id
	var t := _spawn_tank(data, team, arena.get_spawn(team, int(e[5])), int(e[6]))
	t.name = "N%d %s" % [nid, data.display_name]
	t.username = str(e[3])
	t.net_id = nid
	t.net_human = peer != 0
	while Net.tanks.size() <= nid:
		Net.tanks.append(null)
	Net.tanks[nid] = t
	if mine:
		Net.my_nid = nid
		player = t
		t.is_player = true
		Tank.view_team = team
		camera = TankCamera.new()
		camera.name = "Camera"
		camera.target = player
		add_child(camera)
		if OS.get_environment("NET_TEST_BOT") == "1":
			make_bot(t, "capture") # headless network test: a bot drives "your" tank
			t.set_own_view_layers()
		elif OS.get_environment("NET_TEST_BOT") == "drive":
			t.set_own_view_layers() # tests/net_test.gd fills the intent itself
		else:
			var pc := PlayerController.new()
			pc.name = "PlayerController"
			pc.tank = player
			pc.camera = camera
			player.add_child(pc)
		if Net.is_client():
			t.net_mode = Tank.NetMode.LOCAL
	elif Net.is_host():
		if t.net_human:
			t.net_mode = Tank.NetMode.REMOTE
		else:
			make_bot(t, str(e[7]) if str(e[7]) != "" else "capture")
	else:
		t.net_mode = Tank.NetMode.PUPPET
	if Net.is_client() and t.kit != null:
		t.kit.net_passive = true


func _setup_player() -> void:
	_setup_match()

	if not ResourceLoader.exists(GameConfig.tank_path):
		GameConfig.tank_path = GameConfig.TANKS[0]
	var pdata: TankData = load(GameConfig.tank_path)
	Tank.view_team = 0 # the screen shows the blue team's view (Ghost's cloak looks)
	player = _spawn_tank(pdata, 0, arena.get_spawn(0, 2), GameConfig.PLAYER_NUMBERS.get(pdata.key(), 0))
	player.name = "You"
	player.username = GameConfig.player_tag() if GameConfig.player_tag() != "" else "YOU"
	player.is_player = true

	camera = TankCamera.new()
	camera.name = "Camera"
	camera.target = player
	add_child(camera)

	var pc := PlayerController.new()
	pc.name = "PlayerController"
	pc.tank = player
	pc.camera = camera
	player.add_child(pc)


var _red_start := -1 ## first tank (index into TANKS) of the red line-up this match


## Bot i of 9: 0-3 are blue teammates, 4-8 red. They cycle through the tank list (blue starts
## after the player's tank), each with a role. Tests can set BOT_TANKS=id,id,... (9 ids, blue
## first) to pick them.
func _setup_bot(i: int) -> void:
	var n := GameConfig.TANKS.size()
	var forced := OS.get_environment("BOT_TANKS").split(",", false)
	if forced.size() == 9:
		var path := "res://data/tanks/%s.tres" % forced[i]
		if i < 4:
			_spawn_bot(path, GameConfig.BOT_ROLES[i], 0, [0, 1, 3, 4][i], 2 + i)
		else:
			_spawn_bot(path, GameConfig.BOT_ROLES[i - 4], 1, i - 4, 6 + i - 4)
		return
	if i < 4:
		var blue_slots := [0, 1, 3, 4]
		var start := maxi(GameConfig.TANKS.find(GameConfig.tank_path), 0) + 1
		_spawn_bot(GameConfig.TANKS[(start + i) % n], GameConfig.BOT_ROLES[i], 0, blue_slots[i], 2 + i)
	else:
		# Red takes five tanks in list order from a random start each match, so every tank
		# (the roster outgrew five) turns up on the other side too.
		var k := i - 4
		if _red_start < 0:
			_red_start = randi() % n
		_spawn_bot(GameConfig.TANKS[(_red_start + k) % n], GameConfig.BOT_ROLES[k], 1, k, 6 + k)


func _setup_ui() -> void:
	hud = Hud.new()
	hud.setup(player, camera)
	hud.game = game
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)

	if GameInput.touch_mode:
		GameInput.touch_live = false
		var touch := TouchControls.new()
		touch.name = "TouchControls"
		touch.tank = player
		touch.camera = camera
		touch.game = game
		touch.main = self
		add_child(touch)

	var crew := Callouts.new()
	crew.name = "Callouts"
	crew.player = player
	crew.game = game
	add_child(crew)

	Events.shell_hit.connect(_on_shell_hit)
	game.auto_restart = OS.get_environment("OUTRO") == "0"
	game.match_ended.connect(_on_match_ended)


## The end-of-match cinematic (scripts/intro/end_cinematic.gd) takes it from here and hands
## over to the loading screen back to the garage. OUTRO=0 keeps the old 9 s results screen.
func _on_match_ended(_winner: int) -> void:
	# GSL Credits: paid once, right as the match ends (the outro and the results show them).
	Credits.award(game, player)
	# GSL XP toward the research target (Progression), same events, also paid once.
	Progression.award(game, player)
	if game.auto_restart:
		return
	# Straight into the cinematic: no results overlay, no click-to-deploy screen.
	hud.visible = false
	var touch := get_node_or_null("TouchControls")
	if touch != null:
		touch.visible = false
	await get_tree().create_timer(1.2, true, false, true).timeout # let the final kill land
	var end := EndCinematic.new()
	end.name = "Outro"
	end.main = self
	end.arena = arena
	end.game = game
	end.player = player
	add_child(end)


## Adaptive quality watches the frame rate, so it only starts once the match is running.
func _add_quality() -> void:
	var q := Quality.new()
	q.name = "Quality"
	add_child(q)


## The browser compiles each kind of material the first time it's drawn, which shows up as a
## hitch the first time something explodes. Draw one of each, tiny, right in front of the
## camera on the first frames so that happens during the match start instead.
func _warm_up_shaders() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		await get_tree().process_frame
		cam = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position - cam.global_basis.z * 3.0
	Effects.flash(arena, p, Color(1, 1, 1, 0.01), 0.02, 0.3)
	Effects.floating_text(arena, p, ".", Color(1, 1, 1, 0.01), 8)
	var s := Shell.new()
	s.setup(player, Vector3.ZERO, player.data)
	s.set_physics_process(false)
	arena.add_child(s)
	s.global_position = p
	s.scale = Vector3.ONE * 0.01
	var m := Missile.new()
	m.owner_tank = player
	m.set_physics_process(false)
	arena.add_child(m)
	m.global_position = p
	m.scale = Vector3.ONE * 0.01
	m.visible = true
	for i in 3:
		await get_tree().process_frame
	if is_instance_valid(s):
		s.queue_free()
	if is_instance_valid(m):
		m.queue_free()

func _spawn_tank(data: TankData, team: int, xform: Transform3D, number := 0) -> Tank:
	var t := Tank.new()
	t.data = data
	t.team = team
	t.number_index = number
	t.transform = xform
	arena.add_child(t)
	return t


func _spawn_bot(path: String, role: String, team: int, slot: int, number: int) -> void:
	var data: TankData = load(path)
	var t := _spawn_tank(data, team, arena.get_spawn(team, slot), number)
	t.name = "%s %s %d" % [TEAM_NAMES[team], data.display_name, slot + 1]
	t.username = _names.pick()
	make_bot(t, role)


## Hands a tank to the bot AI (also used online when a player leaves mid-match).
func make_bot(t: Tank, role: String) -> void:
	var bot := BotController.new()
	bot.name = "Bot"
	bot.tank = t
	bot.arena = arena
	bot.game = game
	bot.personality = role
	t.add_child(bot)


## Q while the mouse is released goes back to the main menu.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or game.over:
			back_to_menu()


func back_to_menu() -> void:
	if Net.state != "idle":
		Net.leave()
	LoadingScreen.back_to_garage(get_tree(), player.data if player != null else null)


## Floating combat text for hits the player lands or takes.
func _on_shell_hit(info: Dictionary) -> void:
	if info.target != null:
		Sfx.play_hit(arena, info)
	if info.target == null or has_node("Intro"):
		return
	if info.shooter != player and info.target != player:
		return
	var pos: Vector3 = info.position
	match info.result:
		ArmorMath.Result.PENETRATION:
			Effects.floating_text(arena, pos, "-%d" % info.damage, Color(1.0, 0.75, 0.2))
		ArmorMath.Result.RICOCHET:
			Effects.floating_text(arena, pos, "RICOCHET", Color(0.5, 0.9, 1.0), 72)
		ArmorMath.Result.NO_PENETRATION:
			Effects.floating_text(arena, pos, "BLOCKED", Color(0.85, 0.85, 0.9), 72)
