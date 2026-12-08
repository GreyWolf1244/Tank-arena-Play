extends Node
## Headless check of the team intro (scripts/intro/team_intro.gd) and the hand-over reset
## (scripts/game/match_reset.gd). Plays a match start the way PLAY does (loading screen, the
## broadcast intro with its staged battle, then the team intro) at 4x speed. Halfway through
## the team intro it plants every leak Daniel has seen: tanks on fire, marked, overcharged,
## Power Play charge and hit counts, a dead tank with a respawn pending, scores, MVP stats,
## shells and a sticky mine in the world, and crew chief lines asked for. After the hand-over
## it asserts all of it is gone, every tank is at its spawn with full HP, scores are 0, the
## crew chief said nothing during the cinematics, and the time scale is back.
##   godot --headless --path . res://tests/team_intro_test.tscn     (INTRO=0 skips the broadcast intro, TANK=pulse picks your tank)
var main: Node
var f := 0
var planted := false
var said_before := -1
var fails := PackedStringArray()
var t_start := 0
var base_scale := 4.0
var seen_team := false


func _ready() -> void:
	OS.set_environment("NO_TAG_PROMPT", "1")
	GameConfig.show_loading = true
	if OS.get_environment("TANK") != "": # the player's tank (its Power Play effect is the finale)
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	Engine.time_scale = base_scale
	t_start = Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)


func _process(_d: float) -> void:
	f += 1
	var intro := main.get_node_or_null("Intro") as IntroCinematic
	if intro != null and not intro.has_meta("hooked"):
		intro.set_meta("hooked", true)
		intro.finished.connect(func() -> void:
			# (the team intro has already taken over and hidden the tanks by now)
			var bad := MatchReset.audit(main, false)
			print("BROADCAST INTRO DONE at %.1f s real; leaks after its reset: %s" % [(Time.get_ticks_msec() - t_start) / 1000.0, bad if not bad.is_empty() else "none"])
			for b in bad:
				fails.append("after broadcast intro: " + b))
	var team := main.get_node_or_null("TeamIntro") as TeamIntro
	if team != null and not seen_team:
		seen_team = true
		var crew := main.get_node("Callouts") as Callouts
		said_before = crew.said
		print("TEAM INTRO started; callouts said so far: %d; time_scale %.2f" % [said_before, Engine.time_scale])
		team.finished.connect(_check.bind(team))
	if team != null and not planted and team._t > 20.0:
		planted = true
		_plant()
	if team != null and f % 60 == 0:
		print("team intro t=%.1f story=%.2f scale=%.3f paused=%s" % [team._t, team.story(team._t), Engine.time_scale, get_tree().paused])
	if Time.get_ticks_msec() - t_start > 110000:
		print("TEAM INTRO TEST TIMEOUT")
		get_tree().quit(1)


func _plant() -> void:
	var tanks: Array = get_tree().get_nodes_in_group("tanks")
	var red: Tank = null
	var blue: Tank = null
	for n in tanks:
		var t := n as Tank
		if t.team == 1 and red == null:
			red = t
		if t.team == 0 and not t.is_player and blue == null:
			blue = t
	Burn.apply(red, main.player)
	Burn.apply(main.player, red)
	for n in tanks:
		var t := n as Tank
		if t.kit != null:
			t.kit.charge = 0.8
			t.kit.marks = 3
			t.kit._fast_hits = 2
			t.kit._hit_times.append(1.0)
			t.kit.overcharged = true
			t.kit.speed_marks.append(3.0)
			if t.kit.id == "ghost":
				t.kit._cloak() # a Ghost still cloaked from the staged fight
			t.kit.emp_hit(red) # EMP'D by a Relentless in the staged fight
			if t.kit.id == "relentless_tank":
				t.kit._aps_start(red) # a chain-gun burst in progress
			if t.kit.id == "lockdown":
				t.kit._ld_deploy() # legs out from the staged fight
				t.kit.ld_leg = 1.0
				t.kit.ld_state = AbilityKit.LD_LOCKED
				t.kit.passive_left = 3.0
			if t.kit.id == "mirage":
				t.kit._deploy_holos() # holograms still out from the staged fight
				t.kit.passive_left = 5.0 # and The real me running
		AbilityKit.marked_until[t.get_instance_id()] = Time.get_ticks_msec() / 1000.0 + 60.0
	AbilityKit.reveal_until[0] = Time.get_ticks_msec() / 1000.0 + 60.0
	var g: MatchState = main.game
	g._stat(blue).kills = 3
	g.score = [9.0, 3.0]
	blue._die(red) # a kill (scores, kill feed) and a pending respawn
	var s := Shell.new()
	s.setup(red, Vector3(0, 0, -50), red.data)
	main.arena.add_child(s)
	var m := StickyMine.new()
	main.arena.add_child(m)
	m.global_position = Vector3(0, 1, 90)
	var crew := main.get_node("Callouts") as Callouts
	crew.say("kill")
	crew.say("respawn")
	print("PLANTED leaks: burning %s, marks/charge on all, kill by %s, kills %s, suppressed %d, holograms %d" % [
		[red.name, main.player.name], red.name, g.kills, crew.suppressed, get_tree().get_nodes_in_group("holograms").size()])


func _check(team: TeamIntro) -> void:
	var crew := main.get_node("Callouts") as Callouts
	var bad := MatchReset.audit(main)
	for b in bad:
		fails.append(b)
	if not planted:
		fails.append("leaks were never planted")
	for h in get_tree().get_nodes_in_group("holograms"):
		if not h.is_queued_for_deletion():
			fails.append("Mirage hologram left: %s" % h.name)
	if crew.said != said_before:
		fails.append("crew chief spoke during the team intro (%d lines)" % (crew.said - said_before))
	if crew.suppressed < 2:
		fails.append("callouts were not muted (suppressed %d)" % crew.suppressed)
	if crew.muted:
		fails.append("callouts still muted after hand-over")
	if absf(Engine.time_scale - base_scale) > 0.001:
		fails.append("time scale %.3f, expected %.1f" % [Engine.time_scale, base_scale])
	if get_tree().paused:
		fails.append("tree still paused")
	var props := 0
	for c in team.get_children():
		if c is Tank and not c.is_queued_for_deletion():
			props += 1
	if props > 0:
		fails.append("%d staged tanks left" % props)
	if team._gate != null and is_instance_valid(team._gate) and not team._gate.is_queued_for_deletion():
		fails.append("tunnel prop left")
	var pc = main.player.get_node_or_null("PlayerController")
	if pc == null or pc.process_mode != Node.PROCESS_MODE_INHERIT or main.player.get_node_or_null("IntroBot") != null:
		fails.append("player control not handed back")
	var cam_ok: bool = main.camera.get_active_camera().current
	if not cam_ok:
		fails.append("match camera not current")
	if not main.hud.visible:
		fails.append("HUD hidden")
	print("TEAM INTRO finished at t=%.2f (%.1f s real)" % [team._t, (Time.get_ticks_msec() - t_start) / 1000.0])
	if fails.is_empty():
		print("TEAM INTRO TEST PASS")
	else:
		for x in fails:
			print("FAIL: ", x)
		print("TEAM INTRO TEST FAIL (%d)" % fails.size())
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if fails.is_empty() else 1)
