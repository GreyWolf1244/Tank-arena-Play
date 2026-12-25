class_name Hud
extends CanvasLayer
## Everything 2D: aim reticle, gun marker (where the barrel really points, sized by accuracy,
## colored by penetration chance), reload, HP, speed, hit callouts, and the sci-fi gunner sight.

const CYAN := Color(0.3, 0.95, 1.0)
const GREEN := Color(0.35, 1.0, 0.45)
const YELLOW := Color(1.0, 0.85, 0.2)
const RED := Color(1.0, 0.3, 0.3)
const GREY := Color(0.8, 0.85, 0.9)

var tank: Tank
var cam: TankCamera
var game: MatchState

const BLUE_UI := Color(0.35, 0.6, 1.0)
const RED_UI := Color(1.0, 0.35, 0.3)
const ZAP := Color(0.45, 0.75, 1.0) ## Enforcer's electric blue (clamp, Electric Charge, charged rounds)
const CLOAK_UI := Color(0.72, 0.5, 1.0) ## Ghost: The Unseen
const EMP_UI := Color(0.55, 0.82, 1.0) ## Relentless: EMP Heaven

var _canvas: Control
var _settings_btn: Button ## SETTINGS on the pause screen (mouse released / touch paused)
var _font: Font
var _hp_ghost := {} ## tank id -> [ghost frac, last frac, last hit time] for the health plates
var _gun_point := Vector3.ZERO
var _gun_zone: ArmorZone = null
var _gun_normal := Vector3.UP
var _callout := ""
var _callout_color := Color.WHITE
var _callout_time := 0.0
## Incoming-hit icon at the bottom centre (Daniel, 2026-12-15): cracked shield = penetrated,
## shining shield = armour blocked it, arrow off a plate = ricochet. Newest hit replaces it.
const HIT_ICON_TIME := 1.1
var _hit_icon := -1 ## ArmorMath.Result of the last hit taken, -1 = none
var _hit_icon_time := 0.0
var _hit_icon_dmg := 0
var _hit_flash := 0.0
var _heal_flash := {} ## tank id -> engine-clock second it was last healed (green plate flash)
var _respawn_at := 0.0
## A Mirage hologram's fake hit on us: [damage, engine-clock second] (the HP bar flickers as if
## it took it, then shows the truth).
var _fake_hit := [0, -9.0]
const FAKE_FLICKER := 0.45
const HOLO_UI := Color(0.45, 0.8, 1.0) ## Mirage: holograms / The real me
const LOCK_UI := Color(1.0, 0.38, 0.26) ## Lockdown: stabilizers / Shoot and move
const TITAN_UI := Color(0.45, 0.92, 1.0) ## Titan: Hold the Line
const RF_UI := Color(1.0, 0.68, 0.15) ## Titan: Return Fire meter
const RAIN_UI := Color(1.0, 0.42, 0.14) ## Demolisher: Missile rain HUD
const FIRE_UI := Color(1.0, 0.5, 0.12) ## Demolisher: Fire Charge


func setup(p_tank: Tank, p_cam: TankCamera) -> void:
	tank = p_tank
	cam = p_cam


## Forget anything a cinematic left behind (damage ghosts, flashes, callout text).
func reset_state() -> void:
	_hp_ghost.clear()
	_heal_flash.clear()
	_hit_flash = 0.0
	_callout = ""
	_callout_time = 0.0
	_hit_icon_time = 0.0
	_respawn_at = 0.0
	_fake_hit = [0, -9.0]


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	# Pause screen: SETTINGS (Tank models), centred under the controls list (placed in _process).
	_settings_btn = SettingsPanel.gear_button()
	_settings_btn.size = Vector2(96, 84)
	_settings_btn.visible = false
	_settings_btn.pressed.connect(open_settings)
	add_child(_settings_btn)
	Events.shell_hit.connect(_on_shell_hit)
	Events.tank_destroyed.connect(_on_tank_destroyed)
	Events.tank_healed.connect(func(t: Node, amount: int, healer: Node) -> void:
		_heal_flash[t.get_instance_id()] = Time.get_ticks_msec() / 1000.0
		if t == tank and amount > 0 and healer != tank: # an ally's Pulse patched you up
			_set_callout("BACKUP ARRIVED  +%d HP" % amount, Color(0.35, 1.0, 0.5)))


func _process(delta: float) -> void:
	_callout_time = maxf(_callout_time - delta, 0.0)
	_hit_icon_time = maxf(_hit_icon_time - delta, 0.0)
	_hit_flash = maxf(_hit_flash - delta * 2.5, 0.0)
	if tank:
		_gun_point = _trace_gun()
	_settings_btn.visible = tank != null and cam != null and not GameInput.is_live() and (game == null or not game.over) \
		and not (tank.kit != null and tank.kit.rain_intro())
	if _settings_btn.visible:
		var vs := _canvas.size
		_settings_btn.position = Vector2(vs.x * 0.5 - 48.0, vs.y * 0.5 + (100.0 if GameInput.touch_mode else 222.0))
	_canvas.queue_redraw()


## Opens the SETTINGS overlay over the match (the match keeps running; it's just the look).
func open_settings() -> SettingsPanel:
	return SettingsPanel.open(self)


## True when screen point `p` is on the pause screen's SETTINGS button (TouchControls asks).
func settings_hit(p: Vector2) -> bool:
	return _settings_btn != null and _settings_btn.visible and _settings_btn.get_global_rect().has_point(p)


func _trace_gun() -> Vector3:
	var origin := tank.get_muzzle_position()
	var dir := tank.get_gun_direction()
	var exclude := tank.armor_rids.duplicate()
	exclude.append(tank.get_rid())
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * TankCamera.AIM_RANGE, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, exclude)
	q.collide_with_areas = true
	var hit := tank.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_gun_zone = null
		return origin + dir * TankCamera.AIM_RANGE
	_gun_zone = hit.collider as ArmorZone
	_gun_normal = hit.normal
	return hit.position


func _on_shell_hit(info: Dictionary) -> void:
	if tank == null:
		return
	if info.shooter == tank and info.target != null and info.get("source", "") == "explosive":
		_set_callout("EXPLOSIVE AMMO  -%d" % info.damage, YELLOW if info.target.alive else RED)
	elif info.shooter == tank and info.target != null and info.get("source", "") == "residue":
		_set_callout("TEMPORAL RESIDUE  -%d" % info.damage, YELLOW if info.target.alive else RED)
	elif info.shooter == tank and info.target != null and info.get("absorbed", false):
		_set_callout("ABSORBED BY WALL", GREY)
	elif info.shooter == tank and info.target != null and info.get("exploded", false):
		pass # Scatter's pellet went off instead of bouncing; its blast hits set the callout
	elif info.shooter == tank and info.target != null:
		match info.result:
			ArmorMath.Result.PENETRATION:
				_set_callout("PENETRATED  -%d" % info.damage, YELLOW if info.target.alive else RED)
			ArmorMath.Result.RICOCHET:
				_set_callout("RICOCHET", CYAN)
			ArmorMath.Result.NO_PENETRATION:
				_set_callout("NO PENETRATION  (%d mm)" % int(info.effective), GREY)
	elif info.target == tank:
		if info.result == ArmorMath.Result.PENETRATION:
			_hit_flash = 1.0
			if info.get("fake", false):
				_fake_hit = [int(info.damage), Time.get_ticks_msec() / 1000.0]
		if info.result in [ArmorMath.Result.PENETRATION, ArmorMath.Result.RICOCHET, ArmorMath.Result.NO_PENETRATION]:
			_hit_icon = info.result
			_hit_icon_time = HIT_ICON_TIME
			_hit_icon_dmg = int(info.get("damage", 0))


func _on_tank_destroyed(t: Node, killer: Node) -> void:
	if t == tank:
		_respawn_at = Time.get_ticks_msec() / 1000.0 + tank.respawn_delay
	elif killer == tank:
		_set_callout("TARGET DESTROYED", RED)


func _set_callout(text: String, color: Color) -> void:
	_callout = text
	_callout_color = color
	_callout_time = 1.6


# ---------------------------------------------------------------- drawing

func _on_draw() -> void:
	if tank == null or cam == null:
		return
	var size := _canvas.size
	var center := size * 0.5
	var camera := cam.get_active_camera()

	if _hit_flash > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.1, 0.1, 0.25 * _hit_flash))

	var guiding := tank.kit != null and tank.kit.in_missile_view()
	if tank.kit != null and tank.kit.rain_intro():
		# The bomb-bay cinematic: just letterbox bars, nothing else on screen.
		var bar := size.y * 0.09
		_canvas.draw_rect(Rect2(0, 0, size.x, bar), Color(0, 0, 0, 1))
		_canvas.draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0, 0, 0, 1))
		return
	if guiding:
		_draw_guidance(size, center)
	elif cam.zoomed and tank.alive:
		_draw_sight(size, center)
	elif tank.alive:
		_draw_aim_cross(center, 7.0, Color(1, 1, 1, 0.85))

	if not guiding:
		_draw_tank_markers(camera)
	if tank.kit != null and tank.kit.targeting:
		_draw_lock_markers(camera)
	elif AbilityKit.revealed_for(tank.team):
		_draw_lock_markers(camera)
	_draw_marked(camera)
	if tank.alive and not guiding:
		_draw_gun_marker(camera)

	if not (not tank.alive and cam.is_spectating()):
		_draw_status(size)

	if _callout_time > 0.0:
		var c := _callout_color
		c.a = clampf(_callout_time / 0.5, 0.0, 1.0)
		_text_centered(Vector2(center.x, center.y + 90), _callout, 26, c)

	if _hit_icon_time > 0.0 and tank.alive:
		_draw_hit_icon(Vector2(center.x, size.y - 175))

	if not tank.alive:
		var left := maxf(_respawn_at - Time.get_ticks_msec() / 1000.0, 0.0)
		if cam.is_spectating():
			_draw_killer_banner(size, cam.spectate, left)
		else:
			_text_centered(center + Vector2(0, -40), "DESTROYED", 54, RED)
			_text_centered(center + Vector2(0, 10), "Respawning in %.1f s" % left, 24, Color.WHITE)

	if game != null:
		_draw_match_bar(size)
		_draw_kill_feed(size)
		if game.over:
			_draw_end_overlay(size, center)
			return

	if not GameInput.is_live() and (game == null or not game.over):
		_draw_start_overlay(size, center)


