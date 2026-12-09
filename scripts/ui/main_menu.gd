class_name MainMenu
extends Control
## Main menu: a 3D garage (Garage) with the selected tank on a pad, a slowly circling camera and
## the neon GSL / OVERMATCH sign on the back wall. Kept clean (Daniel, 2026-12-08): player tag top
## left, an icon rail (COLLECTION, PROGRESSION, SHOP) on the left, the tank's name plate bottom
## left, GAME MODE + PLAY bottom right. Panels open over it and Esc / Android back closes them:
##   COLLECTION   tank tiles (owned + locked) and the stat card (the only place it shows)
##   PROGRESSION  the research line as a horizontal row: owned, researching (XP bar), offered,
##                in the shop, locked (with what they need)
##   GAME MODE    animated card menu: ONLINE / ZONE CONTROL / TEAM DEATHMATCH (hover = blurb);
##                with ONLINE picked, PLAY opens the online lobby
##   SHOP         skipped tanks for GSL Credits; the credits counter shows only here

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
var _garage: Garage
var _name_label: Label
var _role_label: Label
var _tier_ribbon: PanelContainer
var _tier_badge: TextureRect
var _tier_label: Label
var _bars := {}
var _bar_values := {}
var _abilities: RichTextLabel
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
var _lock_icons: Array[TextureRect] = []
var _card_bars: Array[ProgressBar] = []
var _state_box: VBoxContainer
var _state_label: Label
var _state_bar: ProgressBar
var _tile_art: Array[TextureRect] = []
## Menu rework (Daniel, 2026-12-08).
const ICON_COLLECTION := preload("res://textures/ui/icon_collection.png")
const ICON_PROGRESSION := preload("res://textures/ui/icon_progression.png")
const ICON_SHOP := preload("res://textures/ui/icon_shop.png")
## [id, name, tagline, description, art]
const MODE_CHOICES: Array = [
	["online", "ONLINE", "Real players", "Play with real people. Quick Match finds an open game; Create Room gives you a 4-letter code to share. Team Deathmatch or Zone Control, empty slots filled with bots.", "res://textures/ui/mode_online.jpg"],
	[GameConfig.MODE_ZONE, "ZONE CONTROL", "5v5 vs bots", "Hold the center zone to score. Kills add 3. First to 100, or most points at 5:00.", "res://textures/ui/mode_zone.jpg"],
	[GameConfig.MODE_TDM, "TEAM DEATHMATCH", "5v5 vs bots", "First team to 12 kills wins, or most kills at 5:00.", "res://textures/ui/mode_tdm.jpg"],
]
var _rail_buttons := {}
var _prog_strip: ProgressBar
var _shop_badge: Label
var _nameplate: HBoxContainer
var _plate_badge: TextureRect
var _plate_name: Label
var _plate_role: Label
var _panel := "" ## "", "collection", "progression"
var _collection: PanelContainer
var _collection_count: Label
var _info: PanelContainer
var _progression: PanelContainer
var _mode_button: Button
var _mode_thumb: TextureRect
var _mode_label: Label
var _mode_menu: Control
var _mode_panel: PanelContainer
var _mode_cards: Array = [] ## [id, Button]
var _mode_hover := -1
var _credits_box: PanelContainer
var _cred_waiting := false ## credits earned in the last match tick up the next time the SHOP opens
var _tag_first := false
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
	_refresh_mode_button()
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
	add_child(_shade(Control.PRESET_LEFT_WIDE, Vector2(300, 0), true))
	add_child(_shade(Control.PRESET_BOTTOM_WIDE, Vector2(0, 200), false))

	# Player tag, top left (the OVERMATCH title is the neon sign on the garage wall now).
	_tag_button = Button.new()
	_tag_button.flat = true
	_tag_button.focus_mode = Control.FOCUS_NONE
	_tag_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tag_button.position = Vector2(34, 22)
	_tag_button.custom_minimum_size = Vector2(0, 44)
	_tag_button.add_theme_font_size_override("font_size", 17)
	_tag_button.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_tag_button.add_theme_color_override("font_hover_color", CYAN)
	_tag_button.tooltip_text = "Change your tag"
	_tag_button.pressed.connect(_open_tag_popup.bind(false))
	add_child(_tag_button)
	_refresh_tag()

	# Icon rail, left: COLLECTION, PROGRESSION, SHOP (Daniel, 2026-12-08).
	var rail := VBoxContainer.new()
	rail.name = "Rail"
	rail.position = Vector2(36, 84)
	rail.add_theme_constant_override("separation", 12)
	add_child(rail)
	for spec in [["collection", ICON_COLLECTION, "COLLECTION", CYAN, "Your tanks and their stats"],
			["progression", ICON_PROGRESSION, "PROGRESSION", CYAN, "Your research line: what's unlocked, what's next"],
			["shop", ICON_SHOP, "SHOP", GOLD, "Tanks you skipped, for GSL Credits"]]:
		var b := _icon_button(spec[1], spec[2], spec[3])
		b.name = "Btn_%s" % spec[0]
		b.tooltip_text = spec[4]
		b.pressed.connect(_rail_pressed.bind(spec[0]))
		rail.add_child(b)
		_rail_buttons[spec[0]] = b
	# Research progress under the PROGRESSION icon, item count on the SHOP icon.
	_prog_strip = _strip(CYAN)
	_prog_strip.offset_left = 12
	_prog_strip.offset_right = -12
	_prog_strip.offset_top = -9
	_prog_strip.offset_bottom = -5
	_rail_buttons.progression.add_child(_prog_strip)
	_shop_badge = Label.new()
	_shop_badge.add_theme_font_size_override("font_size", 15)
	_shop_badge.add_theme_color_override("font_color", Color(0.05, 0.04, 0.0))
	var bs := _box(GOLD, GOLD, 0)
	bs.set_corner_radius_all(11)
	bs.content_margin_left = 7
	bs.content_margin_right = 7
	bs.content_margin_top = 0
	bs.content_margin_bottom = 0
	_shop_badge.add_theme_stylebox_override("normal", bs)
	_shop_badge.position = Vector2(80, 4)
	_shop_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_buttons.shop.add_child(_shop_badge)

	# Tank name plate, bottom left (stats live in the collection).
	_nameplate = HBoxContainer.new()
	_nameplate.add_theme_constant_override("separation", 10)
	_nameplate.anchor_top = 1.0
	_nameplate.anchor_bottom = 1.0
	_nameplate.offset_left = 44
	_nameplate.offset_top = -126
	_nameplate.offset_bottom = -78
	_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_nameplate)
	_plate_badge = TextureRect.new()
	_plate_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_plate_badge.custom_minimum_size = Vector2(34, 34)
	_plate_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_nameplate.add_child(_plate_badge)
	_plate_name = Label.new()
	_plate_name.add_theme_font_size_override("font_size", 30)
	_plate_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_plate_name.add_theme_constant_override("outline_size", 4)
	_nameplate.add_child(_plate_name)
	_plate_role = Label.new()
	_plate_role.add_theme_font_size_override("font_size", 16)
	_plate_role.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_plate_role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_nameplate.add_child(_plate_role)

	_build_collection()
	_build_info()
	_build_credits()

	# Bottom right: GAME MODE, then PLAY.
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
	_build_mode_button(bottom)

	var play := Button.new()
	play.name = "Play"
	play.text = "PLAY"
	play.focus_mode = Control.FOCUS_NONE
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
	play.pressed.connect(_play_pressed)
	bottom.add_child(play)
	_play_button = play

	_build_mode_menu()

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
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)


