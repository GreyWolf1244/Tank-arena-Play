extends Node
## Online end-to-end test (relay + several Godot instances). Each instance runs this scene with
##   NET_ROLE=host|client  NET_RELAY=ws://127.0.0.1:PORT  NET_MODE=tdm|zone  NET_HUMANS=n
##   NET_BOTS=1|0 (host: what to set the toggle to; clients: what they must see)
##   NET_NAME=tag  NET_SCENARIO=bots|duel  NET_SHOT=path.png (optional lobby still, needs a display)
## and prints PASS/FAIL lines, then "NET_TEST DONE pass=N fail=M".
##   bots:  host + 2 clients. 5v5 with bots, teams by join order, client input moves its tank
##          on the host, snapshots move tanks on the clients, then the host quits mid-match
##          and both clients must be told and leave the match.
##   duel:  host + 1 client, bots off = 1v1 of humans only. Client shot damages the host's
##          tank and the client sees the HP; score syncs; the client's last kill wins the
##          match and the end reaches both; the client is paid GSL Credits locally.
##   mirage: host + 1 client, both in Mirages (NET_TANK=mirage), bots off. The host deploys
##          Holographic Copies at 6 s: they reach the client as perfect copies (same tag, no
##          tint), shoot the client's tank: fake hits reach the client's HUD, no HP lost; after
##          10 s they shatter and the host's The real me shows on the client. The client deploys
##          at 18 s: its own holograms come back tinted, its HUD counts them, their hits on the
##          host are fake, then The real me runs on the client (speed x1.4 locally) and ends.
##   lockdown: host + 1 client, both in Lockdowns (NET_TANK=lockdown), bots off. The host deploys
##          at 6 s: the client sees its legs out (flag 16), the host's pierce round at 9 s
##          reaches the client as a pierce shell and takes 1000 HP, then the host's legs fold
##          and Shoot and move shows. The client deploys at 14 s: its own tank holds still
##          under throttle, a fresh F press at 17.5 s cancels on the host, and Shoot and move
##          runs on the client (speed x1.3 locally), then ends.
##   scatter: host + 1 client, both in Scatters (NET_TANK=scatter), bots off. The host fires one
##          shotgun blast (five pellets reach the client) and Hit the nail on the head at 6 s:
##          the client sees the host's door open (flag 128) and four rockets fly and hit it
##          (client invulnerable on the host for that part, hits still reported). The client
##          fires its own at 13 s: its door opens locally and its four rockets hit the host.
##          At 18 s the host sets off an Explosive ammo blast on the client's hull: the client
##          sees the blast hit and loses 60 HP.
##   paradox: host + 1 client, both in Paradoxes (NET_TANK=paradox), bots off. The host places a
##          timestamp at 6 s (the client sees flag 256 and the bright drum rings), jumps its tank
##          right beside the client's, takes 700 and rewinds at 8.5 s: the client sees the host's tank
##          snap back to the stamp and the afterimage (kind 1 in "ho") where it was; the afterimage
##          soaks a hit (its plate drops on the client), then explodes and hits the client for 500.
##          The client stamps at 14 s holding F for 0.6 s (one press only: no rewind), drives off
##          and presses F at 16.5 s: the host rewinds it (warp 1), the client's own tank jumps back
##          on its screen, the host follows it again and the client's afterimage shows up.
##   titan: host + 1 client, both in Titans (NET_TANK=titan), bots off. The host folds its walls
##          out at 6 s (the client sees flag 512 and the host's walls swing out and turn solid
##          there too); at 8 s a shell from the client's tank lands on the host's wall on the host:
##          absorbed (no damage, reported absorbed to the client). The client folds its own walls
##          out at 12 s (slow driving here, walls on both screens); at 14 s a host shell lands on
##          the client's wall: absorbed, and the client's own Return Fire meter fills (12%). Both
##          sides see the walls fold back in after 8 s.
##   mimic: host + 1 client, both in Mimics (NET_TANK=mimic), bots off. The client's tank hits the
##          host's (an assault: the host's NEXT is Assault) and the host adapts at 6 s (reload
##          x1/1.2); the client sees flag 1024, the class, the flipped panels and the red glow.
##          The host then marks the client's last attacker as heavy (the client's HUD reads NEXT
##          HEAVY from the kit list) and the client adapts at 12 s: Heavy on both screens (max HP
##          2800, orange), Evolution 7.5 s next; both end and flip back, max HP back to 1600.
##   ram:   host + 1 client, both in Rams (NET_TANK=ram), bots off. The host fires Coming through
##          at 6 s (speed x1.8); the client sees flag 2048 and the thrusters flare. At 7 s the
##          host's Ram rams the client's tank (Explosive contact): ram damage + 250 on both
##          screens, the blast reaches the client (fx ram_blast) and the shove moves the client's
##          own tank there (fx knock); the extension (1/2) shows on the client. The client fires
##          its own at 12 s: x1.8 speed in its own game, thrusters on both screens; all end clean.
## The harness lives under the root (main.tscn replaces this scene), drives "your" tank itself
## (NET_TEST_BOT=drive: no PlayerController) and quits when done.

var role := OS.get_environment("NET_ROLE")
var scenario := OS.get_environment("NET_SCENARIO")
var humans := int(OS.get_environment("NET_HUMANS")) if OS.get_environment("NET_HUMANS") != "" else 2
var want_bots := OS.get_environment("NET_BOTS") != "0"
var n_pass := 0
var n_fail := 0
var t := 0.0 ## seconds since this instance started
var tm := -1.0 ## seconds since the match began here
var phase := "lobby"
var started_sent := false
var bots_set_t := -1.0
var lobby_bots_seen := {}
var _rec := {}
var _done := false
var _checked := {}
var _host_tank_max := 0
var _hit_seen := false
var _hp_low_set := false
var _end_t := -1.0
var _score_seen := false
var _fake_on_me := 0
var _fake_on_other := 0 ## fake hits on a real tank that isn't ours (host: on the client's tank)
var _lobby_ui: OnlineLobby ## the real lobby pop-up, so MATCH FOUND can be seen hiding it
var _found_t := -1.0


func _ready() -> void:
	if get_parent() != get_tree().root or name != "NetHarness":
		# Re-home under the root so the scene change into main.tscn keeps the harness.
		var h := Node.new()
		h.set_script(get_script())
		h.name = "NetHarness"
		h.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(h)
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Credits.file = "user://net_test_%s_%s.cfg" % [role, OS.get_environment("NET_NAME")]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	if OS.get_environment("NET_TANK") != "":
		Progression.set_unlock_all(1) # scenario tanks aren't owned on a fresh test profile
	GameConfig.tank_path = "res://data/tanks/%s.tres" % (OS.get_environment("NET_TANK") if OS.get_environment("NET_TANK") != "" else "strongarm")
	Net.changed.connect(_on_changed)
	Events.shell_hit.connect(func(info: Dictionary) -> void:
		var me: Tank = Net._me()
		if me != null and info.get("target") == me and info.get("fake", false) and info.get("shooter") is MirageHologram:
			_fake_on_me += 1
		elif info.get("fake", false) and info.get("target") is Tank and not (info.get("target") is MirageHologram):
			_fake_on_other += 1)
	print("NET_TEST start role=", role, " scenario=", scenario, " relay=", Net.relay_url())
	var m := OS.get_environment("NET_MODE") if OS.get_environment("NET_MODE") != "" else "tdm"
	var room := OS.get_environment("NET_ROOM_FILE") # private room: host makes it, clients read the code
	if room == "":
		Net.join(m)
	elif role == "host":
		DirAccess.remove_absolute(room)
		Net.join(m, "new")
	else:
		while not FileAccess.file_exists(room) or FileAccess.get_file_as_string(room).strip_edges().length() != 4:
			await get_tree().create_timer(0.5).timeout
		var code := FileAccess.get_file_as_string(room).strip_edges()
		print("NET_TEST client joining room ", code)
		# Lowercase on purpose: codes aren't case sensitive. Mode "zone" on purpose: the room's wins.
		Net.join("zone" if m == "tdm" else "tdm", code.to_lower())


func ok(what: String, cond: bool, detail := "") -> void:
	if _checked.has(what):
		return
	_checked[what] = true
	if cond:
		n_pass += 1
		print("PASS ", role, " ", what, ("  " + detail) if detail != "" else "")
	else:
		n_fail += 1
		print("FAIL ", role, " ", what, ("  " + detail) if detail != "" else "")


func _on_changed() -> void:
	if Net.state == "lobby":
		lobby_bots_seen[Net.bots] = true


