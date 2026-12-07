extends Node3D
## Dev: the player camera's dynamics (scripts/camera/camera_fx.gd). Headless prints PASS/FAIL:
##   - firing kicks the view (bigger for heavier guns), the aim ray stays on the steady camera
##   - the kick and shake settle within 2 s
##   - driving opens the FOV and the view lags behind the hull while accelerating
##   - a blast 10 m away shakes, one 80 m away doesn't
##   - in the gunner sight the same shot moves the view far less
## TANK=<id> (default vehement). MOVIE=1 is a short firing clip for --write-movie
## (player fires at 0.6 s and 3.0 s, ends at 4.4 s).

var tank: Tank
var foe: Tank
var cam: TankCamera
var t := 0.0
var fails := 0
var movie := OS.get_environment("MOVIE") != ""
var tank_id := OS.get_environment("TANK") if OS.get_environment("TANK") != "" else "vehement"
var _fired := {}
var peak_tp := 0.0
var peak_scope := 0.0
var aim_dev := 0.0
var max_lag := 0.0
var max_fov := 0.0
var max_bump := 0.0
var trauma_near := -1.0
var trauma_far := -1.0
var _done := false


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	var east := -PI * 0.5
	tank = _tank(tank_id, 0, Vector3(float(OS.get_environment("X") if OS.get_environment("X") != "" else ("-20" if movie else "-40")), 0.2, 100), east)
	tank.is_player = true
	foe = _tank("commander", 1, Vector3(4 if movie else -2, 0.2, 96 if movie else 104), east + 0.6)
	foe.invulnerable = true
	cam = TankCamera.new()
	cam.target = tank
	add_child(cam)
	cam.pitch = -0.2 if movie else -0.12
	cam.distance = 10.0 if movie else 11.0
	for id in ["ripoff", "wasp", "hamr-9", "commander", "duo", "pulse", "strongarm", "vehement"]:
		print("kick %s = %.2f" % [id, CameraFx.kick_for(load("res://data/tanks/%s.tres" % id))])


func _tank(id: String, team: int, pos: Vector3, yaw: float) -> Tank:
	var tk := Tank.new()
	tk.data = load("res://data/tanks/%s.tres" % id)
	tk.team = team
	tk.respawn_delay = 0.0
	tk.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	tk.name = id.capitalize().replace(" ", "") + str(get_child_count())
	add_child(tk)
	return tk


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _view_angle() -> float:
	var a := cam.get_active_camera().global_basis.get_rotation_quaternion()
	var b := cam.steady_transform().basis.get_rotation_quaternion()
	return rad_to_deg(a.angle_to(b))


func _once(key: String, at: float) -> bool:
	if t >= at and not _fired.has(key):
		_fired[key] = true
		return true
	return false


func _process(delta: float) -> void:
	if _done:
		return
	t += delta
	tank.intent.has_aim = true
	tank.intent.aim_point = foe.global_position + Vector3(0, 1.5, 0)
	tank.intent.fire = false
	if movie:
		_movie_step()
		return
	if t >= 1.0 and t < 1.15:
		tank.intent.fire = true
	if t > 1.0 and t < 2.0:
		peak_tp = maxf(peak_tp, _view_angle())
		var st := cam.steady_transform()
		var c := cam.get_active_camera()
		aim_dev = maxf(aim_dev, (c.global_position - st.origin).length())
	if _once("settle", 3.2):
		var d := cam.fx.debug()
		_check(peak_tp > CameraFx.kick_for(tank.data), "%s shot kicks the view (peak %.2f deg, %.2f m off the steady camera)" % [tank_id, peak_tp, aim_dev])
		_check(d.trauma < 0.02 and absf(d.kick) < 0.02, "kick and shake settle within ~2 s (trauma %.3f kick %.3f)" % [d.trauma, d.kick])
	if t > 3.3 and t < 7.0:
		tank.intent.throttle = 1.0
		tank.intent.steer = 0.6 if t > 5.0 else 0.0
		max_lag = maxf(max_lag, cam.fx.lag.length())
		max_fov = maxf(max_fov, cam.fx.fov_add)
		max_bump = maxf(max_bump, cam.fx.debug().bump)
		if OS.get_environment("DEBUG") != "" and fmod(t, 0.5) < delta:
			print("t=%.1f speed=%.2f pos=%s fx=%s" % [t, tank.current_speed, tank.global_position, cam.fx.debug()])
	elif t >= 7.0:
		tank.intent.throttle = 0.0
		tank.intent.steer = 0.0
	if _once("speedchk", 7.0):
		_check(max_lag > 0.15 and max_lag <= CameraFx.LAG_MAX + 0.01, "view lags behind the hull (max %.2f m, cap %.2f)" % [max_lag, CameraFx.LAG_MAX])
		_check(max_fov > 2.0 and max_fov <= CameraFx.SPEED_FOV + 0.01, "FOV opens with speed (max +%.1f deg)" % max_fov)
		print("landing dip driving off the planter it starts on (x -40): %.2f (0 = no drop)" % max_bump)
	if _once("blast_far", 8.6):
		cam.fx.trauma = 0.0
		Events.explosion.emit(tank.global_position + Vector3(80, 0, 0), 1.0)
		trauma_far = cam.fx.trauma
		Events.explosion.emit(tank.global_position + Vector3(10, 0, 0), 0.85)
		trauma_near = cam.fx.trauma
		_check(trauma_far < 0.001 and trauma_near > 0.2, "blast falloff: 80 m -> %.2f, 10 m -> %.2f trauma" % [trauma_far, trauma_near])
	if _once("zoom", 10.5):
		cam.zoomed = true
	if _once("fire2", 11.0):
		cam.fx.trauma = 0.0
		tank.reload_left = 0.0
		tank.clip_reloading = false
		tank.ammo = maxi(tank.ammo, 1)
	if t >= 11.0 and t < 11.15:
		tank.intent.fire = true
	if t > 11.0 and t < 12.0:
		peak_scope = maxf(peak_scope, _view_angle())
	if _once("end", 12.2):
		_check(peak_scope < peak_tp * 0.3, "gunner sight stays steady (peak %.2f deg vs %.2f third person)" % [peak_scope, peak_tp])
		print("CAMERA FX TEST DONE, fails=%d" % fails)
		_done = true
		get_tree().quit(fails)


func _movie_step() -> void:
	if _once("m1", 0.6) or _once("m2", 3.0):
		tank.reload_left = 0.0
		tank.clip_reloading = false
		tank.ammo = maxi(tank.ammo, 1)
		tank.intent.fire = true
	if tank_id == "ripoff" and t > 0.6 and t < 2.2:
		tank.intent.fire = true
	if t > 4.4:
		_done = true
		get_tree().quit()
