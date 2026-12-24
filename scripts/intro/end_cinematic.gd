class_name EndCinematic
extends Node3D
## End of match (Daniel's storyboard, 2026-12-05). Runs with the match paused:
##  1. The player's team (5 tanks, MVP in the lead of a V) drives up a wide ramp at the blue
##     end and flies off the lip. The frame freezes with them in mid air.
##  2. The VICTORY or DEFEAT banner builds itself behind them piece by piece: the band slams
##     in, stripes slide in from the sides, then the letters drop in one by one.
##  3. The MVP carries on: lands in front of the camera, turns a little sideways and skids
##     to a stop while the camera swings round to a front three-quarter view (team out of shot).
##  4. The MVP banner slams together on screen with the stat that earned it (KILLS: 7 in
##     deathmatch, SCORE: 45 in zone control).
##  5. Under it the GSL Credits the match paid (Credits.award, done when the match ended) tick up
##     with their breakdown.
##  6. The camera whips away and the loading screen slides in for the trip to the garage.
## Any key or click after the first second skips to the garage.
## Banner pieces come from tools/split_banner.py (textures/banners/<name>/parts.json).

signal finished

var LIP := Vector3(6, 0, 88) ## Arena.spot("end_lip") ## top edge of the ramp; tanks fly off toward -Z
const RAMP_W := 32.0
const RAMP_L := 10.0
const RAMP_H := 3.5
const SPEED := 20.0 ## m/s along the ground and up the ramp
const G := 14.0 ## a little heavier than real for a snappier arc
const LIP_T := 1.2 ## when the lead tank leaves the lip
const FREEZE_AIR := 0.5 ## lead tank's time in the air when the frame freezes
const SLOTS := [Vector2(0, 0.0), Vector2(-6.5, 0.12), Vector2(6.5, 0.12), Vector2(-13, 0.24), Vector2(13, 0.24)]
const BANNER_BACK := 24.0 ## banner distance behind the team, away from the camera
const BANNER_W := 38.0
const RESUME_AFTER := 1.6 ## seconds of freeze before the MVP carries on
const YAW_END := -0.7 ## how far the MVP turns while skidding (radians; turns to show its side)
var CAM_START := LIP + Vector3(-20.0, 2.6, -36.0) ## (-14, 2.6, 52) on the stadium ## off to the side so the ramp curb shows, over the crates at (-8, 70)
var CAM_NEAR := LIP + Vector3(-11.0, 2.2, -36.0) ## where it drifts to as the MVP comes down
const CRED_DELAY := 0.9 ## s after the MVP banner starts before the credits panel slides in
const CRED_COUNT := 1.4 ## s the number takes to tick up
const CREDIT_ICON := preload("res://textures/ui/gsl_credit.png")
const TICK := preload("res://audio/ui_type_tick.ogg")

var main: Node
var arena: Arena
var game: MatchState
var player: Tank
var team := 0

var _t := 0.0
var _cam: Camera3D
var _tanks: Array[Tank] = []
var _mvp: Tank
var _mvp_score := 0
var _banner: Node3D
var _banner_parts: Array = [] ## [Sprite3D, final local pos, start time, kind]
var _freeze_t := 0.0
var _resume_t := 0.0
var _land_air := 0.0 ## MVP air time at touchdown
var _land_t := INF
var _stop_t := INF
var _skid_v := 0.0
var _skid_pos := Vector3.ZERO
var _skid_dir := Vector3.FORWARD
var _mvp_pose := Transform3D()
var _orbit_from := Vector3.ZERO
var _orbit_t := INF
var _mvp_ui_t := INF
var _leave_t := INF
var _leaving := false
var _shake := 0.0
var _look := Vector3.ZERO
var _ui: CanvasLayer
var _ui_root: Control
var _flash: ColorRect
var _mvp_parts: Array = [] ## [TextureRect, final pos, start time, kind]
var _mvp_label: Label
var _mvp_box: Control
var _dust: CPUParticles3D
var _theta := 0.0
var _cred: Dictionary = {} ## Credits.award result for this match
var _xp_label: Label ## "+420 XP toward WASP" (Progression.award)
var _cred_box: Control
var _cred_amount: Label
var _cred_lines: Label
var _cred_icon: TextureRect
var _cred_shown := -1
var _tick: AudioStreamPlayer


