class_name MainMenu
extends Control
## Main menu: a 3D garage (Garage) with the selected tank on a pad and a slowly circling
## camera. Tank list on the left, stats top right, mode selector + PLAY bottom right.

const CYAN := Color(0.3, 0.9, 1.0)
const PANEL := Color(0.08, 0.11, 0.18, 0.92)
const TANK_BLURB := {
	"lockdown": "Support/Sniper, 1800 HP, 400 damage, 4 s reload, 55 km/h.  Locked and loaded: land 4 penetrating hits, then F folds out the stabilizer legs and locks you in place for up to 10 s (the turret still turns). Aim time drops to almost nothing and your next shot deals 2.5x damage, always penetrates and goes straight through walls. Firing (or F again) folds the legs back in.  Shoot and move: once the stabilizers are back in, +30% driving speed for 5 s.",
	"mirage": "Light APC, 1600 HP, 90 damage a round, 15-round chain gun (0.3 s between rounds, 5 s mag reload), 60 km/h.  Holographic Copies: charges over time and faster with hits; F deploys two holograms of you that drive and fire just like you for up to 10 s (500 HP each). To the enemy they look exactly like you, and their hits look real, but they do no damage.  The real me: once both holograms are gone (timed out or shot down), +40% damage and +40% speed for 8 s.",
	"relentless_tank": "Heavy Modern, 1700 HP, 200 damage, 3-round magazine (1.5 s between shells, 7 s reload), 60 km/h.  EMP Heaven: charges over time and faster with hits; F sets off an EMP around you (30 m): every enemy caught has its running Power Play shut down, loses 15% of its max Power Play charge and can't use or charge it for 2 s.  Armor-piercing solutions: land 3 hits within 6 s and the turret-top chain gun joins in with 6 high-penetration rounds (100 damage each) at your target.",
	"ghost": "Flanker, 1300 HP, 150 damage, 1.7 s reload, 70 km/h.  The Unseen: charges over time and faster with hits; F flickers you out of sight for 8 s. Enemies can't see or target you (no health plate either); firing or getting hit brings you back.  Cloak Aid Kit: while invisible you move 15% faster and heal 5% of your max HP every second.",
	"enforcer": "Medium, 1600 HP, 200 damage, 2 s reload.  Going somewhere?: charges over time and faster with hits; F fires a tread clamp that latches onto an enemy tank and locks its tracks for 5 s (it can still aim and shoot). Miss and you keep 30% of the charge.  Oh. You thought.: every time you're hit, your shots for the next 4 s carry Electric Charge: 40 a hit, and at 100 the target is shocked for 3 s (no moving, turning or firing) and loses 30% of its Power Play charge.",
	"vehement": "Heavy, 2000 HP, 600 damage, 8 s reload.  Go boom: after 2 hits, F lobs a sticky mine that clamps onto a wall, the floor or an enemy tank (and rides along), then blows 1 s later: 400 damage around it.  Overcharge: every hit charges your next round: it can't be stopped by armour (ricochets still bounce) and sets the target on fire, 5% of its max HP a second for 5 s.",
	"pulse": "Support, 1400 HP.  And the backup has arrived: charges over time and faster with hits; F raises the two canisters, they spin up and slam down, and a healing pulse gives every ally within 28 m up to 500 HP.  The backup has backup: below 50% HP a repair drone flies out and heals you 45 HP a second for 6 s (10 s cooldown after it leaves).",
	"duo": "Striker, 1600 HP.  Death from the sky: after 10 hits, F calls in the Skyguard attack helicopter: it strafes every enemy on a flyby, then hoses one with its machine gun for 4 s and flies out.  You can't hide: every hit marks that enemy for 1 s on your whole team's screens, and marked enemies take 1.5x from the Skyguard.",
	"ripoff": "Light, 1000 HP. Minigun: 50-round belt, 0.08 s per round, 10 s belt reload.  Controlled Destruction: hits charge it; F calls in a missile you steer yourself (1000 dmg), and your whole team sees every enemy until it blows.  Fast as what?: below 80% HP, 3 hits give +30% top speed for 5 s.",
	"commander": "Heavy/Assault, 1800 HP.  Eat This: charges over time and faster with hits; F loads a volley, and your next shot fires three shells.  Who needs a bullseye?: land 3 hits within 7 s and six HE rockets (90 each) launch from the roof pods.",
	"hamr-9": "6-round magazine (0.7 s per shot, 8 s clip reload).  Lost you... Psych!: after 6 hits, F locks onto every enemy, even behind walls; aim at one and fire 3 missiles (300 each) that climb and dive onto it.  Strike Master: a missile kill refills your clip instantly.",
	"wasp": "Swarm of Angry Bees: charges over time; F launches a drone that hunts your current target from above for 10 s, then dives in and self-destructs.  Speed Demon: each hit gives a Speed Mark (5 s, +10% speed, -10% reload, up to 3).",
	"strongarm": "Relentless: each hit you land earns a mark. At 4 marks, F halves your reload but drops armor 10% for 5 s.  Veteran at this: at 30% HP, +15% armor and speed for 8 s.",
}

var _tank_buttons: Array[Button] = []
var _tanks: Array[TankData] = []
var _mode_index := 0
var _garage: Garage
var _name_label: Label
var _role_label: Label
var _tier_ribbon: PanelContainer
var _tier_badge: TextureRect
var _tier_label: Label
var _bars := {}
var _bar_values := {}
var _abilities: RichTextLabel
var _mode_name: Label
var _mode_desc: Label
var _tag_button: Button
var _tag_popup: Control
var _credits_label: Label
var _credits_plus: Label
var _credits_icon: TextureRect
var _cred_from := 0 ## garage counter ticks from here to the saved total after a match
var _cred_to := 0
var _cred_t := -1.0
var _cred_tick: AudioStreamPlayer
var _cred_last := -1
## Progression (scripts/game/progression.gd): locks, research, offers, shop.
const LOCK_ICON := preload("res://textures/ui/lock.png")
const GOLD := Color(1.0, 0.84, 0.32)
var _sel := 0 ## tank shown in the garage (may be locked; GameConfig.tank_path stays on an owned one)
var _play_button: Button
var _online_button: Button
var _lock_icons: Array[TextureRect] = []
var _card_bars: Array[ProgressBar] = []
var _state_box: VBoxContainer
var _state_label: Label
var _state_bar: ProgressBar
var _research_name: Label
var _research_bar: ProgressBar
var _research_xp: Label
var _shop_button: Button
var _overlay: Control ## offer popup or shop panel
var _toast: Label
var _toast_t := -1.0
const CRED_WAIT := 1.1 ## s after the garage appears (the loading screen slides off first)
const CRED_COUNT := 1.3