func _process(delta: float) -> void:
	if _done:
		return
	t += delta
	_check_found()
	if t > 150.0:
		ok("finished in time", false, "phase=" + phase + " net=" + Net.state)
		_finish()
		return
	if phase == "lobby":
		_lobby()
	elif phase == "match":
		tm += delta
		if tm > 2.0:
			ok("MATCH FOUND gone once the match runs", MatchFoundBanner.active == null)
		if role == "host":
			_host_match()
		else:
			_client_match()
	elif phase == "after":
		if t - _end_t > 4.0:
			_finish()


func _lobby() -> void:
	if Net.failed:
		ok("connect", false, Net.status)
		_finish()
		return
	if Net.state == "match":
		phase = "match"
		tm = 0.0
		ok("lobby -> match", true)
		ok("MATCH FOUND played before the match", _found_t >= 0.0)
		# Maps: the host picked one (GameConfig.MAPS) and every side built that one.
		ok("built a registered map", GameConfig.map_def(GameConfig.built_map_id).id == GameConfig.built_map_id and GameConfig.built_map_id != "", GameConfig.built_map_id)
		if role == "host":
			ok("host built its own pick", GameConfig.built_map_id == Net.map, Net.map)
		else:
			ok("client built the host's map id", Net.host_map != "" and GameConfig.built_map_id == Net.host_map and Net.map == Net.host_map, "built %s host %s" % [GameConfig.built_map_id, Net.host_map])
		if _lobby_ui != null and is_instance_valid(_lobby_ui):
			_lobby_ui.queue_free() # in the game the scene change frees it with the garage
		_on_match_start()
		return
	if Net.state != "lobby":
		return
	if _lobby_ui == null:
		_lobby_ui = OnlineLobby.new()
		get_tree().root.add_child(_lobby_ui)
	if role == "host":
		ok("host is lobby host", Net.am_lobby_host())
		var room := OS.get_environment("NET_ROOM_FILE")
		if room != "" and not _rec.has("room"):
			_rec["room"] = true
			ok("private room has a code", Net.room_code.length() == 4, Net.room_code)
			var f := FileAccess.open(room, FileAccess.WRITE)
			f.store_string(Net.room_code)
			f.close()
		if Net.roster.size() >= humans and bots_set_t < 0.0:
			# Flip it the other way first, so clients really see a change come through.
			bots_set_t = t + 0.6
			Net.set_bots(not want_bots)
			await get_tree().create_timer(0.6).timeout
			Net.set_bots(want_bots)
		if bots_set_t > 0.0 and t - bots_set_t > 2.5 and not started_sent:
			started_sent = true
			_lobby_shot()
			print("NET_TEST host roster=", Net.roster)
			Net.start()
	else:
		ok("client is not lobby host", not Net.am_lobby_host())
		if OS.get_environment("NET_ROOM_FILE") != "":
			var want := OS.get_environment("NET_MODE") if OS.get_environment("NET_MODE") != "" else "tdm"
			ok("joined the room by code, room's mode", Net.room_code != "" and Net.mode == want, "code=%s mode=%s" % [Net.room_code, Net.mode])


## The relay's "go" reached us: MATCH FOUND must be up over everything, the lobby pop-up gone.
func _check_found() -> void:
	if _found_t >= 0.0 or Net.state != "found":
		return
	_found_t = t
	var b := MatchFoundBanner.active
	print("NET_TEST ", role, " match found at t=%.2f" % t)
	ok("MATCH FOUND banner up", b != null and is_instance_valid(b) and b.is_inside_tree() and b.layer > 100)
	ok("lobby pop-up hidden under MATCH FOUND", _lobby_ui != null and is_instance_valid(_lobby_ui) and not _lobby_ui.visible)
	if b != null:
		var want := "HUMANS ONLY" if not want_bots else "BOT"
		ok("MATCH FOUND shows mode + teams", b.mode_title != "" and b.info.contains(want), "%s | %s" % [b.mode_title, b.info])


func _lobby_shot() -> void:
	pass


func _on_match_start() -> void:
	var expected := 10 if want_bots else humans
	var n := 0
	var humans_seen := 0
	for e in Net.plan:
		n += 1
		if int(e[4]) != 0:
			humans_seen += 1
	ok("tank count", Net.tanks.size() == expected and n == expected, "tanks=%d expected=%d (humans %d)" % [Net.tanks.size(), expected, humans_seen])
	ok("humans in plan", humans_seen == humans)
	var me: Tank = Net._me()
	ok("my tank spawned", me != null and is_instance_valid(me), "nid=%d" % Net.my_nid)
	if role == "client":
		ok("client toggle state seen", lobby_bots_seen.has(want_bots) and Net.bots == want_bots, "bots=%s seen=%s" % [Net.bots, lobby_bots_seen.keys()])
	# Teams by join order: roster[i] -> team i % 2.
	var team_ok := true
	for i in Net.roster.size():
		if int(Net.roster[i][2]) != i % 2:
			team_ok = false
	ok("teams by join order", team_ok, str(Net.roster))
	if me != null:
		print("NET_TEST ", role, " my team=", me.team, " nid=", me.net_id, " mode=", me.net_mode)


func _tank_of(pid: int) -> Tank:
	return Net.tank_of_peer(pid)


func _other_peer() -> int:
	for e in Net.roster:
		if int(e[0]) != Net.my_id:
			return int(e[0])
	return 0


func _first_client_peer() -> int:
	for e in Net.roster:
		if int(e[0]) != Net.host_id:
			return int(e[0])
	return 0


# ------------------------------------------------------------------- host

func _host_match() -> void:
	var g: MatchState = Net.main.game if Net.main != null else null
	var me: Tank = Net._me()
	var cpeer := _first_client_peer()
	var ct := _tank_of(cpeer)
	if me == null or ct == null or g == null:
		return
	# Input: clients drive forward 1-4.5 s; the host sees the tank move.
	if tm > 0.9 and not _rec.has("c0"):
		_rec["c0"] = ct.global_position
	if tm > 5.2 and not _rec.has("c1"):
		_rec["c1"] = ct.global_position
		var d: float = (_rec["c1"] - _rec["c0"]).length()
		ok("client input moves its tank on the host", d > 4.0, "moved %.1f m, intents=%d" % [d, Net.stats.intents])
		print("NET_TEST host snapshot bytes avg=%d max=%d over %d snaps (%.1f KB/s per client)" % [
			Net.stats.bytes / maxi(Net.stats.sent, 1), Net.stats.bytes_max, Net.stats.sent, Net.stats.bytes / maxf(tm, 0.1) / 1024.0])
	if scenario == "bots":
		if tm > 3.0 and not _rec.has("b0"):
			_rec["b0"] = _bot_positions()
		if tm > 9.0 and not _rec.has("b1"):
			_rec["b1"] = true
			var moved := _bots_moved(_rec["b0"])
			ok("bots run on the host", moved >= 6, "%d of 8 bots moved > 5 m" % moved)
		var hold := float(OS.get_environment("NET_HOLD")) if OS.get_environment("NET_HOLD") != "" else 12.0
		if tm > hold and not _rec.has("leave"):
			_rec["leave"] = true
			print("NET_TEST host leaving mid-match")
			Net.leave()
			_end_t = t
			phase = "after"
		return
	# duel: park the host's tank broadside 32 m in front of the client's, still.
	if tm > 5.4 and not _rec.has("placed"):
		_rec["placed"] = true
		var f := -ct.global_basis.z
		f.y = 0.0
		f = f.normalized()
		var p := ct.global_position + f * 32.0
		p.y = ct.global_position.y + 0.3
		var x := Transform3D(Basis.looking_at(f.cross(Vector3.UP), Vector3.UP), p)
		me.global_transform = x
		me._yaw = x.basis.get_euler().y
		me.velocity = Vector3.ZERO
		me.current_speed = 0.0
		_host_tank_max = me.data.max_hp
		print("NET_TEST host placed its tank at ", p, " client at ", ct.global_position)
	if scenario == "mirage":
		_mirage_host(me, ct)
		return
	if scenario == "lockdown":
		_lockdown_host(me, ct)
		return
	if scenario == "scatter":
		_scatter_host(me, ct)
		return
	if scenario == "paradox":
		_paradox_host(me, ct)
		return
	if scenario == "titan":
		_titan_host(me, ct)
		return
	if scenario == "mimic":
		_mimic_host(me, ct)
		return
	if scenario == "ram":
		_ram_host(me, ct)
		return
	if _rec.has("placed") and not _hit_seen and me.hp < _host_tank_max:
		_hit_seen = true
		print("NET_TEST host: client shot hit, host tank hp=", me.hp)
	if _hit_seen and not _hp_low_set and tm > 0.0:
		# Next kill wins it: client's team on 11 kills, host's tank on its last HP.
		_hp_low_set = true
		await get_tree().create_timer(1.5).timeout
		g.kills[ct.team] = 11
		g.score[ct.team] = 11.0
		me.hp = 1
		me.hp_changed.emit(1, me.data.max_hp)
		print("NET_TEST host set kills=11 for team ", ct.team, " and host tank hp=1")
	if g.over and _end_t < 0.0:
		_end_t = t
		ok("host match over, client's team won", g.winner == ct.team, "winner=%d client team=%d kills=%s" % [g.winner, ct.team, g.kills])
		phase = "after"


