extends Node
## Online play (TDM and Zone Control) over the WebSocket relay in server/. WebSocketPeer runs on
## the web build (single-threaded) and on Android; no ENet.
##
## Host-authoritative, like Daniel's Oxide (scripts/net.gd there): the first player in a lobby
## hosts. The host runs the real match: bots, shells, armor, damage, Power Plays, the zone, the
## score, respawns. Every 1/SNAP_HZ s it sends one snapshot with every tank's pose and HP, the
## shells fired, hits, kills, Power Play effects and the flying things (drones, missiles,
## rockets, the Skyguard). Clients show it all INTERP seconds behind, interpolated.
##
## Clients send their TankIntent (throttle, steer, aim point, fire, sight, F) 20 times a second.
## Hark's pick: each client also drives its own hull locally and sends where it is, and the host
## follows that (the Oxide way), so driving answers at once instead of a round trip late. The
## turret, gun, firing, reload, Power Plays and damage all run on the host from the intent.
##
## Messages (JSON): see server/server.js for the lobby part. In a match, host -> clients:
##   st {plan, mode}    the tank list everyone builds: [nid, team, tank, tag, peer, slot, number, role]
##   begin              everyone has loaded, go
##   s  {...}           snapshot (see _host_snapshot)
##                      "ho" lists Mirage holograms: [nid (1000+), owner nid, plate hp, pos, quat,
##                      turret yaw, gun pitch, speed, firing, kind]; one missing from it is gone (the
##                      client shatters its copy). kind 1 = a Paradox afterimage (ParadoxAfterimage,
##                      still; its blast comes as the "paradox_blast" fx). Their shells and fake hits ride in "sh" / "h"
##                      like any tank's (hits carry a fake flag).
##   o  {w, sc, kl, st} match over: winner, score, kills, per-tank [nid, kills, zone s]
## client -> host (the relay wraps them as {t:"c", from, d}):
##   rdy                loaded
##   i  {...}           intent + own hull pose (see _client_send)

signal changed ## lobby, status or connection changed (the menu redraws)
signal begun ## everyone has loaded; the match runs

## Render free tier (Daniel's relay, server/ + render.yaml). Change it here. For testing:
## ?relay=ws://localhost:8080 on the web build, OVERMATCH_RELAY=... or --relay=... on desktop.
const RELAY_URL := "wss://overmatch-relay.onrender.com"
const SNAP_HZ := 15.0
const SEND_HZ := 20.0
const INTERP := 0.13 ## clients show the match this far behind the host, to interpolate
const WAKE_LIMIT := 100.0 ## Render's free tier sleeps; waking can take about 50 s
const ATTEMPT_TIMEOUT := 20.0
const READY_TIMEOUT := 30.0
const TEAM_SIZE := 5
const HUMAN_SLOTS := [2, 1, 3, 0, 4] ## humans take the middle spawn slots first

var state := "idle" ## idle, connecting, joining, lobby, found, loading, match, over
## "found": the relay said go; the MATCH FOUND banner (scripts/ui/match_found.gd) plays, then
## the match loads. The host has already sent the plan; a client waits for it ("st").
var status := ""
var failed := false
var mode := GameConfig.MODE_TDM
var host_map := "" ## the map id the host's "begin" named (net_test checks the client built it)
var map := "" ## the match's map id: the host picks it at random and sends it with the plan ("st")
var my_id := 0
var host_id := 0
var bots := true
var room_code := "" ## private room code ("" = quick match)
var _join_code := ""
var roster: Array = [] ## [[peer id, tag, team, tank index]] in join order
var plan: Array = []
var tanks: Array = [] ## nid -> Tank, while a match is built
var main: Node
var my_nid := -1
var built := false
const FOUND_TIMEOUT := 15.0 ## client: after the banner, how long to wait for the host's plan

var _found_t := 0.0
var _found_held := false
var _st_got := false
var _banner: MatchFoundBanner

var _ws: WebSocketPeer
var _t_conn := 0.0
var _t_attempt := 0.0
var _t_retry := 0.0
var _t_join := 0.0
var _http: HTTPRequest
var _snap_t := 0.0
var _send_t := 0.0
var _wait_t := 0.0
var _ready_peers := {}
var _pending_ab := {}
var _shells: Array = []
var _hits: Array = []
var _kills: Array = []
var _pps: Array = []
var _abs: Array = []
var _names: Array = []
var _fx: Array = []
var holos := {} ## Mirage holograms, both sides: net id (MirageHologram.NET_BASE+) -> hologram
var _holo_seq := 0
var _ents := {} ## host: eid -> node. client: eid -> [kind, owner nid, proxy or null]
var _ent_ids := {} ## host: node instance id -> eid
var _next_eid := 1
var _clock := 0.0
var _clock_ok := false
var _buf := {} ## client: key -> [[host time, pos, quat, a, b], ...]
var _ab_latch := false
var _ab_held := false ## your own F last frame (Paradox sends only fresh presses)
var _det_latch := 0
var _trail_t := 0.0
var _hooked := false
var _ending := false
var stats := {"snaps": 0, "sent": 0, "shells": 0, "hits": 0, "kills": 0, "pps": 0, "ents": 0, "intents": 0, "bytes": 0, "bytes_max": 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


static func relay_url() -> String:
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('relay') || ''", true)
		if q is String and q != "":
			return q
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relay="):
			return a.substr(8)
	var e := OS.get_environment("OVERMATCH_RELAY")
	return e if e != "" else RELAY_URL


func is_host() -> bool:
	return my_id != 0 and my_id == host_id and (state == "loading" or state == "match" or state == "over")


func is_client() -> bool:
	return my_id != 0 and my_id != host_id and (state == "loading" or state == "match" or state == "over")


## True from the start of an online match until back in the garage.
func online() -> bool:
	return state == "loading" or state == "match" or state == "over"


func in_lobby() -> bool:
	return state == "connecting" or state == "joining" or state == "lobby"


func am_lobby_host() -> bool:
	return state == "lobby" and my_id != 0 and my_id == host_id


func my_tag() -> String:
	if OS.get_environment("NET_NAME") != "":
		return OS.get_environment("NET_NAME")
	var t := GameConfig.player_tag()
	return t if t != "" else "Player%d" % (randi() % 900 + 100)


func my_tank_index() -> int:
	# Progression: only an owned tank goes online (the garage keeps tank_path on one anyway).
	return maxi(GameConfig.TANKS.find(Progression.owned_path_or_default(GameConfig.tank_path)), 0)


# ---------------------------------------------------------------- lobby

## Quick match (code ""), a new private room (code "new") or a room by its code.
func join(p_mode: String, code := "") -> void:
	leave()
	mode = p_mode
	_join_code = code.strip_edges().to_upper()
	state = "connecting"
	failed = false
	_t_conn = 0.0
	_wake()
	_open()
	_set_status("Connecting to the game server...")


func leave() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	state = "idle"
	my_id = 0
	host_id = 0
	roster = []
	room_code = ""
	plan = []
	tanks = []
	main = null
	my_nid = -1
	built = false
	_ents.clear()
	_ent_ids.clear()
	holos.clear()
	_holo_seq = 0
	_buf.clear()
	_clock_ok = false
	_ready_peers.clear()
	_pending_ab.clear()
	_shells.clear()
	_hits.clear()
	_kills.clear()
	_pps.clear()
	_abs.clear()
	_names.clear()
	_fx.clear()
	_hooked = false
	_ending = false
	_found_held = false
	_st_got = false
	if _banner != null and is_instance_valid(_banner):
		_banner.close()
	_banner = null
	changed.emit()


func set_bots(on: bool) -> void:
	if am_lobby_host():
		bots = on
		_send({"t": "bots", "on": on})
		changed.emit()


func start() -> void:
	if am_lobby_host() and roster.size() >= 2:
		_send({"t": "start"})


func set_tank(i: int) -> void:
	if state == "lobby":
		_send({"t": "tank", "tank": i})


func _open() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 21
	_ws.outbound_buffer_size = 1 << 21
	_t_attempt = 0.0
	if _ws.connect_to_url(relay_url()) != OK:
		_ws = null
		_t_retry = 2.5


## A plain HTTP request wakes a sleeping Render service while the socket keeps trying.
func _wake() -> void:
	var url := relay_url().replace("wss://", "https://").replace("ws://", "http://")
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = 60.0
		add_child(_http)
	_http.cancel_request()
	_http.request(url.trim_suffix("/") + "/status")


func _set_status(s: String) -> void:
	if s == status:
		return
	status = s
	if OS.get_environment("NET_ROLE") != "":
		print("NET status: ", s)
	changed.emit()


func _fail(why: String) -> void:
	var was := state
	leave()
	failed = true
	status = why
	print("NET fail (", was, "): ", why)
	changed.emit()


func _send(m: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m))