## Stat card, top right: shown only while the COLLECTION is open.
func _build_info() -> void:
	var info := PanelContainer.new()
	_info = info
	info.name = "StatCard"
	info.visible = false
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
	box.offset_right = -40
	box.offset_left = -240
	box.offset_top = 28
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.tooltip_text = "GSL Credits: earned after every match"
	box.name = "Credits"
	box.visible = false # only while the SHOP is open
	box.z_index = 45
	add_child(box)
	_credits_box = box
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
	_credits_plus.offset_left = -240
	_credits_plus.offset_right = -40
	_credits_plus.offset_top = 84
	_credits_plus.z_index = 46
	_credits_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_credits_plus.modulate.a = 0.0
	_credits_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_credits_plus)
	_cred_to = Credits.total()
	_cred_from = maxi(_cred_to - Credits.pending_tick, 0)
	if Credits.pending_tick > 0:
		_credits_plus.text = "+%s" % Credits.fmt(Credits.pending_tick)
		_cred_waiting = true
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
	if _garage.tank == null or _garage.tank.data != d:
		_garage.show_tank(d, GameConfig.PLAYER_NUMBERS.get(d.key(), 0))
	_plate_name.text = d.display_name.to_upper()
	_plate_name.add_theme_color_override("font_color", d.body_color.lerp(Color.WHITE, 0.35))
	_plate_badge.texture = Tiers.badge(d.tier)
	_plate_role.text = "%s   %s" % [Tiers.label(d.tier), d.role]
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