func _ready() -> void:
	LIP = Arena.spot("end_lip", LIP)
	# A map can move the camera ("end_cam": offset from the lip), e.g. to keep it out from
	# under a bridge; CAM_NEAR keeps its 9 m drift to the right.
	var co: Vector3 = Arena.spot("end_cam", Vector3(-20.0, 2.6, -36.0))
	CAM_START = LIP + co
	CAM_NEAR = LIP + co + Vector3(9.0, -0.4, 0.0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_theta = atan2(RAMP_H, RAMP_L)
	team = player.team if player != null else 0
	_mvp = game.mvp(team) if game != null else player
	_mvp_score = game.personal_score(_mvp) if game != null and _mvp != null else 0
	_hide_match()
	arena._ramp(LIP, Vector3(0, 0, 1), RAMP_W, RAMP_L, RAMP_H, Arena.BLUE if team == 0 else Arena.RED)
	_build_team()
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 900.0
	add_child(_cam)
	_cam.make_current()
	# The match camera follows the tank even while paused; keep it out of the way.
	var mc = main.get("camera") if main != null else null
	if mc is Node:
		(mc as Node).process_mode = Node.PROCESS_MODE_DISABLED
	_look = LIP + Vector3(0, 3.5, -2)
	_cam.look_at_from_position(CAM_START, _look, Vector3.UP)
	_build_banner()
	_build_ui()
	_freeze_t = LIP_T + FREEZE_AIR
	_resume_t = _freeze_t + RESUME_AFTER
	# Touchdown: y(τ) = H + vy τ - ½gτ² = 0.
	var vy := SPEED * sin(_theta)
	_land_air = (vy + sqrt(vy * vy + 2.0 * G * RAMP_H)) / G
	_land_t = _resume_t + (_land_air - FREEZE_AIR)
	Music.play("loading", 0.6)


func _hide_match() -> void:
	for n in get_tree().get_nodes_in_group("tanks"):
		(n as Node3D).visible = false
	for n in arena.get_children():
		if n is Shell or n is ExplosionFx or n is Missile or n is GuidedMissile or n is MissileRain or n is Drone or n is Skyguard or n is Label3D or n is CPUParticles3D or n is PowerPlayFx.Flare:
			(n as Node3D).visible = false
	if main != null:
		for c in ["HUD", "Hud", "TouchControls"]:
			var h := main.get_node_or_null(c)
			if h != null:
				h.visible = false
		if main.get("hud") != null:
			main.hud.visible = false


func _build_team() -> void:
	var mates: Array[Tank] = []
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.team == team and t != _mvp and not (t is MirageHologram):
			mates.append(t)
	# The player rides right behind the MVP when they aren't it.
	mates.sort_custom(func(a: Tank, b: Tank) -> bool: return a.is_player and not b.is_player)
	var order: Array[Tank] = []
	if _mvp != null:
		order.append(_mvp)
	order.append_array(mates)
	for i in mini(order.size(), SLOTS.size()):
		var src := order[i]
		var c := Tank.new()
		c.data = src.data
		c.team = team
		c.number_index = src.number_index
		c.respawn_delay = 0.0
		c.name = "End " + src.name
		add_child(c)
		c.remove_from_group("tanks")
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.set_meta("slot", i)
		c.set_meta("roll", randf_range(-0.07, 0.07))
		c.set_meta("yaw", randf_range(-0.05, 0.05))
		_tanks.append(c)
	_dust = CPUParticles3D.new()
	_dust.local_coords = false
	_dust.amount = 90
	_dust.lifetime = 1.6
	_dust.emitting = false
	_dust.direction = Vector3.UP
	_dust.spread = 70.0
	_dust.initial_velocity_min = 1.5
	_dust.initial_velocity_max = 4.5
	_dust.gravity = Vector3(0, 0.6, 0)
	_dust.damping_min = 1.5
	_dust.damping_max = 3.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(2.0, 0.2, 2.5)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_dust.mesh = q
	var mat := PowerPlayFx.smoke_material().duplicate() as StandardMaterial3D
	_dust.material_override = mat
	_dust.scale_amount_min = 1.2
	_dust.scale_amount_max = 2.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(1, 2.6))
	_dust.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(0.72, 0.66, 0.56, 0.8), Color(0.7, 0.66, 0.6, 0.5), Color(0.7, 0.68, 0.64, 0.0)])
	_dust.color_ramp = g
	add_child(_dust)


# ---------------------------------------------------------------- motion