## Stat bars: label, getter, and whether lower is better. Bars are scaled to the best tank.
const STATS: Array = [
	["HP", "max_hp", false],
	["DAMAGE", "shell_damage", false],
	["RELOAD", "reload_time", true],
	["SPEED", "forward_speed", false],
	["PENETRATION", "shell_penetration", false],
]


func _ready() -> void:
	if Net.online():
		Net.leave() # back from an online match
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in GameConfig.TANKS:
		_tanks.append(load(p))
	_garage = Garage.new()
	_garage.name = "Garage"
	add_child(_garage)
	_build()
	GameConfig.tank_path = Progression.owned_path_or_default(GameConfig.tank_path)
	_select_tank(_index_of(GameConfig.tank_path))
	_select_mode(0 if GameConfig.mode == GameConfig.MODE_ZONE else 1)
	_refresh_progress()
	Music.play("garage", 1.5)
	if LoadingScreen.returning != null and is_instance_valid(LoadingScreen.returning):
		LoadingScreen.returning.finish_return()
	if GameConfig.player_tag() == "" and OS.get_environment("NO_TAG_PROMPT") != "1":
		_open_tag_popup(true)
	# A tank unlocked in the match just played: the unlock cinematic, toast, then the choice of what's next.
	await UnlockCinematic.play_keys(self, Progression.just_unlocked)
	var unlocked := ""
	if not Progression.just_unlocked.is_empty():
		var names := PackedStringArray()
		for k in Progression.just_unlocked:
			names.append(Progression.display(k))
		unlocked = "%s UNLOCKED!" % " + ".join(names)
		Progression.just_unlocked.clear()
	if not Progression.pending_offer().is_empty():
		_open_offer(unlocked) # the popup's header says what unlocked
	elif unlocked != "":
		_show_toast(unlocked)


