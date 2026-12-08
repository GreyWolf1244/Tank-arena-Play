extends Node3D
## Dev: GSL Credits. Headless, prints PASS/FAIL lines: the formula on a scripted match (kills,
## assists inside / outside the 10 s window, damage, zone time, win, MVP), TDM / loss / draw
## variants, that the total is saved in [progress] credits next to the [player] tag, that a
## match pays only once, that an unfinished (quit) match pays nothing, and the number format.
## Uses user://progress_test.cfg, never the real profile.

var fails := 0
var tanks: Array[Tank] = []


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _tank(team: int, x: float) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/strongarm.tres")
	t.team = team
	t.respawn_delay = 0.0
	t.transform = Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))
	add_child(t)
	t.set_physics_process(false)
	tanks.append(t)
	return t


func _match(mode: String) -> MatchState:
	var g := MatchState.new()
	g.mode = mode
	g.auto_restart = false
	add_child(g)
	g.set_physics_process(false) # the clock and zone don't run; the test sets what it needs
	return g


func _ready() -> void:
	Credits.file = "user://progress_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	var cfg := ConfigFile.new()
	cfg.set_value("player", "tag", "TestTag")
	cfg.save(Credits.file)
	Credits.pending_tick = 0
	await get_tree().process_frame
	var me := _tank(0, 0)
	me.is_player = true
	var ally := _tank(0, 10)
	var e1 := _tank(1, 30)
	var e2 := _tank(1, 40)
	var e3 := _tank(1, 50)

	var g := _match(GameConfig.MODE_ZONE)
	# Kill: 300 damage then the kill shot.
	Events.tank_damaged.emit(e1, 300, me)
	Events.tank_destroyed.emit(e1, me)
	# Assist: we hurt e2, an ally finishes it.
	Events.tank_damaged.emit(e2, 250, me)
	Events.tank_damaged.emit(e2, 400, ally)
	Events.tank_destroyed.emit(e2, ally)
	# Too long ago for an assist (11 s).
	Events.tank_damaged.emit(e3, 120, me)
	g._dmg_log[e3][me] = Time.get_ticks_msec() / 1000.0 - 11.0
	Events.tank_destroyed.emit(e3, ally)
	# Friendly damage never counts.
	Events.tank_damaged.emit(ally, 500, me)
	g._stat(me).zone = 64.7
	var st := g.stat_of(me)
	_check(st.kills == 1 and st.assists == 1 and st.damage == 670, "stats: 1 kill, 1 assist (not the old one), 670 damage (got %s)" % [st])
	_check(Credits.award(g, me).total == 0 and Credits.total() == 0, "unfinished match (quit with Q) pays nothing")
	g.over = true
	g.winner = 0
	var r := Credits.compute(g, me)
	print("breakdown: ", r.lines)
	# 100 finish + 100 win + 25 kill + 10 assist + 30 damage (6 x 100) + 30 zone (6 x 10 s) + 50 MVP
	_check(r.total == 345, "zone win formula = 345 (got %d)" % r.total)
	var paid := Credits.award(g, me)
	_check(paid.total == 345 and Credits.total() == 345, "award saves 345 (file %d)" % Credits.total())
	var again := Credits.award(g, me)
	_check(again.total == 345 and Credits.total() == 345, "second award for the same match pays nothing more (file %d)" % Credits.total())
	cfg = ConfigFile.new()
	cfg.load(Credits.file)
	_check(cfg.get_value("player", "tag", "") == "TestTag" and int(cfg.get_value("progress", "credits", -1)) == 345, "[progress] credits saved, [player] tag kept")
	_check(Credits.pending_tick == 345, "garage tick-up queued (%d)" % Credits.pending_tick)

	# Next match: TDM loss, 2 kills, no zone, not MVP (ally has 3).
	var h := _match(GameConfig.MODE_TDM)
	h._stat(me).kills = 2
	h._stat(me).damage = 990
	h._stat(me).zone = 50.0
	h._stat(ally).kills = 3
	h.over = true
	h.winner = 1
	var r2 := Credits.compute(h, me)
	print("breakdown: ", r2.lines)
	# 100 + 50 kills + 45 damage (9 x 100) = 195; zone time ignored in TDM, no win, no MVP
	_check(r2.total == 195, "TDM loss formula = 195 (got %d)" % r2.total)
	Credits.award(h, me)
	_check(Credits.total() == 540, "totals add up across matches (%d)" % Credits.total())
	# Draw: finish + draw bonus, rounded to 5.
	var k := _match(GameConfig.MODE_ZONE)
	k._stat(me).zone = 19.0
	k._stat(ally).kills = 1
	k.over = true
	k.winner = -1
	var r3 := Credits.compute(k, me)
	# 100 + 50 draw + 5 zone (1 x 10 s); MVP is the ally (3 > 19? no: 19 zone > 3) -> +50
	_check(r3.total == 205, "draw formula = 205 (got %d, %s)" % [r3.total, r3.lines])
	_check(Credits.fmt(1250) == "1,250" and Credits.fmt(1234567) == "1,234,567" and Credits.fmt(5) == "5", "number format")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	print("CREDITS TEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)