## Where tank i is at cinematic time t (ignoring the freeze), and its air time.
func _pose(i: int, t: float) -> Transform3D:
	var slot: Vector2 = SLOTS[i]
	var tl: float = LIP_T + slot.y # this tank's lip time
	var x := slot.x + LIP.x
	var yaw: float = _tanks[i].get_meta("yaw")
	var roll: float = _tanks[i].get_meta("roll")
	var ramp_t := RAMP_L / cos(_theta) / SPEED
	var pos: Vector3
	var pitch := 0.0
	if t < tl - ramp_t:
		# On the ground behind the ramp.
		var d := (tl - ramp_t - t) * SPEED
		pos = Vector3(x, 0.0, LIP.z + RAMP_L + d)
		pitch = _theta * clampf(1.0 - d / 2.5, 0.0, 1.0) * 0.6
		roll = 0.0
	elif t < tl:
		var along := (tl - t) * SPEED # metres left up the slope
		var h := RAMP_H - along * sin(_theta)
		pos = Vector3(x, h, LIP.z + along * cos(_theta))
		pitch = _theta
		roll *= 0.3
	else:
		var tau := t - tl
		var vh := SPEED * cos(_theta)
		var vy := SPEED * sin(_theta)
		pos = Vector3(x, RAMP_H + vy * tau - 0.5 * G * tau * tau, LIP.z - vh * tau)
		# The nose comes down slower than the arc (tanks hang nose-up off a jump).
		pitch = _theta - tau * 0.42
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), pos)


func _process(delta: float) -> void:
	_t += delta
	var frozen_at := minf(_t, _freeze_t)
	for i in _tanks.size():
		var tk := _tanks[i]
		if tk == _tanks[0] and _mvp != null and _t > _resume_t:
			_move_mvp(delta)
		else:
			tk.global_transform = _pose(i, frozen_at)
	if _t >= _freeze_t and not has_meta("froze"):
		set_meta("froze", true)
		_shake = 0.5
		_flash.color.a = 0.55
		create_tween().tween_property(_flash, "color:a", 0.0, 0.35)
	_update_banner()
	_update_camera(delta)
	if not _cam.current:
		_cam.make_current()
	_update_mvp_ui()
	_update_credits_ui()
	if _t > _leave_t and not _leaving:
		_leave()


func _move_mvp(delta: float) -> void:
	var tk := _tanks[0]
	var air := FREEZE_AIR + (_t - _resume_t)
	if _t < _land_t:
		tk.global_transform = _pose(0, LIP_T + air)
		return
	if _skid_v == 0.0 and _stop_t == INF:
		# Touchdown: lose a chunk of speed, squash, throw dust.
		var p := _pose(0, LIP_T + _land_air)
		_skid_pos = Vector3(p.origin.x, 0.0, p.origin.z)
		_skid_v = SPEED * cos(_theta) * 0.75
		_skid_dir = Vector3(0, 0, -1)
		_dust.global_position = _skid_pos
		_dust.emitting = true
		_shake = 0.35
		set_meta("land_pitch", _theta - _land_air * 0.42)
	var since := _t - _land_t
	_skid_v = maxf(_skid_v - 14.0 * delta, 0.0)
	# Heading swings round faster than the travel direction: that's the skid.
	var yaw := YAW_END * smoothstep(0.05, 0.85, since)
	_skid_dir = Vector3(-sin(yaw * 0.3), 0, -cos(yaw * 0.3))
	_skid_pos += _skid_dir * _skid_v * delta
	var lp: float = get_meta("land_pitch", 0.0)
	# Nose slams down past level, then the suspension settles.
	var pitch := lp * exp(-since * 9.0) - 0.06 * sin(clampf(since * 6.0, 0.0, PI)) * exp(-since * 2.0)
	var dip := -0.22 * sin(clampf(since * 7.0, 0.0, PI)) * exp(-since * 3.0)
	var roll := 0.05 * sin(clampf(since * 3.0, 0.0, PI)) * minf(_skid_v / 8.0, 1.0)
	tk.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), _skid_pos + Vector3(0, dip, 0))
	_dust.global_position = _skid_pos
	_dust.emitting = _skid_v > 2.0 or since < 0.3
	if _skid_v <= 0.0 and _stop_t == INF:
		_stop_t = _t
		_orbit_t = _t + 0.15
		_orbit_from = _cam.global_position
		_mvp_ui_t = _orbit_t + 1.9
		_leave_t = _mvp_ui_t + (4.8 if not _cred.is_empty() else 2.4)