## Mirage scenario, host side. The host deploys at 6 s (its holograms shoot the client's real
## tank), the client at 18 s (its holograms shoot the host's).
func _mirage_host(me: Tank, ct: Tank) -> void:
	if tm > 5.6 and not _rec.has("charged"):
		_rec["charged"] = true
		me.kit.charge = 1.0
	if tm > 17.0 and not _rec.has("charged2"):
		_rec["charged2"] = true
		ct.kit.charge = 1.0
	if tm > 6.0 and tm < 7.0:
		me.intent.ability = not me.kit.holo_live # held until it goes off (physics may not tick every frame)
	elif tm >= 7.0 and tm < 7.2:
		me.intent.ability = false
	if tm > 7.5 and not _rec.has("m_up"):
		_rec["m_up"] = true
		ok("host: its Mirage deployed 2 holograms (registered for the net)", me.kit.holo_count() == 2 and Net.holos.size() == 2,
			"host %d net %d" % [me.kit.holo_count(), Net.holos.size()])
	if tm > 16.5 and not _rec.has("m_perk"):
		_rec["m_perk"] = true
		print("NET_TEST host: fake hits by the host's holograms on the client's tank: %d" % _fake_on_other)
		ok("host: its holograms gone after 10 s, The real me", Net.holos.is_empty() and me.kit.passive_left > 0.0,
			"net holos %d, host perk %.1f" % [Net.holos.size(), me.kit.passive_left])
	if tm > 19.5 and not _rec.has("m_up2"):
		_rec["m_up2"] = true
		ok("host: the client's F deployed its holograms here", ct.kit.holo_count() == 2 and Net.holos.size() == 2, "client %d net %d" % [ct.kit.holo_count(), Net.holos.size()])
		_rec["hp_me"] = me.hp
		_fake_on_me = 0
	if tm > 27.5 and not _rec.has("m_fake"):
		_rec["m_fake"] = true
		ok("host: the client's holograms' hits are fake", _fake_on_me > 0 and me.hp == _rec["hp_me"], "%d fake hits, hp %d -> %d" % [_fake_on_me, _rec["hp_me"], me.hp])
	if tm > 28.8 and not _rec.has("m_perk2"):
		_rec["m_perk2"] = true
		ok("host: the client's holograms gone, its The real me running", Net.holos.is_empty() and ct.kit.passive_left > 0.0, "client perk %.1f" % ct.kit.passive_left)
	if tm > 38.0 and not _rec.has("m_end"):
		_rec["m_end"] = true
		ok("host: The real me ended", me.kit.passive_left == 0.0 and ct.kit.passive_left == 0.0)
		_end_t = t
		phase = "after"


## Mirage scenario, client side.
func _mirage_client(me: Tank, host: Tank) -> void:
	if tm > 18.0 and tm < 19.0:
		me.intent.ability = me.kit.net_holos == 0 # held until the host's snapshot shows them out
	elif tm >= 19.0 and tm < 19.2:
		me.intent.ability = false
	var counts := func() -> Array:
		var mine := 0
		var theirs := 0
		var tint_ok := true
		var tag_ok := true
		for nid in Net.holos:
			var h = Net.holos[nid]
			if not is_instance_valid(h) or h.gone:
				continue
			if h.source == me:
				mine += 1
				tint_ok = tint_ok and h._tinted
			elif h.source == host:
				theirs += 1
				tint_ok = tint_ok and not h._tinted
			tag_ok = tag_ok and h.username == h.source.username and h.number_index == h.source.number_index and h.is_in_group("tanks")
		return [mine, theirs, tint_ok, tag_ok]
	if tm > 8.0 and not _rec.has("m_up"):
		_rec["m_up"] = true
		var c: Array = counts.call()
		ok("client: the host's 2 holograms synced, untinted (perfect copies), same tag/number", c[1] == 2 and c[0] == 0 and c[2] and c[3], str(c))
		_rec["hp_me"] = me.hp
	if tm > 15.5 and not _rec.has("m_fake"):
		_rec["m_fake"] = true
		var hud: Hud = Net.main.hud
		ok("client: the host's holograms' fake hits reach my HUD, no HP lost", _fake_on_me > 0 and int(hud._fake_hit[0]) > 0 and me.hp == _rec["hp_me"],
			"%d fake hits, HUD %d, hp %d -> %d" % [_fake_on_me, int(hud._fake_hit[0]), _rec["hp_me"], me.hp])
	if tm > 17.0 and not _rec.has("m_perk"):
		_rec["m_perk"] = true
		var c: Array = counts.call()
		ok("client: the host's holograms shattered after 10 s; its The real me buff shown", c[1] == 0 and host.kit.passive_left > 0.0 and host.get_node_or_null("RealMeFx") != null,
			"left %d, host perk %.1f fx %s" % [c[1], host.kit.passive_left, host.get_node_or_null("RealMeFx") != null])
	if tm > 20.0 and not _rec.has("m_up2"):
		_rec["m_up2"] = true
		var c: Array = counts.call()
		ok("client: my 2 holograms synced back to me, tinted", c[0] == 2 and c[2] and c[3], str(c))
		ok("client: HUD shows my holograms", me.kit.holo_count() == 2 and me.kit.get_active_status().begins_with("HOLOGRAMS 2"), me.kit.get_active_status())
	if tm > 29.3 and not _rec.has("m_perk2"):
		_rec["m_perk2"] = true
		var c: Array = counts.call()
		ok("client: my holograms shattered; The real me synced (speed x1.4 locally)",
			c[0] == 0 and me.kit.passive_left > 0.0 and is_equal_approx(me.speed_mult, 1.4) and me.get_node_or_null("RealMeFx") != null,
			"left %d, perk %.1f x%.2f" % [c[0], me.kit.passive_left, me.speed_mult])
	if tm > 38.5 and not _rec.has("m_end"):
		_rec["m_end"] = true
		ok("client: The real me ended", me.kit.passive_left == 0.0 and host.kit.passive_left == 0.0 and is_equal_approx(me.speed_mult, 1.0))
		_end_t = t
		phase = "after"


## Lockdown scenario, host side.
func _lockdown_host(me: Tank, ct: Tank) -> void:
	if tm > 5.8 and not _rec.has("charged"):
		_rec["charged"] = true
		me.kit.marks = AbilityKit.LOCK_HITS
	if tm > 6.0 and tm < 7.0:
		me.intent.ability = not me.kit.is_stabilized()
	elif tm >= 7.0 and tm < 7.2:
		me.intent.ability = false
	if tm > 5.5:
		me.intent.aim_point = ct.get_center()
		me.intent.has_aim = true
	if tm > 8.0 and not _rec.has("l_up"):
		_rec["l_up"] = true
		ok("host: its Lockdown is locked", me.kit.ld_state == AbilityKit.LD_LOCKED, "state %d" % me.kit.ld_state)
		_rec["ct_hp"] = ct.hp
	if tm > 9.0 and tm < 10.0:
		me.reload_left = 0.0
		var off := me.get_gun_direction().angle_to(ct.get_center() - me.get_muzzle_position())
		me.intent.fire = me.kit.ld_state == AbilityKit.LD_LOCKED and off < 0.02
	elif tm >= 10.0 and tm < 10.2:
		me.intent.fire = false
	if tm > 11.0 and not _rec.has("l_hit"):
		_rec["l_hit"] = true
		ok("host: the pierce round hit the client's tank for 1000", ct.hp == int(_rec["ct_hp"]) - 1000 and me.kit.ld_pierce_shots == 1,
			"hp %d -> %d, pierce shots %d" % [_rec["ct_hp"], ct.hp, me.kit.ld_pierce_shots])
		ok("host: legs in, Shoot and move", me.kit.ld_state == AbilityKit.LD_IDLE and me.kit.passive_left > 3.0, "state %d perk %.1f" % [me.kit.ld_state, me.kit.passive_left])
	if tm > 13.5 and not _rec.has("charged2"):
		_rec["charged2"] = true
		ct.kit.marks = AbilityKit.LOCK_HITS
	if tm > 16.0 and not _rec.has("l_up2"):
		_rec["l_up2"] = true
		ok("host: the client's F locked its Lockdown", ct.kit.ld_state == AbilityKit.LD_LOCKED, "state %d" % ct.kit.ld_state)
	if tm > 19.0 and not _rec.has("l_cancel"):
		_rec["l_cancel"] = true
		ok("host: the client's fresh F press cancelled, Shoot and move", ct.kit.ld_ends.get("cancel", 0) == 1 and ct.kit.ld_state == AbilityKit.LD_IDLE and ct.kit.passive_left > 3.0,
			"ends %s state %d perk %.1f" % [ct.kit.ld_ends, ct.kit.ld_state, ct.kit.passive_left])
	if tm > 25.5 and not _rec.has("l_end"):
		_rec["l_end"] = true
		ok("host: Shoot and move ended", me.kit.passive_left == 0.0 and ct.kit.passive_left == 0.0)
		_end_t = t
		phase = "after"