## While the camera watches the tank that killed us (Daniel, 2026-12-17): a banner along the
## bottom with who they are, their tank and tier, and their live match stats (kills, assists,
## score), plus the respawn countdown above it. Slides up as it appears.
func _draw_killer_banner(size: Vector2, k: Tank, left: float) -> void:
	var age := Time.get_ticks_msec() / 1000.0 - (cam._spec_at)
	var e := 1.0 - pow(1.0 - clampf(age / 0.35, 0.0, 1.0), 3.0)
	var w := minf(860.0, size.x - 32.0)
	var h := 104.0
	var x := (size.x - w) * 0.5
	var y := size.y - 24.0 - h + (1.0 - e) * (h + 40.0)
	var team_col := RED_UI if k.team != tank.team else BLUE_UI
	var tier_col := Tiers.color(k.data.tier) if Tiers.valid(k.data.tier) else Color(0.8, 0.85, 0.9)
	# Panel: dark glass, team-coloured edge on the left, tier-coloured line along the top.
	_canvas.draw_rect(Rect2(x, y, w, h), Color(0.02, 0.02, 0.07, 0.82))
	_canvas.draw_rect(Rect2(x, y, 8, h), team_col)
	_canvas.draw_rect(Rect2(x, y, w, 3), Color(tier_col.r, tier_col.g, tier_col.b, 0.9))
	# Respawn countdown and the DESTROYED tag sit just above the panel.
	_text_centered(Vector2(size.x * 0.5, y - 46), "DESTROYED", 34, Color(RED.r, RED.g, RED.b, e))
	_text_centered(Vector2(size.x * 0.5, y - 16), "Respawning in %.1f s" % left, 20, Color(1, 1, 1, e))
	# Left: who.
	var lx := x + 28.0
	_text(Vector2(lx, y + 28), "KILLED BY", 15, Color(team_col.r, team_col.g, team_col.b, 0.95))
	_text(Vector2(lx, y + 62), k.tag(), 30, Color.WHITE)
	var tank_line := k.data.display_name.to_upper()
	if Tiers.valid(k.data.tier):
		tank_line += "   " + Tiers.label(k.data.tier)
	_text(Vector2(lx, y + 90), tank_line, 16, tier_col)
	# Right: live stats.
	if game == null:
		return
	var st := game.stat_of(k)
	var cells := [["KILLS", str(st.kills)], ["ASSISTS", str(st.assists)], ["SCORE", str(game.personal_score(k))]]
	var cw := 120.0
	var cx := x + w - 24.0 - cw * cells.size()
	for i in cells.size():
		var c: Array = cells[i]
		var mx := cx + cw * i + cw * 0.5
		if i > 0:
			_canvas.draw_line(Vector2(cx + cw * i, y + 22), Vector2(cx + cw * i, y + h - 18), Color(1, 1, 1, 0.15), 1.0)
		_text_centered(Vector2(mx, y + 62), c[1], 38, Color.WHITE)
		_text_centered(Vector2(mx, y + 88), c[0], 14, Color(1, 1, 1, 0.65))


func _draw_aim_cross(c: Vector2, r: float, col: Color) -> void:
	_canvas.draw_line(c + Vector2(-r * 2.2, 0), c + Vector2(-r * 0.6, 0), col, 2.0)
	_canvas.draw_line(c + Vector2(r * 0.6, 0), c + Vector2(r * 2.2, 0), col, 2.0)
	_canvas.draw_line(c + Vector2(0, -r * 2.2), c + Vector2(0, -r * 0.6), col, 2.0)
	_canvas.draw_line(c + Vector2(0, r * 0.6), c + Vector2(0, r * 2.2), col, 2.0)


## Circle at the barrel's real impact point. Size = current dispersion, color = pen chance,
## outer arc = reload progress.
func _draw_gun_marker(camera: Camera3D) -> void:
	if camera.is_position_behind(_gun_point):
		return
	var p := camera.unproject_position(_gun_point)
	var dist := tank.get_muzzle_position().distance_to(_gun_point)
	var right := camera.global_basis.x
	var edge := camera.unproject_position(_gun_point + right * dist * tan(tank.dispersion))
	var radius := clampf(p.distance_to(edge), 6.0, 260.0)
	var col := _pen_color()
	_canvas.draw_arc(p, radius, 0.0, TAU, 48, col, 2.0, true)
	_canvas.draw_circle(p, 2.0, col)
	var reload := 1.0 - tank.reload_left / maxf(tank.reload_total, 0.01)
	if reload < 1.0:
		_canvas.draw_arc(p, radius + 6.0, -PI * 0.5, -PI * 0.5 + TAU * reload, 48, Color(1, 1, 1, 0.6), 3.0, true)


## Judged where the barrel actually points (the gun marker), not where you are looking.
## Green = will penetrate, yellow = coin flip, red = won't, cyan = ricochet angle, white = no tank under the aim.
func _pen_color() -> Color:
	var z := _gun_zone
	if z == null or z.tank == tank or z.tank == null or not z.tank.alive:
		return Color(1, 1, 1, 0.9)
	var dir := tank.get_gun_direction()
	var ev := ArmorMath.evaluate(dir, _gun_normal, z.thickness, tank.data.shell_penetration, tank.data.shell_caliber, false)
	if ev.result == ArmorMath.Result.RICOCHET:
		return CYAN
	var ratio: float = tank.data.shell_penetration / ev.effective
	if ratio >= 1.05:
		return GREEN
	if ratio >= 0.95:
		return YELLOW
	return RED


func _draw_sight(size: Vector2, c: Vector2) -> void:
	var r := minf(size.x, size.y) * 0.44
	# Dark mask outside the lens.
	var thick := size.length()
	_canvas.draw_arc(c, r + thick * 0.5, 0.0, TAU, 96, Color(0.0, 0.02, 0.05, 0.92), thick)
	# Lens tint.
	_canvas.draw_circle(c, r, Color(0.1, 0.6, 0.8, 0.06))
	# Rings.
	_canvas.draw_arc(c, r, 0.0, TAU, 128, CYAN, 3.0, true)
	_canvas.draw_arc(c, r - 10.0, 0.0, TAU, 128, Color(CYAN, 0.35), 1.0, true)
	_canvas.draw_arc(c, r * 0.18, 0.0, TAU, 64, Color(CYAN, 0.5), 1.0, true)
	# Tick marks around the lens.
	for i in 72:
		var a := TAU * i / 72.0
		var inner := r - (18.0 if i % 6 == 0 else 9.0)
		var d := Vector2(cos(a), sin(a))
		_canvas.draw_line(c + d * inner, c + d * (r - 2.0), Color(CYAN, 0.7), 1.5 if i % 6 == 0 else 1.0)
	# Crosshair with a center gap.
	var gap := 22.0
	var col := Color(CYAN, 0.85)
	_canvas.draw_line(c + Vector2(-r + 20, 0), c + Vector2(-gap, 0), col, 1.5)
	_canvas.draw_line(c + Vector2(gap, 0), c + Vector2(r - 20, 0), col, 1.5)
	_canvas.draw_line(c + Vector2(0, gap), c + Vector2(0, r - 20), col, 1.5)
	_canvas.draw_line(c + Vector2(0, -r + 20), c + Vector2(0, -gap * 2.5), Color(CYAN, 0.4), 1.0)
	# Range stadia below center.
	for i in range(1, 5):
		var y := c.y + gap + i * 22.0
		var w := 14.0 - i * 2.0
		_canvas.draw_line(Vector2(c.x - w, y), Vector2(c.x + w, y), Color(CYAN, 0.6), 1.0)
	# Center chevron.
	_canvas.draw_line(c + Vector2(-8, 8), c, CYAN, 2.0)
	_canvas.draw_line(c + Vector2(8, 8), c, CYAN, 2.0)
	# Corner brackets.
	var b := r * 0.72
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := c + Vector2(sx * b, sy * b)
			_canvas.draw_line(corner, corner - Vector2(sx * 30, 0), Color(CYAN, 0.5), 2.0)
			_canvas.draw_line(corner, corner - Vector2(0, sy * 30), Color(CYAN, 0.5), 2.0)
	# Readouts.
	var rng := tank.get_muzzle_position().distance_to(cam.aim_point)
	var zoom_x := TankCamera.TP_FOV / TankCamera.SCOPE_FOVS[cam.scope_zoom]
	_text(c + Vector2(r * 0.42, -r * 0.62), "RNG  %4d m" % int(rng), 18, CYAN)
	_text(c + Vector2(r * 0.42, -r * 0.62 + 24), "ZOOM %.1fx" % zoom_x, 18, CYAN)
	_text(c + Vector2(-r * 0.78, -r * 0.62), "PEN  %d mm" % int(tank.data.shell_penetration), 18, CYAN)
	var z := _gun_zone
	if z and z.tank != tank and z.tank and z.tank.alive:
		var dir := tank.get_gun_direction()
		var ev := ArmorMath.evaluate(dir, _gun_normal, z.thickness, tank.data.shell_penetration, tank.data.shell_caliber, false)
		var label := "RICOCHET ANGLE" if ev.result == ArmorMath.Result.RICOCHET else "EFF  %d mm" % int(ev.effective)
		_text(c + Vector2(-r * 0.78, -r * 0.62 + 24), label, 18, _pen_color())
		_text(c + Vector2(-r * 0.78, -r * 0.62 + 48), "%s  %d deg" % [z.zone_name.to_upper().replace("_", " "), int(ev.angle)], 14, Color(CYAN, 0.7))
	# Aim lock bar: fills as dispersion closes to fully aimed.
	var base := deg_to_rad(tank.data.base_dispersion)
	var aimed := clampf(base / maxf(tank.dispersion, 0.0001), 0.0, 1.0)
	var bar := Rect2(c + Vector2(-80, r * 0.62), Vector2(160, 6))
	_canvas.draw_rect(bar, Color(CYAN, 0.2))
	_canvas.draw_rect(Rect2(bar.position, Vector2(160 * aimed, 6)), GREEN if aimed > 0.95 else CYAN)
	_text_centered(c + Vector2(0, r * 0.62 + 26), "LOCK" if aimed > 0.95 else "STABILIZING", 14, Color(CYAN, 0.8))


