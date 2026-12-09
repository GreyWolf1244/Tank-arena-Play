extends Node
## Dev: tank unlock cinematic (scripts/intro/unlock_cinematic.gd). Headless, prints PASS/FAIL.
## Uses user://progress_unlockcine_test.cfg, never the real profile.

var fails := 0
var phases: Array = []
const ORDER := ["dark", "screen", "spot", "orbit", "tracks", "barrel", "fire", "hero", "continue", "exit"]


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_done(c: UnlockCinematic, limit := 30.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(c) and not c.is_queued_for_deletion() and (Time.get_ticks_msec() - t0) < limit * 1000.0:
		await get_tree().process_frame
	await _frames(3)
	return not is_instance_valid(c)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Credits.file = "user://progress_unlockcine_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	var cfg := ConfigFile.new()
	cfg.set_value("player", "tag", "TestTag")
	cfg.save(Credits.file)
	Progression.set_unlock_all(0)
	Progression.just_unlocked.clear()
	UnlockCinematic.set_enabled(true)
	UnlockCinematic.speed = 6.0
	await _frames(2)

	# 1. Research reaches the cost in a match: READY, and back in the garage nothing plays by itself
	# (Daniel, 2026-12-09); the post-match window says so. The player opens Progression and
	# clicks UNLOCK: the cinematic plays once, the offer after it.
	var r := Progression.add_xp(900)
	_check(r.unlocked.is_empty() and r.ready and Progression.status("wasp") == "ready" and Progression.pending_offer().is_empty(), "XP makes Wasp READY, nothing unlocked (%s)" % [r])
	Progression.match_window = {"total": 900, "target": "wasp", "xp_before": 0, "xp": 900, "cost": 800, "ready": true, "unlocked": [], "converted": 0, "offer_pending": false}
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await _frames(4)
	_check(UnlockCinematic.active == null and UnlockCinematic.started == 0, "returning from the match plays no cinematic")
	_check(_find(menu, "OfferPopup") == null, "and opens no offer")
	_check(menu._xp_window != null, "the post-match window shows instead")
	_check(not Progression.owns("wasp"), "Wasp still waits")
	menu.open_progression()
	await _frames(4)
	var ub := _find(menu, "Unlock_wasp") as Button
	_check(ub != null, "Progression shows UNLOCK on Wasp")
	if ub != null:
		ub.pressed.emit()
	await _frames(2)
	var c: UnlockCinematic = UnlockCinematic.active
	_check(c != null and c.key == "wasp" and UnlockCinematic.started == 1, "clicking UNLOCK starts the cinematic once for Wasp")
	_check(Progression.owns("wasp"), "Wasp owned")
	_check(_find(menu, "OfferPopup") == null, "offer popup waits for the cinematic")
	var g = menu.get_node_or_null("Garage")
	_check(g != null and not g.visible, "garage 3D hidden under the cinematic")
	if ub != null and is_instance_valid(ub):
		ub.pressed.emit() # a second click while it plays does nothing
	await _frames(1)
	_check(UnlockCinematic.started == 1, "double click ignored")
	if c != null:
		c.phase.connect(func(p): phases.append(p))
		phases.append("dark") # emitted in _ready, before we could connect
		var done := await _wait_done(c)
		_check(done, "cinematic ends on its own and frees itself")
		_check(phases == ORDER, "phases fire in order: %s" % [phases])
	await _frames(3)
	_check(UnlockCinematic.started == 1, "played exactly once (%d)" % UnlockCinematic.started)
	_check(_find(menu, "OfferPopup") != null, "offer popup shows after the cinematic")
	_check(menu._progression != null and menu._progression.visible, "Progression page still there under the offer")
	_check(g != null and not g.visible, "garage stays hidden while the page is open")
	_check(Progression.just_unlocked.is_empty(), "just_unlocked cleared")
	# Picking with enough banked XP: READY, still no cinematic.
	var st0 := Progression.state()
	st0.xp = 5000
	Progression._save(st0)
	var pk: String = Progression.pending_offer()[0]
	menu._pick_offer(pk)
	await _frames(3)
	_check(UnlockCinematic.active == null and UnlockCinematic.started == 1 and Progression.status(pk) == "ready", "pick with banked XP -> %s READY, no cinematic" % pk)
	menu.close_panels()
	await _frames(2)
	_check(g.visible and g.process_mode != Node.PROCESS_MODE_DISABLED, "garage back after the page closes")
	# Leave an offer up for the skip test below.
	var st1 := Progression.state()
	st1.offer = ["hamr-9"]
	Progression._save(st1)
	menu._open_offer("")

	# 2. Skip: ignored in the first second, then Esc ends it.
	UnlockCinematic.speed = 1.0
	phases.clear()
	c = UnlockCinematic.play(menu, "lockdown")
	_check(c != null, "play(lockdown)")
	c.phase.connect(func(p): phases.append(p))
	await _frames(2)
	c.skip()
	await _frames(2)
	_check(is_instance_valid(c) and not "skip" in phases, "skip ignored before 1 s")
	await get_tree().create_timer(1.1).timeout
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	var done2 := await _wait_done(c, 5.0)
	_check(done2 and "skip" in phases and "exit" in phases and not "hero" in phases, "Esc skips to the garage (%s)" % [phases])
	_check(_find(menu, "OfferPopup") != null, "offer popup still there after a skip")
	_check(UnlockCinematic.play(menu, "nope") == null, "unknown key -> null")

	# 3. Every tank, fast. No leaked nodes.
	UnlockCinematic.speed = 25.0
	await _frames(5)
	var before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for k in Progression.all_keys():
		phases.clear()
		var ck := UnlockCinematic.play(menu, k)
		if ck == null:
			_check(false, "play %s" % k)
			continue
		ck.phase.connect(func(p): phases.append(p))
		var aabb: AABB = ck._aabb
		var s: float = ck._s
		var ok := await _wait_done(ck, 10.0)
		_check(ok and "hero" in phases and "exit" in phases, "%s plays through (size %.1fx%.1fx%.1f, s %.2f)" % [k, aabb.size.x, aabb.size.y, aabb.size.z, s])
	await _frames(20)
	var after := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_check(after - before <= 2, "no leaked nodes (%d -> %d)" % [before, after])

	# 4. Shop purchase -> the cinematic, then the toast/offer.
	UnlockCinematic.speed = 25.0
	var st := Progression.state()
	st.shop = ["commander"]
	st.offer = []
	st.target = "hamr-9"
	Progression._save(st)
	Credits._save_total(7000)
	var n0 := UnlockCinematic.started
	menu._buy("commander")
	await _frames(2)
	var cb: UnlockCinematic = UnlockCinematic.active
	_check(cb != null and cb.key == "commander" and UnlockCinematic.started == n0 + 1, "shop purchase plays it")
	if cb != null:
		await _wait_done(cb, 10.0)
	_check(Progression.owns("commander"), "Commander owned")

	# 5. Turned off -> nothing plays.
	UnlockCinematic.set_enabled(false)
	_check(UnlockCinematic.play(menu, "wasp") == null, "UNLOCKCINE=0 path plays nothing")
	UnlockCinematic.set_enabled(true)
	menu.queue_free()
	await _frames(3)
	print("UNLOCK CINE TEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)
