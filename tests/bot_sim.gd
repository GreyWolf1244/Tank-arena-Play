extends Node
## Headless check for bots: runs the 5v5 match with an idle player and prints how the bots
## are doing every 10 simulated seconds (states, kills, score, zone, stuck tanks).
##   godot --headless --path . res://tests/bot_sim.tscn

var SIM_SECONDS := int(OS.get_environment("SIM_SECONDS")) if OS.get_environment("SIM_SECONDS") != "" else 90
var main: Node
var frame := 0
var shots := 0
var hits := 0
var abilities := {}
var heals := {"pulse_hits": 0, "pulse_hp": 0, "drone_hp": 0} ## Pulse: allies healed by the pulse, HP from pulses and drones
var vehement := {"mine_hits": 0, "mine_dmg": 0, "overcharged_pens": 0} ## Vehement: mine damage, overcharged penetrations
var enforcer := {"shocks": 0, "clamped": 0, "electric_pens": 0} ## Enforcer: shocks set off, clamps latched, damaging charged rounds
var relentless := {"emps": 0, "caught": 0, "stopped": 0, "aps_hits": 0} ## Relentless: EMPs fired, enemies caught, Power Plays stopped, chain-gun hits
var mirage := {"deploys": 0, "holo_shots": 0, "fake_hits": 0, "shot_at_holos": 0, "holos_shot_down": 0, "timed_out": 0, "real_me": 0} ## Mirage
var lockdown := {"tanks": 0, "deploys": 0, "pierce_shots": 0, "pierce_hits": 0, "pierce_dmg": 0, "shoot_move": 0} ## Lockdown
var scatter := {"salvos": 0, "pellets": 0, "pellet_hits": 0, "nail_hits": 0, "nail_dmg": 0, "blasts": 0, "blast_dmg": 0} ## Scatter
var paradox := {"stamps": 0, "rewinds": 0, "expired": 0, "residue_soaked": 0, "residue_hits": 0, "residue_dmg": 0, "shot_at_residue": 0} ## Paradox
var last_pos := {}
var map_use := {"samples": 0, "high": 0, "tunnel": 0, "tanks_high": {}, "tanks_tunnel": {}, "parked_max": 0} ## 2026-12-23 map: decks / tunnels
var still := {}
## Where the fighting happens: landed hits on tanks (at the target) and kills (at the victim),
## by third of the field across X (left x < -SIZE/6, centre, right x > SIZE/6).
var fights := {"hit": [0, 0, 0], "kill": [0, 0, 0]}
var lane_pos := {"in": 0, "out": 0, "flank_in": 0, "flank_n": 0, "states": {}} ## laned bots: samples inside their lane's third