func _draw_status(size: Vector2) -> void:
	var d := tank.data
	# HP panel, bottom left.
	var origin := Vector2(30, size.y - 110)
	_canvas.draw_rect(Rect2(origin - Vector2(12, 34), Vector2(340, 104)), Color(0, 0.02, 0.06, 0.55))
	_text(origin, "%s  -  %s" % [d.display_name.to_upper(), d.role.to_upper()], 18, Tank.TEAM_COLORS[tank.team])
	var frac := float(tank.hp) / float(d.max_hp)
	var shown_hp := tank.hp
	var fake_age := Time.get_ticks_msec() / 1000.0 - float(_fake_hit[1])
	if fake_age < FAKE_FLICKER and tank.alive:
		# A hologram "hit" us: the bar drops as if it were real and flickers back.
		var drop := mini(int(_fake_hit[0]), tank.hp - 1)
		if fake_age < 0.15 or int(fake_age * 22.0) % 2 == 0:
			shown_hp = tank.hp - drop
			frac = float(shown_hp) / float(d.max_hp)
	var hp_rect := Rect2(origin + Vector2(0, 14), Vector2(310, 16))
	_canvas.draw_rect(hp_rect, Color(1, 1, 1, 0.12))
	var hp_col := GREEN if frac > 0.5 else (YELLOW if frac > 0.25 else RED)
	_canvas.draw_rect(Rect2(hp_rect.position, Vector2(310 * frac, 16)), hp_col)
	var hf: float = 1.0 - (Time.get_ticks_msec() / 1000.0 - float(_heal_flash.get(tank.get_instance_id(), -9.0))) / 0.9
	if hf > 0.0: # just healed: the bar glows green for a moment
		_canvas.draw_rect(hp_rect.grow(3.0), Color(0.35, 1.0, 0.5, 0.8 * hf), false, 2.0)
		_canvas.draw_rect(Rect2(hp_rect.position, Vector2(310 * frac, 16)), Color(0.6, 1.0, 0.7, 0.45 * hf))
	if shown_hp != tank.hp:
		_canvas.draw_rect(Rect2(hp_rect.position + Vector2(310 * frac, 0), Vector2(310 * float(tank.hp - shown_hp) / d.max_hp, 16)), Color(1, 1, 1, 0.8))
	_text(origin + Vector2(4, 56), "HP %d / %d     %d km/h" % [shown_hp, d.max_hp, int(absf(tank.current_speed) * 3.6)], 16, Color.WHITE)

	# Reload + ability, bottom center.
	var bc := Vector2(size.x * 0.5, size.y - 60)
	var reload_text := "READY" if tank.reload_left <= 0.0 else "RELOAD %.1f s" % tank.reload_left
	if d.magazine_size > 1:
		reload_text = ("CLIP RELOAD %.1f s" % tank.reload_left) if tank.clip_reloading else "AMMO %d / %d" % [tank.ammo, d.magazine_size]
		# One pip per round.
		# Pips shrink for long belts so the row stays clear of the ability ring.
		var step := minf(18.0, 280.0 / d.magazine_size)
		for k in d.magazine_size:
			var pr := Rect2(bc + Vector2(-d.magazine_size * step * 0.5 + k * step + 1.0, 12), Vector2(maxf(step - 2.0, 2.0), 6))
			_canvas.draw_rect(pr, YELLOW if k < tank.ammo else Color(1, 1, 1, 0.18))
	_text_centered(bc, reload_text, 22, GREEN if tank.reload_left <= 0.0 else Color.WHITE)
	if tank.kit != null and tank.kit.overcharged:
		# Vehement's Overcharge: the next round is charged (the barrel glows the same orange).
		var oc := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * 7.0)
		_text_centered(bc + Vector2(0, -30), "OVERCHARGED  -  NEXT ROUND BURNS", 17, Color(1.0, 0.55, 0.12, oc))
	if tank.kit != null and tank.kit.charged_rounds():
		# Enforcer's "Oh. You thought.": shots carry Electric Charge (the barrel arcs blue too).
		var zc := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * 11.0)
		_text_centered(bc + Vector2(0, -30), "CHARGED ROUNDS  %.1fs" % tank.kit.passive_left, 18, Color(ZAP, zc))
	_draw_own_status(origin, size)
	_draw_ability(Vector2(size.x * 0.5 + 170, size.y - 66))

	# Top banner.
	if game == null:
		_text_centered(Vector2(size.x * 0.5, 34), "PRACTICE RANGE", 16, Color(1, 1, 1, 0.6))


## Ability charge ring: fills clockwise as the active charges, glows when ready.
func _draw_ability(c: Vector2) -> void:
	var kit := tank.kit
	if kit == null:
		return
	var r := 34.0
	var ready := kit.is_ready()
	var t := Time.get_ticks_msec() / 1000.0
	_canvas.draw_circle(c, r + 6.0, Color(0, 0.02, 0.06, 0.6))
	_canvas.draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 6.0, true)
	var fill_col := GREEN if ready else CYAN
	if kit.active_left > 0.0:
		fill_col = YELLOW
	var mimic_col := Color(0, 0, 0, 0)
	if kit.id == "mimic":
		# Adaptability: the ring in the colour of the class it will copy (or is copying), with a
		# class badge in the middle.
		mimic_col = MimicModel.CLASS_COLORS.get(kit.mm_class if kit.adapting() else kit.mm_next, GREEN)
		fill_col = mimic_col
		if kit.adapting():
			_canvas.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(kit.mm_left / maxf(kit.mm_total, 0.1), 0.0, 1.0), 64, mimic_col, 6.0, true)
	if kit.uses_marks() and kit.active_left <= 0.0:
		# Mark pips: one quarter of the ring per Relentless Mark.
		var n := kit.mark_goal()
		for k in n:
			var a0 := -PI * 0.5 + TAU * k / n + 0.08
			var a1 := -PI * 0.5 + TAU * (k + 1) / n - 0.08
			_canvas.draw_arc(c, r, a0, a1, 16, fill_col if k < kit.marks else Color(1, 1, 1, 0.18), 6.0, true)
	elif kit.active_left > 0.0 and kit.uses_marks():
		var total := AbilityKit.LOCK_TIME if kit.targeting else AbilityKit.RELENTLESS_TIME
		_canvas.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * kit.active_left / total, 64, fill_col, 6.0, true)
	elif kit.charge > 0.001:
		_canvas.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * kit.charge, 64, fill_col, 6.0, true)
	if ready:
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		_canvas.draw_arc(c, r + 5.0, 0.0, TAU, 48, Color(GREEN, 0.35 + 0.4 * pulse), 3.0, true)
	if kit.id == "mimic":
		# Hexagon badge behind the F in the class colour (the card's honeycomb).
		var hex := PackedVector2Array()
		for i in 7:
			var a := TAU * i / 6.0
			hex.append(c + Vector2(cos(a), sin(a)) * 20.0)
		_canvas.draw_polyline(hex, Color(mimic_col, 0.9 if (ready or kit.adapting()) else 0.45), 2.5, true)
	_text_centered(c + Vector2(0, 2), "F", 26, Color.WHITE if ready else Color(1, 1, 1, 0.55))
	var sub := kit.get_active_status()
	_text_centered(c + Vector2(0, 20), "READY" if ready else ("" if kit.uses_marks() and kit.active_left <= 0.0 else sub), 13, fill_col)
	_text(c + Vector2(r + 16, -8), "POWER PLAY  %s  -  %s" % [kit.active_name.to_upper(), sub], 16, fill_col)
	var ps := kit.get_passive_status()
	var pc := YELLOW if kit.passive_left > 0.0 else Color(1, 1, 1, 0.65)
	_text(c + Vector2(r + 16, 14), "PERK  %s  -  %s" % [kit.passive_name.to_upper(), ps], 13, pc)