## Lockdown scenario, client side.
func _lockdown_client(me: Tank, host: Tank) -> void:
	if not _rec.has("watch"):
		_rec["watch"] = true
		_rec["pierce_seen"] = 0
		get_tree().node_added.connect(func(n: Node) -> void:
			if n is Shell and (n as Shell).pierce and (n as Shell).ghost:
				_rec["pierce_seen"] = int(_rec["pierce_seen"]) + 1)
	if tm > 8.2 and not _rec.has("l_up"):
		_rec["l_up"] = true
		ok("client: the host's Lockdown shows stabilized, legs out", host.kit.is_stabilized() and host.kit.ld_leg > 0.9 and host.is_immobilized(),
			"state %d leg %.2f" % [host.kit.ld_state, host.kit.ld_leg])
		_rec["hp_me"] = me.hp
	if tm > 11.3 and not _rec.has("l_hit"):
		_rec["l_hit"] = true
		ok("client: the host's pierce round arrived as a pierce shell and took 1000 HP", int(_rec["pierce_seen"]) >= 1 and me.hp == int(_rec["hp_me"]) - 1000,
			"pierce shells %d, hp %d -> %d" % [_rec["pierce_seen"], _rec["hp_me"], me.hp])
		ok("client: the host's legs folded, Shoot and move shown", not host.kit.is_stabilized() and host.kit.ld_leg < 0.05 and host.kit.passive_left > 3.0 \
			and host.get_node_or_null("ShootMoveFx") != null, "state %d leg %.2f perk %.1f" % [host.kit.ld_state, host.kit.ld_leg, host.kit.passive_left])
	if tm > 14.0 and tm < 15.0:
		me.intent.ability = not me.kit.is_stabilized() # held until the host's status shows it
	elif tm >= 15.0 and tm < 15.2:
		me.intent.ability = false
	if tm > 15.2 and tm < 17.2:
		me.intent.throttle = 1.0
		me.intent.steer = 1.0
		if not _rec.has("p0"):
			_rec["p0"] = me.global_position
	elif tm >= 17.2 and tm < 17.4:
		me.intent.throttle = 0.0
		me.intent.steer = 0.0
	if tm > 17.2 and not _rec.has("l_hold"):
		_rec["l_hold"] = true
		var moved: float = me.global_position.distance_to(_rec["p0"])
		ok("client: my Lockdown is stabilized and holds still under throttle", me.kit.is_stabilized() and me.is_immobilized() and moved < 0.6,
			"state %d moved %.2f m, HUD %s" % [me.kit.ld_state, moved, me.kit.get_active_status()])
	if tm > 17.5 and tm < 17.8:
		me.intent.ability = true # a fresh press: cancel
	elif tm >= 17.8 and tm < 18.0:
		me.intent.ability = false
	if tm > 19.3 and not _rec.has("l_cancel"):
		_rec["l_cancel"] = true
		ok("client: cancelled, Shoot and move synced (speed x1.3 locally)", not me.kit.is_stabilized() and me.kit.passive_left > 2.5 and is_equal_approx(me.speed_mult, 1.3),
			"state %d perk %.1f x%.2f" % [me.kit.ld_state, me.kit.passive_left, me.speed_mult])
	if tm > 26.0 and not _rec.has("l_end"):
		_rec["l_end"] = true
		ok("client: Shoot and move ended", me.kit.passive_left == 0.0 and host.kit.passive_left == 0.0 and is_equal_approx(me.speed_mult, 1.0))
		_end_t = t
		phase = "after"


## Scatter scenario, host side.
func _scatter_host(me: Tank, ct: Tank) -> void:
	if not _rec.has("watch"):
		_rec["watch"] = true
		_rec["nail_on_ct"] = 0
		_rec["nail_on_me"] = 0
		Events.shell_hit.connect(func(i: Dictionary) -> void:
			if i.get("source", "") == "nail":
				if i.target == ct:
					_rec["nail_on_ct"] = int(_rec["nail_on_ct"]) + 1
				elif i.target == me:
					_rec["nail_on_me"] = int(_rec["nail_on_me"]) + 1)
	if tm > 5.5:
		me.intent.aim_point = ct.get_center()
		me.intent.has_aim = true
	if tm > 5.8 and not _rec.has("charged"):
		_rec["charged"] = true
		ct.invulnerable = true
		me.kit.charge = 1.0
	if tm > 6.0 and tm < 6.6:
		me.intent.ability = me.kit.sc_t < 0.0 and me.kit.sc_salvos == 0
	elif tm >= 6.6 and tm < 6.8:
		me.intent.ability = false
	if tm > 6.3 and not _rec.has("blast"):
		_rec["blast"] = true
		me.reload_left = 0.0
		me.intent.fire = true
	elif tm > 6.4 and tm < 6.6:
		me.intent.fire = false
	if tm > 9.0 and not _rec.has("s_up"):
		_rec["s_up"] = true
		ok("host: its salvo launched 4 rockets", me.kit.sc_salvos == 1 and me.kit.sc_rockets_total == 4, "salvos %d rockets %d" % [me.kit.sc_salvos, me.kit.sc_rockets_total])
	if tm > 12.0 and not _rec.has("s_hit"):
		_rec["s_hit"] = true
		ok("host: the rockets hit the client's tank", int(_rec["nail_on_ct"]) == 4, "%d rocket hits" % _rec["nail_on_ct"])
		ct.invulnerable = false
		me.invulnerable = true
		ct.kit.charge = 1.0
	if tm > 17.5 and not _rec.has("c_salvo"):
		_rec["c_salvo"] = true
		ok("host: the client's F fired its salvo, its rockets hit the host", ct.kit.sc_salvos == 1 and ct.kit.sc_rockets_total == 4 and int(_rec["nail_on_me"]) == 4,
			"salvos %d rockets %d hits on host %d" % [ct.kit.sc_salvos, ct.kit.sc_rockets_total, _rec["nail_on_me"]])
		me.invulnerable = false
	if tm > 18.0 and not _rec.has("explo"):
		_rec["explo"] = true
		_rec["ct_hp"] = ct.hp
		var zone: ArmorZone = null
		for z in ct.armor_zones:
			if z.zone_name == "hull_side":
				zone = z
		# A grazing round along the client's hull side (82 deg to the plate, like scatter_test): it
		# travels nose-to-tail along the tank (-Z is forward), the side plate faces +X, so a plain
		# round would ricochet. (The old setup fired from the host's muzzle, nearly square-on to
		# the plate given, so it penetrated for full damage instead of exploding.)
		var side_n := ct.global_basis.x.normalized()
		var along := ct.global_basis.z.normalized()
		var sh := Shell.new()
		sh.setup(me, along * 340.0, me.data)
		sh.explosive = true
		me.get_parent().add_child(sh)
		var at := ct.get_center() + side_n * 1.9
		sh.global_position = at - along * 2.0
		sh._handle_hit({"position": at, "normal": side_n.rotated(Vector3.UP, deg_to_rad(8.0)), "collider": zone})
		ok("host: Explosive ammo blast on the client's tank: 60", ct.hp == int(_rec["ct_hp"]) - Shell.EXPLO_DAMAGE, "hp %d -> %d" % [_rec["ct_hp"], ct.hp])
	if tm > 21.0 and not _rec.has("s_end"):
		_rec["s_end"] = true
		_end_t = t
		phase = "after"