func _update_camera(delta: float) -> void:
	var team_c := Vector3(0, 0, 0)
	for i in mini(_tanks.size(), 5):
		if i == 0 and _t > _resume_t:
			continue
		team_c += _tanks[i].global_position
	team_c /= maxf(float(mini(_tanks.size(), 5) - (1 if _t > _resume_t else 0)), 1.0)
	var target := team_c + Vector3(0, 1.0, 0)
	var pos := CAM_START + Vector3(0.45, 0, 0.6) * minf(_t, _freeze_t) # slow push in
	if _t > _resume_t and _tanks.size() > 0:
		var m := _tanks[0].global_position + Vector3(0, 1.2, 0)
		var k := smoothstep(_resume_t, _land_t + 0.4, _t)
		target = target.lerp(m, k)
		pos = pos.lerp(CAM_NEAR, smoothstep(_resume_t, _land_t + 0.8, _t))
	if _t >= _orbit_t:
		var c := _tanks[0].global_position + Vector3(0, 1.1, 0)
		var fwd := -_tanks[0].global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP)
		# Front-left corner, three-quarter view, looking along +X so the team is out of shot.
		# Front-right corner: the camera ends up looking back across the field, away from the
		# team, sweeping round the front of the tank to get there.
		var goal := c + fwd * 9.4 + right * 4.6 + Vector3(0, 0.6, 0)
		var k := smoothstep(0.0, 1.0, clampf((_t - _orbit_t) / 2.0, 0.0, 1.0))
		var a0 := Vector2(_orbit_from.x - c.x, _orbit_from.z - c.z)
		var a1 := Vector2(goal.x - c.x, goal.z - c.z)
		var sweep := fposmod(a1.angle() - a0.angle(), TAU) # always the way round past the nose
		var front := Vector2(fwd.x, fwd.z).angle()
		if absf(angle_difference(a0.angle() + sweep * 0.5, front)) > absf(angle_difference(a0.angle() + (sweep - TAU) * 0.5, front)):
			sweep -= TAU
		var ang := a0.angle() + sweep * k
		var r := lerpf(a0.length(), a1.length(), k)
		pos = Vector3(c.x + cos(ang) * r, lerpf(_orbit_from.y, goal.y, k), c.z + sin(ang) * r)
		# Keep the tank in the left third so the MVP banner has the right side.
		var side := (c - pos)
		side.y = 0.0
		var view_right := side.normalized().cross(Vector3.UP)
		target = target.lerp(c + view_right * 3.3 * k, k)
	if _t < _orbit_t:
		_orbit_from = pos
	_look = _look.lerp(target, minf(delta * 5.0, 1.0)) if _t > 0.05 else target
	var shake := Vector3.ZERO
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		shake = Vector3(sin(_t * 61.0), sin(_t * 47.0 + 1.0), 0) * _shake * 0.35
	if _leaving:
		var k := clampf((_t - _leave_t) / 0.55, 0.0, 1.0)
		var yaw := k * k * 1.6
		var fwd := (_look - pos).rotated(Vector3.UP, yaw)
		_cam.look_at_from_position(pos, pos + fwd, Vector3.UP)
		return
	_cam.look_at_from_position(pos + shake, _look, Vector3.UP)


# ---------------------------------------------------------------- banners

func _banner_name() -> String:
	if game == null or game.winner == -1:
		return "defeat" # a draw uses the defeat banner, greyed out
	return "victory" if game.winner == team else "defeat"


static func load_parts(name: String) -> Dictionary:
	var path := "res://textures/banners/%s/parts.json" % name
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	d["dir"] = "res://textures/banners/%s/" % name
	return d


## Slam order: bands first, then stripes, then letters left to right.
static func order_parts(parts: Array) -> Array:
	var bands := parts.filter(func(p): return p.kind == "band")
	var stripes := parts.filter(func(p): return p.kind == "stripe")
	var letters := parts.filter(func(p): return p.kind == "letter")
	bands.sort_custom(func(a, b): return a.rect[2] * a.rect[3] > b.rect[2] * b.rect[3])
	stripes.sort_custom(func(a, b): return a.rect[0] < b.rect[0])
	letters.sort_custom(func(a, b): return a.rect[0] < b.rect[0])
	return bands + stripes + letters