## Clamped / Electric Charge / shocked on the player's own tank: a meter over the HP panel and
## a big warning under the reticle.
func _draw_own_status(origin: Vector2, size: Vector2) -> void:
	if not tank.alive:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var y := origin.y - 64.0
	if tank.shock > 0.0 or tank.is_stunned():
		var r := Rect2(Vector2(origin.x, y), Vector2(310, 10))
		_canvas.draw_rect(r.grow(4.0), Color(0, 0.02, 0.06, 0.6))
		_canvas.draw_rect(r, Color(1, 1, 1, 0.1))
		var f := 1.0 if tank.is_stunned() else tank.shock / Tank.SHOCK_MAX
		var fl := 0.75 + 0.25 * sin(now * 30.0) if tank.is_stunned() else 1.0
		_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color(ZAP, fl))
		for k in [0.4, 0.8]:
			_canvas.draw_line(Vector2(r.position.x + r.size.x * k, y), Vector2(r.position.x + r.size.x * k, y + 10), Color(0, 0.02, 0.06, 0.9), 2.0)
		var label := ("SHOCKED  %.1fs" % tank.stunned_left) if tank.is_stunned() else "ELECTRIC CHARGE  %d / 100" % int(ceil(tank.shock))
		_text(Vector2(origin.x, y - 8), label, 15, ZAP)
		y -= 34.0
	if tank.fire_charge > 0.0:
		var rf := Rect2(Vector2(origin.x, y), Vector2(310, 10))
		_canvas.draw_rect(rf.grow(4.0), Color(0.06, 0.02, 0.0, 0.6))
		_canvas.draw_rect(rf, Color(1, 1, 1, 0.1))
		_canvas.draw_rect(Rect2(rf.position, Vector2(rf.size.x * tank.fire_charge / Tank.FIRE_MAX, rf.size.y)), FIRE_UI)
		_text(Vector2(origin.x, y - 8), "FIRE CHARGE  %d / 100" % int(ceil(tank.fire_charge)), 15, FIRE_UI)
		y -= 34.0
	if tank.kit != null and tank.kit.is_cloaked():
		# Ghost's The Unseen: a draining purple bar over the HP panel and a big tag under the reticle.
		var kc := tank.kit
		var r2 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
		_canvas.draw_rect(r2.grow(4.0), Color(0.03, 0.0, 0.08, 0.6))
		_canvas.draw_rect(r2, Color(1, 1, 1, 0.1))
		_canvas.draw_rect(Rect2(r2.position, Vector2(r2.size.x * kc.cloak_left / AbilityKit.CLOAK_TIME, r2.size.y)), CLOAK_UI)
		_text(Vector2(origin.x, y - 8), "CLOAKED %.1fs   +15%% SPEED   +%d HP/s" % [kc.cloak_left, roundi(tank.data.max_hp * AbilityKit.CLOAK_HEAL)], 15, CLOAK_UI)
		# Light lavender with the outline, so it reads over the see-through purple hull behind it.
		var tag_a := 0.85 + 0.15 * sin(now * 4.0)
		_text_centered(size * 0.5 + Vector2(0, 150), "CLOAKED %.1fs" % kc.cloak_left, 30, Color(0.9, 0.82, 1.0, tag_a))
		y -= 34.0
	if tank.kit != null and tank.kit.emp_left > 0.0:
		# Caught in an enemy Relentless's EMP Heaven: Power Play offline for a moment.
		var ke := tank.kit
		var r3 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
		_canvas.draw_rect(r3.grow(4.0), Color(0, 0.02, 0.06, 0.6))
		_canvas.draw_rect(r3, Color(1, 1, 1, 0.1))
		_canvas.draw_rect(Rect2(r3.position, Vector2(r3.size.x * ke.emp_left / AbilityKit.EMP_LOCKOUT, r3.size.y)), EMP_UI)
		_text(Vector2(origin.x, y - 8), "EMP'D  %.1fs  -  POWER PLAY OFFLINE" % ke.emp_left, 15, EMP_UI)
		y -= 34.0
	if tank.kit != null and tank.kit.id == "mirage":
		var km := tank.kit
		var nh := km.holo_count()
		if nh > 0 or km.passive_left > 0.0:
			var r4 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
			_canvas.draw_rect(r4.grow(4.0), Color(0, 0.02, 0.06, 0.6))
			_canvas.draw_rect(r4, Color(1, 1, 1, 0.1))
			if km.passive_left > 0.0:
				# The real me: draining bar, flickering a touch, and a tag under the reticle.
				var fl := 0.8 + 0.2 * sin(now * 14.0)
				_canvas.draw_rect(Rect2(r4.position, Vector2(r4.size.x * km.passive_left / AbilityKit.REAL_ME_TIME, r4.size.y)), Color(HOLO_UI, fl))
				_text(Vector2(origin.x, y - 8), "THE REAL ME  %.1fs   +40%% DAMAGE   +40%% SPEED" % km.passive_left, 15, HOLO_UI)
				_text_centered(size * 0.5 + Vector2(0, 150), "THE REAL ME  %.1fs" % km.passive_left, 28, Color(0.75, 0.92, 1.0, 0.85 + 0.15 * sin(now * 5.0)))
			else:
				_canvas.draw_rect(Rect2(r4.position, Vector2(r4.size.x * km.active_left / MirageHologram.HOLO_LIFE, r4.size.y)), HOLO_UI)
				_text(Vector2(origin.x, y - 8), "HOLOGRAMS  %d / 2   %.1fs" % [nh, km.active_left], 15, HOLO_UI)
			y -= 34.0
	if tank.kit != null and tank.kit.id == "titan":
		# Hold the Line: a draining wall bar; Return Fire: the reload cut the walls have built up.
		var kt := tank.kit
		if kt.holding():
			var r8 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
			_canvas.draw_rect(r8.grow(4.0), Color(0, 0.03, 0.06, 0.6))
			_canvas.draw_rect(r8, Color(1, 1, 1, 0.1))
			_canvas.draw_rect(Rect2(r8.position, Vector2(r8.size.x * clampf(kt.tt_left / AbilityKit.HOLD_TIME, 0.0, 1.0), r8.size.y)), TITAN_UI)
			_text(Vector2(origin.x, y - 8), "HOLD THE LINE  %.1fs   WALLS UP   -60%% SPEED" % kt.tt_left, 15, TITAN_UI)
			_text_centered(size * 0.5 + Vector2(0, 150), "HOLD THE LINE", 28, Color(0.75, 0.95, 1.0, 0.82 + 0.15 * sin(now * 5.0)))
			y -= 34.0
		if kt.rf_charge > 0.0 or kt.holding():
			var r9 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
			_canvas.draw_rect(r9.grow(4.0), Color(0.06, 0.03, 0.0, 0.6))
			_canvas.draw_rect(r9, Color(1, 1, 1, 0.1))
			var rfc := RF_UI if kt.rf_hold > 0.0 or kt.holding() else Color(RF_UI, 0.6 + 0.3 * sin(now * 8.0))
			_canvas.draw_rect(Rect2(r9.position, Vector2(r9.size.x * kt.rf_charge, r9.size.y)), rfc)
			for k in [0.25, 0.5, 0.75]:
				_canvas.draw_line(Vector2(r9.position.x + r9.size.x * k, y), Vector2(r9.position.x + r9.size.x * k, y + 10), Color(0, 0.02, 0.06, 0.9), 2.0)
			_text(Vector2(origin.x, y - 8), "RETURN FIRE  %d%%   RELOAD -%d%%" % [roundi(kt.rf_charge * 100.0), roundi(kt.return_fire_cut() * 100.0)], 15, RF_UI)
			y -= 34.0
	if tank.kit != null and tank.kit.id == "mimic":
		var kmm := tank.kit
		var cls: String = kmm.mm_class if kmm.adapting() else kmm.mm_next
		var mc: Color = MimicModel.CLASS_COLORS.get(cls, GREEN)
		if kmm.adapting():
			var rA := Rect2(Vector2(origin.x, y), Vector2(310, 10))
			_canvas.draw_rect(rA.grow(4.0), Color(0, 0.03, 0.02, 0.6))
			_canvas.draw_rect(rA, Color(1, 1, 1, 0.1))
			_canvas.draw_rect(Rect2(rA.position, Vector2(rA.size.x * clampf(kmm.mm_left / maxf(kmm.mm_total, 0.1), 0.0, 1.0), rA.size.y)), mc)
			var eff := {"light": "+50% SPEED", "medium": "+25% SPEED  +25% ARMOUR", "heavy": "+75% MAX HP  HEALING",
				"assault": "20% FASTER RELOAD", "support": "HEALING 7%/s"}
			_text(Vector2(origin.x, y - 8), "ADAPT: %s  %.1f s   %s" % [cls.to_upper(), kmm.mm_left, eff.get(cls, "")], 15, mc)
			_text_centered(size * 0.5 + Vector2(0, 150), "ADAPT: " + cls.to_upper(), 28, Color(mc, 0.82 + 0.15 * sin(now * 5.0)))
		else:
			_text(Vector2(origin.x, y - 8), "NEXT ADAPT: %s   %.1f s" % [cls.to_upper(), kmm.mm_dur], 15, Color(mc, 0.85))
		y -= 34.0
	if tank.kit != null and tank.kit.id == "ram" and tank.kit.ram_boosting():
		# Coming through: the boost bar (extensions included) and the two "+2s" pips.
		var kr := tank.kit
		var amber := Color(1.0, 0.68, 0.14)
		var rR := Rect2(Vector2(origin.x, y), Vector2(250, 10))
		_canvas.draw_rect(rR.grow(4.0), Color(0.04, 0.02, 0.0, 0.6))
		_canvas.draw_rect(rR, Color(1, 1, 1, 0.1))
		_canvas.draw_rect(Rect2(rR.position, Vector2(rR.size.x * clampf(kr.rm_left / maxf(kr.rm_total, 0.1), 0.0, 1.0), rR.size.y)), amber)
		for i in AbilityKit.RAM_MAX_EXT:
			var pr := Rect2(Vector2(origin.x + 262 + i * 30, y - 3), Vector2(24, 16))
			var got := i < kr.rm_ext
			_canvas.draw_rect(pr, Color(amber, 0.9) if got else Color(1, 1, 1, 0.12))
			_canvas.draw_rect(pr, Color(amber, 0.9), false, 1.5)
			_text_centered(pr.position + Vector2(12, 12), "+2s", 10, Color(0.1, 0.05, 0.0) if got else Color(1, 1, 1, 0.6))
		_text(Vector2(origin.x, y - 8), "COMING THROUGH  %.1f s   SPEED x%.1f   +2s %d/%d" % [kr.rm_left, AbilityKit.RAM_SPEED, kr.rm_ext, AbilityKit.RAM_MAX_EXT], 15, amber)
		_text_centered(size * 0.5 + Vector2(0, 150), "COMING THROUGH", 26, Color(amber, 0.8 + 0.15 * sin(now * 7.0)))
		y -= 34.0
	if tank.alive and AbilityKit.titan_damage_mult(tank) < 1.0:
		_text(Vector2(origin.x, y), "COVERED BY HOLD THE LINE  -35% DAMAGE TAKEN", 15, TITAN_UI)
		y -= 26.0
	if tank.kit != null and tank.kit.id == "paradox" and tank.kit.rw_left > 0.0:
		var kp := tank.kit
		var r7 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
		_canvas.draw_rect(r7.grow(4.0), Color(0.03, 0.02, 0.08, 0.6))
		_canvas.draw_rect(r7, Color(1, 1, 1, 0.1))
		var cy := Color(0.3, 0.92, 1.0) if kp.rw_left > 2.0 or fmod(Time.get_ticks_msec() / 1000.0 * 5.0, 1.0) < 0.6 else Color(0.6, 0.4, 1.0)
		_canvas.draw_rect(Rect2(r7.position, Vector2(r7.size.x * kp.rw_left / AbilityKit.REWIND_WINDOW, r7.size.y)), cy)
		_text(Vector2(origin.x, y - 8), "TIMESTAMP SET   F TO REWIND   %.1fs" % kp.rw_left, 15, Color(0.55, 0.95, 1.0))
		y -= 34.0
	if tank.kit != null and tank.kit.id == "scatter" and tank.kit.sc_t >= 0.0:
		var ks := tank.kit
		var r6 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
		_canvas.draw_rect(r6.grow(4.0), Color(0.06, 0.04, 0.0, 0.6))
		_canvas.draw_rect(r6, Color(1, 1, 1, 0.1))
		var left_r := AbilityKit.NAIL_ROCKETS - ks.sc_fired
		_canvas.draw_rect(Rect2(r6.position, Vector2(r6.size.x * float(left_r) / AbilityKit.NAIL_ROCKETS, r6.size.y)), Color(1.0, 0.72, 0.12))
		_text(Vector2(origin.x, y - 8), "HIT THE NAIL ON THE HEAD   ROCKETS %d / %d" % [ks.sc_fired, AbilityKit.NAIL_ROCKETS], 15, Color(1.0, 0.78, 0.3))
		y -= 34.0
	if tank.kit != null and tank.kit.id == "lockdown":
		var kl := tank.kit
		if kl.ld_state != AbilityKit.LD_IDLE or kl.passive_left > 0.0:
			var r5 := Rect2(Vector2(origin.x, y), Vector2(310, 10))
			_canvas.draw_rect(r5.grow(4.0), Color(0.06, 0.0, 0.0, 0.6))
			_canvas.draw_rect(r5, Color(1, 1, 1, 0.1))
			if kl.ld_state == AbilityKit.LD_LOCKED:
				var left := maxf(AbilityKit.LOCK_MAX - kl.ld_t, 0.0)
				_canvas.draw_rect(Rect2(r5.position, Vector2(r5.size.x * left / AbilityKit.LOCK_MAX, r5.size.y)), LOCK_UI)
				_text(Vector2(origin.x, y - 8), "STABILIZED  %.1fs   NEXT SHOT PIERCES   F: RETRACT" % left, 15, LOCK_UI)
				_text_centered(size * 0.5 + Vector2(0, 150), "LOCKED AND LOADED", 28, Color(1.0, 0.55, 0.42, 0.85 + 0.15 * sin(now * 6.0)))
			elif kl.ld_state == AbilityKit.LD_DEPLOY or kl.ld_state == AbilityKit.LD_RETRACT:
				_canvas.draw_rect(Rect2(r5.position, Vector2(r5.size.x * kl.ld_leg, r5.size.y)), Color(LOCK_UI, 0.7))
				_text(Vector2(origin.x, y - 8), "STABILIZERS DEPLOYING" if kl.ld_state == AbilityKit.LD_DEPLOY else "STABILIZERS RETRACTING", 15, LOCK_UI)
			else:
				_canvas.draw_rect(Rect2(r5.position, Vector2(r5.size.x * kl.passive_left / AbilityKit.SHOOT_MOVE_TIME, r5.size.y)), LOCK_UI)
				_text(Vector2(origin.x, y - 8), "SHOOT AND MOVE  %.1fs   +30%% SPEED" % kl.passive_left, 15, LOCK_UI)
			y -= 34.0
	if tank.clamped_left > 0.0:
		_text(Vector2(origin.x, y), "CLAMPED  %.1fs  -  TRACKS LOCKED" % tank.clamped_left, 15, ZAP)
	var c := size * 0.5
	if tank.kit != null:
		_draw_emp_screen(size, now)
	var big := ""
	if tank.is_stunned():
		big = "SHOCKED"
	elif tank.kit != null and tank.kit.emp_left > 0.0:
		big = "EMP'D"
	elif tank.clamped_left > 0.0:
		big = "CLAMPED"
	if big != "":
		var a := 0.7 + 0.3 * sin(now * 9.0)
		_text_centered(c + Vector2(0, 150), big, 30, Color(ZAP, a))