## Scatter scenario, client side.
func _scatter_client(me: Tank, host: Tank) -> void:
	if not _rec.has("watch"):
		_rec["watch"] = true
		_rec["pellets"] = 0
		_rec["host_rockets"] = 0
		_rec["my_rockets"] = 0
		_rec["nail_on_me"] = 0
		_rec["blast_fx"] = 0
		_rec["explo_on_me"] = 0
		get_tree().node_added.connect(func(n: Node) -> void:
			if n is Shell and (n as Shell).ghost and (n as Shell).shooter == host:
				_rec["pellets"] = int(_rec["pellets"]) + 1
			if n is Missile and (n as Missile).net_visual:
				if (n as Missile).owner_tank == host:
					_rec["host_rockets"] = int(_rec["host_rockets"]) + 1
				elif (n as Missile).owner_tank == me:
					_rec["my_rockets"] = int(_rec["my_rockets"]) + 1)
		Events.shell_hit.connect(func(i: Dictionary) -> void:
			if i.target == me and i.get("source", "") == "nail" and int(i.damage) == 500:
				_rec["nail_on_me"] = int(_rec["nail_on_me"]) + 1
			if i.target == me and i.get("source", "") == "explosive":
				_rec["explo_on_me"] = int(_rec["explo_on_me"]) + 1)
	if tm > 6.9 and not _rec.has("door"):
		_rec["door"] = true
		var n: Array = host.get_meta("scatter_door", [])
		var ang: float = absf((n[0] as Node3D).rotation.z) if n.size() >= 3 else 0.0
		ok("client: the host's rocket door shows open", host.kit._sc_net_on and ang > 2.0, "net_on %s door %.2f rad" % [host.kit._sc_net_on, ang])
		ok("client: the host's shotgun blast arrived as 5 pellets", int(_rec["pellets"]) == 5, "%d pellets" % _rec["pellets"])
	if tm > 11.5 and not _rec.has("rockets"):
		_rec["rockets"] = true
		ok("client: the host's 4 rockets flew and hit me for 500 each", int(_rec["host_rockets"]) == 4 and int(_rec["nail_on_me"]) == 4,
			"rockets %d hits %d" % [_rec["host_rockets"], _rec["nail_on_me"]])
		var n2: Array = host.get_meta("scatter_door", [])
		ok("client: the host's door shut again", n2.size() >= 3 and absf((n2[0] as Node3D).rotation.z) < 0.01 and not host.kit._sc_net_on)
	if tm > 13.0 and tm < 13.8:
		me.intent.aim_point = host.get_center()
		me.intent.has_aim = true
		me.intent.ability = not me.kit._sc_net_on # held until the host's status shows the door open
	elif tm >= 13.8 and tm < 14.0:
		me.intent.ability = false
	if tm > 14.3 and not _rec.has("mine"):
		_rec["mine"] = true
		var n3: Array = me.get_meta("scatter_door", [])
		ok("client: my own door opens here, HUD says ROCKETS AWAY", n3.size() >= 3 and absf((n3[0] as Node3D).rotation.z) > 2.0 and me.kit.get_active_status().begins_with("ROCKETS AWAY"),
			"door %.2f rad, HUD %s" % [absf((n3[0] as Node3D).rotation.z) if n3.size() >= 3 else -1.0, me.kit.get_active_status()])
	if tm > 17.8 and not _rec.has("mine_r"):
		_rec["mine_r"] = true
		ok("client: my 4 rockets flew", int(_rec["my_rockets"]) == 4, "%d" % _rec["my_rockets"])
		_rec["hp_me"] = me.hp
	if tm > 19.5 and not _rec.has("explo"):
		_rec["explo"] = true
		ok("client: the host's Explosive ammo blast hit me for 60", int(_rec["explo_on_me"]) >= 1 and me.hp == int(_rec["hp_me"]) - Shell.EXPLO_DAMAGE,
			"blast hits %d hp %d -> %d" % [_rec["explo_on_me"], _rec["hp_me"], me.hp])
	if tm > 21.5 and not _rec.has("s_end"):
		_rec["s_end"] = true
		_end_t = t
		phase = "after"


## A shell from `shooter` straight into the middle of one of `t`'s deployed walls (side +1 / -1).
func _titan_wall_shot(shooter: Tank, t: Tank, side: float) -> void:
	for e in t.get_meta("titan_walls", []):
		if not is_equal_approx(float(e.side), side):
			continue
		var w: Node3D = e.node
		var c: Vector3 = w.global_transform * TitanModel.WALL_BOX_AT
		var n: Vector3 = (w.global_basis.x * side).normalized()
		var sh := Shell.new()
		sh.setup(shooter, -n * 300.0, shooter.data)
		shooter.get_parent().add_child(sh)
		sh.global_position = c + n * 4.0


## Titan scenario, host side.
func _titan_host(me: Tank, ct: Tank) -> void:
	if tm > 5.8 and not _rec.has("charged"):
		_rec["charged"] = true
		me.kit.charge = 1.0
	if tm > 6.0 and tm < 6.3:
		me.intent.ability = me.kit.tt_holds == 0
	elif tm >= 6.3 and tm < 6.5:
		me.intent.ability = false
	if tm > 7.4 and not _rec.has("out"):
		_rec["out"] = true
		ok("host: Hold the Line, walls out and solid", me.kit.holding() and me.kit.tt_wall >= 1.0 and TitanModel.walls_solid(me), "left %.1f wall %.2f" % [me.kit.tt_left, me.kit.tt_wall])
		_rec["hp0"] = me.hp
	if tm > 8.0 and not _rec.has("shot1"):
		_rec["shot1"] = true
		_titan_wall_shot(ct, me, 1.0)
	if tm > 8.6 and not _rec.has("abs1"):
		_rec["abs1"] = true
		ok("host: the client's shell on my wall absorbed, no damage, Return Fire 12%", me.kit.tt_absorbed == 1 and me.hp == int(_rec["hp0"]) \
			and absf(me.kit.rf_charge - AbilityKit.RF_PER_HIT) < 0.001, "absorbed %d hp %d -> %d rf %.2f" % [me.kit.tt_absorbed, _rec["hp0"], me.hp, me.kit.rf_charge])
		ct.kit.charge = 1.0
	if tm > 13.4 and not _rec.has("c_out"):
		_rec["c_out"] = true
		ok("host: the client's F folded its walls out", ct.kit.holding() and TitanModel.walls_solid(ct), "left %.1f wall %.2f" % [ct.kit.tt_left, ct.kit.tt_wall])
		_rec["c_hp0"] = ct.hp
	if tm > 14.0 and not _rec.has("shot2"):
		_rec["shot2"] = true
		_titan_wall_shot(me, ct, -1.0)
	if tm > 14.6 and not _rec.has("abs2"):
		_rec["abs2"] = true
		ok("host: my shell on the client's wall absorbed", ct.kit.tt_absorbed == 1 and ct.hp == int(_rec["c_hp0"]) and ct.kit.rf_charge > 0.1,
			"absorbed %d hp %d -> %d rf %.2f" % [ct.kit.tt_absorbed, _rec["c_hp0"], ct.hp, ct.kit.rf_charge])
	if tm > 22.5 and not _rec.has("in"):
		_rec["in"] = true
		ok("host: both Titans' walls folded back in", not me.kit.holding() and me.kit.tt_wall == 0.0 and not ct.kit.holding() and ct.kit.tt_wall == 0.0,
			"me %.2f client %.2f" % [me.kit.tt_wall, ct.kit.tt_wall])
		_end_t = t
		phase = "after"


