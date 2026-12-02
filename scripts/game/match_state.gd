class_name MatchState
extends Node
## 5v5 match rules. Zone control: hold the center zone to earn points, kills add a few more,
## first to WIN_SCORE or the higher score at the bell. Team deathmatch: one point per kill,
## first to TDM_KILLS. Tanks respawn at their base in both.

signal match_ended(winner: int) ## 0 blue, 1 red, -1 draw

const DURATION := 300.0
const WIN_SCORE := 100.0
const CAPTURE_TIME := 6.0 ## seconds for one tank to swing the zone from neutral to owned
const HOLD_RATE := 1.0 ## points per second while owning the zone
const KILL_POINTS := 3.0
const TDM_KILLS := 12
const RESTART_DELAY := 9.0

var arena: Arena
var mode := GameConfig.MODE_ZONE
var time_left := DURATION
var score: Array[float] = [0.0, 0.0]
var kills: Array[int] = [0, 0]
## -1 (red owns) .. 0 (neutral) .. +1 (blue owns)
var capture := 0.0
var zone_owner := -1 ## -1 neutral
var contested := false
var in_zone: Array[int] = [0, 0]
var over := false
var winner := -1
var kill_feed: Array[Dictionary] = [] ## {killer, victim, killer_team, victim_team, time}


func _ready() -> void:
	Events.tank_destroyed.connect(_on_destroyed)


func _physics_process(delta: float) -> void:
	if over:
		return
	time_left = maxf(time_left - delta, 0.0)
	if mode == GameConfig.MODE_TDM:
		if kills[0] >= TDM_KILLS or kills[1] >= TDM_KILLS or time_left <= 0.0:
			_end()
		return
	in_zone = [0, 0]
	for t in get_tree().get_nodes_in_group("tanks"):
		var tank := t as Tank
		if tank.alive and is_in_zone(tank.global_position):
			in_zone[tank.team] += 1
	contested = in_zone[0] > 0 and in_zone[1] > 0
	if not contested:
		if in_zone[0] > 0:
			capture = move_toward(capture, 1.0, delta / CAPTURE_TIME * sqrt(float(mini(in_zone[0], 3))))
		elif in_zone[1] > 0:
			capture = move_toward(capture, -1.0, delta / CAPTURE_TIME * sqrt(float(mini(in_zone[1], 3))))
	if capture >= 1.0:
		zone_owner = 0
	elif capture <= -1.0:
		zone_owner = 1
	elif (zone_owner == 0 and capture <= 0.0) or (zone_owner == 1 and capture >= 0.0):
		zone_owner = -1
	if zone_owner >= 0:
		score[zone_owner] += HOLD_RATE * delta
	if score[0] >= WIN_SCORE or score[1] >= WIN_SCORE or time_left <= 0.0:
		_end()


func is_in_zone(p: Vector3) -> bool:
	if mode == GameConfig.MODE_TDM:
		return false
	return Vector2(p.x, p.z).length() < Arena.ZONE_RADIUS


func _on_destroyed(victim: Node, killer: Node) -> void:
	if over or victim == null:
		return
	var vt: int = victim.team
	var kt := -1
	if killer != null and is_instance_valid(killer):
		kt = killer.team
	if kt >= 0 and kt != vt:
		kills[kt] += 1
		score[kt] += 1.0 if mode == GameConfig.MODE_TDM else KILL_POINTS
	kill_feed.append({
		"killer": killer.name if kt >= 0 else "", "victim": victim.name,
		"killer_team": kt, "victim_team": vt, "time": Time.get_ticks_msec() / 1000.0,
	})
	if kill_feed.size() > 5:
		kill_feed.pop_front()


func _end() -> void:
	over = true
	if absf(score[0] - score[1]) < 0.5:
		winner = -1
	else:
		winner = 0 if score[0] > score[1] else 1
	match_ended.emit(winner)
	get_tree().paused = true
	get_tree().create_timer(RESTART_DELAY, true).timeout.connect(_restart)


func _restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func is_tdm() -> bool:
	return mode == GameConfig.MODE_TDM


## Score needed to win in this mode.
func target_score() -> float:
	return float(TDM_KILLS) if is_tdm() else WIN_SCORE