## EMP Heaven on screen. Caught in one: the screen flickers blue-white with scanlines and
## glitch bars for EMP_FLICKER s, then a faint tint while EMP'D. Our own Relentless firing it:
## "EMP HEAVEN" and how many enemies / Power Plays it caught, for a couple of seconds.
const EMP_FLICKER := 0.7


func _draw_emp_screen(size: Vector2, now: float) -> void:
	var kc := tank.kit
	var since := now - kc.emp_t
	if since < EMP_FLICKER or kc.emp_left > 0.0:
		var k := clampf(1.0 - since / EMP_FLICKER, 0.0, 1.0)
		var flick := 0.5 + 0.5 * sin(now * 61.0) * sin(now * 23.0 + 1.3)
		_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(EMP_UI, 0.3 * k * flick + (0.05 if kc.emp_left > 0.0 else 0.0)))
		if k > 0.0:
			var yy := 0.0
			while yy < size.y:
				_canvas.draw_line(Vector2(0, yy), Vector2(size.x, yy), Color(0.02, 0.05, 0.1, 0.16 * k), 1.0)
				yy += 5.0
			for i in 4:
				var gy := fmod(absf(sin(floorf(now * 18.0) * (i + 1) * 12.9898)) * 43758.5453, 1.0) * size.y
				var gh := 4.0 + 20.0 * fmod(gy * 0.37, 1.0)
				_canvas.draw_rect(Rect2(Vector2(0, gy), Vector2(size.x, gh)), Color(0.85, 0.95, 1.0, 0.22 * k))
	if kc.id == "relentless_tank" and now - kc.emp_fired_t < 2.4:
		var a := clampf((2.4 - (now - kc.emp_fired_t)) / 0.5, 0.0, 1.0)
		var top := Vector2(size.x * 0.5, size.y * 0.25)
		_text_centered(top, "EMP HEAVEN", 40, Color(EMP_UI, a))
		var sub := "%d ENEM%s HIT" % [kc.emp_caught, "Y" if kc.emp_caught == 1 else "IES"]
		if not kc.emp_stopped.is_empty():
			sub += "   -   %d POWER PLAY%s STOPPED" % [kc.emp_stopped.size(), "" if kc.emp_stopped.size() == 1 else "S"]
		_text_centered(top + Vector2(0, 34), sub, 18, Color(1, 1, 1, 0.85 * a))


func _team_ui(team: int) -> Color:
	return BLUE_UI if team == 0 else RED_UI


