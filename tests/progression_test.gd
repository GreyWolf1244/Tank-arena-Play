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
	# Page cards on a fresh profile: STARTER, FIRST RESEARCH, the next offer (Wasp's children),
	# then the rest in sets of 3; every tank exactly once; the track sits inside the Wasp card.
	var cl := Progression.cards()
	var kinds: Array = []
	var every: Array = []
	for c in cl:
		kinds.append(c.kind)
		every.append_array(c.keys)
	_check(kinds.slice(0, 3) == ["starter", "first", "next"] and cl[0].keys == ["strongarm"] and cl[1].keys == ["wasp"], "fresh cards: starter, first research, next (%s)" % [kinds])
	_check(cl[2].keys == ["hamr-9", "commander", "pulse"] and cl[2].after == "wasp", "next offer predicted from Wasp: %s" % [cl[2].keys])
	var uniq := {}
	for k in every:
		uniq[k] = true
	_check(every.size() == GameConfig.TANKS.size() and uniq.size() == every.size(), "every tank on exactly one card (%d)" % every.size())
	var later_ok := true
	for c in cl.slice(3, cl.size() - 1):
		later_ok = later_ok and c.kind == "later" and c.keys.size() <= 3 and not "scatter" in c.keys
	_check(later_ok, "the rest in sets of up to 3")
	var last: Dictionary = cl[cl.size() - 1]
	_check(last.kind == "branch" and last.keys == ["scatter", "titan", "mimic", "demolisher", "ram", "paradox"] and last.lanes == [["scatter", "titan", "mimic"], ["demolisher", "ram", "paradox"]] \
		and (last.get("soon", []) as Array).is_empty(),
		"the last card is the split: Scatter, Titan, Mimic in lane A, Demolisher, Ram, Paradox in lane B, no COMING SOON (%s)" % [last])
	_check(Progression.status("ram") == "locked" and Progression.lock_reason("ram").contains("DEMOLISHER") and Progression.tier_of("ram") == "legendary" \
		and Progression.xp_cost("ram") == 7000 and Progression.shop_price("ram") == 14000 and not "ram" in Progression.tree_keys(),
		"Ram behind the Demolisher in lane B, Legendary 7000 XP / 14000 credits: %s" % Progression.lock_reason("ram"))
	_check(Progression.status("mimic") == "locked" and Progression.lock_reason("mimic").contains("TITAN") and Progression.tier_of("mimic") == "legendary" \
		and Progression.xp_cost("mimic") == 7000 and Progression.shop_price("mimic") == 14000,
		"Mimic behind the Titan in lane A, Legendary 7000 XP / 14000 credits: %s" % Progression.lock_reason("mimic"))
	_check(Progression.status("titan") == "locked" and Progression.lock_reason("titan").contains("SCATTER") and Progression.tier_of("titan") == "legendary" \
		and Progression.xp_cost("titan") == 7000 and Progression.shop_price("titan") == 14000,
		"Titan behind Scatter in lane A, Legendary 7000 XP / 14000 credits: %s" % Progression.lock_reason("titan"))
	_check(Progression.status("demolisher") == "locked" and Progression.lock_reason("demolisher").contains("1/13"),
		"Demolisher locked on a fresh profile: %s" % Progression.lock_reason("demolisher"))
	_check(Progression.xp_cost("demolisher") == 7000 and Progression.shop_price("demolisher") == 14000 and Progression.tier_of("demolisher") == "legendary",
		"Demolisher: Legendary 7000 XP / 14000 credits")
	_check(Progression.status("paradox") == "locked" and Progression.lock_reason("paradox").contains("RAM") and not "paradox" in Progression.tree_keys(),
		"Paradox behind the Ram in lane B: %s" % Progression.lock_reason("paradox"))
	_check(not "demolisher" in Progression.tree_keys() and Progression.tree_keys().size() == 13, "Demolisher is a branch tank, not a tree tank")
	_check(Progression.status("scatter") == "locked" and Progression.lock_reason("scatter").contains("1/13"),
		"Scatter locked on a fresh profile: %s" % Progression.lock_reason("scatter"))
	_check(is_equal_approx(Progression.track_progress(cl), 1.0), "track at the start of the Wasp card (%.2f)" % Progression.track_progress(cl))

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
	_check(r.xp_before == 0 and r.xp == 587 and r.cost == 800 and not r.ready, "result: 0 -> 587 / 800, not ready")
	var mw := Progression.take_match_window()
	_check(mw.get("total", 0) == 587 and mw.get("target", "") == "wasp", "post-match window gets the result")
	_check(Progression.take_match_window().is_empty(), "the window takes it once")
	_check(absf(Progression.track_progress() - (1.0 + 587.0 / 800.0)) < 0.001, "track %.3f into the Wasp card" % Progression.track_progress())

	# Reaching the cost makes Wasp READY TO UNLOCK; nothing unlocks on its own (Daniel, 2026-12-09).
	var g2 := _match(me, 3, true)
	g2.over = true
	g2.winner = 0
	var r2 := Progression.award(g2, me)
	st = Progression.state()
	_check(r2.unlocked.is_empty() and not "wasp" in st.owned and st.target == "wasp" and st.xp == 587 * 2, "at 800 Wasp is not unlocked (xp %d, owned %s)" % [st.xp, st.owned])
	_check(Progression.status("wasp") == "ready" and Progression.is_ready() and r2.ready, "Wasp READY TO UNLOCK")
	_check(st.offer.is_empty() and Progression.just_unlocked.is_empty(), "no offer, no unlock news yet")
	_check(Progression.result_line(r2).contains("READY TO UNLOCK"), "result line: %s" % Progression.result_line(r2))
	_check(Progression.match_window.get("ready", false) and Progression.match_window.get("xp_before", -1) == 587, "window: 587 -> %d, ready" % int(Progression.match_window.get("xp", 0)))
	_check(absf(Progression.track_progress() - 2.0) < 0.001 and Progression.track_progress() < 2.0, "track full around the Wasp card, short of the next")
	# XP keeps banking on a ready tank.
	Progression.add_xp(100)
	_check(Progression.xp() == 1274 and Progression.status("wasp") == "ready" and not Progression.owns("wasp"), "XP banks while ready (1274), still not unlocked")
	# The click: unlock it. Overflow 474 stays banked; the offer comes and is recorded as a set.
	_check(Progression.unlock_ready() == "wasp", "unlock_ready -> wasp")
	st = Progression.state()
	_check("wasp" in st.owned and st.target == "" and st.xp == 1274 - 800, "Wasp owned, overflow %d banked" % st.xp)
	_check(st.offer == ["hamr-9", "commander", "pulse"], "offer from the frontier: %s" % [st.offer])
	_check(st.sets.size() == 1 and st.sets[0].after == "wasp" and st.sets[0].tanks == st.offer, "offer recorded as a card set: %s" % [st.sets])
	_check(Progression.just_unlocked == ["wasp"], "garage told about the unlock")
	_check(Progression.unlock_ready() == "", "nothing else ready")
	_check(Credits.total() == 2500, "XP pending a choice is not converted")
	_check(is_equal_approx(Progression.track_progress(), 2.0), "track at the start of the offer card (%.2f)" % Progression.track_progress())
	Progression.just_unlocked.clear()

	# Pick HAMR-9: target, banked XP moves in, Commander + Pulse into the shop.
	_check(not Progression.pick("ghost"), "can't pick a tank that wasn't offered")
	_check(Progression.pick("hamr-9"), "pick HAMR-9")
	st = Progression.state()
	_check(st.target == "hamr-9" and st.xp == 474 and st.shop == ["commander", "pulse"] and st.offer.is_empty(), "HAMR-9 target with 474 XP, shop %s" % [st.shop])
	cl = Progression.cards()
	_check(cl[2].kind == "offer" and cl[2].keys == ["hamr-9", "commander", "pulse"] and cl[3].kind == "next" and cl[3].after == "hamr-9", "cards: offer set, then the next after HAMR-9 (%s)" % [cl[3].keys])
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
	_check(not Progression.owns("hamr-9") and Progression.status("hamr-9") == "ready", "HAMR-9 ready, not unlocked")
	_check(Progression.unlock_ready() == "hamr-9", "unlock HAMR-9 by hand")
	st = Progression.state()
	_check("hamr-9" in st.owned and st.xp == 474, "HAMR-9 unlocked, 474 overflow banked")
	_check("vehement" in st.offer, "Vehement offered once HAMR-9 + Commander are owned: %s" % [st.offer])
	_check(st.offer[0] in Progression.TREE["hamr-9"], "children of the tank just unlocked come first: %s" % [st.offer])

	# Lockdown reachable: pick, buy Pulse, keep going until everything is owned.
	var safety := 0
	var scatter_seen_at := -1 ## tree tanks owned when Scatter was first offered
	var scatter_in_shop_seen := -1 ## tree tanks in the shop then (they needn't be bought first)
	var scatter_in_shop := false
	while safety < 40:
		safety += 1
		st = Progression.state()
		scatter_in_shop = scatter_in_shop or "scatter" in st.shop
		if "scatter" in st.offer and scatter_seen_at < 0:
			var have := 0
			for k in Progression.tree_keys():
				have += int(k in st.owned)
			scatter_seen_at = have
			scatter_in_shop_seen = 0
			for k in Progression.tree_keys():
				scatter_in_shop_seen += int(k in st.shop)
			_check(Progression.tree_exhausted(st) and st.target == "", "Scatter offered once the tree's offers ran out")
			_check(st.offer == ["scatter", "demolisher"], "the split offer: Scatter (branch A) and Demolisher (branch B) %s" % [st.offer])
			_check(Progression.status("demolisher") == "offer", "Demolisher offered on the split card")
			var clb := Progression.cards()
			_check(clb[clb.size() - 1].kind == "branch" and Progression.status("scatter") == "offer", "Scatter offered on the split card")
			_check(absf(Progression.track_progress(clb) - float(clb.size() - 1)) < 0.001, "track at the start of the split card (%.2f of %d)" % [Progression.track_progress(clb), clb.size()])
			_check(not Progression.pick(Progression.BRANCH_SOON) and Progression.status(Progression.BRANCH_SOON) == "locked" and not Progression.owns(Progression.BRANCH_SOON), "COMING SOON can't be picked or owned")
			_check(Progression.xp_cost("scatter") == 10000 and Progression.shop_price("scatter") == 20000 and Progression.tier_of("scatter") == "mythic", "Scatter: Mythic 10000 XP / 20000 credits")
		elif scatter_seen_at < 0 and not Progression.tree_exhausted(st):
			for k in st.offer:
				if k == "scatter":
					_check(false, "Scatter offered while the tree still had offers")
		if not st.offer.is_empty():
			var want: String = "lockdown" if "lockdown" in st.offer else st.offer[0]
			Progression.pick(want)
		elif st.target != "":
			Progression.add_xp(maxi(Progression.xp_cost(st.target) - int(st.xp), 0))
			Progression.unlock_ready()
		elif not st.shop.is_empty():
			Credits._save_total(Credits.total() + 20000)
			Progression.buy(st.shop[0])
		else:
			break
	st = Progression.state()
	_check(Progression.tree_keys().size() == 13 and scatter_seen_at > 0 and scatter_seen_at < 13 and scatter_in_shop_seen > 0, "Scatter offered once the offers ran out, shop tanks not bought (%d owned + %d in shop, the rest out of reach behind them)" % [scatter_seen_at, scatter_in_shop_seen])
	_check(not scatter_in_shop and "scatter" in st.owned, "Scatter never went to the shop; researched and owned")
	_check("demolisher" in st.owned, "Demolisher (skipped into the shop at the split) bought and owned")
	_check(not Progression.owns(Progression.BRANCH_SOON) and not Progression.BRANCH_SOON in Progression.frontier(), "COMING SOON still locked with everything owned")
	_check("lockdown" in st.owned, "Lockdown reachable")
	_check(st.owned.size() == GameConfig.TANKS.size(), "every tank reachable (%d/%d)" % [st.owned.size(), GameConfig.TANKS.size()])
	# Everything owned: XP becomes credits at 0.5.
	var before := Credits.total()
	var conv := Progression.add_xp(587)
	_check(conv.converted == 293 and Credits.total() == before + 293 and Progression.xp() == 0, "all owned: 587 XP -> 293 credits")

	# Banked overflow bigger than the next cost: the pick is READY at once, never unlocked.
	_reset()
	Progression._save({"owned": ["strongarm"], "target": "wasp", "xp": 0, "shop": [], "offer": [], "sets": []})
	Progression.add_xp(1800)
	Progression.unlock_ready()
	_check(Progression.xp() == 1000 and Progression.pick("pulse"), "1000 banked, pick Pulse (3000)")
	_check(Progression.status("pulse") == "research" and Progression.xp() == 1000, "1000 < 3000: researching")
	Progression.add_xp(2500)
	Progression.unlock_ready()
	_check(Progression.xp() == 500 and not Progression.pending_offer().is_empty(), "Pulse unlocked, 500 over")
	_check(Progression.pick(Progression.pending_offer()[0]) and Progression.status(Progression.target()) == "research", "overflow below the cost: researching")
	Progression._save({"owned": ["strongarm", "wasp"], "target": "", "xp": 900, "shop": [], "offer": ["hamr-9", "pulse"], "sets": [{"after": "wasp", "tanks": ["hamr-9", "pulse"]}]})
	_check(Progression.pick("hamr-9") is bool and Progression.xp() == 900, "pick with 900 banked")
	Progression.add_xp(2200)
	_check(Progression.status("hamr-9") == "ready" and not Progression.owns("hamr-9"), "banked + new XP -> READY, not owned")
	Progression.add_xp(5000)
	Progression.unlock_ready()
	var nxt: Array = Progression.pending_offer()
	if not nxt.is_empty():
		Progression.pick(nxt[0])
	_check(Progression.target() == "" or Progression.status(Progression.target()) in ["ready", "research"], "a pick after a huge overflow never auto-unlocks (%s %s)" % [Progression.target(), Progression.status(Progression.target())])
	_check(Progression.target() == "" or not Progression.owns(Progression.target()), "target not owned")

	# Old saves without sets: rebuilt from what was seen (tree order, sets of 3, then the offer).
	_reset()
	var cfgl := ConfigFile.new()
	cfgl.load(Credits.file)
	cfgl.set_value("progress", "owned", ["strongarm", "wasp", "hamr-9"])
	cfgl.set_value("progress", "target", "ghost")
	cfgl.set_value("progress", "xp", 1000)
	cfgl.set_value("progress", "shop", ["commander", "pulse"])
	cfgl.set_value("progress", "offer", [])
	cfgl.save(Credits.file)
	st = Progression.state()
	_check(st.sets.size() == 2 and st.sets[0].tanks == ["hamr-9", "commander", "pulse"] and st.sets[1].tanks == ["ghost"], "legacy sets rebuilt: %s" % [st.sets])
	cl = Progression.cards()
	_check(cl[4].kind == "next" and cl[4].after == "ghost", "legacy: next offer after Ghost (%s)" % [cl[4]])
	_check(absf(Progression.track_progress(cl) - (3.0 + 1000.0 / 3000.0)) < 0.001, "legacy track inside the Ghost card")

	# Empty frontier but tanks in the shop: no regular offer can be made, so the split (Scatter)
	# is offered (2026-12-11 rule) and the XP banks on it.
	_reset()
	var s2 := {"owned": ["strongarm", "wasp", "pulse"], "target": "", "xp": 0, "shop": ["hamr-9", "commander", "ghost", "duo", "lockdown"], "offer": []}
	Progression._save(s2)
	_check(Progression.pending_offer() == ["scatter", "demolisher"], "no regular offer left (children in the shop): the split offered %s" % [Progression.pending_offer()])
	var c1 := Progression.add_xp(400)
	_check(c1.converted == 0 and Progression.xp() == 400, "its XP banks while the split offer waits")
	# Same with Scatter already owned: nothing to research, XP converts.
	_reset()
	s2.owned.append("scatter")
	Progression._save(s2)
	_check(Progression.pending_offer() == ["demolisher", "titan"], "Scatter owned, Demolisher not: Demolisher still offered, and the Titan behind Scatter %s" % [Progression.pending_offer()])
	_reset()
	s2.owned.append("titan") # (behind Scatter in lane A)
	s2.owned.append("mimic") # (behind the Titan in lane A)
	s2.owned.append("demolisher")
	s2.owned.append("ram") # (behind the Demolisher in lane B)
	s2.owned.append("paradox") # (behind the Ram in lane B)
	Progression._save(s2)
	_check(Progression.frontier().is_empty() and Progression.pending_offer().is_empty(), "frontier empty (all children in shop, both branch tanks owned)")
	var c2 := Progression.add_xp(400)
	_check(c2.converted == 200 and Credits.total() == 200, "empty frontier: 400 XP -> 200 credits")
	var rl := Progression.result_line({"total": 400, "target": "", "converted": 200})
	_check(rl.contains("200 GSL CREDITS"), "conversion shown: %s" % rl)
	# Buying from the shop with no target opens a new offer (Duo's children).
	Credits._save_total(14000)
	_check(Progression.buy("duo") and not Progression.state().offer.is_empty(), "shop buy with no target -> new offer %s" % [Progression.state().offer])
	_check("relentless_tank" in Progression.state().offer, "Duo opens Relentless")

	# Save / load roundtrip.
	var s3 := {"owned": ["strongarm", "wasp", "commander"], "target": "duo", "xp": 1234, "shop": ["pulse", "hamr-9"], "offer": [], "sets": [{"after": "wasp", "tanks": ["commander", "pulse", "hamr-9"]}, {"after": "commander", "tanks": ["duo"]}]}
	Progression._save(s3)
	var cfg := ConfigFile.new()
	cfg.load(Credits.file)
	st = Progression.state()
	_check(st.owned == s3.owned and st.target == "duo" and st.xp == 1234 and st.shop == s3.shop and cfg.get_value("player", "tag", "") == "TestTag", "save/load roundtrip (tag kept)")
	_check(st.sets.size() == 2 and st.sets[1].after == "commander" and st.sets[1].tanks == ["duo"], "sets saved and loaded")
	# A ready state survives a reload.
	Progression.add_xp(7000)
	_check(Progression.state().xp == 8234 and Progression.status("duo") == "ready", "READY saved in progress.cfg")

	# The split, by hand (Daniel 2026-12-11: the tree's offers running out is enough, shop tanks
	# needn't be bought). Still pending offers -> no Scatter; offers exhausted with tanks in the
	# shop -> Scatter offered (and nothing else); an old save in that state gets it on load.
	_reset()
	var all13: Array = Progression.tree_keys()
	var twelve := all13.duplicate()
	twelve.erase("ghost")
	var ten := twelve.duplicate()
	ten.erase("duo")
	ten.erase("lockdown")
	# Ghost still offered (Duo, Lockdown in the shop): a pending regular offer -> no Scatter.
	Progression._save({"owned": ten, "target": "", "xp": 0, "shop": ["duo", "lockdown"], "offer": ["ghost"], "sets": []})
	_check(not "scatter" in Progression.frontier() and Progression.pending_offer() == ["ghost"] and Progression.status("scatter") == "locked", "Ghost still on offer: Scatter not offered")
	# Picked: Ghost researching -> still no Scatter.
	_check(Progression.pick("ghost") and not "scatter" in Progression.frontier() and Progression.status("scatter") == "locked", "Ghost researching: Scatter not offered")
	_check(Progression.lock_reason("scatter").contains("12/13"), "lock text: %s" % Progression.lock_reason("scatter"))
	Progression.add_xp(maxi(Progression.xp_cost("ghost"), 0))
	var cg := Progression.add_xp(0)
	_check(cg.converted == 0, "no conversion while Ghost waits READY")
	_check(Progression.unlock_ready() == "ghost" and Progression.pending_offer() == ["scatter", "demolisher"], "Ghost unlocked, Duo + Lockdown still in the shop -> the split offer %s" % [Progression.pending_offer()])
	_check(Progression.lock_reason("demolisher").contains("13/13"), "Demolisher lock text: %s" % Progression.lock_reason("demolisher"))
	_check(Progression.shop() == ["duo", "lockdown"] and Progression.status("duo") == "shop", "shop tanks stay buyable, not required")
	_check(Progression.pick("scatter") and Progression.target() == "scatter", "pick Scatter: researching it")
	Progression.add_xp(9999)
	_check(Progression.status("scatter") == "research", "9999 XP: Scatter (Mythic) still researching")
	Progression.add_xp(1)
	_check(Progression.status("scatter") == "ready" and Progression.unlock_ready() == "scatter" and Progression.owns("scatter"), "Scatter ready at 10000, unlocked by hand")
	_check(Progression.pending_offer() == ["titan"] and Progression.target() == "", "after Scatter: the Titan offered (lane A) %s" % [Progression.pending_offer()])
	_check(Progression.pick("titan") and Progression.target() == "titan" and Progression.status("titan") == "research", "pick the Titan: researching it")
	_check(Progression.status("demolisher") == "shop" and "demolisher" in Progression.shop(), "the branch not picked (Demolisher) went to the shop")
	Credits._save_total(Progression.shop_price("duo"))
	_check(Progression.buy("duo") and Progression.owns("duo") and Progression.pending_offer().is_empty() and Progression.target() == "titan", "shop tank bought after Scatter: owned, nothing new to offer (Titan still the target)")
	# 12 owned + Ghost in the shop, no target or offer (the old rule's dead end): Scatter on load.
	_reset()
	Progression._save({"owned": twelve, "target": "", "xp": 0, "shop": ["ghost"], "offer": [], "sets": []})
	_check(Progression.pending_offer() == ["scatter", "demolisher"] and Progression.status("scatter") == "offer", "old save, 12/13 with Ghost in the shop: the split offered on load")
	_check(Progression.lock_reason("ghost") != "" and Progression.status("ghost") == "shop", "Ghost still in the shop")
	# Old save without sets, offers run out with tanks in the shop: rebuilt sets + the split offer.
	_reset()
	var cfgo := ConfigFile.new()
	cfgo.load(Credits.file)
	cfgo.set_value("progress", "owned", ten)
	cfgo.set_value("progress", "target", "")
	cfgo.set_value("progress", "xp", 1500)
	cfgo.set_value("progress", "shop", ["ghost", "duo", "lockdown"])
	cfgo.set_value("progress", "offer", [])
	cfgo.save(Credits.file)
	st = Progression.state()
	_check(st.offer == ["scatter", "demolisher"] and st.xp == 1500, "old save (no sets), 3 tanks in the shop: the split offered on load, XP kept")
	_check(Progression.pick("scatter") and Progression.xp() == 1500 and Progression.status("scatter") == "research", "picked: 1500 banked toward Scatter")
	# Enforcer never offered (its only parent Ghost is in the shop): no offer can come, so the
	# split is offered anyway.
	_reset()
	var eleven := twelve.duplicate()
	eleven.erase("enforcer")
	Progression._save({"owned": eleven, "target": "", "xp": 0, "shop": ["ghost"], "offer": [], "sets": []})
	_check(Progression.pending_offer() == ["scatter", "demolisher"] and Progression.status("enforcer") == "locked", "Enforcer out of reach behind the shop: the split still offered")
	_reset()
	var cfgm := ConfigFile.new()
	cfgm.load(Credits.file)
	cfgm.set_value("progress", "owned", all13)
	cfgm.set_value("progress", "target", "")
	cfgm.set_value("progress", "xp", 0)
	cfgm.set_value("progress", "shop", [])
	cfgm.set_value("progress", "offer", [])
	cfgm.set_value("progress", "sets", [])
	cfgm.save(Credits.file)
	_check(Progression.pending_offer() == ["scatter", "demolisher"], "a finished tree from before the split gets the split offer on load")
	var cv := Progression.add_xp(400)
	_check(cv.converted == 0 and Progression.xp() == 400, "its XP banks (no conversion) while the offer waits")
	_reset()

	# Branch B picked (Demolisher, for now): researched at 7000 XP, unlocked by hand; Scatter to the shop.
	Progression._save({"owned": all13, "target": "", "xp": 0, "shop": [], "offer": ["scatter", "demolisher"], "sets": []})
	_check(Progression.pick("demolisher") and Progression.target() == "demolisher" and Progression.status("scatter") == "shop", "pick Demolisher: researching it, Scatter to the shop")
	var clp := Progression.cards()
	_check(absf(Progression.track_progress(clp) - float(clp.size() - 1)) < 0.001, "track at the start of the split card while Demolisher researches (%.3f)" % Progression.track_progress(clp))
	Progression.add_xp(6999)
	_check(Progression.status("demolisher") == "research", "6999 XP: Demolisher still researching")
	Progression.add_xp(1)
	_check(Progression.status("demolisher") == "ready" and Progression.unlock_ready() == "demolisher" and Progression.owns("demolisher"), "Demolisher ready at 7000, unlocked by hand")
	_check(Progression.pending_offer() == ["ram"] and Progression.status("ram") == "offer", "Demolisher owned: the Ram offered next %s" % [Progression.pending_offer()])
	Credits._save_total(Progression.shop_price("scatter"))
	_check(Progression.buy("scatter") and Progression.owns("scatter") and Credits.total() == 0, "Scatter bought from the shop for 20000")
	_reset()

	# Dev override.
	Progression.set_unlock_all(1)
	_check(Progression.owns("lockdown") and Progression.owns("scatter") and Progression.owns("demolisher") and Progression.status("ripoff") == "owned" and Progression.target() == "" and Progression.shop().is_empty(), "unlockall owns everything")
	_check(not Progression.owns(Progression.BRANCH_SOON) and Progression.status(Progression.BRANCH_SOON) == "locked", "unlockall: COMING SOON still locked")
	Progression.set_unlock_all(0)
	_check(not Progression.owns("lockdown"), "override off again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	print("PROGRESSION TEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)