func _build_banner() -> void:
	var d := load_parts(_banner_name())
	if d.is_empty():
		return
	_banner = Node3D.new()
	add_child(_banner)
	# Behind the frozen team as the camera sees it.
	var team_c := LIP + Vector3(0, 5.0, -7.5)
	var away := team_c - CAM_START
	away.y = 0.0
	var at := team_c + away.normalized() * BANNER_BACK
	at.y = 13.0 # high enough that the lettering clears the frozen team (Daniel, 2026-12-06)
	_banner.global_position = at
	var to_cam := CAM_START - at
	to_cam.y = 0.0
	_banner.global_basis = Basis.looking_at(-to_cam.normalized(), Vector3.UP) # +Z faces the camera
	var w: float = d.size[0]
	var h: float = d.size[1]
	var px := BANNER_W / w
	var grey := game != null and game.winner == -1
	var t0 := 0.15
	var order := order_parts(d.parts)
	for i in order.size():
		var p: Dictionary = order[i]
		var s := Sprite3D.new()
		s.texture = load(d.dir + p.file)
		s.pixel_size = px
		s.shaded = false
		s.double_sided = false
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if grey:
			s.modulate = Color(0.55, 0.55, 0.6)
		var r: Array = p.rect
		var depth: float = {"band": 0.0, "stripe": 0.04, "letter": 0.08}[p.kind]
		var final := Vector3((r[0] + r[2] * 0.5 - w * 0.5) * px, (h * 0.5 - r[1] - r[3] * 0.5) * px, depth)
		s.render_priority = {"band": 0, "stripe": 1, "letter": 2}[p.kind]
		s.visible = false
		_banner.add_child(s)
		var start := t0
		match p.kind:
			"band":
				t0 += 0.12
			"stripe":
				t0 += 0.05
			_:
				t0 += 0.09
		_banner_parts.append([s, final, start, p.kind])


## 0..1 progress of a slam -> scale and offset (big and toward the camera, overshoot, settle).
static func slam(k: float) -> float:
	if k >= 1.0:
		return 1.0
	if k < 0.55:
		var e := k / 0.55
		return e * e
	var b := (k - 0.55) / 0.45
	return 1.0 + sin(b * PI) * 0.06 * (1.0 - b)


func _update_banner() -> void:
	if _banner == null or _t < _freeze_t:
		return
	var bt := _t - _freeze_t
	for e in _banner_parts:
		var s: Sprite3D = e[0]
		var final: Vector3 = e[1]
		var k := clampf((bt - float(e[2])) / 0.28, 0.0, 1.0)
		s.visible = bt >= float(e[2])
		if not s.visible:
			continue
		var m := slam(k)
		match e[3]:
			"stripe":
				# Slide in from its own side.
				var side := signf(final.x) if absf(final.x) > 0.5 else 1.0
				s.position = final + Vector3(side * (1.0 - minf(m, 1.0)) * 30.0, 0, 0)
				s.scale = Vector3.ONE
			_:
				# Drop out of the sky toward the camera and slam down onto the plane.
				var big := 1.0 + (1.0 - minf(m, 1.0)) * (2.2 if e[3] == "letter" else 0.8)
				s.scale = Vector3.ONE * big * (m if m > 1.0 else 1.0)
				s.position = final + Vector3(0, 0, (1.0 - minf(m, 1.0)) * 10.0)
		s.modulate.a = minf(k * 4.0, 1.0)
		if k >= 1.0 and not s.has_meta("landed"):
			s.set_meta("landed", true)
			if e[3] != "stripe":
				_shake = maxf(_shake, 0.12 if e[3] == "letter" else 0.2)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 60
	add_child(_ui)
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_ui_root)
	# Letterbox bars for the broadcast feel (same as the intro).
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 1)
		bar.anchor_right = 1.0
		if top:
			bar.anchor_bottom = 0.0
			bar.offset_bottom = 54
		else:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
			bar.offset_top = -54
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui_root.add_child(bar)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_flash)
	# MVP banner, right half of the screen.
	_mvp_box = Control.new()
	_mvp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_mvp_box)
	var d := load_parts("mvp")
	if not d.is_empty():
		var t0 := 0.0
		for p in order_parts(d.parts):
			var tr := TextureRect.new()
			tr.texture = load(d.dir + p.file)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.visible = false
			_mvp_box.add_child(tr)
			_mvp_parts.append([tr, p.rect, t0, p.kind])
			t0 += 0.1 if p.kind == "band" else (0.045 if p.kind == "stripe" else 0.11)
		_mvp_box.set_meta("size", Vector2(d.size[0], d.size[1]))
		_mvp_box.set_meta("end", t0)
	_mvp_label = Label.new()
	var what := "KILLS" if game == null or game.is_tdm() else "SCORE"
	_mvp_label.text = "%s: %d" % [what, _mvp_score]
	_mvp_label.add_theme_font_size_override("font_size", 64)
	_mvp_label.add_theme_color_override("font_color", Color.WHITE)
	_mvp_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02))
	_mvp_label.add_theme_constant_override("outline_size", 14)
	_mvp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mvp_label.visible = false
	_mvp_box.add_child(_mvp_label)
	var name_label := Label.new()
	name_label.name = "Who"
	name_label.text = ("%s  /  %s" % [_mvp.tag(), _mvp.data.display_name.to_upper()]) if _mvp != null else ""
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	name_label.add_theme_constant_override("outline_size", 8)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.visible = false
	_mvp_box.add_child(name_label)
	_build_credits_ui()