# ---------------------------------------------------------------- pump

func _process(delta: float) -> void:
	if state == "idle":
		return
	if state == "connecting":
		_t_conn += delta
		if _t_conn > 3.5:
			_set_status("Server waking up...  %d s\nThe free server sleeps when nobody plays; it can take up to a minute." % int(_t_conn))
		if _t_conn > WAKE_LIMIT:
			_fail("Can't reach server. Check your connection, or try again in a minute.")
			return
		if _ws == null:
			_t_retry -= delta
			if _t_retry <= 0.0:
				_open()
			return
	if _ws == null:
		return
	_ws.poll()
	var rs := _ws.get_ready_state()
	if state == "connecting":
		_t_attempt += delta
		if rs == WebSocketPeer.STATE_OPEN:
			state = "joining"
			_t_join = 0.0
			var j := {"t": "join", "mode": mode, "name": my_tag(), "tank": my_tank_index()}
			if _join_code != "":
				j["code"] = _join_code
			_send(j)
			_set_status("Finding a match...")
		elif rs == WebSocketPeer.STATE_CLOSED or _t_attempt > ATTEMPT_TIMEOUT:
			_ws = null
			_t_retry = 2.5
		return
	if rs == WebSocketPeer.STATE_CLOSED:
		_lost()
		return
	while _ws != null and _ws.get_available_packet_count() > 0:
		var m = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if m is Dictionary:
			_on_msg(m)
	if _ws == null:
		return
	if state == "joining":
		_t_join += delta
		if _t_join > 15.0:
			_fail("The game server didn't answer. Try again.")
		return
	if state == "found":
		_found_t += delta
		if _found_held and not _st_got and _found_t > MatchFoundBanner.HOLD + FOUND_TIMEOUT:
			_fail("The host didn't start the match. Try again.")
		return
	if state == "loading" and is_host() and built:
		_wait_t += delta
		var all := true
		for e in roster:
			if int(e[0]) != my_id and not _ready_peers.has(int(e[0])):
				all = false
		if all or _wait_t > READY_TIMEOUT:
			_send({"t": "begin", "map": GameConfig.built_map_id})
			_begin()
	if state != "match" or get_tree().paused:
		return
	if is_host():
		_snap_t += delta
		if _snap_t >= 1.0 / SNAP_HZ:
			_snap_t = fmod(_snap_t, 1.0 / SNAP_HZ)
			_host_snapshot()
	else:
		_client_interp(delta)
		_send_t += delta
		if _send_t >= 1.0 / SEND_HZ:
			_send_t = fmod(_send_t, 1.0 / SEND_HZ)
			_client_send()


func _physics_process(_delta: float) -> void:
	if state != "match" or get_tree().paused:
		return
	if is_host():
		# A Power Play press counts for one physics frame, like a key press here.
		for nid in _pending_ab.keys():
			var t: Tank = tanks[nid]
			t.intent.ability = _pending_ab[nid]
			_pending_ab[nid] = false
	else:
		var me := _me()
		if me != null and me.intent.ability:
			# Paradox: one press per press (holding F must not place the timestamp and rewind
			# straight away on the next intent); every other tank keeps the held latch.
			if me.kit == null or me.kit.id != "paradox" or not _ab_held:
				_ab_latch = true
		_ab_held = me != null and me.intent.ability


func _lost() -> void:
	if state == "lobby" or state == "joining" or state == "found":
		_fail("Lost the connection to the game server.")
	elif state == "loading" or state == "match":
		_end_online("Lost the connection to the game server.")
	else:
		leave()


func _on_msg(m: Dictionary) -> void:
	match str(m.get("t", "")):
		"welcome":
			my_id = int(m["id"])
			host_id = int(m["host"])
			bots = bool(m.get("bots", true))
			roster = m.get("roster", [])
			mode = str(m.get("mode", mode))
			room_code = str(m.get("code", ""))
			state = "lobby"
			_set_status("")
			changed.emit()
		"lobby":
			host_id = int(m.get("host", host_id))
			bots = bool(m.get("bots", bots))
			roster = m.get("roster", roster)
			changed.emit()
		"err":
			if bool(m.get("fatal", false)) or state == "joining":
				_fail(str(m.get("why", "")))
			else:
				_set_status(str(m.get("why", "")))
		"go":
			if state != "lobby":
				return
			roster = m.get("roster", roster)
			bots = bool(m.get("bots", bots))
			if my_id == host_id:
				_build_plan()
				map = GameConfig.random_map()
				_send({"t": "st", "plan": plan, "mode": mode, "map": map})
				_st_got = true
			else:
				_set_status("The host is starting the match...")
			_found()
		"st":
			if (state == "lobby" or state == "found") and my_id != host_id:
				plan = m["plan"]
				mode = str(m.get("mode", mode))
				map = str(m.get("map", GameConfig.MAPS[0].id))
				_st_got = true
				if state == "lobby":
					_found()
				else:
					_try_enter()
		"end":
			var why := str(m.get("why", "Match ended."))
			if state == "lobby" or state == "joining" or state == "found":
				_fail(why)
			elif state == "loading" or state == "match":
				_end_online(why)
			else:
				leave()
		"left":
			var pid := int(m["id"])
			if is_host() or (state == "found" and my_id == host_id):
				_host_drop(pid)
		"c":
			if is_host():
				var inner = JSON.parse_string(str(m["d"]))
				if inner is Dictionary:
					_host_client_msg(int(m["from"]), inner)
		"begin":
			if is_client() and state == "loading":
				if str(m.get("map", GameConfig.built_map_id)) != GameConfig.built_map_id:
					push_error("NET map mismatch: host %s, built %s" % [m.get("map"), GameConfig.built_map_id])
				host_map = str(m.get("map", ""))
				_begin()
		"s":
			if is_client() and built:
				_client_snapshot(m)
		"o":
			if is_client() and built:
				_client_over(m)


# ---------------------------------------------------------------- building the match