func _build() -> void:
	# Soft dark edges so the white text reads over the bright garage.
	add_child(_shade(Control.PRESET_LEFT_WIDE, Vector2(520, 0), true))
	add_child(_shade(Control.PRESET_BOTTOM_WIDE, Vector2(0, 220), false))

	# Title, top left.
	var title_box := VBoxContainer.new()
	title_box.position = Vector2(48, 30)
	title_box.add_theme_constant_override("separation", -6)
	add_child(title_box)
	var title := Label.new()
	title.text = "OVERMATCH"
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", CYAN)
	title_box.add_child(title)
	var sub := Label.new()
	sub.text = "GARAGE"
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	title_box.add_child(sub)
	_tag_button = Button.new()
	_tag_button.flat = true
	_tag_button.focus_mode = Control.FOCUS_NONE
	_tag_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tag_button.add_theme_font_size_override("font_size", 16)
	_tag_button.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_tag_button.add_theme_color_override("font_hover_color", CYAN)
	_tag_button.tooltip_text = "Change your tag"
	_tag_button.pressed.connect(_open_tag_popup.bind(false))
	title_box.add_child(_tag_button)
	_refresh_tag()

	# Tank list, left side.
	var list := VBoxContainer.new()
	list.position = Vector2(48, 150)
	# Seven tanks and up: slimmer cards so the list still clears the controls hint.
	var crowded := _tanks.size() >= 7
	var packed := _tanks.size() >= 8 # eight and up: slimmer still
	list.add_theme_constant_override("separation", (5 if packed else 7) if crowded else 10)
	add_child(list)
	list.add_child(_heading("YOUR TANKS"))
	var dense := _tanks.size() >= 9 # nine and up: one line per card (name - role)
	if dense:
		list.add_theme_constant_override("separation", 5)
	for i in _tanks.size():
		var d := _tanks[i]
		var label := ("%s   %s" % [d.display_name.to_upper(), d.role]) if dense else "%s\n%s" % [d.display_name.to_upper(), d.role]
		var h := 40 if dense else ((50 if packed else 56) if crowded else 66)
		var b := _card_button(label, Tiers.color(d.tier), Vector2(322, h))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 16 if dense else 18)
		_tier_card(b, d.tier, h)
		var lock := TextureRect.new()
		lock.texture = LOCK_ICON
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.modulate = Color(1, 1, 1, 0.8)
		lock.anchor_left = 1.0
		lock.anchor_right = 1.0
		lock.anchor_top = 0.5
		lock.anchor_bottom = 0.5
		lock.offset_left = -34
		lock.offset_right = -12
		lock.offset_top = -11
		lock.offset_bottom = 11
		b.add_child(lock)
		_lock_icons.append(lock)
		var strip := ProgressBar.new()
		strip.show_percentage = false
		strip.max_value = 1.0
		strip.step = 0.0
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_theme_stylebox_override("background", _bar_box(Color(0, 0, 0, 0.5)))
		strip.add_theme_stylebox_override("fill", _bar_box(CYAN))
		strip.anchor_top = 1.0
		strip.anchor_bottom = 1.0
		strip.anchor_right = 1.0
		strip.offset_left = 14
		strip.offset_right = -42
		strip.offset_top = -7
		strip.offset_bottom = -3
		b.add_child(strip)
		_card_bars.append(strip)
		b.pressed.connect(_select_tank.bind(i))
		list.add_child(b)
		_tank_buttons.append(b)
	var soon := _card_button("MORE TANKS  coming soon" if crowded else "MORE TANKS\ncoming soon", Color(0.5, 0.5, 0.55), Vector2(270, 38 if crowded else 66))
	soon.alignment = HORIZONTAL_ALIGNMENT_LEFT
	soon.add_theme_font_size_override("font_size", 15 if crowded else 18)
	soon.disabled = true
	soon.modulate = Color(1, 1, 1, 0.45)
	list.add_child(soon)

	_build_credits()
	_build_shop_button()

	# Tank info panel, top right.
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _box(PANEL, Color(1, 1, 1, 0.1), 2))
	info.anchor_left = 1.0
	info.anchor_right = 1.0
	info.offset_left = -500
	info.offset_right = -40
	info.offset_top = 32
	add_child(info)
	var ib := VBoxContainer.new()
	ib.add_theme_constant_override("separation", 8)
	info.add_child(ib)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 40)
	ib.add_child(_name_label)
	# Tier ribbon (badge + LEGENDARY in tier colour), then the class and armour on the same row.
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 14)
	ib.add_child(trow)
	_tier_ribbon = PanelContainer.new()
	_tier_ribbon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(_tier_ribbon)
	var rb := HBoxContainer.new()
	rb.add_theme_constant_override("separation", 6)
	_tier_ribbon.add_child(rb)
	_tier_badge = TextureRect.new()
	_tier_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tier_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tier_badge.custom_minimum_size = Vector2(28, 28)
	rb.add_child(_tier_badge)
	_tier_label = Label.new()
	_tier_label.add_theme_font_size_override("font_size", 17)
	_tier_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_tier_label.add_theme_constant_override("outline_size", 3)
	rb.add_child(_tier_label)
	_role_label = Label.new()
	_role_label.add_theme_font_size_override("font_size", 17)
	_role_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	_role_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(_role_label)
	# Progression state of a tank you don't own: RESEARCHING + bar / SHOP price / LOCKED - needs.
	_state_box = VBoxContainer.new()
	_state_box.add_theme_constant_override("separation", 4)
	ib.add_child(_state_box)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	_state_box.add_child(srow)
	var sicon := TextureRect.new()
	sicon.texture = LOCK_ICON
	sicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sicon.custom_minimum_size = Vector2(22, 22)
	srow.add_child(sicon)
	_state_label = Label.new()
	_state_label.add_theme_font_size_override("font_size", 18)
	_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state_label.custom_minimum_size = Vector2(400, 0)
	srow.add_child(_state_label)
	_state_bar = ProgressBar.new()
	_state_bar.show_percentage = false
	_state_bar.max_value = 1.0
	_state_bar.step = 0.0
	_state_bar.custom_minimum_size = Vector2(0, 10)
	_state_bar.add_theme_stylebox_override("background", _bar_box(Color(1, 1, 1, 0.1)))
	_state_bar.add_theme_stylebox_override("fill", _bar_box(CYAN))
	_state_box.add_child(_state_bar)
	for st in STATS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := Label.new()
		l.text = st[0]
		l.custom_minimum_size = Vector2(130, 0)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(200, 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = 1.0
		bar.step = 0.0
		bar.add_theme_stylebox_override("background", _bar_box(Color(1, 1, 1, 0.1)))
		bar.add_theme_stylebox_override("fill", _bar_box(CYAN))
		row.add_child(bar)
		var v := Label.new()
		v.custom_minimum_size = Vector2(86, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_theme_font_size_override("font_size", 16)
		row.add_child(v)
		ib.add_child(row)
		_bars[st[1]] = bar
		_bar_values[st[1]] = v
	_abilities = RichTextLabel.new()
	_abilities.bbcode_enabled = true
	_abilities.fit_content = true
	_abilities.scroll_active = false
	_abilities.custom_minimum_size = Vector2(440, 0)
	_abilities.add_theme_font_size_override("normal_font_size", 15)
	_abilities.add_theme_font_size_override("bold_font_size", 16)
	_abilities.add_theme_constant_override("line_separation", 4)
	ib.add_child(_abilities)

	# Bottom right: mode selector, then PLAY.
	var bottom := HBoxContainer.new()
	bottom.anchor_left = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_right = -40
	bottom.offset_bottom = -36
	bottom.add_theme_constant_override("separation", 14)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	add_child(bottom)

	# RESEARCH: the tank your XP goes toward (Progression.target), with its bar.
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", _box(PANEL, CYAN.darkened(0.4), 2))
	rp.tooltip_text = "GSL XP from every match goes here automatically"
	# Above ONLINE + PLAY, right-aligned with them.
	rp.anchor_left = 1.0
	rp.anchor_right = 1.0
	rp.anchor_top = 1.0
	rp.anchor_bottom = 1.0
	rp.offset_right = -40
	rp.offset_left = -40 - 454
	rp.offset_bottom = -146
	rp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	rp.add_child(rv)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 10)
	rv.add_child(rrow)
	var rh := Label.new()
	rh.text = "RESEARCH"
	rh.add_theme_font_size_override("font_size", 13)
	rh.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	rh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rrow.add_child(rh)
	_research_name = Label.new()
	_research_name.add_theme_font_size_override("font_size", 20)
	_research_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rrow.add_child(_research_name)
	_research_bar = ProgressBar.new()
	_research_bar.show_percentage = false
	_research_bar.max_value = 1.0
	_research_bar.step = 0.0
	_research_bar.custom_minimum_size = Vector2(0, 8)
	_research_bar.add_theme_stylebox_override("background", _bar_box(Color(1, 1, 1, 0.1)))
	_research_bar.add_theme_stylebox_override("fill", _bar_box(CYAN))
	rv.add_child(_research_bar)
	_research_xp = Label.new()
	_research_xp.add_theme_font_size_override("font_size", 14)
	_research_xp.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	_research_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rrow.add_child(_research_xp)

	var mode_panel := PanelContainer.new()
	mode_panel.add_theme_stylebox_override("panel", _box(PANEL, Color(1, 1, 1, 0.12), 2))
	mode_panel.custom_minimum_size = Vector2(380, 92)
	bottom.add_child(mode_panel)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 2)
	mode_panel.add_child(mv)
	var mh := Label.new()
	mh.text = "MODE"
	mh.add_theme_font_size_override("font_size", 13)
	mh.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	mv.add_child(mh)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mv.add_child(mrow)
	var prev := _arrow_button("<")
	prev.pressed.connect(func() -> void: _select_mode(_mode_index - 1))
	mrow.add_child(prev)
	_mode_name = Label.new()
	_mode_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_name.add_theme_font_size_override("font_size", 22)
	mrow.add_child(_mode_name)
	var nxt := _arrow_button(">")
	nxt.pressed.connect(func() -> void: _select_mode(_mode_index + 1))
	mrow.add_child(nxt)
	_mode_desc = Label.new()
	_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc.custom_minimum_size = Vector2(350, 0)
	_mode_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_desc.add_theme_font_size_override("font_size", 13)
	_mode_desc.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	mv.add_child(_mode_desc)

	# ONLINE (Daniel, 2026-12-07): the online lobby, next to PLAY.
	var online := Button.new()
	online.text = "ONLINE"
	online.custom_minimum_size = Vector2(190, 92)
	online.focus_mode = Control.FOCUS_NONE
	online.add_theme_font_size_override("font_size", 30)
	online.add_theme_color_override("font_color", CYAN)
	online.add_theme_color_override("font_hover_color", Color.WHITE)
	online.add_theme_stylebox_override("normal", _box(PANEL, CYAN, 3))
	online.add_theme_stylebox_override("hover", _box(PANEL.lightened(0.1), CYAN.lightened(0.3), 3))
	online.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.6), CYAN, 3))
	online.pressed.connect(open_online)
	bottom.add_child(online)
	_online_button = online

	var play := Button.new()
	play.text = "PLAY"
	play.custom_minimum_size = Vector2(250, 92)
	play.add_theme_font_size_override("font_size", 38)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		play.add_theme_color_override(k, Color(0.02, 0.05, 0.1))
	play.add_theme_stylebox_override("normal", _box(CYAN, CYAN, 0))
	play.add_theme_stylebox_override("hover", _box(CYAN.lightened(0.3), CYAN, 0))
	play.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.2), CYAN, 0))
	play.add_theme_stylebox_override("focus", _box(CYAN, Color.WHITE, 3))
	play.add_theme_stylebox_override("disabled", _box(Color(0.2, 0.22, 0.26, 0.95), Color(1, 1, 1, 0.15), 2))
	play.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	play.pressed.connect(_deploy)
	bottom.add_child(play)
	_play_button = play

	# Controls hint, bottom left.
	var hint := Label.new()
	hint.text = "Left thumb drive   Drag right side aim   FIRE / SIGHT / POWER buttons" if GameInput.touch_mode \
		else "WASD drive   Mouse aim   LMB fire   RMB or Left Shift sight   F ability"
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 48
	hint.offset_top = -60
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	add_child(hint)