func _third(p: Vector3) -> int:
	var s := 340.0
	if main != null and main.arena != null and "size" in main.arena:
		s = float(main.arena.get("size"))
	return 0 if p.x < -s / 6.0 else (2 if p.x > s / 6.0 else 1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # a match that ends early pauses the tree: still report
	if OS.get_environment("SIM_MODE") == "tdm":
		GameConfig.mode = GameConfig.MODE_TDM
	if OS.get_environment("SIM_TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("SIM_TANK")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Events.shot_fired.connect(func(_t): shots += 1)
	Events.shell_hit.connect(func(i):
		var tg = i.get("target")
		if tg is Tank and not (tg is MirageHologram) and is_instance_valid(tg) and int(i.get("damage", 0)) > 0:
			fights.hit[_third(tg.global_position)] += 1)
	Events.tank_destroyed.connect(func(v, _k):
		if v is Tank and not (v is MirageHologram):
			fights.kill[_third(v.global_position)] += 1)
	Events.shell_hit.connect(func(i): if i.target != null: hits += 1)
	Events.ability_used.connect(func(_t, n): abilities[n] = abilities.get(n, 0) + 1)
	Events.shell_hit.connect(func(i):
		if i.get("source", "") == "mine":
			vehement.mine_hits += 1
			vehement.mine_dmg += i.damage
		elif i.get("overcharged", false) and i.result == ArmorMath.Result.PENETRATION:
			vehement.overcharged_pens += 1)
	Events.tank_shocked.connect(func(_t, _by): enforcer.shocks += 1)
	Events.ability_used.connect(func(_t, n): if n == "EMP Heaven": relentless.emps += 1)
	Events.tank_emped.connect(func(_t, _by, what):
		relentless.caught += 1
		if what != "":
			relentless.stopped += 1)
	Events.shell_hit.connect(func(i): if i.get("source", "") == "aps" and i.target != null: relentless.aps_hits += 1)
	Events.tank_clamped.connect(func(_t, _by): enforcer.clamped += 1)
	Events.ability_used.connect(func(_t, n):
		if n == "Holographic Copies":
			mirage.deploys += 1
		elif n == "The real me":
			mirage.real_me += 1)
	Events.shot_fired.connect(func(t): if t is MirageHologram: mirage.holo_shots += 1)
	Events.shell_hit.connect(func(i):
		if i.get("fake", false) and i.target is Tank:
			mirage.fake_hits += 1
		if i.target is MirageHologram and not i.get("fake", false):
			mirage.shot_at_holos += 1)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is MirageHologram:
			(n as MirageHologram).tree_exiting.connect(func() -> void:
				var h := n as MirageHologram
				if h.gone_why == "shot":
					mirage.holos_shot_down += 1
				elif h.gone_why == "time":
					mirage.timed_out += 1))
	Events.ability_used.connect(func(_t, n):
		if n == "Locked and loaded":
			lockdown.deploys += 1
		elif n == "Shoot and move":
			lockdown.shoot_move += 1)
	Events.shell_hit.connect(func(i):
		if i.get("pierce", false):
			lockdown.pierce_shots += 1
			if i.target is Tank:
				lockdown.pierce_hits += 1
				lockdown.pierce_dmg += int(i.damage))
	Events.shell_hit.connect(func(i): if i.get("electric", false) and i.damage > 0: enforcer.electric_pens += 1)
	Events.ability_used.connect(func(_t, n): if n == "Hit the nail on the head": scatter.salvos += 1)
	Events.shell_hit.connect(func(i):
		var sh = i.get("shooter")
		if not (sh is Tank) or sh.data.key() != "scatter":
			return
		var src := String(i.get("source", ""))
		if src == "" and i.target is Tank:
			scatter.pellet_hits += 1
		elif src == "nail":
			scatter.nail_hits += 1
			scatter.nail_dmg += int(i.damage)
		elif src == "explosive":
			scatter.blasts += 1
			scatter.blast_dmg += int(i.damage))
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Shell and (n as Shell).explosive:
			scatter.pellets += 1)
	Events.ability_used.connect(func(t, n):
		if n == "Rewind":
			paradox.stamps += 1
		elif n == "Temporal residue":
			paradox.rewinds += 1)
	Events.shell_hit.connect(func(i):
		if i.get("source", "") == "residue":
			paradox.residue_hits += 1
			paradox.residue_dmg += int(i.damage)
		elif i.target is ParadoxAfterimage and i.get("source", "") == "":
			paradox.shot_at_residue += 1)
	Events.tank_healed.connect(func(t, amount, healer):
		if healer == t:
			heals.drone_hp += amount
		else:
			heals.pulse_hits += 1
			heals.pulse_hp += amount)