## The online screen over the garage (scripts/ui/online_lobby.gd).
func open_online() -> OnlineLobby:
	if not Progression.owns_path(GameConfig.TANKS[_sel]):
		return null
	close_panels()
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
	_tag_first = first_time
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


# ---------------------------------------------------------------- menu rework (2026-12-08)

## Square icon button for the left rail: custom icon on top, caption under it.
func _icon_button(tex: Texture2D, text: String, accent: Color) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(112, 112)
	b.add_theme_stylebox_override("normal", _box(Color(0.04, 0.06, 0.1, 0.78), accent.darkened(0.55), 2))
	b.add_theme_stylebox_override("hover", _box(Color(0.08, 0.11, 0.18, 0.92), accent, 2))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.72), accent, 3))
	b.add_theme_stylebox_override("hover_pressed", _box(accent.darkened(0.65), accent.lightened(0.2), 3))
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.offset_left = -34
	icon.offset_right = 34
	icon.offset_top = 10
	icon.offset_bottom = 78
	b.add_child(icon)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.88))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.anchor_right = 1.0
	l.offset_top = -32
	l.offset_bottom = -12
	b.add_child(l)
	return b


func _strip(c: Color) -> ProgressBar:
	var strip := ProgressBar.new()
	strip.show_percentage = false
	strip.max_value = 1.0
	strip.step = 0.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("background", _bar_box(Color(0, 0, 0, 0.55)))
	strip.add_theme_stylebox_override("fill", _bar_box(c))
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.anchor_right = 1.0
	return strip


func _owned_count() -> int:
	var n := 0
	for d in _tanks:
		if Progression.owns(d.key()):
			n += 1
	return n


func _rail_pressed(which: String) -> void:
	if which == "shop":
		if _overlay != null and _overlay.name == "ShopPanel":
			_close_overlay()
		else:
			open_shop()
		return
	_set_panel("" if _panel == which else which)


func _set_rail(which: String) -> void:
	for k in _rail_buttons:
		(_rail_buttons[k] as Button).set_pressed_no_signal(k == which)


func open_collection() -> void:
	_set_panel("collection")


func open_progression() -> void:
	_set_panel("progression")


## Closes everything over the clean garage: panels, mode menu, shop / offer overlay.
func close_panels() -> void:
	_close_overlay()
	_close_mode_menu(false)
	_set_panel("")


## Opens one side panel (or none). The pad goes back to your selected owned tank on close.
func _set_panel(which: String) -> void:
	if which != "":
		_close_overlay()
		_close_mode_menu(false)
	_panel = which
	_set_rail(which)
	var coll := which == "collection"
	_collection.visible = coll
	_info.visible = coll
	_nameplate.visible = not coll
	if coll:
		_slide_in(_collection, -40.0)
		_slide_in(_info, 40.0)
	if which == "progression":
		_build_progression()
		_progression.visible = true
		_slide_in(_progression, 0.0, 30.0)
	elif _progression != null:
		_progression.visible = false
	if which == "" and not Progression.owns_path(GameConfig.TANKS[_sel]):
		_select_tank(_index_of(GameConfig.tank_path))


func _slide_in(c: Control, dx: float, dy := 0.0) -> void:
	var to := c.position
	c.position = to + Vector2(dx, dy)
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "position", to, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.16)


# ---- COLLECTION