## Humans first in each team's middle slots; bots (if the host left them on) fill the rest of
## the 5v5. Bots off: only the humans, teams as the relay split them (two players = 1v1).
func _build_plan() -> void:
	plan = []
	var names := Usernames.new()
	var teams := [[], []]
	for e in roster:
		teams[clampi(int(e[2]), 0, 1)].append(e)
	var n := GameConfig.TANKS.size()
	for t in 2:
		var used := {}
		var k := 0
		for e in teams[t]:
			if k >= TEAM_SIZE:
				break
			var ti := clampi(int(e[3]), 0, n - 1)
			var slot: int = HUMAN_SLOTS[k]
			used[slot] = true
			var tid: String = (load(GameConfig.TANKS[ti]) as TankData).key()
			plan.append([plan.size(), t, ti, str(e[1]), int(e[0]), slot, GameConfig.PLAYER_NUMBERS.get(tid, 0), ""])
			k += 1
		if not bots:
			continue
		var bi := 0
		for slot in [0, 1, 2, 3, 4]:
			if used.has(slot):
				continue
			plan.append([plan.size(), t, (t * 2 + bi) % n, names.pick(), 0, slot, 2 + t * 4 + bi, GameConfig.BOT_ROLES[bi % GameConfig.BOT_ROLES.size()]])
			bi += 1


## The relay said go (lobby full, or the host pressed START): MATCH FOUND over everything,
## then the match. Host and clients all get "go" at the same moment, so the banners run in
## step; every side waits the same HOLD, so the ready handshake and its timeouts are unchanged.
func _found() -> void:
	state = "found"
	_found_t = 0.0
	_found_held = false
	if MatchFoundBanner.enabled():
		_banner = MatchFoundBanner.show_on(get_tree(), GameConfig.mode_title(mode).to_upper(), MatchFoundBanner.team_line(roster, bots))
		_banner.held.connect(func() -> void:
			_found_held = true
			_try_enter())
	else:
		_found_held = true
	print("NET match found as ", "host" if my_id == host_id else "client", " banner=", _banner != null)
	changed.emit()
	_try_enter()


func _try_enter() -> void:
	if state == "found" and _found_held and _st_got:
		_enter_match()


func _enter_match() -> void:
	state = "loading"
	built = false
	_wait_t = 0.0
	tanks = []
	my_nid = -1
	GameConfig.mode = mode
	GameConfig.map_id = map if map != "" else String(GameConfig.MAPS[0].id) # every side builds the host's map
	GameConfig.show_loading = OS.get_environment("NET_ROLE") == ""
	print("NET enter match as ", "host" if my_id == host_id else "client", " tanks=", plan.size())
	get_tree().change_scene_to_file("res://scenes/main.tscn")


## main.gd calls this once every tank is built (the tree stays paused until `begun`).
func match_built(p_main: Node) -> void:
	main = p_main
	built = true
	if not _hooked:
		_hooked = true
		if is_host():
			Events.shell_hit.connect(_host_on_hit)
			Events.tank_destroyed.connect(_host_on_kill)
			Events.ability_used.connect(_host_on_ability)
			main.game.match_ended.connect(_host_on_over)
		else:
			main.game.net_passive = true
	if is_host():
		# Anyone who left while MATCH FOUND played is in the plan but gone: a bot takes over.
		var here := {}
		for e in roster:
			here[int(e[0])] = true
		for e in plan:
			var pid := int(e[4])
			if pid != 0 and pid != my_id and not here.has(pid):
				_host_drop(pid)
	if is_client():
		_send({"t": "rdy"})


func _begin() -> void:
	state = "match"
	print("NET begin as ", "host" if is_host() else "client")
	begun.emit()


func wait_begin() -> void:
	if state != "match":
		await begun


func tank_of_peer(pid: int) -> Tank:
	for t in tanks:
		if is_instance_valid(t) and _peer_of(t) == pid:
			return t
	return null


func _peer_of(t: Tank) -> int:
	if t.net_id < 0 or t.net_id >= plan.size():
		return 0
	return int(plan[t.net_id][4])


func _me() -> Tank:
	if my_nid < 0 or my_nid >= tanks.size():
		return null
	return tanks[my_nid]


# ---------------------------------------------------------------- host

func _host_client_msg(pid: int, m: Dictionary) -> void:
	match str(m.get("t", "")):
		"rdy":
			_ready_peers[pid] = true
		"i":
			var t := tank_of_peer(pid)
			if t == null or t.net_mode != Tank.NetMode.REMOTE:
				return
			stats.intents += 1
			var it := t.intent
			it.throttle = clampf(float(m.get("th", 0.0)), -1.0, 1.0)
			it.steer = clampf(float(m.get("sr", 0.0)), -1.0, 1.0)
			it.aim_point = _v3(m.get("a"))
			it.has_aim = bool(m.get("ha", false))
			it.fire = bool(m.get("f", false))
			it.zoom = bool(m.get("z", false))
			if bool(m.get("ab", false)):
				_pending_ab[t.net_id] = true
			if int(m.get("l", -1)) == t.life and int(m.get("w", 0)) == t.warp and t.alive:
				t.net_pos = _v3(m.get("p"))
				var q = m.get("q")
				if q is Array and q.size() == 4:
					t.net_quat = Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()
				t.net_speed = float(m.get("sp", 0.0))
				t.net_has = true
			var g = m.get("g")
			if g is Array and g.size() >= 3 and t.kit != null and t.kit.is_guiding():
				var gm: GuidedMissile = t.kit.guiding
				gm.net_yaw = float(g[0])
				gm.net_pitch = float(g[1])
				gm.net_got = true
				gm.net_det = gm.net_det or int(g[2]) == 1


## A player left mid-match: a bot takes their tank over.
func _host_drop(pid: int) -> void:
	for i in roster.size():
		if int(roster[i][0]) == pid:
			roster.remove_at(i)
			break
	_ready_peers.erase(pid)
	var t := tank_of_peer(pid)
	if t == null or main == null:
		return
	t.net_mode = Tank.NetMode.NONE
	t.net_human = false
	t.intent.clear()
	plan[t.net_id][4] = 0
	t.username = t.username + " (BOT)"
	_names.append([t.net_id, t.username])
	main.make_bot(t, "capture")
	print("NET host: player %d left, a bot takes %s" % [pid, t.username])


## Shell._physics_process calls this on its first frame (it's in place by then).
func shell_spawned(s: Shell) -> void:
	if s.shooter == null or not is_instance_valid(s.shooter) or s.shooter.net_id < 0:
		return
	var p := s.global_position
	var look := 3 if s.pierce else (2 if s.overcharged else (1 if s.electric else 0))
	_shells.append([s.shooter.net_id, _r(p.x), _r(p.y), _r(p.z), _r(s.velocity.x), _r(s.velocity.y), _r(s.velocity.z), s.tracer_scale, s.source, look])


## A Mirage hologram on the host gets a network id (its shells and hits use it like a tank's).
func register_holo(h: Tank) -> void:
	h.net_id = MirageHologram.NET_BASE + _holo_seq
	_holo_seq += 1
	holos[h.net_id] = h


## Drones, missiles, rockets, guided missiles and the Skyguard register on the host.
func track(n: Node3D, kind: String) -> void:
	var eid := _next_eid
	_next_eid += 1
	_ents[eid] = [n, kind]
	_ent_ids[n.get_instance_id()] = eid