func _shade(preset: int, min_size: Vector2, horizontal: bool) -> TextureRect:
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.6))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 64
	gt.height = 64
	gt.fill_from = Vector2(0, 0) if horizontal else Vector2(0, 1)
	gt.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 0)
	var r := TextureRect.new()
	r.texture = gt
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(preset)
	r.custom_minimum_size = min_size
	if horizontal:
		r.offset_right = min_size.x
	else:
		r.offset_top = -min_size.y
	return r


func _arrow_button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(44, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.08), CYAN.darkened(0.3), 2))
	b.add_theme_stylebox_override("hover", _box(Color(1, 1, 1, 0.16), CYAN, 2))
	b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.6), CYAN, 2))
	return b


func _bar_box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	return s


## GSL Credits counter, top right next to the tank info panel: the coin and the total. After a
## match it starts at the old total and ticks up to the new one, with a "+N" that fades out.
func _build_credits() -> void:
	var box := PanelContainer.new()
	var st := _box(Color(0.05, 0.05, 0.07, 0.9), Color(1.0, 0.76, 0.2, 0.75), 2)
	st.content_margin_left = 10
	st.content_margin_right = 18
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", st)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_right = -516
	box.offset_left = -716
	box.offset_top = 32
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.tooltip_text = "GSL Credits: earned after every match"
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_credits_icon = TextureRect.new()
	_credits_icon.texture = preload("res://textures/ui/gsl_credit.png")
	_credits_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_credits_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_credits_icon.custom_minimum_size = Vector2(40, 40)
	_credits_icon.pivot_offset = Vector2(20, 20)
	row.add_child(_credits_icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	row.add_child(col)
	_credits_label = Label.new()
	_credits_label.add_theme_font_size_override("font_size", 24)
	_credits_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.32))
	col.add_child(_credits_label)
	var cap := Label.new()
	cap.text = "GSL CREDITS"
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	col.add_child(cap)
	_credits_plus = Label.new()
	_credits_plus.add_theme_font_size_override("font_size", 20)
	_credits_plus.add_theme_color_override("font_color", Color(1.0, 0.84, 0.32))
	_credits_plus.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_credits_plus.add_theme_constant_override("outline_size", 6)
	_credits_plus.anchor_left = 1.0
	_credits_plus.anchor_right = 1.0
	_credits_plus.offset_left = -700
	_credits_plus.offset_right = -520
	_credits_plus.offset_top = 84
	_credits_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_credits_plus.modulate.a = 0.0
	_credits_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_credits_plus)
	_cred_to = Credits.total()
	_cred_from = maxi(_cred_to - Credits.pending_tick, 0)
	if Credits.pending_tick > 0:
		_credits_plus.text = "+%s" % Credits.fmt(Credits.pending_tick)
		_cred_t = 0.0
		Credits.pending_tick = 0
		_cred_tick = AudioStreamPlayer.new()
		_cred_tick.stream = preload("res://audio/ui_type_tick.ogg")
		_cred_tick.volume_db = -16.0
		_cred_tick.max_polyphony = 3
		add_child(_cred_tick)
	_credits_label.text = Credits.fmt(_cred_from)