func _build_collection() -> void:
	_collection = PanelContainer.new()
	_collection.name = "Collection"
	var st := _box(PANEL, CYAN.darkened(0.45), 2)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 12
	st.content_margin_bottom = 16
	_collection.add_theme_stylebox_override("panel", st)
	_collection.position = Vector2(164, 84)
	_collection.visible = false
	add_child(_collection)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_collection.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var h := Label.new()
	h.text = "COLLECTION"
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", CYAN)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h)
	_collection_count = Label.new()
	_collection_count.add_theme_font_size_override("font_size", 15)
	_collection_count.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_collection_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_collection_count)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(3 * 152 + 2 * 10 + 8, 590)
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for i in _tanks.size():
		grid.add_child(_tank_tile(i))


## A tank tile: loading art, tier border + badge, name; lock icon and dimmed art if not owned,
## research bar on the research target.
func _tank_tile(i: int) -> Button:
	var d := _tanks[i]
	var tc := Tiers.color(d.tier)
	var b := _card_button("", tc, Vector2(152, 106))
	b.name = "Tile_%s" % d.key()
	b.clip_contents = true
	var art := _art(d.key(), Vector2.ZERO, true)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 4
	art.offset_top = 4
	art.offset_right = -4
	art.offset_bottom = -4
	b.add_child(art)
	_tile_art.append(art)
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.62)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.anchor_right = 1.0
	band.offset_left = 4
	band.offset_right = -4
	band.offset_top = -32
	band.offset_bottom = -4
	b.add_child(band)
	var badge := TextureRect.new()
	badge.texture = Tiers.badge(d.tier)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.anchor_top = 1.0
	badge.anchor_bottom = 1.0
	badge.offset_left = 8
	badge.offset_right = 28
	badge.offset_top = -29
	badge.offset_bottom = -9
	b.add_child(badge)
	var nl := Label.new()
	nl.text = d.display_name.to_upper()
	nl.add_theme_font_size_override("font_size", 15)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl.anchor_top = 1.0
	nl.anchor_bottom = 1.0
	nl.offset_left = 32
	nl.offset_top = -31
	nl.offset_bottom = -7
	b.add_child(nl)
	var lock := TextureRect.new()
	lock.texture = LOCK_ICON
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.anchor_left = 1.0
	lock.anchor_right = 1.0
	lock.offset_left = -32
	lock.offset_right = -10
	lock.offset_top = 10
	lock.offset_bottom = 32
	b.add_child(lock)
	_lock_icons.append(lock)
	var strip := _strip(CYAN)
	strip.offset_left = 8
	strip.offset_right = -8
	strip.offset_top = -40
	strip.offset_bottom = -35
	b.add_child(strip)
	_card_bars.append(strip)
	b.pressed.connect(_select_tank.bind(i))
	_tank_buttons.append(b)
	return b


# ---- PROGRESSION

## Research line order: owned, researching, offered, in the shop, locked; each group in tree
## order (breadth first from Strongarm).
func _research_line() -> Array:
	var order: Array = []
	var q: Array = [Progression.START]
	while not q.is_empty():
		var k: String = q.pop_front()
		if k in order:
			continue
		order.append(k)
		q.append_array(Progression.TREE.get(k, []))
	for k in Progression.all_keys():
		if not k in order:
			order.append(k)
	var out: Array = []
	for st in ["owned", "research", "offer", "shop", "locked"]:
		for k in order:
			if Progression.status(k) == st:
				out.append(k)
	return out