## One-off Power Play effects that aren't tied to the activation (PowerPlayFx calls it):
## "emp" (EMP Heaven blast), "heal" (Pulse's heal ring), "mine" (sticky mine blast).
func fx(kind: String, t: Tank, at: Vector3, radius: float) -> void:
	_fx.append([kind, t.net_id if t != null and is_instance_valid(t) else -1, _r(at.x), _r(at.y), _r(at.z), _r(radius)])


## Paradox rewound (host): where it jumped from (`from`) and the pose it jumped back to, so your
## own tank can jump on your screen and every copy snaps instead of gliding across the map.
## [kind, nid, from x, y, z, 0, [warp, x, y, z, qx, qy, qz, qw, turret yaw, gun pitch]]
func rewind_fx(t: Tank, from: Vector3) -> void:
	var p := t.global_position
	var q := t.global_basis.get_rotation_quaternion()
	_fx.append(["paradox_rewind", t.net_id, _r(from.x), _r(from.y), _r(from.z), 0.0,
		[t.warp, p.x, p.y, p.z, q.x, q.y, q.z, q.w, t.turret.rotation.y, t.gun.rotation.x]])


## Ram's Explosive contact shoved a tank an online player drives (host): their own game moves
## it, so the shove goes to them. [kind, nid, vx, vy, vz, 0]
func knock(t: Tank, v: Vector3) -> void:
	if t.net_id >= 0:
		_fx.append(["knock", t.net_id, _r(v.x), _r(v.y), _r(v.z), 0.0])


func power_play(t: Tank, id: String) -> void:
	if t.net_id < 0:
		return
	var extra := []
	if (id == "ripoff" or id == "demolisher") and t.kit != null and t.kit.is_guiding():
		var gm: GuidedMissile = t.kit.guiding
		var p := gm.global_position
		extra = [_r(p.x), _r(p.y), _r(p.z), _r3(gm._yaw), _r3(gm._pitch)]
	_pps.append([t.net_id, id, extra])


func _host_on_hit(info: Dictionary) -> void:
	var tg = info.get("target")
	var sh = info.get("shooter")
	if not (tg is Tank) or not (sh is Tank) or tg.net_id < 0 or sh.net_id < 0:
		return
	var p: Vector3 = info.position
	_hits.append([sh.net_id, tg.net_id, int(info.result), int(info.damage), _r(p.x), _r(p.y), _r(p.z),
		str(info.get("source", "")), str(info.get("zone", "")), int(info.get("effective", 0.0)), 1 if info.get("fake", false) else 0])


func _host_on_kill(victim: Node, killer: Node) -> void:
	if not (victim is Tank) or victim.net_id < 0:
		return
	var kid: int = killer.net_id if killer is Tank and is_instance_valid(killer) else -1
	_kills.append([victim.net_id, kid])


func _host_on_ability(t: Node, ability_name: String) -> void:
	if t is Tank and t.net_id >= 0:
		_abs.append([t.net_id, ability_name])


func _host_on_over(winner: int) -> void:
	_host_snapshot()
	var g: MatchState = main.game
	var st := []
	for n in tanks: # untyped: a tank may have been freed
		if not is_instance_valid(n):
			continue
		var t: Tank = n
		var s: Dictionary = g.stat_of(t)
		st.append([t.net_id, int(s.kills), _r(float(s.zone)), int(s.get("damage", 0)), int(s.get("assists", 0))])
	_send({"t": "o", "w": winner, "sc": [_r(g.score[0]), _r(g.score[1])], "kl": g.kills, "st": st})
	state = "over"


func _host_snapshot() -> void:
	if main == null or main.game == null:
		return
	var g: MatchState = main.game
	var r := []
	var kits := []
	for n in tanks: # untyped: a tank may have been freed
		if not is_instance_valid(n):
			continue
		var t: Tank = n
		var p := t.global_position
		var q := t.global_basis.get_rotation_quaternion()
		r.append([t.net_id, 1 if t.alive else 0, t.hp, t.life, _r(p.x), _r(p.y), _r(p.z),
			_r3(q.x), _r3(q.y), _r3(q.z), _r3(q.w), _r3(t.turret.rotation.y), _r3(t.gun.rotation.x),
			_r(t.current_speed), 1 if (t.intent.fire and t.alive) else 0])
		if t.net_human and t.kit != null:
			var k := t.kit
			kits.append([t.net_id, _r3(k.charge), k.marks, _r(k.active_left), _r(k.passive_left), _r(k.passive_cooldown),
				1 if k.passive_used else 0, k.speed_marks.size(), 1 if k.volley_loaded else 0, 1 if k.targeting else 0,
				k.locked.net_id if (k.locked != null and is_instance_valid(k.locked)) else -1, k._fast_hits, k._hit_times.size(),
				_r(t.reload_left), _r(t.reload_total), t.ammo, 1 if t.clip_reloading else 0, k.holo_count(),
				_r3(k.rf_charge), _r(k.rf_hold), AbilityKit.class_index(k.mm_next), _r(k.mm_dur)])
	# Statuses, only for tanks that have one: [nid, flags, clamped, stunned, shock, cloak, emp]
	# flags: 1 burning, 2 cloaked, 4 Vehement round charged, 8 Mirage The real me, 16 Lockdown
	# stabilized (deploying or locked), 32 Lockdown Shoot and move, 64 Lockdown legs retracting,
	# 128 Scatter rocket door open (salvo running, before the pod goes back in), 256 Paradox
	# timestamp set, 512 Titan Hold the Line (walls out), 1024 Mimic Adaptability (x[8] class
	# index into AbilityKit.ADAPT_CLASSES, x[9] its max HP now), 2048 Ram Coming through (x[8]
	# extensions used).
	# x[7]: seconds left on the perk flag 8 or 32 stands for, on the Paradox timestamp (256), or on
	# Hold the Line (512).
	var x := []
	for n in tanks: # untyped: a tank may have been freed
		if not is_instance_valid(n):
			continue
		var t: Tank = n
		var fl := 0
		if Burn.is_burning(t):
			fl |= 1
		if t.is_cloaked():
			fl |= 2
		var k: AbilityKit = t.kit
		if k != null and k.overcharged:
			fl |= 4
		var cl: float = k.cloak_left if k != null else 0.0
		var em: float = k.emp_left if k != null else 0.0
		var rm := 0.0 # perk seconds left (Mirage's The real me flag 8, Lockdown's Shoot and move flag 32)
		if k != null and k.id == "mirage" and k.passive_left > 0.0:
			fl |= 8
			rm = k.passive_left
		if k != null and k.id == "lockdown":
			if k.ld_state == AbilityKit.LD_DEPLOY or k.ld_state == AbilityKit.LD_LOCKED:
				fl |= 16
			elif k.ld_state == AbilityKit.LD_RETRACT:
				fl |= 64
			if k.passive_left > 0.0:
				fl |= 32
				rm = k.passive_left
		if k != null and k.id == "scatter" and k.sc_t >= 0.0 and k.sc_t < AbilityKit.NAIL_CLOSE:
			fl |= 128
		if k != null and k.id == "paradox" and k.rw_left > 0.0:
			fl |= 256
			rm = k.rw_left
		if k != null and k.id == "titan" and k.tt_left > 0.0:
			fl |= 512
			rm = k.tt_left
		var mx := []
		if k != null and k.id == "mimic" and k.mm_left > 0.0:
			fl |= 1024
			rm = k.mm_left
			mx = [AbilityKit.class_index(k.mm_class), t.data.max_hp]
		if k != null and k.id == "ram" and k.rm_left > 0.0:
			fl |= 2048
			rm = k.rm_left
			mx = [k.rm_ext]
		if fl != 0 or t.clamped_left > 0.0 or t.stunned_left > 0.0 or t.shock > 0.0 or cl > 0.0 or em > 0.0:
			x.append([t.net_id, fl, _r(t.clamped_left), _r(t.stunned_left), _r(t.shock), _r(cl), _r(em), _r(rm)] + mx)
	# Mirage holograms: [nid, owner nid, plate hp, pos, quat, turret, gun, speed, firing].
	var ho := []
	for nid in holos.keys():
		var h = holos[nid]
		if not is_instance_valid(h) or h.gone:
			holos.erase(nid)
			continue
		var hp3: Vector3 = h.global_position
		var hq: Quaternion = h.global_basis.get_rotation_quaternion()
		var own: int = h.source.net_id if (h.source != null and is_instance_valid(h.source)) else -1
		ho.append([nid, own, h.hp, _r(hp3.x), _r(hp3.y), _r(hp3.z), _r3(hq.x), _r3(hq.y), _r3(hq.z), _r3(hq.w),
			_r3(h.turret.rotation.y), _r3(h.gun.rotation.x), _r(h.current_speed), 1 if h.intent.fire else 0,
			ParadoxAfterimage.NET_KIND if h is ParadoxAfterimage else 0])
	var e := []
	for eid in _ents.keys():
		var n = _ents[eid][0]
		if not is_instance_valid(n) or n.is_queued_for_deletion() or (n is TreadClamp and n.target != null):
			# A latched clamp stops flying: clients drop the flying copy and build the latched
			# one on the tank from its clamp status (_apply_status).
			_ents.erase(eid)
			continue
		var p: Vector3 = n.global_position
		var q: Quaternion = n.global_basis.get_rotation_quaternion()
		var ow = n.get("owner_tank")
		e.append([eid, _ents[eid][1], ow.net_id if (ow != null and is_instance_valid(ow)) else -1, _r(p.x), _r(p.y), _r(p.z),
			_r3(q.x), _r3(q.y), _r3(q.z), _r3(q.w), 1 if n.visible else 0])
	var m := {"t": "s", "ht": _r3(Time.get_ticks_msec() / 1000.0), "tm": _r(g.time_left), "sc": [_r(g.score[0]), _r(g.score[1])],
		"kl": g.kills, "cp": _r3(g.capture), "zo": g.zone_owner, "ct": 1 if g.contested else 0, "iz": g.in_zone, "r": r, "k": kits, "e": e}
	if not _shells.is_empty():
		m["sh"] = _shells
		stats.shells += _shells.size()
	if not _hits.is_empty():
		m["h"] = _hits
		stats.hits += _hits.size()
	if not _kills.is_empty():
		m["kd"] = _kills
		stats.kills += _kills.size()
	if not _pps.is_empty():
		m["pp"] = _pps
		stats.pps += _pps.size()
	if not _abs.is_empty():
		m["ab"] = _abs
	if not _names.is_empty():
		m["nm"] = _names
	if not x.is_empty():
		m["x"] = x
	if not _fx.is_empty():
		m["fx"] = _fx
	if not ho.is_empty():
		m["ho"] = ho
	var txt := JSON.stringify(m)
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(txt)
	stats.sent += 1
	stats.bytes += txt.length()
	stats.bytes_max = maxi(stats.bytes_max, txt.length())
	stats.ents = e.size()
	_shells = []
	_hits = []
	_kills = []
	_pps = []
	_abs = []
	_names = []
	_fx = []