func _process(delta: float) -> void:
	_update_toast(delta)
	if _cred_t < 0.0:
		return
	_cred_t += delta
	var ct := _cred_t - CRED_WAIT
	if ct < 0.0:
		return
	_credits_plus.modulate.a = clampf(ct / 0.2, 0.0, 1.0) * clampf((CRED_COUNT + 1.6 - ct) / 0.5, 0.0, 1.0)
	_credits_plus.offset_top = 84.0 - 10.0 * clampf(ct / (CRED_COUNT + 1.6), 0.0, 1.0)
	var k := clampf(ct / CRED_COUNT, 0.0, 1.0)
	var n := int(round(lerpf(_cred_from, _cred_to, 1.0 - pow(1.0 - k, 2.2))))
	if n != _cred_last:
		if _cred_last >= 0 and _cred_tick != null and (n / 5) != (_cred_last / 5):
			_cred_tick.pitch_scale = 0.9 + 0.5 * k
			_cred_tick.play()
		_cred_last = n
		_credits_label.text = Credits.fmt(n)
	# The coin pops when the count lands.
	var pop := 1.0 + 0.25 * exp(-maxf(ct - CRED_COUNT, 0.0) * 7.0) * float(k >= 1.0)
	_credits_icon.scale = Vector2.ONE * pop
	if ct > CRED_COUNT + 2.2:
		_cred_t = -1.0
		_credits_plus.modulate.a = 0.0
		_credits_icon.scale = Vector2.ONE


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	return l


func _card_button(text: String, accent: Color, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _box(PANEL, accent.darkened(0.45), 3))
	b.add_theme_stylebox_override("hover", _box(PANEL.lightened(0.08), accent.darkened(0.15), 3))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.7), accent, 4))
	b.add_theme_stylebox_override("hover_pressed", _box(accent.darkened(0.6), accent, 4))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	return b


## Tier look on a tank card: a solid tier-coloured bar down the left edge and the tier badge
## in front of the name (the card's border is already the tier colour).
func _tier_card(b: Button, tier: String, h: int) -> void:
	var tc := Tiers.color(tier)
	var icon := mini(h - 12, 30)
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		var st := b.get_theme_stylebox(k) as StyleBoxFlat
		if st != null:
			st.content_margin_left = 16 + icon + 8
	var bar := Panel.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = tc
	bs.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("panel", bs)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_bottom = 1.0
	bar.offset_left = 4
	bar.offset_right = 9
	bar.offset_top = 6
	bar.offset_bottom = -6
	b.add_child(bar)
	var badge := TextureRect.new()
	badge.texture = Tiers.badge(tier)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.anchor_top = 0.5
	badge.anchor_bottom = 0.5
	badge.offset_left = 15
	badge.offset_right = 15 + icon
	badge.offset_top = -icon * 0.5
	badge.offset_bottom = icon * 0.5
	b.add_child(badge)
	b.tooltip_text = "%s tier" % Tiers.label(tier).capitalize()


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(8)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _index_of(path: String) -> int:
	for i in GameConfig.TANKS.size():
		if GameConfig.TANKS[i] == path:
			return i
	return 0


func _select_tank(i: int) -> void:
	for k in _tank_buttons.size():
		_tank_buttons[k].button_pressed = k == i
	_sel = i
	if Progression.owns_path(GameConfig.TANKS[i]):
		GameConfig.tank_path = GameConfig.TANKS[i]
	var d := _tanks[i]
	_garage.show_tank(d, GameConfig.PLAYER_NUMBERS.get(d.key(), 0))
	_name_label.text = d.display_name.to_upper()
	_name_label.add_theme_color_override("font_color", d.body_color.lerp(Color.WHITE, 0.25))
	var tc := Tiers.color(d.tier)
	_tier_badge.texture = Tiers.badge(d.tier)
	_tier_label.text = Tiers.label(d.tier)
	_tier_label.add_theme_color_override("font_color", tc.lerp(Color.WHITE, 0.15))
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(tc.r, tc.g, tc.b, 0.16)
	rs.border_color = tc
	rs.border_width_left = 4
	rs.set_corner_radius_all(3)
	rs.skew = Vector2(-0.18, 0)
	rs.content_margin_left = 8
	rs.content_margin_right = 14
	rs.content_margin_top = 2
	rs.content_margin_bottom = 2
	_tier_ribbon.add_theme_stylebox_override("panel", rs)
	var armor := [int(d.armor_hull_front), int(d.armor_hull_side), int(d.armor_hull_rear)]
	if d.role.length() > 10: # long class names ("Heavy Modern") keep the row inside the panel
		_role_label.text = "%s   Armor %d/%d/%d mm" % [d.role, armor[0], armor[1], armor[2]]
	else:
		_role_label.text = "%s    Armor %d / %d / %d mm" % [d.role, armor[0], armor[1], armor[2]]
	for st in STATS:
		var key: String = st[1]
		var v: float = d.get(key)
		var best := 0.0
		for t in _tanks:
			var tv: float = t.get(key)
			best = maxf(best, (1.0 / tv) if st[2] else tv)
		_bars[key].value = (((1.0 / v) if st[2] else v) / best) if best > 0.0 else 0.0
		var txt := ""
		match key:
			"reload_time": txt = "%.1f s" % v
			"forward_speed": txt = "%d km/h" % roundi(v * 3.6)
			"shell_penetration": txt = "%d mm" % int(v)
			_: txt = "%d" % int(v)
		_bar_values[key].text = txt
	var info: Array = AbilityKit.INFO.get(d.key(), ["-", "-", 0.0])
	_abilities.text = (
		"[b][color=#4de6ff]POWER PLAY (F): %s[/color][/b]\n[b]PERK: %s[/b]\n" % [info[0], info[1]]
		+ "[color=#ffffffaa]%s[/color]" % TANK_BLURB.get(d.key(), "")
	)
	_refresh_state()


func _select_mode(i: int) -> void:
	_mode_index = wrapi(i, 0, GameConfig.MODES.size())
	GameConfig.mode = GameConfig.MODES[_mode_index][0]
	_mode_name.text = GameConfig.MODES[_mode_index][1]
	_mode_desc.text = GameConfig.MODES[_mode_index][2]


