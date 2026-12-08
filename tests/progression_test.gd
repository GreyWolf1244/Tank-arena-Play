extends Node3D
## Dev: tank progression (scripts/game/progression.gd). Headless, prints PASS/FAIL lines.
## Uses user://progress_prog_test.cfg, never the real profile.

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _tank(team: int) -> Tank:
	var t := Tank.new()
	t.data = load("res://data/tanks/strongarm.tres")
	t.team = team
	t.respawn_delay = 0.0
	add_child(t)
	t.set_physics_process(false)
	return t


func _match(me: Tank, kills: int, won: bool) -> MatchState:
	var g := MatchState.new()
	g.mode = GameConfig.MODE_ZONE
	g.auto_restart = false
	add_child(g)
	g.set_physics_process(false)
	g._stat(me).kills = kills
	g._stat(me).damage = 1250
	g._stat(me).zone = 65.0
	g._stat(me).assists = 2
	return g


func _reset(credits := 0) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	var cfg := ConfigFile.new()
	cfg.set_value("player", "tag", "TestTag")
	if credits > 0:
		cfg.set_value("progress", "credits", credits)
	cfg.save(Credits.file)
	Progression.just_unlocked.clear()
	Credits.pending_tick = 0


func _ready() -> void:
	Credits.file = "user://progress_prog_test.cfg"
	Progression.set_unlock_all(0)
	await get_tree().process_frame
	# Old save (credits only, from before progression): fresh at Strongarm, credits kept.
	_reset(2500)
	var st := Progression.state()
	_check(st.owned == ["strongarm"] and st.target == "wasp" and st.xp == 0 and st.shop.is_empty(), "fresh save: Strongarm owned, Wasp target (%s)" % [st])
	_check(Credits.total() == 2500, "old save keeps its credits")
	_check(Progression.owns("strongarm") and not Progression.owns("wasp") and Progression.status("wasp") == "research", "owns/status")
	_check(Progression.status("vehement") == "locked" and Progression.lock_reason("vehement").contains("HAMR-9"), "Vehement locked text: %s" % Progression.lock_reason("vehement"))
	_check(Progression.owned_path_or_default("res://data/tanks/ghost.tres") == "res://data/tanks/strongarm.tres", "locked tank path falls back to Strongarm")

	# A simulated match: XP goes to Wasp.
	var me := _tank(0)
	me.is_player = true
	var foe := _tank(1)
	var g := _match(me, 3, true)
	_check(Progression.award(g, me).total == 0 and Progression.xp() == 0, "Q quit (match not over) gives 0 XP")
	g.over = true
	g.winner = 0
	var r := Progression.award(g, me)
	# 120 finish + 120 win + 105 kills + 30 assists + 96 damage (12) + 36 zone (6) + 80 MVP = 587
	print("xp lines: ", r.lines)
	_check(r.total == 587 and r.target == "wasp" and Progression.xp() == 587, "match XP 587 toward Wasp (got %d -> %s, saved %d)" % [r.total, r.target, Progression.xp()])
	_check(Progression.award(g, me).total == 587 and Progression.xp() == 587, "a match pays XP only once")
	print("line: ", Progression.result_line(r))
	_check(Progression.result_line(r).contains("toward WASP"), "result line names the target")

	# Reaching the cost unlocks Wasp; overflow carries; offer = HAMR-9, Commander, Pulse.
	var g2 := _match(me, 3, true)
	g2.over = true
	g2.winner = 0
	var r2 := Progression.award(g2, me)
	st = Progression.state()
	_check("wasp" in r2.unlocked and "wasp" in st.owned and st.target == "" and st.xp == 587 * 2 - 800, "Wasp unlocks at 800, overflow %d banked" % st.xp)
	_check(st.offer == ["hamr-9", "commander", "pulse"], "offer from the frontier: %s" % [st.offer])
	_check(Progression.just_unlocked == ["wasp"], "garage told about the unlock")
	_check(Progression.result_line(r2).contains("UNLOCKED"), "result line says UNLOCKED: %s" % Progression.result_line(r2))
	_check(Credits.total() == 2500, "XP pending a choice is not converted")

	# Pick HAMR-9: target, banked XP moves in, Commander + Pulse into the shop.
	_check(not Progression.pick("ghost"), "can't pick a tank that wasn't offered")
	_check(Progression.pick("hamr-9"), "pick HAMR-9")
	st = Progression.state()
	_check(st.target == "hamr-9" and st.xp == 374 and st.shop == ["commander", "pulse"] and st.offer.is_empty(), "HAMR-9 target with 374 XP, shop %s" % [st.shop])
	_check(Progression.status("commander") == "shop", "Commander shows as SHOP")

	# Shop: refuse without credits, buy with them.
	_check(not Progression.buy("commander") and Credits.total() == 2500, "buy refused with 2500 < 6000 credits")
	Credits._save_total(7000)
	_check(Progression.buy("commander") and Credits.total() == 1000 and Progression.owns("commander"), "buy Commander: owned, 6000 deducted (left %d)" % Credits.total())
	_check(not Progression.buy("ghost"), "can't buy a tank that isn't in the shop")
	st = Progression.state()
	_check(st.target == "hamr-9" and st.offer.is_empty(), "buying with a target set keeps the target, no popup")
	_check(not "vehement" in Progression.frontier(), "Vehement not offerable before HAMR-9 is owned (frontier %s)" % [Progression.frontier()])

	# Research HAMR-9 -> now both HAMR-9 and Commander owned: Vehement can be offered.
	Progression.just_unlocked.clear()
	Progression.add_xp(3000)
	st = Progression.state()
	_check("hamr-9" in st.owned, "HAMR-9 unlocked")
	_check("vehement" in st.offer, "Vehement offered once HAMR-9 + Commander are owned: %s" % [st.offer])
	_check(st.offer[0] in Progression.TREE["hamr-9"], "children of the tank just unlocked come first: %s" % [st.offer])

	# Lockdown reachable: pick, buy Pulse, keep going until everything is owned.
	var safety := 0
	while safety < 40:
		safety += 1
		st = Progression.state()
		if not st.offer.is_empty():
			var want: String = "lockdown" if "lockdown" in st.offer else st.offer[0]
			Progression.pick(want)
		elif st.target != "":
			Progression.add_xp(Progression.xp_cost(st.target))
		elif not st.shop.is_empty():
			Credits._save_total(Credits.total() + 20000)
			Progression.buy(st.shop[0])
		else:
			break
	st = Progression.state()
	_check("lockdown" in st.owned, "Lockdown reachable")
	_check(st.owned.size() == GameConfig.TANKS.size(), "every tank reachable (%d/%d)" % [st.owned.size(), GameConfig.TANKS.size()])
	# Everything owned: XP becomes credits at 0.5.
	var before := Credits.total()
	var conv := Progression.add_xp(587)
	_check(conv.converted == 293 and Credits.total() == before + 293 and Progression.xp() == 0, "all owned: 587 XP -> 293 credits")

	# Empty frontier but tanks in the shop: no target, XP converts.
	_reset()
	var s2 := {"owned": ["strongarm", "wasp", "pulse"], "target": "", "xp": 0, "shop": ["hamr-9", "commander", "ghost", "duo", "lockdown"], "offer": []}
	Progression._save(s2)
	_check(Progression.frontier().is_empty(), "frontier empty (all children in shop)")
	var c2 := Progression.add_xp(400)
	_check(c2.converted == 200 and Credits.total() == 200, "empty frontier: 400 XP -> 200 credits")
	var rl := Progression.result_line({"total": 400, "target": "", "converted": 200})
	_check(rl.contains("200 GSL CREDITS"), "conversion shown: %s" % rl)
	# Buying from the shop with no target opens a new offer (Duo's children).
	Credits._save_total(14000)
	_check(Progression.buy("duo") and not Progression.state().offer.is_empty(), "shop buy with no target -> new offer %s" % [Progression.state().offer])
	_check("relentless_tank" in Progression.state().offer, "Duo opens Relentless")

	# Save / load roundtrip.
	var s3 := {"owned": ["strongarm", "wasp", "commander"], "target": "duo", "xp": 1234, "shop": ["pulse", "hamr-9"], "offer": []}
	Progression._save(s3)
	var cfg := ConfigFile.new()
	cfg.load(Credits.file)
	st = Progression.state()
	_check(st.owned == s3.owned and st.target == "duo" and st.xp == 1234 and st.shop == s3.shop and cfg.get_value("player", "tag", "") == "TestTag", "save/load roundtrip (tag kept)")

	# Dev override.
	Progression.set_unlock_all(1)
	_check(Progression.owns("lockdown") and Progression.status("ripoff") == "owned" and Progression.target() == "" and Progression.shop().is_empty(), "unlockall owns everything")
	Progression.set_unlock_all(0)
	_check(not Progression.owns("lockdown"), "override off again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	print("PROGRESSION TEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)