# ---------------------------------------------------------------- client

func _client_send() -> void:
	var me := _me()
	if me == null:
		return
	var it := me.intent
	var p := me.global_position
	var q := me.global_basis.get_rotation_quaternion()
	var m := {"t": "i", "l": me.life, "w": me.warp, "th": _r3(it.throttle), "sr": _r3(it.steer),
		"a": [_r(it.aim_point.x), _r(it.aim_point.y), _r(it.aim_point.z)], "ha": it.has_aim, "f": it.fire, "z": it.zoom,
		"ab": _ab_latch, "p": [_r(p.x), _r(p.y), _r(p.z)], "q": [_r3(q.x), _r3(q.y), _r3(q.z), _r3(q.w)], "sp": _r(me.current_speed)}
	_ab_latch = false
	if me.kit != null and me.kit.is_guiding():
		var gm: GuidedMissile = me.kit.guiding
		m["g"] = [_r3(gm._yaw), _r3(gm._pitch), 1 if gm._detonate else 0]
	elif _det_latch > 0:
		_det_latch -= 1
		m["g"] = [0, 0, 1]
	_send(m)


func _client_snapshot(m: Dictionary) -> void:
	stats.snaps += 1
	var g: MatchState = main.game
	if g == null or g.over:
		return
	var ht := float(m["ht"])
	var target := ht - INTERP
	if not _clock_ok or absf(_clock - target) > 0.3:
		_clock = target
		_clock_ok = true
	else:
		_clock = lerpf(_clock, target, 0.08)
	g.time_left = float(m["tm"])
	g.score = [float(m["sc"][0]), float(m["sc"][1])]
	g.kills = [int(m["kl"][0]), int(m["kl"][1])]
	g.capture = float(m["cp"])
	g.zone_owner = int(m["zo"])
	g.contested = int(m["ct"]) == 1
	g.in_zone = [int(m["iz"][0]), int(m["iz"][1])]
	for nm in m.get("nm", []):
		var t := _tank(nm[0])
		if t != null:
			t.username = str(nm[1])
	_client_holos(ht, m.get("ho", []))
	for s in m.get("sh", []):
		_client_shell(s)
	for h in m.get("h", []):
		_client_hit(h)
	for kd in m.get("kd", []):
		var v := _tank(kd[0])
		if v != null and v.alive:
			v.hp = 0
			v.hp_changed.emit(0, v.data.max_hp)
			v._die(_tank(kd[1]))
		stats.kills += 1
	for e in m["r"]:
		var t := _tank(e[0])
		if t == null:
			continue
		var alive := int(e[1]) == 1
		var life := int(e[3])
		var pos := Vector3(float(e[4]), float(e[5]), float(e[6]))
		var quat := Quaternion(float(e[7]), float(e[8]), float(e[9]), float(e[10])).normalized()
		if alive and (not t.alive or life != t.life):
			t._respawn()
			t.life = life
			if t.net_mode == Tank.NetMode.PUPPET:
				t.global_transform = Transform3D(Basis(quat), pos)
				_buf.erase("t%d" % t.net_id)
		elif not alive and t.alive:
			t.hp = 0
			t._die(null)
		var hp := int(e[2])
		if hp != t.hp:
			t.hp = hp
			t.hp_changed.emit(hp, t.data.max_hp)
		if t.net_mode == Tank.NetMode.PUPPET:
			_push("t%d" % t.net_id, [ht, pos, quat, float(e[11]), float(e[12])])
			t.current_speed = float(e[13])
			t.intent.fire = int(e[14]) == 1
			t.intent.throttle = signf(t.current_speed) * 0.6
	for k in m["k"]:
		var t := _tank(k[0])
		if t == null or t.kit == null:
			continue
		var kit := t.kit
		kit.charge = float(k[1])
		kit.marks = int(k[2])
		kit.active_left = float(k[3])
		kit.passive_left = float(k[4])
		kit.passive_cooldown = float(k[5])
		kit.passive_used = int(k[6]) == 1
		kit.speed_marks.clear()
		for i in int(k[7]):
			kit.speed_marks.append(kit.passive_left)
		kit.volley_loaded = int(k[8]) == 1
		kit.targeting = int(k[9]) == 1
		kit.locked = _tank(k[10])
		kit._fast_hits = int(k[11])
		kit._hit_times.clear()
		for i in int(k[12]):
			kit._hit_times.append(kit._clock)
		t.reload_left = float(k[13])
		t.reload_total = float(k[14])
		t.ammo = int(k[15])
		t.clip_reloading = int(k[16]) == 1
		kit.net_holos = int(k[17]) if k.size() > 17 else 0
		if k.size() > 19:
			kit.rf_charge = float(k[18])
			kit.rf_hold = float(k[19])
		if k.size() > 21 and kit.id == "mimic":
			var ni := int(k[20])
			if ni >= 0 and ni < AbilityKit.ADAPT_CLASSES.size():
				kit.mm_next = AbilityKit.ADAPT_CLASSES[ni]
			kit.mm_dur = float(k[21])
	_client_status(m.get("x", []))
	for f in m.get("fx", []):
		_client_fx(f)
	for pp in m.get("pp", []):
		_client_pp(pp)
	for ab in m.get("ab", []):
		var t := _tank(ab[0])
		if t != null:
			Events.ability_used.emit(t, str(ab[1]))
	_client_ents(ht, m.get("e", []))


