extends Node
## Dev: the garage menu rework (Daniel, 2026-12-08). Headless, prints PASS/FAIL lines.
## Clean by default (no tank list, stat card or credits), COLLECTION with the stat card,
## PROGRESSION as a horizontal research line with an XP bar, GAME MODE card menu that sets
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
	menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await _frames(4)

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
	_check(menu._tank_buttons.size() == GameConfig.TANKS.size(), "a tile per tank (%d)" % menu._tank_buttons.size())
	var ghost_i := menu._index_of("res://data/tanks/ghost.tres")
	_check(menu._lock_icons[ghost_i].visible and menu._card_bars[ghost_i].visible, "locked research target shows lock + XP strip")
	menu._tank_buttons[ghost_i].pressed.emit()
	await _frames(2)
	_check(menu._play_button.disabled and menu._play_button.text == "LOCKED", "a locked tank on the pad: PLAY says LOCKED")
	_check(GameConfig.tank_path == "res://data/tanks/wasp.tres", "GameConfig keeps the owned tank")
	await _esc()
	_check(not menu._collection.visible and not menu._info.visible, "Esc closes the collection")
	_check(menu._sel == menu._index_of("res://data/tanks/wasp.tres") and not menu._play_button.disabled, "closing goes back to the owned tank, PLAY ready")

	# ---- progression
	(menu._rail_buttons.progression as Button).pressed.emit()
	await _frames(3)
	var prog: PanelContainer = menu._progression
	_check(prog != null and prog.is_visible_in_tree(), "PROGRESSION opens")
	var scroll := prog.find_child("Line", true, false) as ScrollContainer
	var row := prog.find_child("Row", true, false) as HBoxContainer
	_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and row != null, "horizontal research line (scrolls sideways)")
	var states := {}
	var order: Array = []
	if row != null:
		for c in row.get_children():
			if c is Button and c.has_meta("status"):
				states[String(c.get_meta("status"))] = c
				order.append(String(c.get_meta("status")))
	_check(order.size() == GameConfig.TANKS.size(), "every tank on the line (%d)" % order.size())
	_check(states.has("owned") and states.has("research") and states.has("locked") and states.has("shop"), "owned, researching, shop and locked cards (%s)" % ",".join(PackedStringArray(states.keys())))
	_check(order.find("research") > order.rfind("owned") and order.find("locked") > order.find("research"), "line order: owned -> researching -> ... -> locked")
	var xpb: ProgressBar = states.research.find_child("XPBar", true, false) if states.has("research") else null
	_check(xpb != null and absf(xpb.value - 1720.0 / 3000.0) < 0.01, "research card XP bar at 1720/3000 (%.3f)" % (xpb.value if xpb else -1.0))
	var rb := prog.find_child("ResearchBar", true, false) as ProgressBar
	_check(rb != null and rb.value > 0.5, "header research bar")
	(menu._rail_buttons.progression as Button).pressed.emit()
	await _frames(2)
	_check(not prog.visible, "PROGRESSION button again closes it")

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

	GameConfig.play_online = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Credits.file))
	print("GARAGE UI TEST DONE: %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	get_tree().quit(1 if fails > 0 else 0)


func select_offline() -> void:
	menu.select_mode(GameConfig.MODE_ZONE)