## Score, clock and zone status, top center.
func _draw_match_bar(size: Vector2) -> void:
	var cx := size.x * 0.5
	var panel := Rect2(Vector2(cx - 230, 12), Vector2(460, 74))
	_canvas.draw_rect(panel, Color(0, 0.02, 0.06, 0.6))
	var t := int(ceil(game.time_left))
	_text_centered(Vector2(cx, 44), "%d:%02d" % [t / 60, t % 60], 28, Color.WHITE)
	# Score bars fill toward the clock.
	var w := 160.0
	var f0 := clampf(game.score[0] / game.target_score(), 0.0, 1.0)
	var f1 := clampf(game.score[1] / game.target_score(), 0.0, 1.0)
	_canvas.draw_rect(Rect2(Vector2(cx - 60 - w, 24), Vector2(w, 18)), Color(1, 1, 1, 0.1))
	_canvas.draw_rect(Rect2(Vector2(cx - 60 - w * f0, 24), Vector2(w * f0, 18)), BLUE_UI)
	_canvas.draw_rect(Rect2(Vector2(cx + 60, 24), Vector2(w, 18)), Color(1, 1, 1, 0.1))
	_canvas.draw_rect(Rect2(Vector2(cx + 60, 24), Vector2(w * f1, 18)), RED_UI)
	_text(Vector2(cx - 60 - w, 62), "BLUE  %d" % int(game.score[0]), 16, BLUE_UI)
	var rs := "%d  RED" % int(game.score[1])
	var rw := _font.get_string_size(rs, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_text(Vector2(cx + 60 + w - rw, 62), rs, 16, RED_UI)
	if game.is_tdm():
		_text_centered(Vector2(cx, 74), "FIRST TO %d KILLS" % MatchState.TDM_KILLS, 13, Color(1, 1, 1, 0.8))
		return
	# Zone capture meter: centre is neutral, fills left for blue, right for red.
	var zr := Rect2(Vector2(cx - 50, 56), Vector2(100, 8))
	_canvas.draw_rect(zr, Color(1, 1, 1, 0.15))
	var c := game.capture
	if c > 0.0:
		_canvas.draw_rect(Rect2(Vector2(cx - 50 * c, 56), Vector2(50 * c, 8)), BLUE_UI)
	elif c < 0.0:
		_canvas.draw_rect(Rect2(Vector2(cx, 56), Vector2(-50 * c, 8)), RED_UI)
	var label := "ZONE NEUTRAL"
	var lc := Color(1, 1, 1, 0.8)
	if game.contested:
		label = "ZONE CONTESTED"
		lc = YELLOW
	elif game.zone_owner == 0:
		label = "BLUE HOLDS ZONE"
		lc = BLUE_UI
	elif game.zone_owner == 1:
		label = "RED HOLDS ZONE"
		lc = RED_UI
	_text_centered(Vector2(cx, 80), label, 13, lc)
	if game.is_in_zone(tank.global_position) and tank.alive:
		_text_centered(Vector2(cx, 108), "IN ZONE - CAPTURING" if not game.contested else "IN ZONE - CONTESTED", 16, YELLOW)


## Name and HP over teammates, and over enemies you can actually see.
func _draw_tank_markers(camera: Camera3D) -> void:
	var space := tank.get_world_3d().direct_space_state
	var eye := camera.global_position
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not shows_plate_for(t):
			continue
		var head := t.global_position + Vector3(0, t.get_camera_height() + 0.6, 0)
		if camera.is_position_behind(head):
			continue
		var d := eye.distance_to(head)
		if d > 260.0:
			continue
		var enemy := t.team != tank.team
		if enemy:
			var q := PhysicsRayQueryParameters3D.create(eye, t.get_center() + Vector3(0, 0.5, 0), Tank.LAYER_WORLD)
			if not space.intersect_ray(q).is_empty():
				continue
		var p := camera.unproject_position(head)
		_draw_health_plate(t, p, d)


## Whether a tank gets a health plate and name tag at all (line of sight and range aside): not
## our own, alive, and not an enemy Ghost under The Unseen.
func shows_plate_for(t: Tank) -> bool:
	return t != tank and t.alive and not t.is_hidden_from(tank.team)


## Sports-broadcast style plate over a tank (Daniel, 2026-12-06): a slanted bar with a team
## tab, 250 HP segment ticks, a white chunk that drains after a hit, and the player's tag.
func _draw_health_plate(t: Tank, p: Vector2, d: float) -> void:
	var col := _team_ui(t.team)
	var now := Time.get_ticks_msec() / 1000.0
	var frac := clampf(float(t.hp) / float(t.data.max_hp), 0.0, 1.0)
	var id := t.get_instance_id()
	var g: Array = _hp_ghost.get(id, [frac, frac, now, now]) # [ghost, last frac, hit time, last draw]
	var dt := clampf(now - g[3], 0.0, 0.1)
	if frac < g[1]:
		g[2] = now
	if frac > g[0]:
		g[0] = frac
	g[1] = frac
	g[3] = now
	if now - g[2] > 0.4: # hold the white chunk a beat, then drain it fast
		g[0] = maxf(frac, g[0] - dt * 0.9)
	_hp_ghost[id] = g
	var scale := clampf(1.15 - d / 260.0, 0.6, 1.0)
	var bw := 84.0 * scale
	var bh := 8.0 * scale
	var sk := bh * 0.6 # slant
	var x0 := p.x - bw * 0.5
	var y0 := p.y - bh
	var tab := 6.0 * scale
	# dark backing with a thin rim
	_skew_rect(x0 - tab - 3.0, y0 - 2.0, bw + tab + 6.0, bh + 4.0, sk, Color(0.02, 0.03, 0.06, 0.78))
	# team tab on the left
	_skew_rect(x0 - tab - 1.0, y0, tab - 1.0, bh, sk, col)
	# ghost chunk, then the fill
	if g[0] > frac:
		_skew_rect(x0 + bw * frac, y0, bw * (g[0] - frac), bh, sk, Color(1, 1, 1, 0.85))
	if frac > 0.0:
		var fill := col if frac > 0.3 else col.lerp(Color(1.0, 0.25, 0.2), 0.6)
		_skew_rect(x0, y0, bw * frac, bh, sk, fill)
		_skew_rect(x0, y0, bw * frac, bh * 0.35, sk * 0.35, Color(1, 1, 1, 0.28))
	# On fire (Vehement's Burn I): a flickering orange glow over the bar.
	if Burn.is_burning(t):
		var fl := 0.5 + 0.5 * sin(now * 19.0) * sin(now * 7.0)
		_skew_rect(x0 - tab - 5.0, y0 - 4.0, bw + tab + 10.0, bh + 8.0, sk, Color(1.0, 0.45, 0.1, 0.25 + 0.25 * fl))
	# Demolisher's Fire Charge: an orange meter under the bar.
	if t.fire_charge > 0.0:
		var fh := maxf(3.0 * scale, 2.0)
		var fy := y0 + bh + 2.0 + (fh + 3.0 if t.shock > 0.0 or t.is_stunned() else 0.0)
		_skew_rect(x0 - 1.0, fy, bw + 2.0, fh + 2.0, sk * 0.4, Color(0.06, 0.02, 0.0, 0.8))
		_skew_rect(x0, fy + 1.0, bw * t.fire_charge / Tank.FIRE_MAX, fh, sk * 0.4, FIRE_UI)
	# Enforcer's statuses: Electric Charge meter under the bar, CLAMPED / SHOCKED tag.
	if t.shock > 0.0 or t.is_stunned():
		var f := 1.0 if t.is_stunned() else t.shock / Tank.SHOCK_MAX
		var mh := maxf(3.0 * scale, 2.0)
		_skew_rect(x0 - 1.0, y0 + bh + 2.0, bw + 2.0, mh + 2.0, sk * 0.4, Color(0.02, 0.03, 0.06, 0.8))
		var zc := ZAP if not t.is_stunned() else Color(ZAP, 0.7 + 0.3 * sin(now * 30.0))
		_skew_rect(x0, y0 + bh + 3.0, bw * f, mh, sk * 0.4, zc)
	if t.is_stunned() or t.clamped_left > 0.0:
		var st := "SHOCKED" if t.is_stunned() else "CLAMPED"
		var sfs := maxi(int(round(13.0 * scale)), 11)
		var sw := _font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		var sp := Vector2(p.x - sw * 0.5, y0 + bh + 8.0 + sfs)
		_canvas.draw_string_outline(_font, sp, st, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, 4, Color(0, 0, 0, 0.9))
		_canvas.draw_string(_font, sp, st, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, ZAP)
	# Just healed: a green glow over the bar that fades out.
	var hf: float = 1.0 - (now - float(_heal_flash.get(id, -9.0))) / 0.9
	if hf > 0.0:
		_skew_rect(x0 - tab - 5.0, y0 - 4.0, bw + tab + 10.0, bh + 8.0, sk, Color(0.3, 1.0, 0.45, 0.35 * hf))
		_skew_rect(x0, y0, bw * frac, bh, sk, Color(0.55, 1.0, 0.65, 0.6 * hf))
	# segment ticks every 250 HP
	var seg := 250.0 / float(t.data.max_hp)
	var s := seg
	while s < 0.999:
		var x := x0 + bw * s
		_canvas.draw_line(Vector2(x + sk, y0), Vector2(x, y0 + bh), Color(0.02, 0.03, 0.06, 0.9), maxf(1.5 * scale, 1.0))
		s += seg
	# The tag sits over every plate that shows (Daniel, 2026-12-07): all teammates, and any enemy in sight.
	if true:
		var fs := maxi(int(round(15.0 * scale)), 12)
		var label := t.tag().to_upper()
		if t is ParadoxAfterimage:
			label += "  (AFTERIMAGE)" # a see-through ghost to everyone, so both sides are told
		elif t is MirageHologram and t.team == tank.team:
			label += "  (HOLO)" # your own side knows which is which; the enemy sees the plain tag
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var lx := p.x - w * 0.5
		_canvas.draw_string_outline(_font, Vector2(lx, y0 - 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
		_canvas.draw_string(_font, Vector2(lx, y0 - 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE.lerp(col, 0.25))


## Parallelogram leaning right, top edge shifted by `sk`.
func _skew_rect(x: float, y: float, w: float, h: float, sk: float, c: Color) -> void:
	if not (w >= 0.5) or not (h >= 0.5) or not is_finite(x + y + sk) or absf(x) > 1e5 or absf(y) > 1e5:
		return # slivers and wild off-screen points fail triangulation
	_canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(x + sk, y), Vector2(x + w + sk, y), Vector2(x + w, y + h), Vector2(x, y + h)]), c)


## Ripoff steering its missile: a nose reticle, the controls and the fuel left.
func _draw_guidance(size: Vector2, c: Vector2) -> void:
	var gm: GuidedMissile = tank.kit.guiding
	if gm.rain:
		_draw_rain(size, c, gm)
		return
	var col := Color(1.0, 0.45, 0.12)
	_canvas.draw_arc(c, 26.0, 0.0, TAU, 40, col, 2.0, true)
	for k in 4:
		var d := Vector2.from_angle(k * PI * 0.5)
		_canvas.draw_line(c + d * 34.0, c + d * 60.0, col, 2.0)
	_canvas.draw_circle(c, 2.5, col)
	var left := clampf(1.0 - gm._life / GuidedMissile.MAX_LIFE, 0.0, 1.0)
	var bar := Rect2(Vector2(c.x - 160, size.y - 150), Vector2(320, 8))
	_canvas.draw_rect(bar, Color(0, 0, 0, 0.5))
	_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), col)
	_text_centered(Vector2(c.x, size.y - 166), "CONTROLLED DESTRUCTION  -  %d m" % int(gm.global_position.y), 18, col)
	var how := "Drag to steer - tap FIRE to detonate" if GameInput.touch_mode else "Steer with the mouse or WASD - click to detonate"
	_text_centered(Vector2(c.x, size.y - 124), how, 14, Color(1, 1, 1, 0.8))