func _client_shell(s: Array) -> void:
	var t := _tank(s[0])
	if t == null:
		return
	stats.shells += 1
	var sh := Shell.new()
	sh.ghost = true
	sh.setup(t, Vector3(float(s[4]), float(s[5]), float(s[6])), t.data)
	sh.tracer_scale = float(s[7])
	sh.source = str(s[8])
	var look := int(s[9]) if s.size() > 9 else 0
	if look == 1:
		sh._color = Color(0.45, 0.75, 1.0)
	elif look == 2:
		sh._color = Color(1.0, 0.5, 0.1)
	elif look == 3:
		# Lockdown's pierce round: flies through walls here too, with its glow and big boom.
		sh.pierce = true
		sh._color = Shell.PIERCE_COLOR
	t.get_parent().add_child(sh)
	sh.global_position = Vector3(float(s[1]), float(s[2]), float(s[3]))
	if sh.source == "":
		t.shot_fx()
		if look == 3:
			t.pierce_fx()


func _client_hit(h: Array) -> void:
	var sh := _tank(h[0])
	var tg := _tank(h[1])
	if sh == null or tg == null:
		return
	stats.hits += 1
	var src := str(h[7])
	var res := int(h[2])
	if sh.data.key() == "duo" and src == "" and res != -1 and tg.team != sh.team:
		AbilityKit.marked_until[tg.get_instance_id()] = Time.get_ticks_msec() / 1000.0 + AbilityKit.MARK_TIME
	Events.shell_hit.emit({
		"shooter": sh, "target": tg, "zone": str(h[8]), "position": Vector3(float(h[4]), float(h[5]), float(h[6])),
		"result": res, "damage": int(h[3]), "effective": float(h[9]), "angle": 0.0, "overmatch": false, "source": src,
		"fake": h.size() > 10 and int(h[10]) == 1,
		"absorbed": str(h[8]) == "wall", # a Titan's Hold the Line wall soaked it
	})


## Statuses from the host: Enforcer clamp/shock, Ghost cloak, Vehement burn and charge,
## Relentless EMP. Your own tank needs the clamp and stun to stop driving here.
func _client_status(list: Array) -> void:
	var seen := {}
	for x in list:
		var t := _tank(x[0])
		if t == null:
			continue
		seen[t.net_id] = true
		_apply_status(t, int(x[1]), float(x[2]), float(x[3]), float(x[4]), float(x[5]), float(x[6]))
		if t.kit != null and t.kit.id == "mirage" and t.net_id != my_nid:
			t.kit.passive_left = float(x[7]) if ((int(x[1]) & 8) != 0 and x.size() > 7) else 0.0
		if t.kit != null and t.kit.id == "scatter":
			t.kit.sc_net_state((int(x[1]) & 128) != 0)
		if t.kit != null and t.kit.id == "paradox":
			t.kit.rw_net_state((int(x[1]) & 256) != 0, float(x[7]) if x.size() > 7 else 0.0)
		if t.kit != null and t.kit.id == "titan":
			t.kit.tt_net_state((int(x[1]) & 512) != 0, float(x[7]) if x.size() > 7 else 0.0)
		if t.kit != null and t.kit.id == "ram":
			var ron: bool = (int(x[1]) & 2048) != 0
			t.kit.rm_net_state(ron, float(x[7]) if ron and x.size() > 7 else 0.0, int(x[8]) if ron and x.size() > 8 else 0)
		if t.kit != null and t.kit.id == "mimic":
			var mon: bool = (int(x[1]) & 1024) != 0 and x.size() > 9
			t.kit.mm_net_state(mon, float(x[7]) if mon else 0.0, int(x[8]) if mon else -1, int(x[9]) if mon else 0)
		if t.kit != null and t.kit.id == "lockdown":
			t.kit.ld_net_state((int(x[1]) & 16) != 0, (int(x[1]) & 64) != 0)
			if t.net_id != my_nid:
				t.kit.passive_left = float(x[7]) if ((int(x[1]) & 32) != 0 and x.size() > 7) else 0.0
	for t in tanks:
		if is_instance_valid(t) and not seen.has(t.net_id):
			_apply_status(t, 0, 0.0, 0.0, 0.0, 0.0, 0.0)
			if t.kit != null and t.kit.id == "mirage" and t.net_id != my_nid:
				t.kit.passive_left = 0.0
			if t.kit != null and t.kit.id == "scatter":
				t.kit.sc_net_state(false)
			if t.kit != null and t.kit.id == "paradox":
				t.kit.rw_net_state(false, 0.0)
			if t.kit != null and t.kit.id == "titan":
				t.kit.tt_net_state(false, 0.0)
			if t.kit != null and t.kit.id == "mimic":
				t.kit.mm_net_state(false, 0.0, -1, 0)
			if t.kit != null and t.kit.id == "ram":
				t.kit.rm_net_state(false, 0.0, 0)
			if t.kit != null and t.kit.id == "lockdown":
				t.kit.ld_net_state(false, false)
				if t.net_id != my_nid:
					t.kit.passive_left = 0.0


func _apply_status(t: Tank, fl: int, clamped: float, stunned: float, shock: float, cloak: float, emp: float) -> void:
	t.clamped_left = clamped
	if clamped > 0.0 and t.alive:
		TreadClamp.net_latch(t)
	t.shock = shock
	if stunned > 0.0 and t.stunned_left <= 0.0:
		t._start_shock_fx()
	elif stunned <= 0.0 and t.stunned_left > 0.0:
		t._stop_shock_fx()
	t.stunned_left = stunned
	var cloaked := (fl & 2) != 0
	if cloaked != t.is_cloaked():
		t.set_cloaked(cloaked, true)
	var burning := (fl & 1) != 0
	if burning and not Burn.is_burning(t) and t.alive:
		var b := Burn.apply(t, null)
		if b != null:
			b.net_visual = true
	elif not burning and Burn.is_burning(t):
		var b := t.get_node_or_null(Burn.NODE_NAME) as Burn
		if b != null:
			b._end()
	var k: AbilityKit = t.kit
	if k != null:
		k.cloak_left = cloak
		if emp > 0.0 and k.emp_left <= 0.0:
			k.emp_t = Time.get_ticks_msec() / 1000.0
		k.emp_left = emp
		var oc := (fl & 4) != 0
		if oc != k.overcharged:
			k.overcharged = oc
			if t.data.model == "vehement":
				VehementModel.set_charged(t, oc)