func _build_progression() -> void:
	if _progression == null:
		_progression = PanelContainer.new()
		_progression.name = "Progression"
		var st := _box(PANEL, CYAN.darkened(0.45), 2)
		st.content_margin_left = 18
		st.content_margin_right = 18
		st.content_margin_top = 12
		st.content_margin_bottom = 12
		_progression.add_theme_stylebox_override("panel", st)
		_progression.anchor_top = 1.0
		_progression.anchor_bottom = 1.0
		_progression.anchor_right = 1.0
		_progression.offset_left = 164
		_progression.offset_right = -40
		_progression.offset_bottom = -146
		_progression.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_progression.visible = false
		add_child(_progression)
	for c in _progression.get_children():
		_progression.remove_child(c)
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_progression.add_child(v)
	# Header: title, then the current research with a big bar.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	v.add_child(head)
	var h := Label.new()
	h.text = "PROGRESSION"
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", CYAN)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(h)
	var tgt := Progression.target()
	var xp := Progression.xp()
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(rv)
	var rrow := HBoxContainer.new()
	rv.add_child(rrow)
	var rl := Label.new()
	rl.add_theme_font_size_override("font_size", 18)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rrow.add_child(rl)
	var xl := Label.new()
	xl.add_theme_font_size_override("font_size", 17)
	xl.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	rrow.add_child(xl)
	if tgt != "":
		rl.text = "RESEARCHING  %s" % Progression.display(tgt)
		rl.add_theme_color_override("font_color", Tiers.color(Progression.tier_of(tgt)).lerp(Color.WHITE, 0.35))
		xl.text = "%s / %s XP" % [Credits.fmt(xp), Credits.fmt(Progression.xp_cost(tgt))]
		var big := ProgressBar.new()
		big.name = "ResearchBar"
		big.show_percentage = false
		big.max_value = 1.0
		big.step = 0.0
		big.custom_minimum_size = Vector2(0, 14)
		big.value = clampf(float(xp) / Progression.xp_cost(tgt), 0.0, 1.0)
		big.add_theme_stylebox_override("background", _bar_box(Color(1, 1, 1, 0.1)))
		big.add_theme_stylebox_override("fill", _bar_box(CYAN))
		rv.add_child(big)
	elif not Progression.pending_offer().is_empty():
		rl.text = "CHOOSE YOUR NEXT TANK"
		rl.add_theme_color_override("font_color", CYAN)
		var pick := _card_button("CHOOSE NEXT", CYAN, Vector2(200, 44))
		pick.toggle_mode = false
		pick.pressed.connect(func() -> void: _open_offer(""))
		rrow.add_child(pick)
	else:
		rl.text = "ALL RESEARCHED" if Progression.shop().is_empty() else "NOTHING TO RESEARCH"
		xl.text = "XP turns into credits (2 XP = 1)"
	var hint := Label.new()
	hint.text = "GSL XP from every match goes into the tank you're researching. Every unlock offers the next ones; the ones you skip wait in the SHOP."
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	v.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.name = "Line"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 246)
	v.add_child(scroll)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 4)
	scroll.add_child(row)
	var line := _research_line()
	var focus: Control = null
	for n in line.size():
		if n > 0:
			var arrow := Label.new()
			arrow.text = "›"
			arrow.add_theme_font_size_override("font_size", 34)
			arrow.add_theme_color_override("font_color", Color(1, 1, 1, 0.3))
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(arrow)
		var card := _line_card(line[n])
		row.add_child(card)
		if Progression.status(line[n]) == "research":
			focus = card
	if focus != null:
		scroll.call_deferred("ensure_control_visible", focus)


