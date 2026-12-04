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


func _ready() -> void:
	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)

	game = MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.mode
	add_child(game)

	if not ResourceLoader.exists(GameConfig.tank_path):
		GameConfig.tank_path = GameConfig.TANKS[0]
	var pdata: TankData = load(GameConfig.tank_path)
	player = _spawn_tank(pdata, 0, arena.get_spawn(0, 2), GameConfig.PLAYER_NUMBERS.get(pdata.display_name.to_lower(), 0))
	player.name = "You"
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

	# Bots cycle through the tank list (blue starts after the player's tank), each with a role.
	var blue_slots := [0, 1, 3, 4]
	var n := GameConfig.TANKS.size()
	var start := maxi(GameConfig.TANKS.find(GameConfig.tank_path), 0) + 1
	for i in 4:
		_spawn_bot(GameConfig.TANKS[(start + i) % n], GameConfig.BOT_ROLES[i], 0, blue_slots[i], 2 + i)
	for i in 5:
		_spawn_bot(GameConfig.TANKS[i % n], GameConfig.BOT_ROLES[i], 1, i, 6 + i)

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

	var q := Quality.new()
	q.name = "Quality"
	add_child(q)
	_warm_up_shaders()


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
	s.queue_free()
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
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


## Floating combat text for hits the player lands or takes.
func _on_shell_hit(info: Dictionary) -> void:
	if info.target == null:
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