func _physics_process(_delta: float) -> void:
	frame += 1
	var g: MatchState = main.game
	if frame % 60 == 0:
		for t in get_tree().get_nodes_in_group("tanks"):
			if t.alive and t.get_node_or_null("Bot") != null and not (t is MirageHologram):
				map_use.samples += 1
				var tp: Vector3 = t.global_position
				var lb := t.get_node("Bot") as BotController
				if lb.lane != "":
					var inl := _third(tp) == _third(Vector3(lb._lane_x, 0, 0))
					lane_pos["in" if inl else "out"] += 1
					if lb._lane_kind == "flank":
						lane_pos.flank_n += 1
						if inl:
							lane_pos.flank_in += 1
						else:
							var sn := lb.get_state_name()
							lane_pos.states[sn] = int(lane_pos.states.get(sn, 0)) + 1
				if tp.y > 1.8:
					map_use.high += 1
					map_use.tanks_high[t.name] = true
				elif not t.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(tp + Vector3(0, 2.5, 0), tp + Vector3(0, 9.0, 0), Tank.LAYER_WORLD)).is_empty():
					map_use.tunnel += 1
					map_use.tanks_tunnel[t.name] = true
		for t in get_tree().get_nodes_in_group("tanks"):
			var p: Vector3 = t.global_position
			if t.is_immobilized():
				still[t] = 0 # clamped or shocked by an Enforcer: held still on purpose, not parked
			elif last_pos.has(t) and t.alive and p.distance_to(last_pos[t]) < 0.3:
				still[t] = still.get(t, 0) + 1
				var bt := t.get_node_or_null("Bot") as BotController
				if OS.get_environment("PARK_DEBUG") != "" and bt != null and still[t] >= 2:
					print("  still%d %s %s thr=%.2f st=%.2f spd=%.2f rev=%.1f/%.0f back=%.1f settle=%.1f moved=%.2f" % [still[t], t.name, bt.get_state_name(), t.intent.throttle, t.intent.steer, t.current_speed, bt._reverse_t, bt._reverse_dir, bt._backoff_t, bt._settle_t, p.distance_to(last_pos[t])])
			else:
				still[t] = 0
			last_pos[t] = p
	if frame % 600 == 0:
		var states := {}
		var stuck := []
		var parked := 0
		var parked_names := []
		for t in get_tree().get_nodes_in_group("tanks"):
			var bot := t.get_node_or_null("Bot") as BotController
			if bot:
				var s := bot.get_state_name() if t.alive else "DEAD"
				states[s] = states.get(s, 0) + 1
				if still.get(t, 0) >= 4 and t.alive:
					parked += 1
					parked_names.append("%s:%s" % [t.name, bot.get_state_name()])
					if OS.get_environment("PARK_DEBUG") != "":
						print("  PARKED %s thr=%.2f steer=%.2f spd=%.2f tgt=%s settle=%.1f shuf=%.1f cover=%s pos=%s reload=%.1f" % [t.name, t.intent.throttle, t.intent.steer, t.current_speed, bot.target != null, bot._settle_t, bot._shuffle_t, bot._cover, Vector3i(t.global_position), t.reload_left])
				if still.get(t, 0) >= 6 and bot.state != BotController.State.CAPTURE and bot.state != BotController.State.FIGHT:
					stuck.append("%s@%s" % [t.name, Vector3i(t.global_position)])
		var where := []
		for n in get_tree().get_nodes_in_group("tanks"):
			var tk := n as Tank
			var bc := tk.get_node_or_null("Bot") as BotController
			if tk.alive and (Vector2(tk.global_position.x, tk.global_position.z).length() < 14.0 or (bc != null and bc.state == BotController.State.CAPTURE)):
				where.append("%s@%s%s wp=%s/%s next=%s spd=%.1f" % [tk.name, Vector3i(tk.global_position), "" if bc == null else bc.get_state_name(), bc._path_i if bc else -1, bc._path.size() if bc else -1, (Vector3i(bc._path[bc._path_i]) if bc and bc._path_i < bc._path.size() else null), tk.current_speed])
		print("capturers ", where)
		var lds := []
		for n in get_tree().get_nodes_in_group("tanks"):
			var tk := n as Tank
			if tk.kit != null and tk.kit.id == "lockdown":
				var bc := tk.get_node_or_null("Bot") as BotController
				var f: Tank = null if bc == null else (bc.target if bc.target != null else bc.foe)
				lds.append("%s m%d st%d f=%s" % [tk.name, tk.kit.marks, tk.kit.ld_state, "-" if f == null or not is_instance_valid(f) else "%.0fm" % f.global_position.distance_to(tk.global_position)])
		lockdown.tanks = lds.size()
		if not lds.is_empty():
			print("lockdowns ", lds)
		if OS.get_environment("LANE_DEBUG") != "":
			var lp := []
			for n in get_tree().get_nodes_in_group("tanks"):
				var tk := n as Tank
				var bc := tk.get_node_or_null("Bot") as BotController
				if bc != null and bc.lane != "" and tk.alive:
					lp.append("%s%d:%s(%.0f,%.0f,%.0f)%s" % ["B" if tk.team == 0 else "R", tk.team, bc.lane.substr(0, 1), tk.global_position.x, tk.global_position.y, tk.global_position.z, bc.get_state_name()])
			print("lanes ", lp)
		map_use.parked_max = maxi(map_use.parked_max, parked)
		print("t=%ds score=%d-%d kills=%d-%d capture=%.2f owner=%d shots=%d hits=%d states=%s parked=%d %s stuck=%s" % [
			frame / 60, g.score[0], g.score[1], g.kills[0], g.kills[1], g.capture, g.zone_owner, shots, hits, states, parked, parked_names, stuck])
	if frame >= SIM_SECONDS * 60 or g.over:
		var ghost := {}
		for n in get_tree().get_nodes_in_group("tanks"):
			var tk := n as Tank
			if tk.kit != null and tk.kit.id == "ghost":
				for k in tk.kit.cloak_breaks:
					ghost[k] = int(ghost.get(k, 0)) + int(tk.kit.cloak_breaks[k])
		print("GHOST cloaks ended by: ", ghost)
		print("MAP USE samples=%d high=%d (%.0f%%) tunnel=%d (%.0f%%) bots_on_high_ground=%d bots_through_tunnels=%d parked_max=%d" % [map_use.samples, map_use.high, 100.0 * map_use.high / maxi(map_use.samples, 1), map_use.tunnel, 100.0 * map_use.tunnel / maxi(map_use.samples, 1), map_use.tanks_high.size(), map_use.tanks_tunnel.size(), map_use.parked_max])
		var fh: Array = fights.hit
		var fk: Array = fights.kill
		var ft := [fh[0] + fk[0], fh[1] + fk[1], fh[2] + fk[2]]
		var tot := maxi(ft[0] + ft[1] + ft[2], 1)
		var lanes := {}
		for n in get_tree().get_nodes_in_group("tanks"):
			var bc := (n as Node).get_node_or_null("Bot")
			if bc != null and "lane" in bc:
				lanes[bc.lane] = int(lanes.get(bc.lane, 0)) + 1
		print("LANE POS laned bots in their lane's third %d/%d, flankers %d/%d, flankers out of lane by state %s" % [lane_pos.in, lane_pos.in + lane_pos.out, lane_pos.flank_in, lane_pos.flank_n, lane_pos.states])
		print("FIGHTS left/centre/right hits=%s kills=%s share=%.0f%%/%.0f%%/%.0f%% lanes=%s" % [fh, fk, 100.0 * ft[0] / tot, 100.0 * ft[1] / tot, 100.0 * ft[2] / tot, lanes])
		print("SIM DONE over=", g.over, " winner=", g.winner, " abilities=", abilities, " heals=", heals, " vehement=", vehement, " burn_dmg=", Burn.total_damage, " enforcer=", enforcer, " clamps fired/latched=%d/%d" % [TreadClamp.fired, TreadClamp.latched], " relentless=", relentless, " mirage=", mirage, " lockdown=", lockdown, " scatter=", scatter, " paradox=", _paradox_report(), " titan=", _titan_report(), " mimic=", _mimic_report(), " ram=", _ram_report())
		get_tree().quit()