func _line_card(k: String) -> Button:
	var st := Progression.status(k)
	var tc := Tiers.color(Progression.tier_of(k))
	var accent: Color = {"owned": tc, "research": CYAN, "offer": CYAN, "shop": GOLD}.get(st, Color(0.5, 0.52, 0.58))
	var b := _card_button("", accent, Vector2(204, 240))
	b.toggle_mode = false
	b.name = "Line_%s" % k
	b.set_meta("status", st)
	if st == "research":
		b.add_theme_stylebox_override("normal", _box(CYAN.darkened(0.78), CYAN, 4))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 5
	v.offset_top = 5
	v.offset_right = -5
	v.offset_bottom = -8
	b.add_child(v)
	var art := _art(k, Vector2(194, 108), true)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if st != "owned":
		art.modulate = Color(0.45, 0.47, 0.52) if st == "locked" else Color(0.8, 0.82, 0.86)
	v.add_child(art)
	if st == "locked":
		var lk := TextureRect.new()
		lk.texture = LOCK_ICON
		lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lk.set_anchors_preset(Control.PRESET_CENTER)
		lk.offset_left = -18
		lk.offset_right = 18
		lk.offset_top = -18
		lk.offset_bottom = 18
		art.add_child(lk)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 6)
	v.add_child(pad)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(inner)
	var br := _badge_row(k, 17)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(br)
	var chip := Label.new()
	chip.add_theme_font_size_override("font_size", 13)
	inner.add_child(chip)
	var info := Label.new()
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(180, 0)
	match st:
		"owned":
			chip.text = "OWNED"
			chip.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
			info.text = Progression.BLURB.get(k, "")
		"research":
			chip.text = "RESEARCHING"
			chip.add_theme_color_override("font_color", CYAN)
			var bar := ProgressBar.new()
			bar.name = "XPBar"
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.step = 0.0
			bar.custom_minimum_size = Vector2(0, 12)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.value = clampf(float(Progression.xp()) / Progression.xp_cost(k), 0.0, 1.0)
			bar.add_theme_stylebox_override("background", _bar_box(Color(1, 1, 1, 0.12)))
			bar.add_theme_stylebox_override("fill", _bar_box(CYAN))
			inner.add_child(bar)
			info.text = "%s / %s XP" % [Credits.fmt(Progression.xp()), Credits.fmt(Progression.xp_cost(k))]
			info.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		"offer":
			chip.text = "OFFERED - PICK NEXT"
			chip.add_theme_color_override("font_color", CYAN)
			info.text = "%s XP to research" % Credits.fmt(Progression.xp_cost(k))
		"shop":
			chip.text = "IN THE SHOP"
			chip.add_theme_color_override("font_color", GOLD)
			info.text = "%s GSL credits" % Credits.fmt(Progression.shop_price(k))
		_:
			chip.text = "LOCKED"
			chip.add_theme_color_override("font_color", Color(1, 0.62, 0.55))
			info.text = "%s\n%s XP to research" % [Progression.lock_reason(k).trim_prefix("LOCKED - ").capitalize(), Credits.fmt(Progression.xp_cost(k))]
	inner.add_child(info)
	b.tooltip_text = Progression.BLURB.get(k, "")
	match st:
		"shop":
			b.pressed.connect(open_shop)
		"offer":
			b.pressed.connect(func() -> void: _open_offer(""))
		_:
			b.pressed.connect(_select_tank.bind(_index_of("res://data/tanks/%s.tres" % k)))
	return b


# ---- GAME MODE

func _mode_index_of(id: String) -> int:
	for i in MODE_CHOICES.size():
		if MODE_CHOICES[i][0] == id:
			return i
	return 1


func _mode_id() -> String:
	return "online" if GameConfig.play_online else GameConfig.mode


func _mode_art(i: int) -> Texture2D:
	var p: String = MODE_CHOICES[i][4]
	return load(p) if ResourceLoader.exists(p) else null


func _build_mode_button(parent: Control) -> void:
	var b := Button.new()
	b.name = "GameMode"
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(340, 92)
	b.add_theme_stylebox_override("normal", _box(PANEL, CYAN.darkened(0.35), 2))
	b.add_theme_stylebox_override("hover", _box(PANEL.lightened(0.08), CYAN, 2))
	b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.72), CYAN, 3))
	b.add_theme_stylebox_override("hover_pressed", _box(CYAN.darkened(0.66), CYAN, 3))
	b.tooltip_text = "Pick a game mode"
	b.pressed.connect(func() -> void:
		if _mode_menu.visible:
			_close_mode_menu(true)
		else:
			open_mode_menu())
	parent.add_child(b)
	_mode_button = b
	_mode_thumb = TextureRect.new()
	_mode_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mode_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_mode_thumb.clip_contents = true
	_mode_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_thumb.anchor_bottom = 1.0
	_mode_thumb.offset_left = 8
	_mode_thumb.offset_right = 8 + 128
	_mode_thumb.offset_top = 8
	_mode_thumb.offset_bottom = -8
	b.add_child(_mode_thumb)
	var cap := Label.new()
	cap.text = "GAME MODE  ▲"
	cap.add_theme_font_size_override("font_size", 13)
	cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.position = Vector2(150, 14)
	b.add_child(cap)
	_mode_label = Label.new()
	_mode_label.add_theme_font_size_override("font_size", 22)
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_label.position = Vector2(150, 36)
	_mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_label.custom_minimum_size = Vector2(182, 0)
	b.add_child(_mode_label)


func _refresh_mode_button() -> void:
	var i := _mode_index_of(_mode_id())
	_mode_label.text = MODE_CHOICES[i][1]
	_mode_thumb.texture = _mode_art(i)
	for c in _mode_cards:
		var sel: bool = c[0] == _mode_id()
		(c[1] as Button).set_pressed_no_signal(sel)
	_hover_mode(_mode_hover)


