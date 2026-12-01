extends Node3D
## Practice range for Milestone 2: the player tank plus target tanks set at different angles
## (front-on, angled, side-on, rear-facing, and one driving in a loop) to test the armor model.
## Becomes the 5v5 match setup once bots land in Milestone 4.

const PLAYER_TANK := "res://data/tanks/bastion.tres"
const TARGETS: Array = [
	# [tank file, position, yaw degrees (0 = facing -Z), drives?]
	["res://data/tanks/bastion.tres", Vector3(-22, 0.2, 28), 180.0, false],
	["res://data/tanks/lancer.tres", Vector3(-10, 0.2, 14), 145.0, false],
	["res://data/tanks/medic_x.tres", Vector3(22, 0.2, 28), 90.0, false],
	["res://data/tanks/inferno.tres", Vector3(32, 0.2, 4), 0.0, false],
	["res://data/tanks/volt.tres", Vector3(45, 0.2, 62), 0.0, true],
]

var arena: Arena
var player: Tank
var camera: TankCamera
var hud: Hud


func _ready() -> void:
	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)

	player = _spawn_tank(load(PLAYER_TANK), 0, arena.get_spawn(0, 2))
	player.name = "Player"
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

	hud = Hud.new()
	hud.setup(player, camera)
	add_child(hud)

	for t in TARGETS:
		var basis := Basis(Vector3.UP, deg_to_rad(t[2]))
		var target := _spawn_tank(load(t[0]), 1, Transform3D(basis, t[1]))
		target.respawn_delay = 5.0
		if t[3]:
			var drive := TargetDriveController.new()
			drive.tank = target
			target.add_child(drive)

	Events.shell_hit.connect(_on_shell_hit)


func _spawn_tank(data: TankData, team: int, xform: Transform3D) -> Tank:
	var t := Tank.new()
	t.data = data
	t.team = team
	t.transform = xform
	arena.add_child(t)
	return t


## Floating combat text over the tank that was hit.
func _on_shell_hit(info: Dictionary) -> void:
	if info.target == null:
		return
	var pos: Vector3 = info.position
	match info.result:
		ArmorMath.Result.PENETRATION:
			Effects.floating_text(arena, pos, "-%d" % info.damage, Color(1.0, 0.75, 0.2))
		ArmorMath.Result.RICOCHET:
			Effects.floating_text(arena, pos, "RICOCHET", Color(0.5, 0.9, 1.0), 72)
		ArmorMath.Result.NO_PENETRATION:
			Effects.floating_text(arena, pos, "BLOCKED", Color(0.85, 0.85, 0.9), 72)
