class_name MatchReset
extends RefCounted
## Puts a match back to a clean start after a cinematic (the broadcast intro, the team intro).
## Daniel saw matches start with a tank on fire, enemies still marked, voice lines from the
## intro's staged fight and scores that weren't zero; everything a staged fight can leave
## behind is cleared here, in one place, right before control is handed over:
##  - every tank: Tank.reset_for_match() (spawn, full HP, no pending respawn, no ghost) and
##    AbilityKit.reset_all() (charge, marks, Duo/Ripoff/Vehement/Pulse counters, buffs, Overcharge)
##  - static marks: AbilityKit.marked_until (You can't hide) and reveal_until (Ripoff)
##  - things in the world: shells, missiles, guided missiles, drones, repair drones, Skyguards,
##    sticky mines, Burn fire, flares, tread clamps (flying or latched), electric arcs,
##    floating combat text, Mirage holograms
##  - Enforcer statuses on every tank: clamp, Electric Charge buildup, shock (Tank.clear_status)
##  - MatchState: clock, score, kills, zone, kill feed, per-tank stats (MVP)
##  - crew chief (Callouts): no line playing, cooldowns and one-offs cleared
##  - HUD damage ghosts / flashes, player camera shake and kick
##  - bot controllers back to a fresh plan


## Node types that only exist because of play and must not survive a reset.
static func is_play_leftover(n: Node) -> bool:
	return n is Shell or n is ExplosionFx or n is Missile or n is GuidedMissile or n is MissileRain or n is Drone or n is RepairDrone \
		or n is Skyguard or n is StickyMine or n is Burn or n is PowerPlayFx.Flare \
		or n is TreadClamp or n is ElectricArcs or n is MirageHologram or n is PowerPlayFx.TimestampMarker


static func reset(main: Node) -> void:
	var tree := main.get_tree()
	# Things in the air and on fire first (a mine stuck to a tank is the tank's child).
	var doomed: Array[Node] = []
	_collect(main, doomed)
	for n in doomed:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	AbilityKit.marked_until.clear()
	AbilityKit.reveal_until = [0.0, 0.0]
	for n in tree.get_nodes_in_group("tanks"):
		var t := n as Tank
		t.reset_for_match()
		if t.kit != null:
			t.kit.reset_all()
		t.hp = t.data.max_hp
		t.hp_changed.emit(t.hp, t.data.max_hp)
		for c in t.get_children():
			if c is BotController:
				(c as BotController).reset_plan()
	var g: MatchState = main.get("game")
	if g != null:
		g.time_left = MatchState.DURATION
		g.score = [0.0, 0.0]
		g.kills = [0, 0]
		g.capture = 0.0
		g.zone_owner = -1
		g.contested = false
		g.in_zone = [0, 0]
		g.kill_feed.clear()
		g.clear_tracking()
		g.over = false
		g.winner = -1
	var crew := main.get_node_or_null("Callouts") as Callouts
	if crew != null:
		crew.reset()
	var hud = main.get("hud")
	if hud != null and hud.has_method("reset_state"):
		hud.reset_state()
	var cam = main.get("camera")
	if cam is TankCamera:
		(cam as TankCamera).fx.reset()


static func _collect(n: Node, out: Array[Node]) -> void:
	for c in n.get_children():
		if is_play_leftover(c):
			out.append(c)
			continue
		# Floating combat text ("-320", "BURN", "+500") from Effects.floating_text.
		if c is Label3D and (c as Label3D).fixed_size and (c as Label3D).no_depth_test:
			out.append(c)
			continue
		_collect(c, out)


## For tests: what a reset should have cleared, as a list of problems (empty = clean).
static func audit(main: Node, check_visible := true) -> PackedStringArray:
	var bad := PackedStringArray()
	var left: Array[Node] = []
	_collect(main, left)
	for n in left:
		if not n.is_queued_for_deletion():
			bad.append("leftover %s (%s)" % [n.name, n.get_class()])
	if not AbilityKit.marked_until.is_empty():
		bad.append("marked_until not empty")
	if AbilityKit.reveal_until[0] > 0.0 or AbilityKit.reveal_until[1] > 0.0:
		bad.append("reveal_until set")
	for n in main.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.hp != t.data.max_hp:
			bad.append("%s hp %d/%d alive=%s" % [t.name, t.hp, t.data.max_hp, t.alive])
		if t.global_position.distance_to(t._spawn_transform.origin) > 0.5:
			bad.append("%s not at spawn (%.1f m)" % [t.name, t.global_position.distance_to(t._spawn_transform.origin)])
		if Burn.is_burning(t) or t.get_node_or_null(Burn.NODE_NAME) != null:
			bad.append("%s burning" % t.name)
		if AbilityKit.is_marked(t):
			bad.append("%s marked" % t.name)
		if t.kit != null and not t.kit.is_fresh():
			bad.append("%s kit not fresh (charge %.2f marks %d overcharged %s)" % [t.name, t.kit.charge, t.kit.marks, t.kit.overcharged])
		if t.clamped_left > 0.0 or t.shock > 0.0 or t.stunned_left > 0.0:
			bad.append("%s status clamp %.1f shock %.0f stun %.1f" % [t.name, t.clamped_left, t.shock, t.stunned_left])
		if t.invulnerable:
			bad.append("%s invulnerable" % t.name)
		if check_visible and not t.visible:
			bad.append("%s hidden" % t.name)
	var g: MatchState = main.get("game")
	if g != null:
		if g.score[0] != 0.0 or g.score[1] != 0.0 or g.kills[0] != 0 or g.kills[1] != 0:
			bad.append("score %s kills %s" % [g.score, g.kills])
		if not g.stats.is_empty() or not g.kill_feed.is_empty():
			bad.append("stats/kill feed not empty")
		if g.time_left != MatchState.DURATION and g.time_left < MatchState.DURATION - 1.0:
			bad.append("clock %.1f" % g.time_left)
	return bad