## Demolisher's point missile (Daniel: "change up the UI a little, it's different"): an
## orange-red strike HUD. Corner brackets and a warm vignette frame the view, a diamond reticle
## with a chevron, a pitch ladder on the left and an altitude tape on the right, the swarm as
## eight pips that go dark as they land, and a 3 s control bar that drains; when it runs out the
## reticle greys and CONTROL LOST - LOCKED ON COURSE flashes. Enemies in view get small red
## diamonds with their range.
func _draw_rain(size: Vector2, c: Vector2, gm: GuidedMissile) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var ctl := gm.in_control()
	var col := RAIN_UI if ctl else Color(0.75, 0.75, 0.78)
	# Warm vignette at the edges.
	for k in 6:
		var w := 26.0 + k * 22.0
		var a := 0.07 - k * 0.011
		_canvas.draw_rect(Rect2(0, 0, w, size.y), Color(0.6, 0.08, 0.02, a))
		_canvas.draw_rect(Rect2(size.x - w, 0, w, size.y), Color(0.6, 0.08, 0.02, a))
	# Corner brackets.
	var m := Vector2(size.x * 0.1, size.y * 0.12)
	var L := 46.0
	for cx in [m.x, size.x - m.x]:
		for cy in [m.y, size.y - m.y]:
			var sx := 1.0 if cx < c.x else -1.0
			var sy := 1.0 if cy < c.y else -1.0
			_canvas.draw_line(Vector2(cx, cy), Vector2(cx + sx * L, cy), col, 3.0)
			_canvas.draw_line(Vector2(cx, cy), Vector2(cx, cy + sy * L), col, 3.0)
	# Diamond reticle with a chevron and a centre dot.
	var r := 30.0
	var dia := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)])
	_canvas.draw_polyline(dia, col, 2.5, true)
	_canvas.draw_polyline(PackedVector2Array([c + Vector2(-14, 10), c + Vector2(0, -2), c + Vector2(14, 10)]), col, 2.5, true)
	_canvas.draw_circle(c, 2.5, col)
	for d in [Vector2(-1, 0), Vector2(1, 0)]:
		_canvas.draw_line(c + d * (r + 8.0), c + d * (r + 52.0), col, 2.0)
	# Pitch ladder (left) and altitude tape (right).
	var pitch_deg := rad_to_deg(gm._pitch)
	var lx := c.x - 240.0
	for k in range(-4, 5):
		var deg := roundf(pitch_deg / 10.0) * 10.0 + k * 10.0
		var y := c.y + (pitch_deg - deg) * 6.0
		if absf(y - c.y) > 150.0:
			continue
		var long := int(deg) % 30 == 0
		_canvas.draw_line(Vector2(lx, y), Vector2(lx + (34.0 if long else 18.0), y), Color(col, 0.75), 2.0)
		if long:
			_text(Vector2(lx - 36.0, y + 5.0), "%d" % int(deg), 12, Color(col, 0.75))
	_canvas.draw_line(Vector2(lx + 40.0, c.y), Vector2(lx + 54.0, c.y), col, 3.0)
	var alt := gm.global_position.y
	var rx := c.x + 230.0
	_canvas.draw_rect(Rect2(rx, c.y - 150.0, 4.0, 300.0), Color(col, 0.35))
	var ay := c.y + 150.0 - clampf(alt / 90.0, 0.0, 1.0) * 300.0
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(rx - 2.0, ay), Vector2(rx - 14.0, ay - 7.0), Vector2(rx - 14.0, ay + 7.0)]), col)
	_text(Vector2(rx + 12.0, ay + 5.0), "%d m" % int(alt), 14, col)
	# Title and the swarm pips.
	_text_centered(Vector2(c.x, m.y + 6.0), "MISSILE RAIN", 24, col)
	var n_total := 8
	var alive := n_total
	if gm.rain_node != null and is_instance_valid(gm.rain_node):
		n_total = gm.rain_node.swarm_total()
		alive = gm.rain_node.swarm_alive()
	var pw := 14.0
	var px0 := c.x - (n_total * (pw + 6.0)) * 0.5
	for i in n_total:
		var on := i < alive
		var pr := Rect2(px0 + i * (pw + 6.0), m.y + 18.0, pw, 6.0)
		_canvas.draw_rect(pr, col if on else Color(col, 0.2))
	_text_centered(Vector2(c.x, m.y + 44.0), "SWARM  %d" % alive, 13, Color(col, 0.85))
	# Enemies in view: small red diamonds with range.
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		for n in tank.get_tree().get_nodes_in_group("tanks"):
			var t := n as Tank
			if not t.alive or t.team == tank.team or t.is_hidden_from(tank.team):
				continue
			var p3 := t.get_center()
			if camera.is_position_behind(p3):
				continue
			var p := camera.unproject_position(p3)
			var dd := camera.global_position.distance_to(p3)
			var s := clampf(900.0 / maxf(dd, 1.0), 7.0, 18.0)
			_canvas.draw_polyline(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0), p + Vector2(0, -s)]), Color(1.0, 0.2, 0.15, 0.9), 2.0, true)
			_text_centered(p + Vector2(0, s + 14.0), "%d m" % int(dd), 11, Color(1.0, 0.3, 0.2, 0.9))
	# Control bar (3 s) or the lost-control warning.
	var bar := Rect2(Vector2(c.x - 180, size.y - m.y - 20.0), Vector2(360, 10))
	_canvas.draw_rect(bar.grow(3.0), Color(0.08, 0.01, 0.0, 0.6))
	if ctl:
		var left := clampf(1.0 - gm._life / gm.control_time, 0.0, 1.0)
		for i in 12:
			var seg := Rect2(bar.position + Vector2(i * 30.0, 0), Vector2(26.0, bar.size.y))
			var on := (i + 1) / 12.0 <= left + 0.001
			_canvas.draw_rect(seg, col if on else Color(col, 0.15))
		_text_centered(Vector2(c.x, bar.position.y - 12.0), "CONTROL  %.1f s" % maxf(gm.control_time - gm._life, 0.0), 16, col)
		var how := "Drag to steer" if GameInput.touch_mode else "Steer with the mouse or WASD"
		_text_centered(Vector2(c.x, bar.position.y + 34.0), how, 13, Color(1, 1, 1, 0.75))
	else:
		var fl := 0.55 + 0.45 * sin(now * 14.0)
		_text_centered(Vector2(c.x, bar.position.y + 6.0), "CONTROL LOST  -  LOCKED ON COURSE", 18, Color(1.0, 0.25, 0.15, fl))


## "You can't hide": enemies a Duo on your team just hit, through walls, as a target reticle.
func _draw_marked(camera: Camera3D) -> void:
	if AbilityKit.marked_until.is_empty():
		return
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team or not AbilityKit.is_marked(t) or t.is_hidden_from(tank.team):
			continue
		var c3 := t.get_center() + Vector3(0, 0.6, 0)
		if camera.is_position_behind(c3):
			continue
		var p := camera.unproject_position(c3)
		var d := camera.global_position.distance_to(c3)
		var r := clampf(1200.0 / maxf(d, 1.0), 16.0, 46.0)
		var col := Color(1.0, 0.25, 0.2, 0.9)
		_canvas.draw_arc(p, r, 0.0, TAU, 32, col, 2.0, true)
		for k in 4:
			var dv := Vector2.from_angle(k * PI * 0.5)
			_canvas.draw_line(p + dv * r * 0.55, p + dv * r * 1.35, col, 2.0)
		_text_centered(p + Vector2(0, r + 14.0), "MARKED", 11, col)


## HAMR-9 lock-on: red brackets on every enemy, walls or not; the selected one locks solid.
func _draw_lock_markers(camera: Camera3D) -> void:
	var t_now := Time.get_ticks_msec() / 1000.0
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team or t.is_hidden_from(tank.team):
			continue
		var c3 := t.get_center() + Vector3(0, 0.6, 0)
		if camera.is_position_behind(c3):
			continue
		var p := camera.unproject_position(c3)
		var d := camera.global_position.distance_to(c3)
		var sz := clampf(1400.0 / maxf(d, 1.0), 18.0, 60.0)
		var sel := tank.kit != null and t == tank.kit.locked
		var col := RED if sel else Color(RED, 0.65)
		var w := 3.0 if sel else 2.0
		var spin := t_now * 2.0 if not sel else 0.0
		for k in 4:
			var a := spin + PI * 0.25 + PI * 0.5 * k
			var corner := p + Vector2(cos(a), sin(a)) * sz
			var along := Vector2(cos(a + PI * 0.75), sin(a + PI * 0.75)) * sz * 0.5
			var across := Vector2(cos(a - PI * 0.75), sin(a - PI * 0.75)) * sz * 0.5
			_canvas.draw_line(corner, corner + along, col, w)
			_canvas.draw_line(corner, corner + across, col, w)
		if sel:
			_canvas.draw_circle(p, 3.0, RED)
			_text_centered(p + Vector2(0, sz + 18.0), "LOCKED  %d m" % int(d), 14, RED)
		else:
			_text_centered(p + Vector2(0, sz + 14.0), "%d m" % int(d), 11, Color(RED, 0.65))


func _draw_kill_feed(size: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var y := 30.0
	for k in game.kill_feed:
		if now - float(k.time) > 8.0:
			continue
		var line: String = ("%s  >  %s" % [k.killer, k.victim]) if k.killer != "" else ("%s destroyed" % k.victim)
		var w := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var col := _team_ui(k.killer_team) if k.killer_team >= 0 else Color.WHITE
		_text(Vector2(size.x - 24 - w, y), line, 15, col)
		y += 22.0


func _draw_end_overlay(size: Vector2, c: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.02, 0.06, 0.6))
	var title := "DRAW"
	var col := Color.WHITE
	if game.winner == tank.team:
		title = "VICTORY"
		col = GREEN
	elif game.winner >= 0:
		title = "DEFEAT"
		col = RED
	_text_centered(c + Vector2(0, -40), title, 72, col)
	_text_centered(c + Vector2(0, 20), "BLUE %d  -  %d RED" % [int(game.score[0]), int(game.score[1])], 28, Color.WHITE)
	_text_centered(c + Vector2(0, 60), "Kills  %d  -  %d" % [game.kills[0], game.kills[1]], 20, Color(1, 1, 1, 0.8))
	if not game.credits_result.is_empty():
		_text_centered(c + Vector2(0, 88), "+%s GSL CREDITS" % Credits.fmt(int(game.credits_result.total)), 22, Color(1.0, 0.8, 0.25))
	if not game.xp_result.is_empty():
		_text_centered(c + Vector2(0, 116), Progression.result_line(game.xp_result), 20, Color(0.4, 0.9, 1.0))
	_text_centered(c + Vector2(0, 150), "Back to the menu in a few seconds  (Q to go now)", 18, Color(1, 1, 1, 0.7))