## Mirage holograms from the host: build a puppet copy for each new one, pose it, shatter the
## ones the host dropped.
func _client_holos(ht: float, list: Array) -> void:
	var seen := {}
	for e in list:
		var nid := int(e[0])
		seen[nid] = true
		var pos := Vector3(float(e[3]), float(e[4]), float(e[5]))
		var quat := Quaternion(float(e[6]), float(e[7]), float(e[8]), float(e[9])).normalized()
		var h = holos.get(nid)
		if h == null or not is_instance_valid(h):
			var owner := _tank(e[1])
			if owner == null or main == null:
				continue
			var nh: MirageHologram = null
			if e.size() > 14 and int(e[14]) == ParadoxAfterimage.NET_KIND:
				nh = ParadoxAfterimage.make_from(owner, Transform3D(Basis(quat), pos))
			else:
				nh = MirageHologram.make(owner, 1.0, Transform3D(Basis(quat), pos))
			nh.net_mode = Tank.NetMode.PUPPET
			nh.net_id = nid
			nh.start_hp = int(e[2])
			owner.get_parent().add_child(nh)
			if nh.kit != null:
				nh.kit.net_passive = true
			holos[nid] = nh
			h = nh
		if h.gone:
			continue
		var hp := int(e[2])
		if hp != h.hp:
			h.hp = hp
			h.hp_changed.emit(hp, h.data.max_hp)
		h.current_speed = float(e[12])
		h.intent.fire = int(e[13]) == 1
		_push("h%d" % nid, [ht, pos, quat, float(e[10]), float(e[11])])
	for nid in holos.keys():
		if seen.has(nid):
			continue
		var h = holos[nid]
		holos.erase(nid)
		_buf.erase("h%d" % nid)
		if is_instance_valid(h) and not h.gone:
			h.vanish("net")


func _client_fx(f: Array) -> void:
	var t := _tank(f[1])
	var at := Vector3(float(f[2]), float(f[3]), float(f[4]))
	match str(f[0]):
		"emp":
			if t != null:
				PowerPlayFx.emp_blast(t, float(f[5]))
		"heal":
			if t != null:
				PowerPlayFx.heal_pulse(t, float(f[5]))
		"mine":
			if main != null and main.arena != null:
				PowerPlayFx.mine_blast(main.arena, at, float(f[5]))
		"scatter_blast":
			if main != null and main.arena != null:
				PowerPlayFx.scatter_blast(main.arena, at, float(f[5]))
		"paradox_blast":
			if main != null and main.arena != null:
				PowerPlayFx.paradox_blast(main.arena, at, float(f[5]))
		"paradox_stamp":
			if t != null and t.kit != null:
				PowerPlayFx.paradox_stamp(t)
				if t.net_id == my_nid:
					t.kit._rw_show_marker(t.global_transform)
		"paradox_rewind":
			if t != null and f.size() > 6:
				_client_rewind(t, at, f[6])
		"ram_blast":
			if main != null and main.arena != null:
				PowerPlayFx.ram_blast(main.arena, at)
		"knock":
			# (at carries the shove velocity here)
			if t != null and t.net_id == my_nid and t.net_mode == Tank.NetMode.LOCAL:
				t.knock(at)


## Paradox rewound on the host: your own tank jumps here (and takes the new warp count, so the
## host listens to it again); anyone else's copy snaps to the stamp. Everyone gets the trail.
func _client_rewind(t: Tank, from: Vector3, x) -> void:
	if not (x is Array) or x.size() < 10:
		return
	var to := Transform3D(Basis(Quaternion(float(x[4]), float(x[5]), float(x[6]), float(x[7])).normalized()), Vector3(float(x[1]), float(x[2]), float(x[3])))
	var old := Transform3D(t.global_basis, from)
	if t.net_mode == Tank.NetMode.LOCAL:
		t.warp = int(x[0])
		t.global_transform = to
		t._yaw = to.basis.get_euler().y
		t._up = to.basis.y
		t.velocity = Vector3.ZERO
		t.current_speed = 0.0
		t.lat_speed = 0.0
		t.turret.rotation.y = float(x[8])
		t.gun.rotation.x = float(x[9])
		if t.kit != null:
			t.kit._rw_hide_marker()
	elif t.net_mode == Tank.NetMode.PUPPET:
		_buf.erase("t%d" % t.net_id)
		t.global_transform = to
		t.turret.rotation.y = float(x[8])
		t.gun.rotation.x = float(x[9])
	PowerPlayFx.paradox_rewind(t, old, to)


func _client_pp(pp: Array) -> void:
	var t := _tank(pp[0])
	if t == null:
		return
	stats.pps += 1
	var id := str(pp[1])
	PowerPlayFx.activate(t, id)
	if id == "ripoff" or id == "demolisher":
		if id == "ripoff":
			AbilityKit.reveal_until[t.team] = INF
		var x: Array = pp[2]
		if t.net_id == my_nid and x.size() >= 5:
			# Your own Controlled Destruction: you fly a local copy; the host's follows its nose.
			var gm := GuidedMissile.new()
			gm.owner_tank = t
			gm.net_visual = true
			gm.player_controlled = t.get_node_or_null("PlayerController") != null
			if id == "demolisher":
				# Missile rain online: no bomb bay, you take the point missile straight away.
				gm.rain = true
				gm.control_time = MissileRain.CONTROL_TIME
			t.get_parent().add_child(gm)
			gm.global_position = Vector3(float(x[0]), float(x[1]), float(x[2]))
			gm._yaw = float(x[3])
			gm._pitch = float(x[4])
			gm._apply_rotation()
			gm.exploded.connect(func() -> void: _det_latch = 4)
			t.kit.guiding = gm


func _client_ents(ht: float, list: Array) -> void:
	var seen := {}
	for e in list:
		var eid := int(e[0])
		seen[eid] = true
		var kind := str(e[1])
		var owner := _tank(e[2])
		var pos := Vector3(float(e[3]), float(e[4]), float(e[5]))
		var quat := Quaternion(float(e[6]), float(e[7]), float(e[8]), float(e[9])).normalized()
		if not _ents.has(eid):
			var proxy: Node3D = null
			if not (kind == "guided" and owner != null and owner.net_id == my_nid):
				proxy = _make_proxy(kind, owner)
			if proxy != null:
				proxy.global_transform = Transform3D(Basis(quat), pos)
			_ents[eid] = [kind, owner, proxy]
		var p = _ents[eid][2]
		if p != null and is_instance_valid(p):
			p.visible = int(e[10]) == 1
			_push("e%d" % eid, [ht, pos, quat, 0.0, 0.0])
	for eid in _ents.keys():
		if seen.has(eid):
			continue
		var rec: Array = _ents[eid]
		_ents.erase(eid)
		_buf.erase("e%d" % eid)
		var owner: Tank = rec[1]
		if rec[0] == "guided" and owner != null:
			AbilityKit.reveal_until[owner.team] = Time.get_ticks_msec() / 1000.0 + AbilityKit.REVEAL_AFTER
			if owner.net_id == my_nid and owner.kit != null and owner.kit.is_guiding():
				owner.kit.guiding._explode(owner.kit.guiding.global_position)
		var p = rec[2]
		if p == null or not is_instance_valid(p):
			continue
		match rec[0]:
			"drone":
				p._explode()
			"missile", "rocket", "guided":
				p._explode(p.global_position)
			_:
				p.queue_free()


