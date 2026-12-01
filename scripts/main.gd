extends Node3D
## 5v5 zone control: the player plus four bot teammates (blue, +Z) against five bots (red, -Z).
## Bots use the same tank code as the player through TankIntent.

const PLAYER_TANK := "res://data/tanks/bastion.tres"
## [tank file, personality] per bot slot. The player takes blue slot 2.
const BLUE_BOTS: Array = [
	["res://data/tanks/volt.tres", "flank"],
	["res://data/tanks/lancer.tres", "capture"],
	["res://data/tanks/medic_x.tres", "support"],
	["res://data/tanks/inferno.tres", "capture"],
]
const RED_BOTS: Array = [
	["res://data/tanks/volt.tres", "flank"],
	["res://data/tanks/lancer.tres", "capture"],
	["res://data/tanks/bastion.tres", "capture"],
	["res://data/tanks/medic_x.tres", "support"],
	["res://data/tanks/inferno.tres", "capture"],
]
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
	add_child(game)

	player = _spawn_tank(load(PLAYER_TANK), 0, arena.get_spawn(0, 2))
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
	for i in BLUE_BOTS.size():
		_spawn_bot(BLUE_BOTS[i], 0, blue_slots[i])
	for i in RED_BOTS.size():
		_spawn_bot(RED_BOTS[i], 1, i)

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