## The online screen over the garage (scripts/ui/online_lobby.gd).
func open_online() -> OnlineLobby:
	if not Progression.owns_path(GameConfig.TANKS[_sel]):
		return null
	var existing := get_node_or_null("Online") as OnlineLobby
	if existing != null:
		return existing
	var o := OnlineLobby.new()
	o.name = "Online"
	add_child(o)
	return o


func _deploy() -> void:
	if not Progression.owns_path(GameConfig.TANKS[_sel]):
		return
	GameConfig.show_loading = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _refresh_tag() -> void:
	var t := GameConfig.player_tag()
	_tag_button.text = ("PLAYER  %s   [ EDIT ]" % t) if t != "" else "PLAYER  -   [ SET TAG ]"


## Tag prompt (Daniel, 2026-12-06): on first launch the player picks the name everyone sees
## in the kill feed and over their tank. Ready for multiplayer later.
func _open_tag_popup(first_time: bool) -> void:
	if _tag_popup != null:
		return
	var veil := ColorRect.new()
	veil.color = Color(0, 0.01, 0.04, 0.72)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	_tag_popup = veil
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var panel := PanelContainer.new()
	var box := _box(PANEL, CYAN.darkened(0.2), 3)
	box.content_margin_left = 36
	box.content_margin_right = 36
	box.content_margin_top = 28
	box.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(440, 0)
	panel.add_child(v)
	var h := Label.new()
	h.text = "WELCOME TO OVERMATCH" if first_time else "CHANGE YOUR TAG"
	h.add_theme_font_size_override("font_size", 30)
	h.add_theme_color_override("font_color", CYAN)
	v.add_child(h)
	var sub := Label.new()
	sub.text = "Pick your tag. It shows over your tank and in the kill feed."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	v.add_child(sub)
	var edit := LineEdit.new()
	edit.placeholder_text = "Your tag"
	edit.max_length = 16
	edit.text = GameConfig.player_tag()
	edit.add_theme_font_size_override("font_size", 24)
	edit.custom_minimum_size = Vector2(0, 52)
	edit.add_theme_stylebox_override("normal", _box(Color(0.02, 0.04, 0.08, 0.95), Color(1, 1, 1, 0.2), 2))
	edit.add_theme_stylebox_override("focus", _box(Color(0.02, 0.04, 0.08, 0.95), CYAN, 2))
	v.add_child(edit)
	var err := Label.new()
	err.text = "3 to 16 characters: letters, numbers, _ - ."
	err.add_theme_font_size_override("font_size", 14)
	err.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	v.add_child(err)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	if not first_time:
		var cancel := _card_button("CANCEL", Color(0.6, 0.6, 0.65), Vector2(130, 48))
		cancel.toggle_mode = false
		cancel.pressed.connect(_close_tag_popup)
		row.add_child(cancel)
	var ok := _card_button("SAVE TAG" if not first_time else "LET'S GO", CYAN, Vector2(160, 48))
	ok.toggle_mode = false
	row.add_child(ok)
	var submit := func(_t: String) -> void:
		var tag := edit.text.strip_edges()
		var problem := GameConfig.tag_problem(tag)
		if problem != "":
			err.text = problem
			err.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
			return
		GameConfig.set_player_tag(tag)
		_refresh_tag()
		_close_tag_popup()
	ok.pressed.connect(submit.bind(""))
	edit.text_submitted.connect(submit)
	edit.call_deferred("grab_focus")


func _close_tag_popup() -> void:
	if _tag_popup != null:
		_tag_popup.queue_free()
		_tag_popup = null


# ---------------------------------------------------------------- progression

## Everything that shows progression state: cards, research panel, SHOP button, info panel.
func _refresh_progress() -> void:
	var tgt := Progression.target()
	var txp := Progression.xp()
	for i in _tanks.size():
		var k := _tanks[i].key()
		var st := Progression.status(k)
		var owned := st == "owned"
		_lock_icons[i].visible = not owned
		_lock_icons[i].modulate = (GOLD if st == "shop" else (CYAN if st == "research" else Color(1, 1, 1, 0.7)))
		_card_bars[i].visible = st == "research"
		if st == "research":
			_card_bars[i].value = clampf(float(txp) / Progression.xp_cost(k), 0.0, 1.0)
		var b := _tank_buttons[i]
		var fc := Color(1, 1, 1, 1.0) if owned else Color(0.62, 0.64, 0.7)
		b.add_theme_color_override("font_color", fc)
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1.0 if owned else 0.75))
		var tip := "%s tier" % Tiers.label(_tanks[i].tier).capitalize()
		match st:
			"research": tip += " - researching"
			"shop": tip += " - in the SHOP"
			"locked": tip += " - locked"
		b.tooltip_text = tip
	if tgt != "":
		_research_name.text = Progression.display(tgt)
		_research_name.add_theme_color_override("font_color", Tiers.color(Progression.tier_of(tgt)).lerp(Color.WHITE, 0.3))
		_research_bar.visible = true
		_research_bar.value = clampf(float(txp) / Progression.xp_cost(tgt), 0.0, 1.0)
		_research_xp.text = "%s / %s XP" % [Credits.fmt(txp), Credits.fmt(Progression.xp_cost(tgt))]
	elif not Progression.pending_offer().is_empty():
		_research_name.text = "CHOOSE NEXT"
		_research_name.add_theme_color_override("font_color", CYAN)
		_research_bar.visible = false
		_research_xp.text = "A tank is waiting to be picked"
	else:
		_research_name.text = "ALL RESEARCHED" if Progression.shop().is_empty() else "NOTHING TO RESEARCH"
		_research_name.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		_research_bar.visible = false
		_research_xp.text = "XP turns into credits (2 XP = 1)"
	var n := Progression.shop().size()
	_shop_button.text = "SHOP  (%d)" % n if n > 0 else "SHOP"
	_credits_label.text = Credits.fmt(Credits.total()) if _cred_t < 0.0 else _credits_label.text
	_refresh_state()