func _build_mode_menu() -> void:
	_mode_menu = Control.new()
	_mode_menu.name = "ModeMenu"
	_mode_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mode_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_menu.visible = false
	_mode_menu.z_index = 30
	add_child(_mode_menu)
	# Tap anywhere outside the menu closes it (touch has no hover-off).
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			_close_mode_menu(true))
	_mode_menu.add_child(catcher)
	_mode_panel = PanelContainer.new()
	var st := _box(PANEL, CYAN.darkened(0.25), 2)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 12
	_mode_panel.add_theme_stylebox_override("panel", st)
	_mode_panel.anchor_left = 1.0
	_mode_panel.anchor_right = 1.0
	_mode_panel.anchor_top = 1.0
	_mode_panel.anchor_bottom = 1.0
	_mode_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_mode_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_mode_panel.offset_right = -40
	_mode_panel.offset_bottom = -142
	_mode_menu.add_child(_mode_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_mode_panel.add_child(v)
	var h := Label.new()
	h.text = "SELECT GAME MODE"
	h.add_theme_font_size_override("font_size", 16)
	h.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	v.add_child(h)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in MODE_CHOICES.size():
		var m: Array = MODE_CHOICES[i]
		var b := _card_button("", CYAN, Vector2(212, 160))
		b.name = "Mode_%s" % m[0]
		b.clip_contents = true
		b.add_theme_stylebox_override("normal", _box(Color(0.03, 0.05, 0.09, 0.95), Color(1, 1, 1, 0.14), 2))
		b.add_theme_stylebox_override("pressed", _box(CYAN.darkened(0.7), CYAN, 4))
		b.add_theme_stylebox_override("hover_pressed", _box(CYAN.darkened(0.62), CYAN.lightened(0.25), 4))
		var art := TextureRect.new()
		art.texture = _mode_art(i)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents = true
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.anchor_right = 1.0
		art.offset_left = 4
		art.offset_right = -4
		art.offset_top = 4
		art.offset_bottom = 4 + 110
		b.add_child(art)
		var nl := Label.new()
		nl.text = m[1]
		nl.add_theme_font_size_override("font_size", 17)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.position = Vector2(12, 116)
		b.add_child(nl)
		var tl := Label.new()
		tl.text = m[2]
		tl.add_theme_font_size_override("font_size", 12)
		tl.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.position = Vector2(12, 138)
		b.add_child(tl)
		b.pressed.connect(_pick_mode.bind(i)) # no tooltip: the description line under the cards does that
		b.mouse_entered.connect(_hover_mode.bind(i))
		b.mouse_exited.connect(_hover_mode.bind(-1))
		row.add_child(b)
		_mode_cards.append([m[0], b])
	_mode_desc = Label.new()
	_mode_desc.name = "ModeDesc"
	_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc.custom_minimum_size = Vector2(3 * 212 + 20, 40)
	_mode_desc.add_theme_font_size_override("font_size", 14)
	_mode_desc.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	v.add_child(_mode_desc)


func open_mode_menu() -> void:
	_set_panel("")
	_close_overlay()
	_mode_menu.visible = true
	_mode_button.set_pressed_no_signal(true)
	_mode_hover = -1
	_refresh_mode_button()
	# Grow up out of the button, cards fading in one after another.
	_mode_panel.pivot_offset = _mode_panel.size
	_mode_panel.scale = Vector2(0.9, 0.35)
	_mode_panel.modulate.a = 0.0
	var tw := _mode_panel.create_tween().set_parallel(true)
	tw.tween_property(_mode_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_mode_panel, "modulate:a", 1.0, 0.14)
	for i in _mode_cards.size():
		var b: Button = _mode_cards[i][1]
		b.modulate.a = 0.0
		tw.tween_property(b, "modulate:a", 1.0, 0.16).set_delay(0.06 + 0.05 * i)


func _close_mode_menu(animated: bool) -> void:
	if _mode_menu == null or not _mode_menu.visible:
		return
	_mode_button.set_pressed_no_signal(false)
	if not animated:
		_mode_menu.visible = false
		return
	_mode_panel.pivot_offset = _mode_panel.size
	var tw := _mode_panel.create_tween().set_parallel(true)
	tw.tween_property(_mode_panel, "scale", Vector2(0.92, 0.4), 0.13).set_ease(Tween.EASE_IN)
	tw.tween_property(_mode_panel, "modulate:a", 0.0, 0.13)
	tw.chain().tween_callback(func() -> void:
		_mode_menu.visible = false
		_mode_panel.scale = Vector2.ONE
		_mode_panel.modulate.a = 1.0)


## Description under the cards: the hovered card's, else the selected one's.
func _hover_mode(i: int) -> void:
	_mode_hover = i
	if _mode_desc == null:
		return
	var k := i if i >= 0 else _mode_index_of(_mode_id())
	_mode_desc.text = "%s: %s" % [MODE_CHOICES[k][1], MODE_CHOICES[k][3]]


## Sets the mode: ONLINE (PLAY opens the online lobby) or an offline mode (GameConfig.mode).
func select_mode(id: String) -> void:
	if id == "online":
		GameConfig.play_online = true
	else:
		GameConfig.play_online = false
		GameConfig.mode = id
	_refresh_mode_button()


func _pick_mode(i: int) -> void:
	select_mode(MODE_CHOICES[i][0])
	# Short beat so the highlight lands, then fold away.
	get_tree().create_timer(0.22).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_close_mode_menu(true))


