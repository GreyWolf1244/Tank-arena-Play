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
## Per-tank numbers for the MVP and GSL Credits: Tank -> {kills, zone, damage, assists}
## (zone = seconds alive in the zone, damage = HP taken off enemy tanks).
var stats := {}
## GSL Credits paid for this match (Credits.award); empty until the match is paid out.
var credits_result := {}
## GSL XP applied for this match (Progression.award); empty until then.
var xp_result := {}
## Online client: the host's winner, so match_ended (credits, XP) sees the right result.
var forced_winner := -2
## Who hurt whom lately, for assists: victim -> {attacker: engine-clock second}.
var _dmg_log := {}
## The end-of-match cinematic takes over the exit; tests without it go back after a delay.
var auto_restart := true
## Online client: the host runs the clock, the zone and the score; Net copies them in.
var net_passive := false


func _ready() -> void:
	Events.tank_destroyed.connect(_on_destroyed)
	Events.tank_damaged.connect(_on_damaged)


func _on_damaged(victim: Node, amount: int, attacker: Node) -> void:
	if over or victim == null or attacker == null or not is_instance_valid(attacker) or not (attacker is Tank):
		return
	if attacker.team == victim.team:
		return
	_stat(attacker).damage += amount
	if not _dmg_log.has(victim):
		_dmg_log[victim] = {}
	_dmg_log[victim][attacker] = Time.get_ticks_msec() / 1000.0


## Stats and assist memory back to nothing (MatchReset).
func clear_tracking() -> void:
	stats.clear()
	_dmg_log.clear()
	credits_result = {}
	xp_result = {}


func _physics_process(delta: float) -> void:
	if over or net_passive:
		return
	time_left = maxf(time_left - delta, 0.0)
	if mode == GameConfig.MODE_TDM:
		if kills[0] >= TDM_KILLS or kills[1] >= TDM_KILLS or time_left <= 0.0:
			_end()
		return
	in_zone = [0, 0]
	for t in get_tree().get_nodes_in_group("tanks"):
		var tank := t as Tank
		if tank.alive and not (tank is MirageHologram) and is_in_zone(tank.global_position): # holograms don't capture
			in_zone[tank.team] += 1
			_stat(tank).zone += delta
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
	if arena != null and is_instance_valid(arena):
		return arena.in_zone(p)
	return Vector2(p.x, p.z).length() < 14.0


func _on_destroyed(victim: Node, killer: Node) -> void:
	if over or victim == null:
		return
	var vt: int = victim.team
	var kt := -1
	if killer != null and is_instance_valid(killer):
		kt = killer.team
	if kt >= 0 and kt != vt:
		kills[kt] += 1
		_stat(killer).kills += 1
	# Assists: everyone else on the killing side who hurt it in the last ASSIST_WINDOW s.
	var hurt: Dictionary = _dmg_log.get(victim, {})
	var now := Time.get_ticks_msec() / 1000.0
	for a in hurt: # untyped: an attacker may have been freed
		if is_instance_valid(a) and a != killer and a.team != vt and now - float(hurt[a]) <= Credits.ASSIST_WINDOW:
			_stat(a).assists += 1
	_dmg_log.erase(victim)
	if kt >= 0 and kt != vt:
		score[kt] += 1.0 if mode == GameConfig.MODE_TDM else KILL_POINTS
	kill_feed.append({
		"killer": _tag(killer) if kt >= 0 else "", "victim": _tag(victim),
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
	if forced_winner >= -1:
		winner = forced_winner
	get_tree().paused = true
	match_ended.emit(winner)
	if auto_restart:
		get_tree().create_timer(RESTART_DELAY, true).timeout.connect(_restart)


func _restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _tag(t: Node) -> String:
	return t.tag() if t is Tank else String(t.name)


func _stat(t: Node) -> Dictionary:
	if not stats.has(t):
		stats[t] = {"kills": 0, "zone": 0.0, "damage": 0, "assists": 0}
	return stats[t]


## A tank's numbers (zeros if it has none yet).
func stat_of(t: Node) -> Dictionary:
	return stats.get(t, {"kills": 0, "zone": 0.0, "damage": 0, "assists": 0})


## A tank's MVP score: kills in deathmatch; in zone control kills are worth KILL_POINTS and
## every second in the zone is a point (the zone is how the match is won).
func personal_score(t: Node) -> int:
	var st: Dictionary = stats.get(t, {"kills": 0, "zone": 0.0})
	if is_tdm():
		return st.kills
	return int(round(st.kills * KILL_POINTS + st.zone))


## Best tank on a team (ties go to more kills, then the player).
func mvp(team: int) -> Tank:
	var best: Tank = null
	var best_s := -1.0
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.team != team or t is MirageHologram:
			continue
		var s: float = personal_score(t) + stats.get(t, {"kills": 0}).kills * 0.01 + (0.001 if t.is_player else 0.0)
		if s > best_s:
			best_s = s
			best = t
	return best


func is_tdm() -> bool:
	return mode == GameConfig.MODE_TDM


## Score needed to win in this mode.
func target_score() -> float:
	return float(TDM_KILLS) if is_tdm() else WIN_SCORE