## Info panel state + PLAY / ONLINE for the tank on the pad.
func _refresh_state() -> void:
	if _state_box == null or _play_button == null:
		return
	var k := _tanks[_sel].key()
	var st := Progression.status(k)
	_state_box.visible = st != "owned"
	_state_bar.visible = st == "research"
	match st:
		"research":
			var x := Progression.xp()
			var c := Progression.xp_cost(k)
			_state_label.text = "RESEARCHING  %s / %s XP" % [Credits.fmt(x), Credits.fmt(c)]
			_state_label.add_theme_color_override("font_color", CYAN)
			_state_bar.value = clampf(float(x) / c, 0.0, 1.0)
		"shop":
			_state_label.text = "IN THE SHOP  %s GSL credits" % Credits.fmt(Progression.shop_price(k))
			_state_label.add_theme_color_override("font_color", GOLD)
		"offer":
			_state_label.text = "OFFERED - pick your next research target"
			_state_label.add_theme_color_override("font_color", CYAN)
		_:
			_state_label.text = Progression.lock_reason(k)
			_state_label.add_theme_color_override("font_color", Color(1, 0.62, 0.55))
	var owned := st == "owned"
	_play_button.disabled = not owned
	_play_button.text = "PLAY" if owned else "LOCKED"
	_online_button.disabled = not owned
	_online_button.modulate = Color(1, 1, 1, 1.0 if owned else 0.4)


func _build_shop_button() -> void:
	_shop_button = Button.new()
	_shop_button.text = "SHOP"
	_shop_button.focus_mode = Control.FOCUS_NONE
	_shop_button.anchor_left = 1.0
	_shop_button.anchor_right = 1.0
	_shop_button.offset_right = -516
	_shop_button.offset_left = -716
	_shop_button.offset_top = 98
	_shop_button.offset_bottom = 140
	_shop_button.add_theme_font_size_override("font_size", 18)
	_shop_button.add_theme_color_override("font_color", GOLD)
	_shop_button.add_theme_color_override("font_hover_color", Color.WHITE)
	_shop_button.add_theme_stylebox_override("normal", _box(Color(0.05, 0.05, 0.07, 0.9), Color(1.0, 0.76, 0.2, 0.6), 2))
	_shop_button.add_theme_stylebox_override("hover", _box(Color(0.12, 0.1, 0.05, 0.95), GOLD, 2))
	_shop_button.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.18, 0.04, 0.95), GOLD, 2))
	_shop_button.tooltip_text = "Tanks you skipped, for GSL Credits"
	_shop_button.pressed.connect(open_shop)
	add_child(_shop_button)


func _show_toast(text: String) -> void:
	if _toast == null:
		_toast = Label.new()
		_toast.add_theme_font_size_override("font_size", 34)
		_toast.add_theme_color_override("font_color", CYAN.lerp(Color.WHITE, 0.4))
		_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_toast.add_theme_constant_override("outline_size", 10)
		_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast.anchor_left = 0.5
		_toast.anchor_right = 0.5
		_toast.offset_left = -400
		_toast.offset_right = 400
		_toast.offset_top = 160
		_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast.z_index = 50
		add_child(_toast)
	_toast.text = text
	_toast_t = 0.0
	_toast.modulate.a = 1.0


func _update_toast(delta: float) -> void:
	if _toast == null or _toast_t < 0.0:
		return
	_toast_t += delta
	_toast.modulate.a = clampf(_toast_t / 0.25, 0.0, 1.0) * clampf((4.0 - _toast_t) / 0.6, 0.0, 1.0)
	_toast.offset_top = 160.0 + 8.0 * (1.0 - clampf(_toast_t / 0.25, 0.0, 1.0))
	if _toast_t > 4.0:
		_toast_t = -1.0


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


## Dark veil + centred panel; returns the panel's VBox.
func _overlay_panel(accent: Color) -> VBoxContainer:
	_close_overlay()
	var veil := ColorRect.new()
	veil.color = Color(0, 0.01, 0.04, 0.78)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.z_index = 40
	add_child(veil)
	_overlay = veil
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var panel := PanelContainer.new()
	var box := _box(PANEL, accent.darkened(0.2), 3)
	box.content_margin_left = 32
	box.content_margin_right = 32
	box.content_margin_top = 24
	box.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	return v


func _art(key: String, size: Vector2) -> TextureRect:
	var path := "res://textures/loading/%s.jpg" % key
	var r := TextureRect.new()
	r.texture = load(path) if ResourceLoader.exists(path) else null
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.custom_minimum_size = size
	r.clip_contents = true
	return r


func _badge_row(key: String, font: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var tier := Progression.tier_of(key)
	var bd := TextureRect.new()
	bd.texture = Tiers.badge(tier)
	bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bd.custom_minimum_size = Vector2(font + 10, font + 10)
	row.add_child(bd)
	var nl := Label.new()
	nl.text = Progression.display(key)
	nl.add_theme_font_size_override("font_size", font)
	nl.add_theme_color_override("font_color", Tiers.color(tier).lerp(Color.WHITE, 0.35))
	row.add_child(nl)
	var tl := Label.new()
	tl.text = Tiers.label(tier)
	tl.add_theme_font_size_override("font_size", 13)
	tl.add_theme_color_override("font_color", Tiers.color(tier))
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tl)
	return row