## Titan scenario, client side.
func _titan_client(me: Tank, host: Tank) -> void:
	if not _rec.has("watch"):
		_rec["watch"] = true
		_rec["abs_seen"] = 0
		Events.shell_hit.connect(func(i: Dictionary) -> void:
			if i.target == host and i.shooter == me and i.get("absorbed", false):
				_rec["abs_seen"] = int(_rec["abs_seen"]) + 1)
	if tm > 7.6 and not _rec.has("seen_out"):
		_rec["seen_out"] = true
		ok("client: the host's walls are out here (flag 512, posed, solid)", host.kit._tt_net_on and host.kit.tt_wall >= 1.0 and TitanModel.walls_solid(host) \
			and host.kit.get_active_status().begins_with("WALLS UP"), "net_on %s wall %.2f" % [host.kit._tt_net_on, host.kit.tt_wall])
		_rec["host_hp"] = host.hp
	if tm > 9.0 and not _rec.has("abs1"):
		_rec["abs1"] = true
		ok("client: my shell on the host's wall reported absorbed, the host's HP unchanged", int(_rec["abs_seen"]) == 1 and host.hp == int(_rec["host_hp"]),
			"absorbed hits %d host hp %d" % [_rec["abs_seen"], host.hp])
	if tm > 12.0 and tm < 12.5:
		me.intent.ability = not me.kit._tt_net_on
	elif tm >= 12.5 and tm < 12.7:
		me.intent.ability = false
	if tm > 13.0 and tm < 15.5:
		me.intent.throttle = -1.0
	elif tm >= 15.5 and tm < 15.7:
		me.intent.throttle = 0.0
	if tm > 14.0 and not _rec.has("my_out"):
		_rec["my_out"] = true
		ok("client: my own walls out here, slow drive", me.kit._tt_net_on and me.kit.tt_wall >= 1.0 and is_equal_approx(me.speed_mult, AbilityKit.HOLD_SPEED),
			"wall %.2f speed x%.2f" % [me.kit.tt_wall, me.speed_mult])
	if tm > 15.2 and not _rec.has("rf"):
		_rec["rf"] = true
		ok("client: my Return Fire meter filled from the absorbed hit", absf(me.kit.rf_charge - AbilityKit.RF_PER_HIT) < 0.01 and absf(me.reload_mult - (1.0 - AbilityKit.RF_MAX_CUT * me.kit.rf_charge)) < 0.01,
			"rf %.2f reload x%.2f" % [me.kit.rf_charge, me.reload_mult])
	if tm > 22.5 and not _rec.has("in"):
		_rec["in"] = true
		ok("client: both Titans' walls folded back in here", not host.kit._tt_net_on and host.kit.tt_wall == 0.0 and not me.kit._tt_net_on and me.kit.tt_wall == 0.0,
			"host %.2f me %.2f" % [host.kit.tt_wall, me.kit.tt_wall])
		_end_t = t
		phase = "after"


func _mm_col(t: Tank) -> Color:
	var mats: Array = t.get_meta("mimic_mats", [])
	return (mats[0] as StandardMaterial3D).albedo_color if not mats.is_empty() else Color.BLACK


## Mimic scenario, host side.
func _mimic_host(me: Tank, ct: Tank) -> void:
	if tm > 5.5 and not _rec.has("hit"):
		_rec["hit"] = true
		me.apply_hit(10, ct)
		me.kit.charge = 1.0
	if tm > 6.0 and tm < 6.3:
		me.intent.ability = me.kit.mm_uses == 0
	elif tm >= 6.3 and tm < 6.5:
		me.intent.ability = false
	if tm > 7.2 and not _rec.has("on"):
		_rec["on"] = true
		ok("host: adapted to the client's class (assault), reload x1/1.2, panels flipped", me.kit.adapting() and me.kit.mm_class == "assault" \
			and absf(me.reload_mult - 1.0 / 1.2) < 0.001 and me.kit.mm_flip == 1.0, "class %s reload x%.3f flip %.2f" % [me.kit.mm_class, me.reload_mult, me.kit.mm_flip])
	if tm > 10.5 and not _rec.has("mark"):
		_rec["mark"] = true
		ct.kit.mm_next = "heavy"
		ct.kit.charge = 1.0
	if tm > 13.4 and not _rec.has("c_on"):
		_rec["c_on"] = true
		ok("host: the client's F adapted it Heavy (max HP 2800, +1200 HP)", ct.kit.adapting() and ct.kit.mm_class == "heavy" and ct.data.max_hp == 2800 \
			and ct.hp > 1600 and is_equal_approx(ct.kit.mm_dur, 7.5), "class %s max %d hp %d next %.1f" % [ct.kit.mm_class, ct.data.max_hp, ct.hp, ct.kit.mm_dur])
		ok("host: my own Adaptability ended and flipped back", not me.kit.adapting() and me.kit.mm_flip == 0.0 and is_equal_approx(me.reload_mult, 1.0) \
			and me.kit.mm_ends.get("time", 0) == 1, "flip %.2f reload x%.2f" % [me.kit.mm_flip, me.reload_mult])
	if tm > 19.5 and not _rec.has("end"):
		_rec["end"] = true
		ok("host: the client's Heavy ended, max HP back to 1600", not ct.kit.adapting() and ct.data.max_hp == 1600 and ct.hp <= 1600 and ct.alive,
			"max %d hp %d" % [ct.data.max_hp, ct.hp])
		_end_t = t
		phase = "after"


## Mimic scenario, client side.
func _mimic_client(me: Tank, host: Tank) -> void:
	if tm > 7.4 and not _rec.has("seen_on"):
		_rec["seen_on"] = true
		ok("client: the host's Adaptability shows here (flag 1024, assault, flipped, red)", host.kit._mm_net_on and host.kit.mm_class == "assault" \
			and host.kit.mm_flip == 1.0 and _mm_col(host).r > 0.9 and _mm_col(host).g < 0.4, "on %s class %s flip %.2f col %s" % [host.kit._mm_net_on, host.kit.mm_class, host.kit.mm_flip, _mm_col(host)])
	if tm > 11.6 and not _rec.has("next"):
		_rec["next"] = true
		ok("client: my HUD's next class came from the host (HEAVY)", me.kit.mm_next == "heavy" and me.kit.get_active_status() == "NEXT: HEAVY", me.kit.get_active_status())
	if tm > 12.0 and tm < 12.5:
		me.intent.ability = not me.kit._mm_net_on
	elif tm >= 12.5 and tm < 12.7:
		me.intent.ability = false
	if tm > 13.6 and not _rec.has("my_on"):
		_rec["my_on"] = true
		ok("client: my own Heavy here (max HP 2800, orange, flipped, next 7.5 s)", me.kit._mm_net_on and me.kit.mm_class == "heavy" and me.data.max_hp == 2800 \
			and me.kit.mm_flip == 1.0 and _mm_col(me).r > 0.9 and _mm_col(me).g > 0.2 and _mm_col(me).g < 0.6 and is_equal_approx(me.kit.mm_dur, 7.5),
			"class %s max %d flip %.2f col %s next %.1f" % [me.kit.mm_class, me.data.max_hp, me.kit.mm_flip, _mm_col(me), me.kit.mm_dur])
		ok("client: the host's ended here and flipped back", not host.kit._mm_net_on and host.kit.mm_flip == 0.0, "flip %.2f" % host.kit.mm_flip)
	if tm > 19.7 and not _rec.has("end"):
		_rec["end"] = true
		ok("client: my Heavy ended, max HP back to 1600, flipped back", not me.kit._mm_net_on and me.data.max_hp == 1600 and me.kit.mm_flip == 0.0 and me.hp <= 1600,
			"max %d hp %d flip %.2f" % [me.data.max_hp, me.hp, me.kit.mm_flip])
		_end_t = t
		phase = "after"


var _ram_ct_hp := 0
var _ram_knock := 0.0
var _ram_blast_seen := false


## Ram scenario, host side.
func _ram_host(me: Tank, ct: Tank) -> void:
	if tm > 5.8 and not _rec.has("charged"):
		_rec["charged"] = true
		me.kit.charge = 1.0
	if tm > 6.0 and tm < 6.3:
		me.intent.ability = me.kit.rm_uses == 0
	elif tm >= 6.3 and tm < 6.5:
		me.intent.ability = false
	if tm > 6.6 and not _rec.has("on"):
		_rec["on"] = true
		ok("host: Coming through on, speed x1.8, thrusters flaring", me.kit.ram_boosting() and is_equal_approx(me.speed_mult, 1.8) and me.kit.rm_flare > 0.5,
			"boost %s speed x%.2f flare %.2f" % [me.kit.ram_boosting(), me.speed_mult, me.kit.rm_flare])
	if tm > 7.0 and not _rec.has("ram"):
		_rec["ram"] = true
		ct.hp = ct.data.max_hp
		_ram_ct_hp = ct.hp
		var want := mini(int(Tank.RAM_K * 100.0 * sqrt(me.hull_volume() / ct.hull_volume())), Tank.RAM_MAX) + AbilityKit.RAM_BONUS
		me._ram_hit(ct, ct.get_center(), 10.0)
		ok("host: rammed the client's Ram: ram damage + 250, +2 s (1/2)", _ram_ct_hp - ct.hp == want and me.kit.rm_ext == 1 and me.kit.rm_blasts == 1,
			"dmg %d want %d ext %d" % [_ram_ct_hp - ct.hp, want, me.kit.rm_ext])
	if tm > 11.8 and tm < 11.9:
		ct.kit.charge = 1.0
	if tm > 13.8 and not _rec.has("c_on"):
		_rec["c_on"] = true
		ok("host: the client's F fired Coming through", ct.kit.ram_boosting() and ct.kit.rm_uses == 1, "boost %s uses %d" % [ct.kit.ram_boosting(), ct.kit.rm_uses])
		ok("host: my own boost ended (5 + 2 s)", not me.kit.ram_boosting() and me.kit.rm_ends.get("time", 0) == 1 and is_equal_approx(me.speed_mult, 1.0),
			"ends %s speed x%.2f" % [me.kit.rm_ends, me.speed_mult])
	if tm > 19.5 and not _rec.has("end"):
		_rec["end"] = true
		ok("host: the client's boost ended", not ct.kit.ram_boosting() and ct.alive, "boost %s" % ct.kit.ram_boosting())
		_end_t = t
		phase = "after"