func _draw_start_overlay(size: Vector2, c: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.02, 0.06, 0.7))
	_text_centered(c + Vector2(0, -150), "OVERMATCH", 64, CYAN)
	_text_centered(c + Vector2(0, -90), "TAP TO DEPLOY" if GameInput.touch_mode else "CLICK TO DEPLOY", 28, Color.WHITE)
	var lines := [
		"Left thumb  -  drive (push the stick where you touch)",
		"Right side  -  drag to aim (drag FIRE to aim while firing)",
		"FIRE  -  hold to fire        SIGHT  -  gunner sight on / off        ZOOM  -  zoom level",
		"POWER  -  Power Play (lights up when charged)        II  -  pause",
	] if GameInput.touch_mode else [
		"W / S  -  forward / reverse        A / D  -  turn hull",
		"Mouse  -  aim (the turret takes a moment to catch up)",
		"LMB  -  fire        RMB or Left Shift (hold)  -  gunner sight        Wheel  -  zoom",
		"F  -  Power Play (Strongarm: spend 4 Relentless Marks, earned by hits)        Esc  -  release mouse",
		"Q  -  back to main menu (while the mouse is released)",
		"",
		("5v5 team deathmatch: first team to %d kills, or most kills at 5:00, wins." % MatchState.TDM_KILLS) if game != null and game.is_tdm() else "5v5 zone control: hold the center zone to score. First to 100 or most points at 5:00 wins.",
		"Gun marker: green = will penetrate, yellow = maybe, red = won't, cyan = ricochet",
	]
	for i in lines.size():
		_text_centered(c + Vector2(0, -20 + i * 30), lines[i], 18, Color(1, 1, 1, 0.85))


func _text(pos: Vector2, text: String, font_size: int, col: Color) -> void:
	_canvas.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, col.a * 0.8))
	_canvas.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _text_centered(pos: Vector2, text: String, font_size: int, col: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(pos - Vector2(w * 0.5, 0), text, font_size, col)


## The incoming-hit icon. Drawn in code (no textures) so it stays crisp at any size.
## Pops in a little oversized, holds, then fades over its last 0.35 s.
func _draw_hit_icon(c: Vector2) -> void:
	var age := HIT_ICON_TIME - _hit_icon_time
	var pop := 1.0 + 0.4 * clampf(1.0 - age / 0.14, 0.0, 1.0)
	var a := clampf(_hit_icon_time / 0.35, 0.0, 1.0)
	var r := 40.0 * pop
	match _hit_icon:
		ArmorMath.Result.PENETRATION:
			_draw_cracked_shield(c, r, age, a)
		ArmorMath.Result.NO_PENETRATION:
			_draw_shining_shield(c, r, age, a)
		ArmorMath.Result.RICOCHET:
			_draw_ricochet_icon(c, r, age, a)


func _shield_points(c: Vector2, r: float, dx := 0.0) -> PackedVector2Array:
	var unit := [Vector2(-0.9, -0.82), Vector2(0.0, -1.0), Vector2(0.9, -0.82), Vector2(0.88, 0.05),
		Vector2(0.55, 0.62), Vector2(0.0, 1.0), Vector2(-0.55, 0.62), Vector2(-0.88, 0.05)]
	var out := PackedVector2Array()
	for u in unit:
		out.append(c + Vector2(u.x * r + dx, u.y * r))
	return out


func _poly_outline(pts: PackedVector2Array, col: Color, w: float) -> void:
	var loop := pts.duplicate()
	loop.append(pts[0])
	_canvas.draw_polyline(loop, col, w, true)


## Penetrated: a red shield split down a jagged crack, the halves knocked a few pixels apart.
func _draw_cracked_shield(c: Vector2, r: float, age: float, a: float) -> void:
	var red := Color(RED, a)
	var crack: Array = [Vector2(-0.08, -1.0), Vector2(0.12, -0.55), Vector2(-0.14, -0.2), Vector2(0.16, 0.18), Vector2(-0.06, 0.55), Vector2(0.04, 1.0)]
	var gap := 3.0 + 4.0 * clampf(age / 0.18, 0.0, 1.0)
	var full := _shield_points(c, r)
	for side in [-1.0, 1.0]:
		# Each half: the shield's own points on that side plus the crack line.
		var half := PackedVector2Array()
		var off := Vector2(side * gap * 0.5, 0)
		for k in crack.size():
			var q: Vector2 = crack[k] if side > 0.0 else crack[crack.size() - 1 - k]
			half.append(c + Vector2(q.x * r, q.y * r) + off)
		var idx := [4, 3, 2, 1] if side > 0.0 else [0, 7, 6]
		for i in idx:
			half.append(full[i] + off)
		# fill + outline
		var poly := half.duplicate()
		if Geometry2D.triangulate_polygon(poly).size() > 0:
			_canvas.draw_colored_polygon(poly, Color(0.6, 0.06, 0.08, 0.85 * a))
		_poly_outline(poly, red, 3.0)
	# shards flying off the crack
	for k in 3:
		var t := clampf(age / 0.5, 0.0, 1.0)
		var dir := Vector2(1.0 if k % 2 == 0 else -1.0, -0.6 + k * 0.5).normalized()
		var p := c + dir * (r * 0.4 + t * r * 0.9)
		_canvas.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(RED, a * (1.0 - t)))
	if _hit_icon_dmg > 0:
		_text_centered(c + Vector2(0, r + 22), "-%d" % _hit_icon_dmg, 18, red)


## Blocked: a steel-blue shield with a white glint sweeping across it and a couple of sparkles.
func _draw_shining_shield(c: Vector2, r: float, age: float, a: float) -> void:
	var pts := _shield_points(c, r)
	_canvas.draw_colored_polygon(pts, Color(0.2, 0.45, 0.8, 0.9 * a))
	_canvas.draw_colored_polygon(_shield_points(c, r * 0.62), Color(0.3, 0.6, 0.95, 0.35 * a))
	_poly_outline(pts, Color(0.75, 0.92, 1.0, a), 3.0)
	# glint: a bright diagonal stripe that slides from upper left to lower right, kept inside
	var t := clampf(age / 0.45, 0.0, 1.0)
	var along := lerpf(-0.75, 0.75, t)
	var g := c + Vector2(along * r, along * r * 0.7)
	var perp := Vector2(0.55, -0.62) * r * (1.0 - absf(along) * 0.55)
	_canvas.draw_line(g - perp, g + perp, Color(1, 1, 1, 0.9 * a * (1.0 - t * 0.4)), 5.0, true)
	_canvas.draw_line(g - perp + Vector2(8, 6), g + perp + Vector2(8, 6), Color(1, 1, 1, 0.4 * a), 2.0, true)
	# sparkles
	var tw := 0.5 + 0.5 * sin(age * 18.0)
	for sp in [[Vector2(r * 0.95, -r * 0.95), 7.0], [Vector2(-r * 1.05, -r * 0.2), 5.0]]:
		var p: Vector2 = c + sp[0]
		var l: float = sp[1] * (0.6 + 0.6 * tw)
		_canvas.draw_line(p - Vector2(l, 0), p + Vector2(l, 0), Color(1, 1, 1, a), 2.0)
		_canvas.draw_line(p - Vector2(0, l), p + Vector2(0, l), Color(1, 1, 1, a), 2.0)


## Ricochet: an angled armour plate with an arrow coming in and glancing back off it.
func _draw_ricochet_icon(c: Vector2, r: float, age: float, a: float) -> void:
	var col := Color(CYAN, a)
	# the plate
	var p0 := c + Vector2(-r * 1.2, r * 0.75)
	var p1 := c + Vector2(r * 1.2, r * 0.45)
	_canvas.draw_line(p0, p1, Color(0.75, 0.85, 0.95, a), 5.0, true)
	for k in 5:
		var q := p0.lerp(p1, 0.1 + k * 0.2)
		_canvas.draw_line(q, q + Vector2(-6, 8), Color(0.75, 0.85, 0.95, 0.6 * a), 2.0, true)
	# the path: in from the upper left, bounce point on the plate, out to the upper right
	var start := c + Vector2(-r * 1.1, -r * 0.9)
	var hit := p0.lerp(p1, 0.42) + Vector2(0, -4)
	var end := c + Vector2(r * 1.15, -r * 0.75)
	var t := clampf(age / 0.3, 0.0, 1.0)
	var tip: Vector2
	if t < 0.5:
		tip = start.lerp(hit, t * 2.0)
		_canvas.draw_line(start, tip, col, 4.0, true)
	else:
		tip = hit.lerp(end, (t - 0.5) * 2.0)
		_canvas.draw_line(start, hit, Color(CYAN, a * 0.5), 3.0, true)
		_canvas.draw_line(hit, tip, col, 4.0, true)
		# impact flash at the bounce point
		_canvas.draw_circle(hit, 5.0 * (1.0 - (t - 0.5)), Color(1, 1, 1, a))
	# arrowhead at the moving tip
	var from := start if t < 0.5 else hit
	var dir := (tip - from).normalized()
	if dir.length() > 0.0:
		var side := Vector2(-dir.y, dir.x)
		_canvas.draw_colored_polygon(PackedVector2Array([tip + dir * 9.0, tip - dir * 5.0 + side * 7.0, tip - dir * 5.0 - side * 7.0]), col)
