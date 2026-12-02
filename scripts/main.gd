extends Node3D
## 5v5 zone control: the player plus four bot teammates (blue, +Z) against five bots (red, -Z).
## Bots use the same tank code as the player through TankIntent.

## 5v5: the player plus four bot teammates (blue, +Z) against five bots (red, -Z). The player's
## tank and the mode come from the main menu (GameConfig). Blue bots drive the other four tanks.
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

	player = _spawn_tank(load(GameConfig.tank_path), 0, arena.get_spawn(0, 2))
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

	var blue_slots := [0, 1, 3, 4]
	var blue_bots := GameConfig.TANKS.filter(func(e: Array) -> bool: return e[0] != GameConfig.tank_path)
	for i in mini(blue_bots.size(), 4):
		_spawn_bot(blue_bots[i], 0, blue_slots[i])
	for i in GameConfig.TANKS.size():
		_spawn_bot(GameConfig.TANKS[i], 1, i)

	hud = Hud.new()
	hud.setup(player, camera)
	hud.game = game
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)

	Events.shell_hit.connect(_on_shell_hit)


func _spawn_tank(data: TankData, team: int, xform: Transform3D) -> Tank:
	var t := Tank.new()
	t.data = data
	t.team = team
	t.transform = xform
	arena.add_child(t)
	return t


func _spawn_bot(entry: Array, team: int, slot: int) -> void:
	var data: TankData = load(entry[0])
	var t := _spawn_tank(data, team, arena.get_spawn(team, slot))
	t.name = "%s %s" % [TEAM_NAMES[team], data.display_name]
	var bot := BotController.new()
	bot.name = "Bot"
	bot.tank = t
	bot.arena = arena
	bot.game = game
	bot.personality = entry[1]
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