## Ram scenario, client side.
func _ram_client(me: Tank, host: Tank) -> void:
	_ram_knock = maxf(_ram_knock, me.knock_vel.length())
	if not _ram_blast_seen and Net.main != null and Net.main.arena != null:
		for c in Net.main.arena.get_children():
			if c is ExplosionFx:
				_ram_blast_seen = true
				break
	if tm > 6.8 and not _rec.has("seen_on"):
		_rec["seen_on"] = true
		var fl: Array = host.get_meta("ram_flames", [])
		ok("client: the host's Coming through shows here (flag 2048, thrusters flaring)", host.kit._rm_net_on and host.kit.rm_flare > 0.9 \
			and not fl.is_empty() and (fl[0][0] as MeshInstance3D).visible, "on %s flare %.2f" % [host.kit._rm_net_on, host.kit.rm_flare])
	if tm > 7.8 and not _rec.has("hit"):
		_rec["hit"] = true
		ok("client: the ram reached me (HP down by ram + 250)", me.hp <= me.data.max_hp - AbilityKit.RAM_BONUS, "hp %d" % me.hp)
		ok("client: the blast showed here (fx ram_blast)", _ram_blast_seen, "")
		ok("client: the shove moved my own tank (fx knock)", _ram_knock > 5.0, "knock %.1f m/s" % _ram_knock)
		ok("client: the host's extension shows (1/2, ~6 s left)", host.kit.rm_ext == 1 and host.kit.rm_left > 5.0, "ext %d left %.1f" % [host.kit.rm_ext, host.kit.rm_left])
	if tm > 12.0 and tm < 12.5:
		me.intent.ability = not me.kit._rm_net_on
	elif tm >= 12.5 and tm < 12.7:
		me.intent.ability = false
	if tm > 14.0 and not _rec.has("my_on"):
		_rec["my_on"] = true
		ok("client: my own Coming through here (x1.8 speed, thrusters)", me.kit._rm_net_on and is_equal_approx(me.speed_mult, 1.8) and me.kit.rm_flare > 0.9,
			"on %s speed x%.2f flare %.2f" % [me.kit._rm_net_on, me.speed_mult, me.kit.rm_flare])
		ok("client: the host's ended here, thrusters off", not host.kit._rm_net_on and host.kit.rm_flare == 0.0, "flare %.2f" % host.kit.rm_flare)
	if tm > 19.7 and not _rec.has("end"):
		_rec["end"] = true
		ok("client: my boost ended, speed back, thrusters off", not me.kit._rm_net_on and is_equal_approx(me.speed_mult, 1.0) and me.kit.rm_flare == 0.0,
			"speed x%.2f flare %.2f" % [me.speed_mult, me.kit.rm_flare])
		_end_t = t
		phase = "after"


## Paradox scenario, host side.
func _paradox_host(me: Tank, ct: Tank) -> void:
	if tm > 5.8 and not _rec.has("charged"):
		_rec["charged"] = true
		me.kit.charge = 1.0
		_rec["ct_hp0"] = ct.hp
	if tm > 6.0 and tm < 6.3:
		me.intent.ability = me.kit.rw_stamps == 0
	elif tm >= 6.3 and tm < 6.5:
		me.intent.ability = false
	if tm > 6.6 and not _rec.has("stamped"):
		_rec["stamped"] = true
		_rec["stamp_pos"] = me.global_position
		ok("host: timestamp set", me.kit.rw_left > 9.0 and me.kit.charge == 0.0, "left %.2f charge %.2f" % [me.kit.rw_left, me.kit.charge])
	if tm > 7.0 and not _rec.has("jumped"):
		# "Drives" next to the client's tank (parked alongside it, 0.6 m off its hull side).
		_rec["jumped"] = true
		var side := ct.global_basis.x.normalized()
		var p := ct.global_position + side * (ct.data.hull_size.x * 0.5 + me.data.hull_size.x * 0.5 + 0.6)
		p.y = ct.global_position.y + 0.2
		me.global_transform = Transform3D(ct.global_basis, p)
		me._yaw = ct.global_basis.get_euler().y
		me.velocity = Vector3.ZERO
		me.current_speed = 0.0
	if tm > 7.8 and not _rec.has("hurt"):
		_rec["hurt"] = true
		me.apply_hit(700, ct)
		_rec["from_pos"] = me.global_position
	if tm > 8.5 and tm < 8.8:
		me.intent.ability = me.kit.rw_rewinds == 0
	elif tm >= 8.8 and tm < 9.0:
		me.intent.ability = false
	if tm > 9.1 and not _rec.has("rewound"):
		_rec["rewound"] = true
		var sp: Vector3 = _rec["stamp_pos"]
		ok("host: rewound to the stamp, HP back", me.kit.rw_rewinds == 1 and me.global_position.distance_to(sp) < 0.5 and me.hp == me.data.max_hp,
			"%.2f m off, hp %d" % [me.global_position.distance_to(sp), me.hp])
		var a = me.kit.afterimage
		ok("host: afterimage registered for the snapshots", a != null and is_instance_valid(a) and a.net_id >= MirageHologram.NET_BASE and Net.holos.has(a.net_id),
			"nid %d" % (a.net_id if a != null and is_instance_valid(a) else -1))
		if a != null and is_instance_valid(a):
			a.apply_hit(300, ct) # soaks a hit: the plate drops on the client too
	if tm > 12.5 and not _rec.has("blast"):
		_rec["blast"] = true
		ok("host: the residue blast hit the client's tank for 500", ct.hp == int(_rec["ct_hp0"]) - ParadoxAfterimage.BLAST_DAMAGE, "hp %d -> %d" % [_rec["ct_hp0"], ct.hp])
		ct.kit.charge = 1.0
	if tm > 14.8 and not _rec.has("c_stamped"):
		_rec["c_stamped"] = true
		ok("host: the client's F (held 0.6 s) placed a timestamp, no rewind", ct.kit.rw_stamps == 1 and ct.kit.rw_rewinds == 0 and ct.kit.rw_left > 8.0,
			"stamps %d rewinds %d left %.1f" % [ct.kit.rw_stamps, ct.kit.rw_rewinds, ct.kit.rw_left])
		_rec["c_stamp_pos"] = ct.global_position
	if tm > 18.0 and not _rec.has("c_rewound"):
		_rec["c_rewound"] = true
		var csp: Vector3 = _rec["c_stamp_pos"]
		ok("host: the client's second F rewound it (warp 1) and the host follows its tank again", ct.kit.rw_rewinds == 1 and ct.warp == 1 and ct.net_has \
			and ct.global_position.distance_to(csp) < 2.0, "rewinds %d warp %d net_has %s %.2f m from its stamp" % [ct.kit.rw_rewinds, ct.warp, ct.net_has, ct.global_position.distance_to(csp)])
	if tm > 20.0 and not _rec.has("p_end"):
		_rec["p_end"] = true
		_end_t = t
		phase = "after"