func _make_proxy(kind: String, owner: Tank) -> Node3D:
	if owner == null:
		return null
	var parent := owner.get_parent()
	var n: Node3D
	match kind:
		"drone":
			var d := Drone.new()
			d.owner_tank = owner
			d.net_visual = true
			n = d
		"missile", "rocket":
			var mi := Missile.new()
			mi.owner_tank = owner
			mi.net_visual = true
			if kind == "rocket":
				mi.direct = true
				mi.model_scale = 0.7
			n = mi
		"guided":
			var gm := GuidedMissile.new()
			gm.owner_tank = owner
			gm.net_visual = true
			n = gm
		"mine":
			var mn := StickyMine.new()
			mn.owner_tank = owner
			mn.team = owner.team
			mn.net_visual = true
			n = mn
		"clamp":
			var cp := TreadClamp.new()
			cp.owner_tank = owner
			cp.team = owner.team
			cp.net_visual = true
			n = cp
		"repair":
			var rd := RepairDrone.new()
			rd.owner_tank = owner
			rd.net_visual = true
			n = rd
		"skyguard":
			var sg := Skyguard.new()
			sg.owner_tank = owner
			sg.team = owner.team
			sg.net_visual = true
			n = sg
			if owner.kit != null:
				owner.kit.skyguard = sg
		_:
			return null
	n.set_physics_process(false)
	parent.add_child(n)
	n.set_physics_process(false)
	return n


func _push(key: String, rec: Array) -> void:
	var b: Array = _buf.get(key, [])
	if not b.is_empty() and float(b[-1][0]) >= float(rec[0]):
		return
	b.append(rec)
	while b.size() > 12:
		b.pop_front()
	_buf[key] = b


## Pose at the render clock: between the two snapshots around it.
func _sample(key: String) -> Array:
	var b: Array = _buf.get(key, [])
	if b.is_empty():
		return []
	while b.size() > 2 and float(b[1][0]) <= _clock:
		b.pop_front()
	var a: Array = b[0]
	if b.size() == 1 or _clock <= float(a[0]):
		return a
	var c: Array = b[1]
	var span := maxf(float(c[0]) - float(a[0]), 0.001)
	var k := clampf((_clock - float(a[0])) / span, 0.0, 1.0)
	return [_clock, (a[1] as Vector3).lerp(c[1], k), (a[2] as Quaternion).slerp(c[2], k), lerp_angle(float(a[3]), float(c[3]), k), lerpf(float(a[4]), float(c[4]), k)]


func _client_interp(delta: float) -> void:
	if not _clock_ok:
		return
	_clock += delta
	for n in tanks: # untyped: a tank may have been freed
		if not is_instance_valid(n) or n.net_mode != Tank.NetMode.PUPPET:
			continue
		var t: Tank = n
		var s := _sample("t%d" % t.net_id)
		if s.is_empty():
			continue
		t.global_transform = Transform3D(Basis(s[2] as Quaternion), s[1])
		t.turret.rotation.y = float(s[3])
		t.gun.rotation.x = float(s[4])
	for nid in holos.keys():
		var h = holos[nid]
		if not is_instance_valid(h) or h.gone:
			continue
		var hs := _sample("h%d" % nid)
		if hs.is_empty():
			continue
		h.global_transform = Transform3D(Basis(hs[2] as Quaternion), hs[1])
		h.turret.rotation.y = float(hs[3])
		h.gun.rotation.x = float(hs[4])
	_trail_t -= delta
	var trail := _trail_t <= 0.0
	if trail:
		_trail_t = 0.035
	for eid in _ents.keys():
		var rec: Array = _ents[eid]
		var p = rec[2]
		if p == null or not is_instance_valid(p):
			continue
		var s := _sample("e%d" % eid)
		if s.is_empty():
			continue
		p.global_transform = Transform3D(Basis(s[2] as Quaternion), s[1])
		if rec[0] == "missile" or rec[0] == "rocket" or rec[0] == "guided":
			p.scale = Vector3.ONE * (0.7 if rec[0] == "rocket" else 1.0)
			if trail and p.visible:
				Effects.flash(p.get_parent(), p.global_position + p.global_basis.z * (2.6 if rec[0] == "guided" else 0.9), Color(0.68, 0.5, 0.95, 0.45), 1.2 if rec[0] == "guided" else 0.9, 0.5)
		elif rec[0] == "skyguard":
			if p._rotor != null:
				p._rotor.rotate_y(delta * 36.0)
			if p._fan != null:
				p._fan.rotate_x(delta * 60.0)
		elif rec[0] == "drone":
			for r in p._rotors:
				r.rotate_y(delta * 60.0)


func _client_over(m: Dictionary) -> void:
	var g: MatchState = main.game
	if g == null or g.over:
		return
	g.score = [float(m["sc"][0]), float(m["sc"][1])]
	g.kills = [int(m["kl"][0]), int(m["kl"][1])]
	g.stats.clear()
	for s in m.get("st", []):
		var t := _tank(s[0])
		if t != null:
			g.stats[t] = {"kills": int(s[1]), "zone": float(s[2]), "damage": int(s[3]) if s.size() > 3 else 0,
				"assists": int(s[4]) if s.size() > 4 else 0}
	state = "over"
	print("NET client: match over, winner ", int(m["w"]))
	g.forced_winner = int(m["w"]) # credits / XP on match_ended see the host's result
	g._end()
	# The host's winner wins ties the same way everywhere.
	g.winner = int(m["w"])


## The host left, or the connection dropped: say so, then back to the garage.
func _end_online(why: String) -> void:
	if _ending:
		return
	_ending = true
	print("NET end: ", why)
	var data: TankData = null
	var me := _me()
	if me != null and is_instance_valid(me):
		data = me.data
	if _ws != null:
		_ws.close()
	_ws = null
	var tree := get_tree()
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var veil := ColorRect.new()
	veil.color = Color(0, 0.01, 0.04, 0.78)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(veil)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	veil.add_child(box)
	var h := Label.new()
	h.text = "MATCH ENDED"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 54)
	h.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	box.add_child(h)
	var l := Label.new()
	l.text = why + "\nBack to the garage..."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	box.add_child(l)
	tree.root.add_child(layer)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await tree.create_timer(3.5, true, false, true).timeout
	layer.queue_free()
	leave()
	if OS.get_environment("NET_ROLE") != "":
		return
	LoadingScreen.back_to_garage(tree, data)


# ---------------------------------------------------------------- helpers

func _tank(nid) -> Tank:
	var i := int(nid)
	if i >= MirageHologram.NET_BASE:
		var h = holos.get(i)
		return h if (h != null and is_instance_valid(h)) else null
	if i < 0 or i >= tanks.size():
		return null
	var t: Tank = tanks[i]
	return t if is_instance_valid(t) else null


static func _r(x: float) -> float:
	return snappedf(x, 0.01)


static func _r3(x: float) -> float:
	return snappedf(x, 0.001)


static func _v3(a) -> Vector3:
	if not (a is Array) or a.size() < 3:
		return Vector3.ZERO
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
