extends Node
## Dev: the garage menu rework (Daniel, 2026-12-08). Headless, prints PASS/FAIL lines.
## Clean by default (no tank list, stat card or credits), COLLECTION (owned tanks only) with the
## stat card, PROGRESSION as its own page (cards per offer set, group shots, the research track
## that fills on open, drag to scroll, READY -> UNLOCK), the post-match XP window (not on first
## boot; fills, READY, click opens Progression), GAME MODE card menu that sets
## GameConfig, ONLINE + PLAY opens the online lobby, SHOP shows the credits, Esc closes panels,
## locked tanks lock PLAY. Uses user://progress_garage_ui_test.cfg, never the real profile.
## Run: NO_TAG_PROMPT=1 UNLOCKCINE=0 godot --headless --path . res://tests/garage_ui_test.tscn

var fails := 0
var menu: MainMenu


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _esc() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	get_viewport().push_input(up)
	await _frames(3)


func _click(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	get_viewport().push_input(mv, true)
	await _frames(2)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = p
		ev.global_position = p
		get_viewport().push_input(ev, true)
		await _frames(2)


func _any_tile_visible() -> bool:
	for b in menu._tank_buttons:
		if is_instance_valid(b) and b.is_visible_in_tree():
			return true
	return false


func _ready() -> void:
	Credits.file = "user://progress_garage_ui_test.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "credits", 7400)
	cfg.set_value("progress", "owned", ["strongarm", "wasp", "hamr-9"])
	cfg.set_value("progress", "target", "ghost")
	cfg.set_value("progress", "xp", 1720)
	cfg.set_value("progress", "shop", ["mirage"])
	cfg.set_value("progress", "offer", [])
	cfg.save(Credits.file)
	Progression.set_unlock_all(0)
	GameConfig.tank_path = "res://data/tanks/wasp.tres"
	GameConfig.mode = GameConfig.MODE_ZONE
	GameConfig.play_online = false
	Progression.match_window = {}
	menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await _frames(4)
	_check(menu._xp_window == null and menu.get_node_or_null("XpWindow") == null, "no post-match window on first boot")

	# ---- clean garage
	_check(not _any_tile_visible(), "no tank list by default")
	_check(not menu._info.is_visible_in_tree(), "no stat card by default")
	_check(not menu._credits_box.is_visible_in_tree(), "no credits counter by default")
	_check(menu.get_node_or_null("Rail") != null and menu._rail_buttons.size() == 3, "icon rail with COLLECTION, PROGRESSION, SHOP")
	var big := true
	for k in menu._rail_buttons:
		var b: Button = menu._rail_buttons[k]
		big = big and b.size.x >= 96 and b.size.y >= 96
	_check(big, "rail buttons are touch sized (>= 96 px)")
	_check(menu._play_button.text == "PLAY" and not menu._play_button.disabled, "PLAY ready on an owned tank")

	# ---- collection
	(menu._rail_buttons.collection as Button).pressed.emit()
	await _frames(3)
	_check(menu._collection.is_visible_in_tree() and _any_tile_visible(), "COLLECTION opens the tank tiles")
	_check(menu._info.is_visible_in_tree(), "collection shows the stat card")
	var tile_keys: Array = []
	for b in menu._tank_buttons:
		tile_keys.append(menu._tanks[int(b.get_meta("tank_index"))].key())
	_check(tile_keys == ["strongarm", "wasp", "hamr-9"], "collection shows only owned tanks: %s" % [tile_keys])
	_check(menu._collection.find_child("Tile_ghost", true, false) == null and menu._collection_count.text.begins_with("3 /"), "no locked tiles (%s)" % menu._collection_count.text)
	var ghost_i := menu._index_of("res://data/tanks/ghost.tres")
	menu._select_tank(ghost_i) # a locked tank can still end up on the pad (safety)
	await _frames(2)
	_check(menu._play_button.disabled and menu._play_button.text == "LOCKED", "a locked tank on the pad: PLAY says LOCKED")
	_check(GameConfig.tank_path == "res://data/tanks/wasp.tres", "GameConfig keeps the owned tank")
	await _esc()
	_check(not menu._collection.visible and not menu._info.visible, "Esc closes the collection")
	_check(menu._sel == menu._index_of("res://data/tanks/wasp.tres") and not menu._play_button.disabled, "closing goes back to the owned tank, PLAY ready")

	# ---- progression: its own page
	(menu._rail_buttons.progression as Button).pressed.emit()
	await _frames(2)
	var page: ProgressionPage = menu._progression
	_check(page != null and page.is_visible_in_tree(), "PROGRESSION opens its page")
	await _frames(4)
	var vs := get_viewport().get_visible_rect().size
	_check(page != null and page.get_global_rect().size.is_equal_approx(vs) and page.z_index >= 30, "the page covers the whole screen (%s)" % [page.get_global_rect().size if page else Vector2.ZERO])
	_check(not menu._garage.visible, "no 3D garage under the page")
	var list := Progression.cards()
	_check(page.card_count() == list.size() and page.card_count() >= 5, "a card per set (%d)" % page.card_count())
	var kinds: Array = []
	for i in page.card_count():
		kinds.append(String(page.card(i).get_meta("kind")))
	_check(kinds[0] == "starter" and kinds[1] == "first" and kinds[2] == "offer", "cards start STARTER, FIRST RESEARCH, the legacy offer set (%s)" % [kinds])
	var pics_ok := true
	var states := {}
	for i in page.card_count():
		var c := page.card(i)
		var g := c.find_child("Group", true, false)
		var n := 0
		for ch in g.get_children():
			if ch is TextureRect and String(ch.name).begins_with("Pic_") and ch.texture != null:
				n += 1
		pics_ok = pics_ok and n == (c.get_meta("keys") as Array).size()
		for b in c.find_children("Tank_*", "Button", true, false):
			states[String(b.get_meta("key"))] = String(b.get_meta("status"))
	_check(pics_ok, "every card has a group shot of all its tanks")
	_check(states.size() == GameConfig.TANKS.size(), "every tank has a column (%d)" % states.size())
	_check(states.get("strongarm") == "owned" and states.get("ghost") == "research" and states.get("mirage") == "shop" and states.get("vehement") == "locked", "states: owned / research / shop / locked")
	var scroll := page.find_child("Line", true, false) as ScrollContainer
	_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.get_h_scroll_bar().max_value > scroll.size.x, "cards scroll sideways (%d px of cards)" % (scroll.get_h_scroll_bar().max_value if scroll else 0))
	_check(page.find_child("ResearchBar", true, false) == null and page.find_child("XPBar", true, false) == null, "no XP bar on top: the track is the bar")
	var trk: ProgressionPage.Track = page.track()
	var goal := trk.distance_at(page.goal_progress())
	_check(page.is_animating() and trk.fill < goal, "the track fill animates in (%.0f -> %.0f)" % [trk.fill, goal])
	var t0 := Time.get_ticks_msec()
	while page.is_animating() and Time.get_ticks_msec() - t0 < 6000:
		await _frames(1)
	_check(absf(trk.fill - goal) < 1.0 and goal > 0.0, "fill lands on the research progress (%.0f)" % trk.fill)
	# goal = card index of Ghost + 1720/3000 of the way around it
	var gi := -1
	for i in list.size():
		if "ghost" in list[i].keys:
			gi = i
	_check(absf(page.goal_progress() - (gi + 1720.0 / 3000.0)) < 0.001, "track progress %.3f (Ghost card %d)" % [page.goal_progress(), gi])
	_check(trk.distance_at(gi) < goal and goal < trk.distance_at(gi + 1), "fill ends inside the Ghost card's wrap")
	# Drag to scroll (mouse here; touch arrives as emulated mouse).
	scroll.scroll_horizontal = 0
	var a := scroll.get_global_rect().get_center()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = a
	ev.global_position = a
	get_viewport().push_input(ev, true)
	await _frames(2)
	for k in 6:
		var mv := InputEventMouseMotion.new()
		mv.position = a - Vector2(60.0 * (k + 1), 0)
		mv.global_position = mv.position
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(mv, true)
		await _frames(1)
	var up := ev.duplicate()
	up.pressed = false
	up.position = a - Vector2(360, 0)
	up.global_position = up.position
	get_viewport().push_input(up, true)
	await _frames(3)
	_check(scroll.scroll_horizontal >= 300, "dragging scrolls the cards (%d)" % scroll.scroll_horizontal)
	_check(menu._overlay == null and menu._progression != null, "a drag that ends on a card doesn't press it")
	# Shop tank column opens the shop over the page; Esc back to the page.
	var mir := page.find_child("Tank_mirage", true, false) as Button
	mir.pressed.emit()
	await _frames(2)
	_check(menu._overlay != null and menu._overlay.name == "ShopPanel" and menu._progression != null, "IN THE SHOP tank opens the shop over the page")
	await _esc()
	_check(menu._overlay == null and menu._progression != null and menu._progression.visible, "Esc closes the shop, back on the page")
	await _esc()
	_check(menu._progression == null and menu._garage.visible, "Esc closes the page, garage back")
	(menu._rail_buttons.progression as Button).pressed.emit()
	await _frames(3)
	var back := menu._progression.find_child("Back", true, false) as Button
	_check(back != null and back.size.y >= 60, "GARAGE back button, touch sized")
	back.pressed.emit()
	await _frames(2)
	_check(menu._progression == null, "GARAGE button closes the page")
	menu.open_progression()
	await _frames(4)
	var sc2 := menu._progression.find_child("Line", true, false) as ScrollContainer
	sc2.scroll_horizontal = 0
	var wh := InputEventMouseButton.new()
	wh.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wh.pressed = true
	wh.position = sc2.get_global_rect().get_center()
	wh.global_position = wh.position
	get_viewport().push_input(wh, true)
	await _frames(2)
	_check(sc2.scroll_horizontal > 0, "mouse wheel scrolls the cards sideways (%d)" % sc2.scroll_horizontal)
	(menu._progression.find_child("Tank_strongarm", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(menu._progression == null and menu._sel == menu._index_of("res://data/tanks/strongarm.tres") and GameConfig.tank_path.ends_with("strongarm.tres"), "tapping an owned tank puts it on the pad and returns to the garage")
	menu._select_tank(menu._index_of("res://data/tanks/wasp.tres"))

	# ---- game mode
	_check(menu._mode_label.text == "ZONE CONTROL", "GAME MODE button shows the mode (%s)" % menu._mode_label.text)
	menu._mode_button.pressed.emit()
	await _frames(3)
	_check(menu._mode_menu.visible and menu._mode_cards.size() == 3, "mode menu opens with 3 cards")
	var ids := []
	for c in menu._mode_cards:
		ids.append(c[0])
	_check(ids == ["online", GameConfig.MODE_ZONE, GameConfig.MODE_TDM], "cards: ONLINE, ZONE CONTROL, TEAM DEATHMATCH")
	var arts := true
	for c in menu._mode_cards:
		var tr: TextureRect = null
		for ch in (c[1] as Button).get_children():
			if ch is TextureRect:
				tr = ch
		arts = arts and tr != null and tr.texture != null
	_check(arts, "every mode card has its picture")
	menu._hover_mode(2)
	_check(menu._mode_desc.text.begins_with("TEAM DEATHMATCH"), "hover shows the description")
	(menu._mode_cards[2][1] as Button).pressed.emit()
	await _frames(2)
	_check(GameConfig.mode == GameConfig.MODE_TDM and not GameConfig.play_online and menu._mode_label.text == "TEAM DEATHMATCH", "TDM card -> GameConfig.mode tdm")
	_check((menu._mode_cards[2][1] as Button).button_pressed and not (menu._mode_cards[1][1] as Button).button_pressed, "selected card highlighted")
	await get_tree().create_timer(0.6).timeout
	_check(not menu._mode_menu.visible, "menu folds away after picking")
	menu.open_mode_menu()
	(menu._mode_cards[1][1] as Button).pressed.emit()
	await _frames(2)
	_check(GameConfig.mode == GameConfig.MODE_ZONE and not GameConfig.play_online, "ZONE card -> GameConfig.mode zone")
	(menu._mode_cards[0][1] as Button).pressed.emit()
	await _frames(2)
	_check(GameConfig.play_online and menu._mode_label.text == "ONLINE", "ONLINE card -> play_online")
	await get_tree().create_timer(0.5).timeout # the ONLINE pick folds it away
	menu.open_mode_menu()
	await _frames(3)
	_check(menu._mode_menu.visible, "mode menu open again")
	await _esc()
	await get_tree().create_timer(0.3).timeout
	_check(not menu._mode_menu.visible, "Esc closes the mode menu")
	menu._play_button.pressed.emit()
	await _frames(3)
	var lobby := menu.get_node_or_null("Online") as OnlineLobby
	_check(lobby != null, "ONLINE + PLAY opens the online lobby")
	if lobby != null:
		_check(lobby._mode == GameConfig.MODE_ZONE, "lobby starts on the garage's last offline mode (%s)" % lobby._mode)
		lobby._close()
		await _frames(2)
	select_offline()

	# ---- shop (a real click at the SHOP icon, right after the mode menu closed)
	menu._mode_button.pressed.emit()
	await _frames(3)
	await _esc()
	await get_tree().create_timer(0.3).timeout
	await _click((menu._rail_buttons.shop as Button).get_global_rect().get_center())
	_check(menu._overlay != null and menu._overlay.name == "ShopPanel", "SHOP opens")
	_check(menu._credits_box.is_visible_in_tree() and menu._credits_label.text == "7,400", "credits counter shows in the shop (%s)" % menu._credits_label.text)
	await _esc()
	_check(menu._overlay == null and not menu._credits_box.visible, "Esc closes the shop, credits hidden again")
	_check(not menu.back(), "nothing left to close")

	# ---- READY: no auto unlock; the page shows UNLOCK, click -> unlocked (cinematic off here) + offer
	Progression.add_xp(3000 - 1720)
	_check(Progression.status("ghost") == "ready" and not Progression.owns("ghost"), "Ghost READY, not owned")
	menu._refresh_progress()
	_check(menu._prog_alert.visible, "PROGRESSION icon shows the ! badge")
	menu.open_progression()
	await _frames(4)
	var ub := menu._progression.find_child("Unlock_ghost", true, false) as Button
	_check(ub != null and ub.size.y >= 48, "ready tank has a big UNLOCK button")
	_check(menu._progression.find_child("UnlockTop", true, false) != null, "and one in the top bar")
	ub.pressed.emit()
	await _frames(4)
	_check(Progression.owns("ghost"), "UNLOCK unlocks Ghost")
	_check(menu._overlay != null and menu._overlay.name == "OfferPopup", "then the next offer")
	_check(menu._progression != null and menu._progression.visible, "page still under the offer")
	var offer := Progression.pending_offer()
	(menu._overlay.find_child("Pick_%s" % offer[0], true, false) as Button).pressed.emit()
	await _frames(4)
	_check(Progression.target() == offer[0] and not Progression.owns(offer[0]), "pick -> researching %s, not unlocked" % offer[0])
	await _esc()
	menu._rail_buttons.collection.pressed.emit()
	await _frames(3)
	_check(menu._collection.find_child("Tile_ghost", true, false) != null and menu._tank_buttons.size() == 4, "Ghost tile in the collection now")
	await _esc()

	# ---- post-match window: back from a match (new menu, like a scene change)
	var before := Progression.xp()
	var cost := Progression.xp_cost(Progression.target())
	Progression.add_xp(cost) # the "match": now ready
	Progression.match_window = {"total": cost, "target": Progression.target(), "xp_before": before, "xp": Progression.xp(), "cost": cost, "ready": true, "unlocked": [], "converted": 0, "offer_pending": false}
	menu.queue_free()
	await _frames(2)
	XpWindow.speed = 3.0
	menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await _frames(3)
	var w: XpWindow = menu._xp_window
	_check(w != null and is_instance_valid(w), "post-match window shows after a match")
	_check(Progression.match_window.is_empty(), "taken once")
	_check(w != null and w.global_position.x < 200.0 and w.global_position.y > 400.0, "on the left of the garage (%s)" % [w.global_position if w else Vector2.ZERO])
	await get_tree().create_timer(0.9).timeout
	var mid := w.bar_value()
	_check(mid > float(before) / cost - 0.001 and mid < 1.0, "bar mid-fill (%.2f)" % mid)
	await get_tree().create_timer(0.7).timeout
	_check(w.is_ready_shown() and w.bar_value() >= 0.999, "full: READY TO UNLOCK shown")
	_check((w.find_child("Ready", true, false) as Label).text.contains("open Progression"), "says open Progression")
	await _click(w.get_global_rect().get_center() + Vector2(-120, 20))
	await _frames(3)
	_check(menu._progression != null and not is_instance_valid(w), "clicking it opens Progression and closes it")
	await _esc()
	# Auto hide, and nothing for a match that paid nothing.
	var w2 := menu.show_xp_window({"total": 200, "target": Progression.target(), "xp_before": 0, "xp": 200, "cost": 3000, "ready": false})
	XpWindow.speed = 12.0
	await get_tree().create_timer(1.2).timeout
	_check(not is_instance_valid(w2), "auto-hides after a few seconds")
	XpWindow.speed = 1.0

	GameConfig.play_online = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	print("GARAGE UI TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)


func select_offline() -> void:
	menu.select_mode(GameConfig.MODE_ZONE)