## GSL Credits panel: icon, "+250 GSL CREDITS" ticking up, and the breakdown under it.
func _build_credits_ui() -> void:
	if game != null and player != null:
		_cred = Credits.award(game, player) # already paid at match end; returns the same result
	if _cred.is_empty() or int(_cred.total) <= 0:
		_cred = {}
		return
	_cred_box = Control.new()
	_cred_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cred_box.visible = false
	_ui_root.add_child(_cred_box)
	var bg := ColorRect.new()
	bg.name = "Bg"
	bg.color = Color(0.02, 0.02, 0.03, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cred_box.add_child(bg)
	var edge := ColorRect.new()
	edge.name = "Edge"
	edge.color = Color(1.0, 0.76, 0.18)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cred_box.add_child(edge)
	_cred_icon = TextureRect.new()
	_cred_icon.texture = CREDIT_ICON
	_cred_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cred_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cred_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cred_box.add_child(_cred_icon)
	_cred_amount = Label.new()
	_cred_amount.add_theme_font_size_override("font_size", 40)
	_cred_amount.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	_cred_amount.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.0))
	_cred_amount.add_theme_constant_override("outline_size", 10)
	_cred_box.add_child(_cred_amount)
	_cred_lines = Label.new()
	_cred_lines.add_theme_font_size_override("font_size", 15)
	_cred_lines.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_cred_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var parts := PackedStringArray()
	for l in _cred.lines:
		var detail: String = l[1]
		parts.append(("%s %s  +%d" % [l[0], detail, l[2]]) if detail != "" else "%s  +%d" % [l[0], l[2]])
	_cred_lines.text = "   ".join(parts)
	_cred_box.add_child(_cred_lines)
	# GSL XP toward the research target, under the credits.
	var xr: Dictionary = Progression.award(game, player) if game != null and player != null else {}
	var xl := Progression.result_line(xr)
	if xl != "":
		_xp_label = Label.new()
		_xp_label.text = xl
		_xp_label.add_theme_font_size_override("font_size", 20)
		var rdy: bool = bool(xr.get("ready", false))
		_xp_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if rdy else Color(0.4, 0.9, 1.0))
		_xp_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_xp_label.add_theme_constant_override("outline_size", 6)
		_xp_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cred_box.add_child(_xp_label)
	_tick = AudioStreamPlayer.new()
	_tick.stream = TICK
	_tick.volume_db = -14.0
	_tick.max_polyphony = 3
	add_child(_tick)