func _play_pressed() -> void:
	if not Progression.owns_path(GameConfig.TANKS[_sel]):
		return
	if GameConfig.play_online:
		open_online()
	else:
		_deploy()


# ---- back / Esc

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if back():
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## Closes the top-most thing over the garage. False when there was nothing to close.
func back() -> bool:
	if get_node_or_null("Online") != null:
		return false # the lobby handles its own Esc
	if _tag_popup != null:
		if not _tag_first:
			_close_tag_popup()
		return true
	if _overlay != null:
		_close_overlay()
		_set_rail(_panel)
		return true
	if _mode_menu != null and _mode_menu.visible:
		_close_mode_menu(true)
		return true
	if _panel != "":
		_set_panel("")
		return true
	return false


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
		_tile_art[i].modulate = Color.WHITE if owned else (Color(0.42, 0.44, 0.5) if st == "locked" else Color(0.75, 0.77, 0.82))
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
	_prog_strip.visible = tgt != ""
	if tgt != "":
		_prog_strip.value = clampf(float(txp) / Progression.xp_cost(tgt), 0.0, 1.0)
	_rail_buttons.progression.tooltip_text = ("Researching %s: %s / %s XP" % [Progression.display(tgt), Credits.fmt(txp), Credits.fmt(Progression.xp_cost(tgt))]) if tgt != "" else "Your research line"
	var n := Progression.shop().size()
	_shop_badge.text = str(n)
	_shop_badge.visible = n > 0
	_collection_count.text = "%d / %d owned" % [_owned_count(), _tanks.size()]
	if _progression != null and _progression.visible:
		_build_progression()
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
		if _rail_buttons.has("shop"):
			(_rail_buttons.shop as Button).set_pressed_no_signal(false)
	if _credits_box != null:
		_credits_box.visible = false
		_credits_plus.modulate.a = 0.0
		_cred_t = -1.0
		_credits_label.text = Credits.fmt(Credits.total())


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


func _art(key: String, size: Vector2, focus := false) -> TextureRect:
	var path := "res://textures/loading/%s.jpg" % key
	var r := TextureRect.new()
	r.texture = load(path) if ResourceLoader.exists(path) else null
	if focus and r.texture != null:
		# Zoom on the tank (it flies through the upper left of every loading still).
		var at := AtlasTexture.new()
		at.atlas = r.texture
		at.region = Rect2(Vector2(r.texture.get_width(), r.texture.get_height()) * Vector2(0.04, 0.03), Vector2(r.texture.get_width(), r.texture.get_height()) * 0.66)
		r.texture = at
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
	_close_mode_menu(false)
	_set_panel("")
	_set_rail("shop")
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
	# The GSL Credits counter (top right) shows only while the shop is open; credits won in the
	# last match tick up now.
	_credits_box.visible = true
	if _cred_waiting:
		_cred_waiting = false
		_cred_t = CRED_WAIT - 0.35
		_cred_last = -1
		_credits_label.text = Credits.fmt(_cred_from)
	else:
		_credits_label.text = Credits.fmt(Credits.total())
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