## The choice after an unlock: 1-3 tank cards, pick one to research; the rest go to the SHOP.
func _open_offer(unlocked := "") -> void:
	var offer := Progression.pending_offer()
	if offer.is_empty():
		return
	var v := _overlay_panel(CYAN)
	_overlay.name = "OfferPopup"
	if unlocked != "":
		var u := Label.new()
		u.text = unlocked
		u.add_theme_font_size_override("font_size", 22)
		u.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6))
		u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(u)
	var h := Label.new()
	h.text = "CHOOSE YOUR NEXT TANK"
	h.add_theme_font_size_override("font_size", 32)
	h.add_theme_color_override("font_color", CYAN)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var sub := Label.new()
	sub.text = ("Pick your next research target. Your GSL XP goes into it after every match.\nThe ones you skip go to the SHOP, where they cost GSL Credits."
		if offer.size() > 1 else "Your next research target. Your GSL XP goes into it after every match.")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	v.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for k in offer:
		var tc := Tiers.color(Progression.tier_of(k))
		var card := PanelContainer.new()
		var cs := _box(Color(0.04, 0.06, 0.1, 0.95), tc, 3)
		cs.content_margin_left = 0
		cs.content_margin_right = 0
		cs.content_margin_top = 0
		cs.content_margin_bottom = 14
		card.add_theme_stylebox_override("panel", cs)
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		cv.custom_minimum_size = Vector2(330, 0)
		card.add_child(cv)
		cv.add_child(_art(k, Vector2(330, 186)))
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 16)
		pad.add_theme_constant_override("margin_right", 16)
		pad.add_child(inner)
		cv.add_child(pad)
		inner.add_child(_badge_row(k, 24))
		var role := Label.new()
		var d := Progression.data(k)
		role.text = d.role if d != null else ""
		role.add_theme_font_size_override("font_size", 14)
		role.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		inner.add_child(role)
		var bl := Label.new()
		bl.text = Progression.BLURB.get(k, "")
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.custom_minimum_size = Vector2(298, 44)
		bl.add_theme_font_size_override("font_size", 15)
		inner.add_child(bl)
		var cost := Label.new()
		cost.text = "%s XP to research" % Credits.fmt(Progression.xp_cost(k))
		cost.add_theme_font_size_override("font_size", 17)
		cost.add_theme_color_override("font_color", CYAN)
		inner.add_child(cost)
		var go := _card_button("RESEARCH", tc, Vector2(298, 46))
		go.toggle_mode = false
		go.name = "Pick_%s" % k
		go.pressed.connect(_pick_offer.bind(k))
		inner.add_child(go)


func _pick_offer(key: String) -> void:
	if not Progression.pick(key):
		return
	_close_overlay()
	var st := Progression.status(key)
	var msg := "RESEARCHING %s" % Progression.display(key)
	if st == "owned": # banked XP covered it already: unlocked, and maybe another choice
		await UnlockCinematic.play_keys(self, [key])
		msg = "%s UNLOCKED!" % Progression.display(key)
		Progression.just_unlocked.clear()
	_refresh_progress()
	if not Progression.pending_offer().is_empty():
		_open_offer(msg if st == "owned" else "")
	else:
		_show_toast(msg)


## The SHOP: tanks offered but skipped, for GSL Credits.
func open_shop() -> void:
	var v := _overlay_panel(GOLD)
	_overlay.name = "ShopPanel"
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	var h := Label.new()
	h.text = "SHOP"
	h.add_theme_font_size_override("font_size", 32)
	h.add_theme_color_override("font_color", GOLD)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	var coin := TextureRect.new()
	coin.texture = preload("res://textures/ui/gsl_credit.png")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(34, 34)
	top.add_child(coin)
	var have := Label.new()
	have.text = Credits.fmt(Credits.total())
	have.add_theme_font_size_override("font_size", 24)
	have.add_theme_color_override("font_color", GOLD)
	top.add_child(have)
	var sub := Label.new()
	sub.text = "Tanks you skipped in your research line. Buy one with GSL Credits to unlock it now."
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	v.add_child(sub)
	var list := Progression.shop()
	if list.is_empty():
		var none := Label.new()
		none.text = "Nothing here yet. Tanks you don't pick after an unlock end up here."
		none.add_theme_font_size_override("font_size", 17)
		none.custom_minimum_size = Vector2(640, 60)
		v.add_child(none)
	var credits := Credits.total()
	for k in list:
		var tc := Tiers.color(Progression.tier_of(k))
		var rowp := PanelContainer.new()
		var rs := _box(Color(0.04, 0.06, 0.1, 0.95), tc.darkened(0.3), 2)
		rs.content_margin_left = 8
		rs.content_margin_top = 8
		rs.content_margin_bottom = 8
		rowp.add_theme_stylebox_override("panel", rs)
		v.add_child(rowp)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		rowp.add_child(row)
		row.add_child(_art(k, Vector2(160, 90)))
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 4)
		mid.custom_minimum_size = Vector2(330, 0)
		mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mid)
		mid.add_child(_badge_row(k, 22))
		var bl := Label.new()
		bl.text = Progression.BLURB.get(k, "")
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.add_theme_font_size_override("font_size", 14)
		bl.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		mid.add_child(bl)
		var price := Progression.shop_price(k)
		var pl := Label.new()
		pl.text = "%s" % Credits.fmt(price)
		pl.custom_minimum_size = Vector2(90, 0)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pl.add_theme_font_size_override("font_size", 22)
		pl.add_theme_color_override("font_color", GOLD if credits >= price else Color(1, 0.55, 0.5))
		row.add_child(pl)
		var buy := _card_button("BUY", GOLD, Vector2(110, 50))
		buy.toggle_mode = false
		buy.name = "Buy_%s" % k
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.disabled = credits < price
		buy.add_theme_stylebox_override("disabled", _box(Color(0.15, 0.15, 0.17, 0.9), Color(1, 1, 1, 0.12), 2))
		buy.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
		buy.tooltip_text = "" if credits >= price else "You need %s more credits" % Credits.fmt(price - credits)
		buy.pressed.connect(_buy.bind(k))
		row.add_child(buy)
	var close := _card_button("CLOSE", Color(0.6, 0.6, 0.65), Vector2(140, 46))
	close.toggle_mode = false
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(_close_overlay)
	v.add_child(close)


func _buy(key: String) -> void:
	if not Progression.buy(key):
		return
	_close_overlay()
	await UnlockCinematic.play_keys(self, [key])
	Progression.just_unlocked.clear()
	_refresh_progress()
	for i in _tanks.size():
		if _tanks[i].key() == key:
			_select_tank(i)
	if not Progression.pending_offer().is_empty():
		_open_offer("%s UNLOCKED!" % Progression.display(key))
	else:
		_show_toast("%s UNLOCKED!" % Progression.display(key))