func _update_credits_ui() -> void:
	if _cred.is_empty() or _cred_box == null:
		return
	var ct := _t - _mvp_ui_t - CRED_DELAY
	_cred_box.visible = ct >= 0.0
	if not _cred_box.visible:
		return
	var vs := _ui_root.size
	var w := vs.x * 0.42
	var h := 112.0 if _xp_label == null else 150.0
	var slide := 1.0 - pow(1.0 - clampf(ct / 0.3, 0.0, 1.0), 3.0)
	_cred_box.position = Vector2(vs.x * 0.56 + (1.0 - slide) * vs.x * 0.45, vs.y - 54.0 - h - 18.0)
	_cred_box.size = Vector2(w, h)
	_cred_box.modulate.a = slide
	var bg := _cred_box.get_node("Bg") as ColorRect
	bg.position = Vector2.ZERO
	bg.size = Vector2(w, h)
	var edge := _cred_box.get_node("Edge") as ColorRect
	edge.position = Vector2.ZERO
	edge.size = Vector2(5, h)
	_cred_icon.position = Vector2(16, 10)
	_cred_icon.size = Vector2(56, 56)
	# Count up with an ease-out, ticking as the number climbs; pop when it lands.
	var k := clampf((ct - 0.25) / CRED_COUNT, 0.0, 1.0)
	var n := int(round(float(_cred.total) * (1.0 - pow(1.0 - k, 2.2))))
	if n != _cred_shown:
		if _cred_shown >= 0 and _tick != null and (n / 5) != (_cred_shown / 5):
			_tick.pitch_scale = 0.9 + 0.5 * k
			_tick.play()
		_cred_shown = n
		_cred_amount.text = "+%s  GSL CREDITS" % Credits.fmt(n)
	var pop := 1.0 + 0.18 * exp(-maxf(ct - 0.25 - CRED_COUNT, 0.0) * 8.0) * float(k >= 1.0)
	_cred_amount.position = Vector2(84, 8)
	_cred_amount.size = Vector2(w - 96, 52)
	_cred_amount.pivot_offset = Vector2(0, 26)
	_cred_amount.scale = Vector2.ONE * pop
	_cred_lines.position = Vector2(84, 62)
	_cred_lines.size = Vector2(w - 96, 44)
	if _xp_label != null:
		_xp_label.position = Vector2(84, 108)
		_xp_label.size = Vector2(w - 96, 36)
		_xp_label.modulate.a = clampf((ct - 0.25 - CRED_COUNT) / 0.3, 0.0, 1.0)


func _update_mvp_ui() -> void:
	var vs := _ui_root.size
	if vs.x <= 0.0 or not _mvp_box.has_meta("size"):
		return
	var bsz: Vector2 = _mvp_box.get_meta("size")
	var w := vs.x * 0.42
	var sc := w / bsz.x
	var origin := Vector2(vs.x * 0.56, vs.y * 0.22)
	var bt := _t - _mvp_ui_t
	for e in _mvp_parts:
		var tr: TextureRect = e[0]
		var r: Array = e[1]
		var k := clampf((bt - float(e[2])) / 0.26, 0.0, 1.0)
		tr.visible = bt >= float(e[2])
		if not tr.visible:
			continue
		var m := slam(k)
		var size := Vector2(r[2], r[3]) * sc
		var final := origin + Vector2(r[0], r[1]) * sc
		var centre := final + size * 0.5
		if e[3] == "stripe":
			var side := signf(centre.x - (origin.x + w * 0.5))
			side = side if side != 0.0 else 1.0
			tr.size = size
			tr.position = final + Vector2(side * (1.0 - minf(m, 1.0)) * vs.x * 0.6, 0)
		else:
			var big := (1.0 + (1.0 - minf(m, 1.0)) * 2.5) * (m if m > 1.0 else 1.0)
			tr.size = size * big
			tr.position = centre - tr.size * 0.5
		tr.modulate.a = minf(k * 4.0, 1.0)
		if k >= 1.0 and not tr.has_meta("landed"):
			tr.set_meta("landed", true)
			if e[3] != "stripe":
				_shake = maxf(_shake, 0.1)
	var end: float = _mvp_box.get_meta("end")
	var lt := bt - end - 0.1
	var bh := bsz.y * sc
	for lbl: Label in [_mvp_label, _mvp_box.get_node("Who") as Label]:
		lbl.visible = lt >= 0.0
		if lbl.visible:
			var m := slam(clampf(lt / 0.3, 0.0, 1.0))
			var big := 1.0 + (1.0 - minf(m, 1.0)) * 1.6
			lbl.scale = Vector2.ONE * big
			lbl.size = Vector2(w, 80)
			lbl.pivot_offset = lbl.size * 0.5
			var y := origin.y + bh + (8.0 if lbl == _mvp_label else 84.0)
			lbl.position = Vector2(origin.x, y)
			lbl.modulate.a = minf(lt * 6.0, 1.0)


# ---------------------------------------------------------------- exit

func _leave() -> void:
	_leaving = true
	var data: TankData = player.data if player != null else null
	LoadingScreen.back_to_garage(get_tree(), data, true)
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _t < 1.0:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_leave_t = _t
		get_viewport().set_input_as_handled()