## Paradox totals from every Paradox kit and the afterimages still around.
func _paradox_report() -> Dictionary:
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t != null and t.kit != null and t.kit.id == "paradox" and not (t is MirageHologram):
			paradox.expired += int(t.kit.rw_ends.get("expired", 0))
	paradox.residue_soaked = ParadoxAfterimage.total_absorbed
	return paradox


## Titan: Hold the Lines fired, hits the walls absorbed, how they ended, best Return Fire seen.
func _titan_report() -> Dictionary:
	var out := {"tanks": 0, "holds": 0, "absorbed": 0, "absorbed_dmg": 0, "ends": {}}
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t != null and t.kit != null and t.kit.id == "titan" and not (t is MirageHologram):
			out.tanks += 1
			out.holds += t.kit.tt_holds
			out.absorbed += t.kit.tt_absorbed
			out.absorbed_dmg += t.kit.tt_absorbed_dmg
			for k in t.kit.tt_ends:
				out.ends[k] = int(out.ends.get(k, 0)) + int(t.kit.tt_ends[k])
	return out


## Mimic: Adaptabilities fired, by class, how they ended, HP healed.
func _mimic_report() -> Dictionary:
	var out := {"tanks": 0, "adapts": 0, "ends": {}, "healed": 0}
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t != null and t.kit != null and t.kit.id == "mimic" and not (t is MirageHologram):
			out.tanks += 1
			out.adapts += t.kit.mm_uses
			out.healed += t.kit.mm_healed
			for k in t.kit.mm_ends:
				out.ends[k] = int(out.ends.get(k, 0)) + int(t.kit.mm_ends[k])
	return out


## Ram: boosts, Explosive contacts, their bonus damage, extensions, how boosts ended.
func _ram_report() -> Dictionary:
	var out := {"tanks": 0, "boosts": 0, "blasts": 0, "bonus_dmg": 0, "ends": {}, "bot_charges": 0}
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t != null and t.kit != null and t.kit.id == "ram" and not (t is MirageHologram):
			out.tanks += 1
			out.boosts += t.kit.rm_uses
			out.blasts += t.kit.rm_blasts
			out.bonus_dmg += t.kit.rm_bonus_dmg
			for k in t.kit.rm_ends:
				out.ends[k] = int(out.ends.get(k, 0)) + int(t.kit.rm_ends[k])
			for c in t.get_children():
				if c is BotController:
					out.bot_charges += (c as BotController).ram_charges
	return out
