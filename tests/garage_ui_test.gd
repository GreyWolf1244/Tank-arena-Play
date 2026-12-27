extends Node
## Dev: the garage menu rework (Daniel, 2026-12-08). Headless, prints PASS/FAIL lines.
## Clean by default (no tank list, stat card or credits), Daniel's rail badges, COLLECTION as its own
## page (owned tanks as a left list, tank card on the right, tap = on the pad, SELECT, Esc/back), PROGRESSION as its own page (cards per offer set, group shots, the research track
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

	# ---- rail icons: Daniel's badges, transparent around the shape
	for k in ["collection", "progression", "shop"]:
		var ic := (menu._rail_buttons[k] as Button).get_node_or_null("Icon") as TextureRect
		var img: Image = ic.texture.get_image() if ic != null and ic.texture != null else null
		var ok := img != null and img.get_width() >= 120
		if ok:
			if img.is_compressed():
				img.decompress()
			var corner := img.get_pixel(0, 0).a + img.get_pixel(img.get_width() - 1, img.get_height() - 1).a
			var mid := img.get_pixel(img.get_width() / 2, img.get_height() / 2).a
			ok = corner < 0.1 and mid > 0.9
		_check(ok, "%s icon is Daniel's badge, background keyed out" % k)
	_check(menu._shop_badge.get_parent() == menu._rail_buttons.shop and menu._shop_badge.visible and menu._shop_badge.text == "1", "SHOP count badge still on the icon (%s)" % menu._shop_badge.text)

	# ---- SETTINGS: gear top right, Tank models Detailed / Classic, live on the pad
	await _settings_checks()

	# ---- collection: its own page
	(menu._rail_buttons.collection as Button).pressed.emit()
	await _frames(4)
	var cp: CollectionPage = menu._collection
	_check(cp != null and cp.is_visible_in_tree() and cp.get_global_rect().size.is_equal_approx(get_viewport().get_visible_rect().size) and cp.z_index >= 30, "COLLECTION opens its full page")
	_check(not menu._garage.visible and not menu._info.is_visible_in_tree(), "no 3D garage (and no old stat card) under it")
	var tile_keys: Array = []
	for b in menu._tank_buttons:
		tile_keys.append(String(b.get_meta("key")))
	_check(tile_keys == ["strongarm", "wasp", "hamr-9"], "list shows only owned tanks: %s" % [tile_keys])
	_check(cp.find_child("Tile_ghost", true, false) == null and (cp.find_child("Count", true, false) as Label).text.begins_with("3 /"), "no locked tiles")
	var lst := cp.find_child("List", true, false) as Control
	var left_ok := lst.get_global_rect().position.x < 80.0 and lst.get_global_rect().size.y > 500.0
	var vertical := true
	for i in range(1, menu._tank_buttons.size()):
		vertical = vertical and menu._tank_buttons[i].global_position.y > menu._tank_buttons[i - 1].global_position.y and is_equal_approx(menu._tank_buttons[i].global_position.x, menu._tank_buttons[0].global_position.x)
	_check(left_ok and vertical, "tiles in a vertical list on the left")
	var icons := true
	for b in menu._tank_buttons:
		var ic := b.get_node_or_null("Icon") as TextureRect
		icons = icons and ic != null and ic.texture != null
		icons = icons and b.size.y >= 96 and b.size.x >= 180
	_check(icons, "every tile has its arcade icon and is touch sized")
	_check(cp.shown_key() == "wasp" and menu._tank_buttons[1].button_pressed, "opens on the tank on the pad (Wasp)")
	var tn := cp.find_child("TankName", true, false) as Label
	_check(tn.text == "WASP" and cp.art_texture() != null, "detail: name + arcade art")
	var card := cp.find_child("Card", true, false) as Control
	_check(card.get_global_rect().position.x > lst.get_global_rect().end.x and card.get_global_rect().end.x <= get_viewport().get_visible_rect().size.x + 1.0, "detail card on the right, inside the screen")
	var ham := load("res://data/tanks/hamr-9.tres") as TankData
	var hb: Button = null
	for b in menu._tank_buttons:
		if String(b.get_meta("key")) == "hamr-9":
			hb = b
	await _click(hb.get_global_rect().get_center())
	await _frames(2)
	_check(cp.shown_key() == "hamr-9" and tn.text == "HAMR-9", "tapping a tile shows that tank")
	_check(GameConfig.tank_path.ends_with("hamr-9.tres") and menu._sel == menu._index_of("res://data/tanks/hamr-9.tres"), "and puts it on the pad for PLAY")
	var vals := {}
	for id in ["hp", "damage", "reload", "speed"]:
		vals[id] = (cp.find_child("Value_%s" % id, true, false) as Label).text
	_check(vals.hp == str(ham.max_hp) and vals.damage == str(ham.shell_damage) and vals.reload == "0.7s" and vals.speed == "%d" % roundi(ham.forward_speed * 3.6) and (cp.find_child("Unit_speed", true, false) as Label).text == "KMH", "stats from TankData: %s" % [vals])
	var clash := []
	for k in ["strongarm", "wasp", "hamr-9"]:
		cp.show_tank(k)
		for id in ["hp", "damage", "reload", "speed"]:
			var nl := cp.find_child("StatName_%s" % id, true, false) as Label
			var vl := cp.find_child("Value_%s" % id, true, false) as Label
			var ul := cp.find_child("Unit_%s" % id, true, false) as Label
			var nend := nl.position.x + nl.get_theme_font("font").get_string_size(nl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nl.get_theme_font_size("font_size")).x
			var vw := vl.get_theme_font("font").get_string_size(vl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, vl.get_theme_font_size("font_size")).x
			var vstart := vl.position.x + vl.size.x - vw
			var uw := ul.get_theme_font("font").get_string_size(ul.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x if ul.text != "" else 0.0
			if vstart < nend + 4.0 or vl.position.x + vl.size.x > ul.position.x + ul.size.x - uw + 0.5:
				clash.append("%s %s" % [k, id])
	_check(clash.is_empty(), "stat values clear their names and units %s" % [clash])
	cp.show_tank("hamr-9")
	var tier := cp.find_child("Tier", true, false) as Label
	_check(tier.text == "EPIC", "tier badge + label (%s)" % tier.text)
	var ppn := cp.find_child("PowerPlay", true, false)
	_check(ppn != null and cp.find_child("Perk", true, false) != null, "POWER PLAY and PERK panels")
	var names: Array = []
	for l in cp.find_children("AbilityName_*", "Label", true, false):
		names.append(l.text)
	_check(names == [String(AbilityKit.INFO["hamr-9"][0]).to_upper(), String(AbilityKit.INFO["hamr-9"][1]).to_upper()], "ability names from AbilityKit (%s)" % [names])
	# Every text on the page fits its box and uses glyphs the font has.
	var font := ThemeDB.fallback_font
	var missing := []
	var spill := []
	for l in cp.find_children("*", "Label", true, false):
		var lb := l as Label
		for ch in lb.text:
			if ch != "\n" and ch != " " and not font.has_char(ch.unicode_at(0)):
				missing.append(ch)
		if lb.autowrap_mode == TextServer.AUTOWRAP_OFF and lb.text != "" and not lb.clip_text:
			var f: Font = lb.get_theme_font("font")
			var w := f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.get_theme_font_size("font_size")).x
			if w > lb.size.x + 2.0:
				spill.append("%s (%d > %d)" % [lb.text, w, lb.size.x])
		elif lb.autowrap_mode != TextServer.AUTOWRAP_OFF and lb.get_line_count() > lb.get_visible_line_count():
			spill.append(lb.text.left(30))
	for k in ["strongarm", "wasp", "hamr-9"]:
		cp.show_tank(k)
		await _frames(1)
		for l in cp.find_children("AbilityText_*", "Label", true, false):
			if (l as Label).get_line_count() > 3:
				spill.append("%s: %s" % [k, (l as Label).text.left(30)])
	_check(missing.is_empty(), "no missing glyphs on the page %s" % [missing])
	_check(spill.is_empty(), "every label fits %s" % [spill])
	cp.show_tank("hamr-9")
	(cp.find_child("Select", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(menu._collection == null and menu._garage.visible and GameConfig.tank_path.ends_with("hamr-9.tres") and menu._garage.tank.data.key() == "hamr-9", "SELECT: back to the garage with HAMR-9 on the pad")
	menu.open_collection()
	await _frames(3)
	await _esc()
	_check(menu._collection == null and menu._garage.visible, "Esc closes the collection page")
	menu.open_collection()
	await _frames(3)
	(menu._collection.find_child("Back", true, false) as Button).pressed.emit()
	await _frames(2)
	_check(menu._collection == null, "GARAGE button closes it")
	menu._notification(NOTIFICATION_WM_GO_BACK_REQUEST) # nothing open: no crash
	menu.open_collection()
	await _frames(3)
	menu._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(menu._collection == null, "Android back closes it")
	var ghost_i := menu._index_of("res://data/tanks/ghost.tres")
	menu._select_tank(ghost_i) # a locked tank can still end up on the pad (safety)
	await _frames(2)
	_check(menu._play_button.disabled and menu._play_button.text == "LOCKED", "a locked tank on the pad: PLAY says LOCKED")
	_check(GameConfig.tank_path.ends_with("hamr-9.tres"), "GameConfig keeps the owned tank")
	menu.close_panels()
	await _frames(2)
	menu._select_tank(menu._index_of("res://data/tanks/wasp.tres"))
	_check(not menu._play_button.disabled and GameConfig.tank_path.ends_with("wasp.tres"), "back on Wasp, PLAY ready")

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
		var n := 0
		for g in c.find_children("Group", "", true, false): # the split card has one per lane
			for ch in g.get_children():
				if ch is TextureRect and String(ch.name).begins_with("Pic_") and ch.texture != null:
					n += 1
		pics_ok = pics_ok and n == (c.get_meta("keys") as Array).size()
		for b in c.find_children("Tank_*", "Button", true, false):
			states[String(b.get_meta("key"))] = String(b.get_meta("status"))
	_check(pics_ok, "every card has a group shot of all its tanks")
	var soon_state = states.get(Progression.BRANCH_SOON)
	states.erase(Progression.BRANCH_SOON)
	_check(states.size() == GameConfig.TANKS.size(), "every tank has a column (%d)" % states.size())
	# The split after the tree's offers: the last card, two lanes, Scatter on top, COMING SOON below.
	var lastc := page.card(page.card_count() - 1)
	var la := lastc.find_child("LaneA", true, false) as Control
	var lb := lastc.find_child("LaneB", true, false) as Control
	_check(String(lastc.get_meta("kind")) == "branch" and la != null and lb != null and la.get_global_rect().end.y <= lb.get_global_rect().position.y, "last card: the split, lane A above lane B")
	_check(la != null and la.find_child("Tank_scatter", true, false) != null and states.get("scatter") == "locked", "lane A: Scatter, locked until the tree's offers run out")
	# Lane B: Paradox (for now, Daniel 2026-12-15) instead of the COMING SOON slot.
	_check(lb != null and lb.find_child("Tank_paradox", true, false) != null and states.get("paradox") == "locked", "lane B: Paradox, locked until the tree's offers run out")
	_check(soon_state == null and lastc.find_child("Tank_" + Progression.BRANCH_SOON, true, false) == null, "no COMING SOON slot while lane B has a tank")
	var lb_txt := ""
	for l in lb.find_children("*", "Label", true, false):
		lb_txt += (l as Label).text + " "
	_check(lb_txt.contains("BRANCH B") and lb_txt.contains("DEMOLISHER") and lb_txt.contains("PARADOX") and not lb_txt.contains("COMING SOON"), "lane B: BRANCH B heading, DEMOLISHER then PARADOX (%s)" % lb_txt.strip_edges())
	var lpic := lb.find_child("Group", true, false)
	var lpics := 0
	for ch in lpic.get_children():
		if ch is TextureRect and String(ch.name).begins_with("Pic_") and ch.texture != null:
			lpics += 1
	_check(lpics == 3, "lane B has the Demolisher, Ram and Paradox card art (%d)" % lpics)
	_check(states.get("strongarm") == "owned" and states.get("ghost") == "research" and states.get("mirage") == "shop" and states.get("vehement") == "locked", "states: owned / research / shop / locked")
	var scroll := page.find_child("Line", true, false) as ScrollContainer
	_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.get_h_scroll_bar().max_value > scroll.size.x, "cards scroll sideways (%d px of cards)" % (scroll.get_h_scroll_bar().max_value if scroll else 0))
	_check(page.find_child("ResearchBar", true, false) == null and page.find_child("XPBar", true, false) == null, "no XP bar on top: the track is the bar")
	var trk: ProgressionPage.Track = page.track()
	var lrect := lastc.get_global_rect()
	var srect := (page.find_child("Strip", true, false) as Control).get_global_rect()
	_check(trk.fork != Vector2.INF and trk.fork.x + srect.position.x < lrect.position.x and trk.soon_lanes().is_empty() and trk.idle_lanes().size() == 3, "the track forks before the split card; lane B drawn plain, nothing dashed (%d / %d paths)" % [trk.idle_lanes().size(), trk.soon_lanes().size()])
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
	var cap := menu._mode_button.get_node("Caption") as Label
	var fnt := ThemeDB.fallback_font
	var glyphs_ok := true
	for ch in cap.text:
		glyphs_ok = glyphs_ok and (ch == " " or fnt.has_char(ch.unicode_at(0)))
	_check(glyphs_ok and cap.text == "GAME MODE" and menu._mode_button.get_node_or_null("Chevron") != null, "GAME MODE caption: no missing glyph, drawn chevron")
	var chv := menu._mode_button.get_node("Chevron") as Control
	_check(chv.position.x > cap.position.x + fnt.get_string_size(cap.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x and chv.get_rect().end.x < menu._mode_button.size.x, "chevron sits after the caption, inside the button")
	for mid in ["online", GameConfig.MODE_ZONE, GameConfig.MODE_TDM]:
		menu.select_mode(mid)
		await _frames(1)
		var ml := menu._mode_label
		var fs := ml.get_theme_font_size("font_size")
		var tw := fnt.get_string_size(ml.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var br := Rect2(Vector2.ZERO, menu._mode_button.size)
		var lr := Rect2(ml.position, Vector2(tw.x, fnt.get_height(fs)))
		var single := ml.get_line_count() == 1
		_check(single and br.encloses(lr) and lr.end.x <= ml.position.x + ml.size.x + 0.5 and fs >= 16, "%s fits on one line inside the button (font %d, %.0f px of %.0f)" % [ml.text, fs, tw.x, ml.size.x])
	menu.select_mode(GameConfig.MODE_ZONE)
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
	menu._collection.pick("ghost")
	await _frames(1)
	_check(menu._collection.shown_key() == "ghost" and GameConfig.tank_path.ends_with("ghost.tres"), "new tank selectable from the collection")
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


func _settings_checks() -> void:
	var had := FileAccess.file_exists(GameSettings.PATH)
	var keep := FileAccess.get_file_as_string(GameSettings.PATH) if had else ""
	GameSettings.set_tank_models(GameSettings.MODELS_DETAILED, false)
	var gear := menu.get_node_or_null("SettingsButton") as Button
	_check(gear != null and gear.is_visible_in_tree() and gear.get_global_rect().position.x > 1000.0, "SETTINGS gear top right")
	if gear == null:
		return
	menu._select_tank(menu._index_of("res://data/tanks/strongarm.tres"))
	await _frames(3)
	var pad: Tank = menu._garage.tank
	_check(pad != null and pad.visual.get_node_or_null("Model") != null, "Strongarm on the pad in the Detailed look")
	await _click(gear.get_global_rect().get_center())
	await _frames(3)
	_check(SettingsPanel.is_open(), "gear opens SETTINGS")
	var sp := SettingsPanel.current
	var classic := sp.find_child("Opt_classic", true, false) as Button if sp != null else null
	var detailed := sp.find_child("Opt_detailed", true, false) as Button if sp != null else null
	_check(detailed != null and detailed.button_pressed and classic != null and not classic.button_pressed, "Detailed (Meshy) selected (the test sets it; the default is Classic)")
	if classic != null:
		await _click(classic.get_global_rect().get_center())
		await _frames(3)
	_check(GameSettings.tank_models() == GameSettings.MODELS_CLASSIC and classic.button_pressed, "click Classic selects it")
	_check(is_instance_valid(pad) and menu._garage.tank == pad and pad.visual.get_node_or_null("Model") == null, "pad tank switched to the Classic look live")
	var cf := ConfigFile.new()
	_check(cf.load(GameSettings.PATH) == OK and cf.get_value("graphics", "tank_models", "") == "classic", "choice saved")
	await _esc()
	_check(not SettingsPanel.is_open() and menu._panel == "" and menu._garage.visible, "Esc closes SETTINGS only")
	menu.open_settings()
	await _frames(2)
	var d2 := SettingsPanel.current.find_child("Opt_detailed", true, false) as Button
	await _click(d2.get_global_rect().get_center())
	await _frames(3)
	_check(pad.visual.get_node_or_null("Model") != null, "back to Detailed live")
	var close := SettingsPanel.current.find_child("Close", true, false) as Button
	await _click(close.get_global_rect().get_center())
	await _frames(3)
	_check(not SettingsPanel.is_open(), "CLOSE closes it")
	if had:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_string(keep)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	GameSettings.reload()
	menu._select_tank(menu._index_of("res://data/tanks/wasp.tres"))
	await _frames(3)


func select_offline() -> void:
	menu.select_mode(GameConfig.MODE_ZONE)
