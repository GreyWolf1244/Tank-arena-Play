extends Node3D
## Dev: a short player-like drive for a preview clip (drift through a hard turn, then up the
## plaza ramp). Autopilot fills the tank's intent like a player would; TankCamera follows.
##   Xvfb: DISPLAY=:99 GODOT --rendering-driver opengl3 --path . res://tests/drift_clip.tscn \
##         --fixed-fps 30 --write-movie /tmp/clip/f.png      (headless: prints the path only)
## TANK=wasp (default), SECONDS=11.
var T: Tank
var tc: TankCamera
var t := 0.0
var wp := [Vector3(26, 0, 92), Vector3(6, 0, 70), Vector3(2, 0, 50), Vector3(0, 0, 36), Vector3(0, 0, 27)]
var wi := 0
var secs := 11.0
var max_lat := 0.0


func _ready() -> void:
	if OS.get_environment("SECONDS") != "":
		secs = OS.get_environment("SECONDS").to_float()
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var game := MatchState.new()
	game.name = "Match"
	game.arena = arena
	game.mode = GameConfig.MODE_TDM
	game.auto_restart = false
	add_child(game)
	var id := OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "wasp"
	T = Tank.new()
	T.number_index = GameConfig.PLAYER_NUMBERS.get(id, 5)
	T.data = load("res://data/tanks/%s.tres" % id)
	T.team = 0
	T.is_player = true
	T.respawn_delay = 0.0
	T.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(58, 0.2, 92)) # facing -x
	add_child(T)
	var pc := Node.new()
	pc.name = "PlayerController"
	T.add_child(pc)
	if DisplayServer.get_name() != "headless":
		tc = TankCamera.new()
		tc.target = T
		add_child(tc)


func _physics_process(delta: float) -> void:
	t += delta
	var p := T.global_position
	var w: Vector3 = wp[wi]
	var to := Vector3(w.x - p.x, 0, w.z - p.z)
	if to.length() < 5.0 and wi < wp.size() - 1:
		wi += 1
	var want := atan2(-to.x, -to.z)
	var err := wrapf(T._yaw - want, -PI, PI) # > 0: target to the right
	T.intent.steer = clampf(err / 0.3, -1.0, 1.0) if t > 0.3 else 0.0
	T.intent.throttle = 0.0 if (wi == wp.size() - 1 and to.length() < 6.0) or t < 0.3 else 1.0
	max_lat = maxf(max_lat, absf(T.lat_speed))
	if tc != null:
		tc.yaw = lerp_angle(tc.yaw, T._yaw, 1.0 - exp(-3.0 * delta))
		tc.pitch = lerpf(tc.pitch, -0.16, 0.1)
	if Engine.get_physics_frames() % 10 == 0:
		print("t %.2f p (%.1f, %.2f, %.1f) v %.1f lat %.2f slide %.2f wp %d steer %.2f" % [t, p.x, p.y, p.z, T.current_speed, T.lat_speed, T.slide, wi, T.intent.steer])
	if t >= secs:
		print("CLIP DONE max sideways %.2f m/s, end y %.2f" % [max_lat, T.global_position.y])
		get_tree().quit()