## Paradox scenario, client side.
func _paradox_client(me: Tank, host: Tank) -> void:
	if not _rec.has("watch"):
		_rec["watch"] = true
		_rec["residue_on_me"] = 0
		Events.shell_hit.connect(func(i: Dictionary) -> void:
			if i.target == me and i.get("source", "") == "residue" and int(i.damage) == ParadoxAfterimage.BLAST_DAMAGE:
				_rec["residue_on_me"] = int(_rec["residue_on_me"]) + 1)
	if tm > 5.9 and not _rec.has("hp0"):
		_rec["hp0"] = me.hp
		_rec["host_stamp"] = host.global_position
	if tm > 6.9 and not _rec.has("seen_stamp"):
		_rec["seen_stamp"] = true
		var gm: StandardMaterial3D = host.get_meta("paradox_glow", null)
		ok("client: the host's timestamp shows (flag 256, bright drums, countdown)", host.kit._rw_net_on and gm != null and gm.emission_energy_multiplier > ParadoxModel.RING_E + 1.0 \
			and host.kit.rw_left > 8.0, "net_on %s left %.1f" % [host.kit._rw_net_on, host.kit.rw_left])
		ok("client: no timestamp marker for someone else's stamp", host.kit._rw_marker == null)
	if tm > 8.2 and not _rec.has("host_from"):
		_rec["host_from"] = host.global_position
	if tm > 9.4 and not _rec.has("seen_rewind"):
		_rec["seen_rewind"] = true
		var hs: Vector3 = _rec["host_stamp"]
		ok("client: the host's tank snapped back to its stamp", host.global_position.distance_to(hs) < 1.5 and not host.kit._rw_net_on,
			"%.2f m off" % host.global_position.distance_to(hs))
		var ai: ParadoxAfterimage = null
		for nid in Net.holos.keys():
			if Net.holos[nid] is ParadoxAfterimage and is_instance_valid(Net.holos[nid]):
				ai = Net.holos[nid]
		var hf: Vector3 = _rec["host_from"]
		ok("client: the host's afterimage is here, where it was", ai != null and ai.source == host and ai.global_position.distance_to(hf) < 1.5,
			"%s" % ("none" if ai == null else "%.2f m off" % ai.global_position.distance_to(hf)))
		_rec["ai"] = ai
	if tm > 10.2 and not _rec.has("ai_plate"):
		_rec["ai_plate"] = true
		var ai2 = _rec.get("ai")
		ok("client: the afterimage's plate dropped after the host's hit", ai2 != null and is_instance_valid(ai2) and ai2.hp < ai2.start_hp, "hp %s" % (ai2.hp if ai2 != null and is_instance_valid(ai2) else -1))
	if tm > 12.8 and not _rec.has("blast"):
		_rec["blast"] = true
		ok("client: the residue blast hit me for 500", int(_rec["residue_on_me"]) >= 1 and me.hp == int(_rec["hp0"]) - ParadoxAfterimage.BLAST_DAMAGE,
			"hits %d hp %d -> %d" % [_rec["residue_on_me"], _rec["hp0"], me.hp])
		var left := 0
		for nid in Net.holos.keys():
			if is_instance_valid(Net.holos[nid]) and Net.holos[nid] is ParadoxAfterimage and not Net.holos[nid].gone:
				left += 1
		ok("client: the afterimage is gone after its blast", left == 0, "%d left" % left)
	# My own: stamp holding F for 0.6 s, drive off, F again.
	if tm > 14.0 and tm < 14.6:
		me.intent.ability = true
		if not _rec.has("my_stamp"):
			_rec["my_stamp"] = me.global_position
	elif tm >= 14.6 and tm < 14.7:
		me.intent.ability = false
	if tm > 14.9 and tm < 16.0:
		me.intent.throttle = -1.0 # back the way it came (forward may run into cover)
	elif tm >= 16.0 and tm < 16.4:
		me.intent.throttle = 0.0
	if tm > 15.2 and not _rec.has("my_set"):
		_rec["my_set"] = true
		ok("client: my timestamp is set (one press), marker on my screen, HUD countdown", me.kit._rw_net_on and me.kit._rw_marker != null and me.kit.get_active_status().begins_with("REWIND READY"),
			"net_on %s marker %s HUD %s" % [me.kit._rw_net_on, me.kit._rw_marker != null, me.kit.get_active_status()])
	if tm > 16.4 and not _rec.has("my_far"):
		_rec["my_far"] = me.global_position.distance_to(_rec["my_stamp"])
	if tm > 16.5 and tm < 16.6:
		me.intent.ability = true
	elif tm >= 16.6 and tm < 16.7:
		me.intent.ability = false
	if tm > 17.6 and not _rec.has("my_rewind"):
		_rec["my_rewind"] = true
		var ms: Vector3 = _rec["my_stamp"]
		ok("client: my own tank jumped back to my stamp here (warp 1)", float(_rec["my_far"]) > 4.0 and me.global_position.distance_to(ms) < 1.5 and me.warp == 1,
			"drove %.1f m, now %.2f m from the stamp, warp %d" % [_rec["my_far"], me.global_position.distance_to(ms), me.warp])
		var mine := false
		for nid in Net.holos.keys():
			if is_instance_valid(Net.holos[nid]) and Net.holos[nid] is ParadoxAfterimage and Net.holos[nid].source == me:
				mine = true
		ok("client: my afterimage shows up", mine)
	if tm > 20.5 and not _rec.has("p_end"):
		_rec["p_end"] = true
		_end_t = t
		phase = "after"


func _bot_positions() -> Dictionary:
	var d := {}
	for tk in Net.tanks:
		if is_instance_valid(tk) and not tk.net_human:
			d[tk.net_id] = tk.global_position
	return d


func _bots_moved(before: Dictionary) -> int:
	var n := 0
	for tk in Net.tanks:
		if is_instance_valid(tk) and before.has(tk.net_id) and tk.global_position.distance_to(before[tk.net_id]) > 5.0:
			n += 1
	return n


# ------------------------------------------------------------------- client

func _client_match() -> void:
	var me: Tank = Net._me()
	var g: MatchState = Net.main.game if Net.main != null and is_instance_valid(Net.main) else null
	if Net.state == "idle":
		# The match was ended for us (host left).
		if scenario == "bots":
			ok("host leave ends the match for the client", _rec.has("ended_msg") and tm > 8.0, "after %.1f s" % tm)
			_end_t = t
			phase = "after"
		return
	if me == null or g == null:
		return
	if tm < 1.0:
		me.intent.throttle = 0.0
	elif tm < 4.5:
		me.intent.throttle = 1.0
		me.intent.steer = 0.0
	else:
		me.intent.throttle = 0.0
	if scenario == "bots":
		if tm > 3.0 and not _rec.has("b0"):
			_rec["b0"] = _bot_positions()
		if tm > 9.0 and not _rec.has("b1"):
			_rec["b1"] = true
			var moved := _bots_moved(_rec["b0"])
			ok("snapshots move bot tanks on the client", moved >= 6, "%d of 8 bots moved > 5 m, snaps=%d" % [moved, Net.stats.snaps])
			ok("timer syncs", g.time_left < MatchState.DURATION - 5.0, "time_left=%.1f" % g.time_left)
		if Net._ending:
			_rec["ended_msg"] = true
		return
	# duel
	var host := _tank_of(Net.host_id)
	if host == null:
		return
	if scenario == "mirage":
		_mirage_client(me, host)
		return
	if scenario == "lockdown":
		_lockdown_client(me, host)
		return
	if scenario == "scatter":
		_scatter_client(me, host)
		return
	if scenario == "paradox":
		_paradox_client(me, host)
		return
	if scenario == "titan":
		_titan_client(me, host)
		return
	if scenario == "mimic":
		_mimic_client(me, host)
		return
	if scenario == "ram":
		_ram_client(me, host)
		return
	if tm > 7.0:
		me.intent.aim_point = host.global_position + Vector3(0, 1.3, 0)
		me.intent.has_aim = true
		me.intent.fire = true
	if host.hp < host.data.max_hp and host.hp > 1 and not _rec.has("hp"):
		_rec["hp"] = true
		ok("client sees the HP its shot took off the host's tank", true, "host tank hp=%d/%d at %.1f s" % [host.hp, host.data.max_hp, tm])
	if g.kills[me.team] == 11 or g.score[me.team] >= 11.0:
		_score_seen = true
	if g.over and _end_t < 0.0:
		_end_t = t
		ok("score synced to the client", _score_seen and g.kills[me.team] >= 12, "kills=%s score=%s" % [g.kills, g.score])
		ok("match end reached the client, its team won", g.winner == me.team, "winner=%d my team=%d" % [g.winner, me.team])
		await get_tree().create_timer(0.5).timeout
		ok("client paid GSL Credits locally", g.credits_result.get("total", 0) > 0 and Credits.total() > 0,
			"credits=%s total=%d" % [g.credits_result.get("total", 0), Credits.total()])
		# Progression: the win counts (host's winner set before match_ended) and XP goes to Wasp.
		var xr: Dictionary = g.xp_result
		ok("client earned GSL XP toward its research target, with the win", int(xr.get("total", 0)) > 0 and String(xr.get("target", "")) == "wasp"
			and Progression.xp() == int(xr.total) and xr.lines.any(func(l: Array) -> bool: return l[0] == "VICTORY"),
			"xp=%s" % [xr])
		phase = "after"


func _finish() -> void:
	if _done:
		return
	_done = true
	if role == "client" and scenario == "duel" and not _rec.has("hp"):
		ok("client sees the HP its shot took off the host's tank", false)
	print("NET_TEST stats ", Net.stats)
	print("NET_TEST DONE role=%s pass=%d fail=%d" % [role, n_pass, n_fail])
	get_tree().quit(1 if n_fail > 0 else 0)
