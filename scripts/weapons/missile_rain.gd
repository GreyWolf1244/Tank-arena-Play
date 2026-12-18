class_name MissileRain
extends Node3D
## Demolisher's Power Play "Missile rain" (Daniel's doc + his storyboard, 2026-12-17).
##
## Player: the view cuts to the inside of a bomber's bomb bay, high over the arena and pitch
## black. A crack of light opens between the bay doors, the doors slide apart, the swarm drops out
## of the racks and falls away below you, then the camera drops through the doors, overtakes the
## swarm and becomes the point missile (a GuidedMissile in `rain` mode). From there the driver
## steers for at most CONTROL_TIME s; after that the missile is locked on its course. The swarm
## flies in formation behind it and, when it goes off, dives onto where it hit, spread round it.
## Bots (and online drivers on the host) skip the bay: the lead and the swarm start in the air.
##
## The Demolisher is invulnerable from F until the whole thing is over (doc: until the Power Play
## is complete and the camera is back on the tank): an orange shield shimmers round it. This node
## clears it when it leaves the tree.
##
## Numbers are Hark's picks: lead 700 (full within 3.5 m, 30% at 10 m), SWARM x 300 (Daniel) (full within
## 2.5 m, splash 7 m), swarm spread 9 m round the impact.

const INTRO_TIME := 3.0 ## s of bomb-bay cinematic before the driver takes over
const T_CRACK := 0.65
const T_OPEN := 1.05
const T_OPEN_END := 1.6
const T_DROP := 1.35 ## first swarm missile leaves its rack
const T_CAM := 2.05 ## the camera starts its fall through the doors
const CONTROL_TIME := 3.0 ## Daniel's doc: at most three seconds of control
const SWARM := 8
const LEAD_DAMAGE := 700
const LEAD_SPEED := 34.0 ## slower than Ripoff's (42/58) so the 3 s of steering mean something
const LEAD_BOOST := 46.0
const SWARM_DAMAGE := 300 ## Daniel 2026-12-18 (was 180)
const SWARM_SPREAD := 9.0
const PLANE_HEIGHT := 86.0
const PLANE_BACK := 36.0
const MAX_TIME := 26.0
const SHIELD_COLOR := Color(1.0, 0.45, 0.12)

var owner_tank: Tank
var intro := false ## the bay cinematic (local player only)
var remote := false ## an online driver steers the lead (host)
var target: Tank ## bots: who the lead goes after
var lead: GuidedMissile
var swarm: Array = [] ## untyped: they get freed

var _t := 0.0
var _aim := Vector3.ZERO
var _frame := Transform3D.IDENTITY ## the bay: -Z along the flight line
var _bay: Node3D
var _doors: Array[MeshInstance3D] = []
var _crack: MeshInstance3D
var _bay_light: OmniLight3D
var _racks: Array = [] ## [MissileModel, local position]
var _cam: Camera3D
var _cam_from := Transform3D.IDENTITY
var _cam_to := Transform3D.IDENTITY
var _black: ColorRect
var _layer: CanvasLayer
var _shield: MeshInstance3D
var _rumble: AudioStreamPlayer
var _dropped := 0
var _impact := Vector3.INF
var _released := false


## Kicks it off over `aim` (where the driver was aiming, or a bot's target).
func start(aim: Vector3) -> void:
	_aim = aim
	var flat := aim - owner_tank.global_position
	flat.y = 0.0
	if flat.length() < 1.0:
		flat = -owner_tank.global_basis.z
	flat = flat.normalized()
	var origin := owner_tank.global_position + Vector3(0, PLANE_HEIGHT, 0) - flat * PLANE_BACK
	_frame = Transform3D(Basis.looking_at(flat, Vector3.UP), origin)
	owner_tank.invulnerable = true
	_build_shield()
	if intro:
		_build_bay()
		_build_overlay()
		_cam = Camera3D.new()
		_cam.fov = 74.0
		_cam.near = 0.05
		_cam.far = 900.0
		add_child(_cam)
		_cam_from = _frame * Transform3D(Basis.looking_at(Vector3(0, -2.6, -5.4), Vector3.UP), Vector3(0, 0.9, 3.2))
		_cam.global_transform = _cam_from
		_cam.make_current()
		_rumble = AudioStreamPlayer.new()
		_rumble.stream = Sfx.ENGINE
		_rumble.pitch_scale = 0.45
		_rumble.volume_db = -4.0
		_rumble.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(_rumble)
		if DisplayServer.get_name() != "headless":
			_rumble.play()
	_spawn_lead()
	if not intro:
		_release_lead()
		for i in SWARM:
			_spawn_swarm(i, lead.global_transform * _slot(i), 0.0, -lead.global_basis.z * LEAD_SPEED)


func intro_running() -> bool:
	return intro and not _released


func swarm_alive() -> int:
	var n := 0
	for m in swarm:
		if m != null and is_instance_valid(m) and not m.is_queued_for_deletion():
			n += 1
	return n


func swarm_total() -> int:
	return SWARM


## Formation slot behind the lead, in its space (-Z forward): two staggered rings.
func _slot(i: int) -> Vector3:
	var a := TAU * i / SWARM + (0.4 if i % 2 == 1 else 0.0)
	var r := 3.2 if i % 2 == 0 else 5.0
	return Vector3(cos(a) * r, sin(a) * r * 0.7, 7.0 + (i % 4) * 2.6)


func _lead_start() -> Transform3D:
	return _frame * Transform3D(Basis.IDENTITY, Vector3(0, -21.0, -24.0))


func _spawn_lead() -> void:
	var gm := GuidedMissile.new()
	gm.owner_tank = owner_tank
	gm.rain = true
	gm.rain_node = self
	gm.held = true
	gm.player_controlled = intro
	gm.remote = remote
	gm.target = target
	gm.control_time = CONTROL_TIME
	gm.damage = LEAD_DAMAGE
	gm.source = "rain"
	gm.blast_size = 1.5
	gm.cruise = LEAD_SPEED
	gm.boost = LEAD_BOOST
	var at := _lead_start().origin
	var d := (_aim - at).normalized()
	gm._yaw = atan2(-d.x, -d.z)
	gm._pitch = clampf(asin(clampf(d.y, -1.0, 1.0)), -1.3, -0.45)
	gm.visible = not intro
	get_parent().add_child(gm)
	gm.global_position = at
	gm._apply_rotation()
	lead = gm
	if owner_tank.kit != null:
		owner_tank.kit.guiding = gm
	gm.exploded.connect(_on_lead_exploded)


func _release_lead() -> void:
	if _released:
		return
	_released = true
	if lead != null and is_instance_valid(lead):
		lead.visible = true
		lead.release()
	if _cam != null:
		_cam.queue_free()
		_cam = null
	if _bay != null:
		_bay.queue_free()
		_bay = null
	if _layer != null:
		_layer.queue_free()
		_layer = null
	if _rumble != null:
		_rumble.stop()


func _spawn_swarm(i: int, at: Vector3, fall: float, vel: Vector3) -> void:
	var m := Missile.new()
	m.owner_tank = owner_tank
	m.damage = SWARM_DAMAGE
	m.splash = 7.0
	m.direct_radius = 2.5
	m.source = "rain"
	m.model_scale = 1.15
	m.spread = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * randf_range(2.5, SWARM_SPREAD)
	get_parent().add_child(m)
	m.global_position = at
	m.start_rain(lead, _slot(i), fall, vel)
	if vel.length() > 0.1:
		m.look_at(at + vel, Vector3.UP)
	swarm.append(m)


func _on_lead_exploded() -> void:
	_impact = lead.last_pos if lead != null and is_instance_valid(lead) else Vector3.INF
	for m in swarm:
		if m != null and is_instance_valid(m):
			(m as Missile).rain_impact = _impact


func _physics_process(delta: float) -> void:
	_t += delta
	if owner_tank == null or not is_instance_valid(owner_tank):
		queue_free()
		return
	if _shield != null:
		_shield.global_position = owner_tank.get_center()
		var mat := _shield.material_override as StandardMaterial3D
		mat.albedo_color.a = 0.1 + 0.05 * sin(_t * 9.0)
	if intro and not _released:
		_tick_intro(delta)
	var lead_gone := lead == null or not is_instance_valid(lead) or lead.is_queued_for_deletion()
	if (lead_gone and swarm_alive() == 0 and _released) or _t > MAX_TIME:
		if not lead_gone:
			lead._detonate = true
		queue_free()


func _exit_tree() -> void:
	if owner_tank != null and is_instance_valid(owner_tank):
		owner_tank.invulnerable = false
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()


# ------------------------------------------------------------------ the bomb bay

func _tick_intro(delta: float) -> void:
	# Black, then the crack of light, then the doors part.
	if _black != null:
		_black.color.a = 1.0 if _t < T_CRACK - 0.08 else maxf(0.0, 1.0 - (_t - (T_CRACK - 0.08)) / 0.12)
	var gap := 0.0
	if _t >= T_CRACK:
		gap = lerpf(0.0, 0.07, clampf((_t - T_CRACK) / (T_OPEN - T_CRACK), 0.0, 1.0))
	if _t >= T_OPEN:
		var k := clampf((_t - T_OPEN) / (T_OPEN_END - T_OPEN), 0.0, 1.0)
		gap = lerpf(0.07, 1.65, k * k * (3.0 - 2.0 * k))
	for i in _doors.size():
		var side := -1.0 if i == 0 else 1.0
		_doors[i].position.x = side * (0.82 + gap)
	if _crack != null:
		_crack.visible = _t >= T_CRACK
		_crack.scale = Vector3(maxf(gap * 2.0, 0.02), 1.0, 1.0)
		# Blinding while it's a crack, fading out as the doors open on the arena below.
		(_crack.material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - (gap - 0.07) * 2.2, 0.0, 1.0)
	if _bay_light != null:
		_bay_light.light_energy = clampf(gap * 8.0, 0.0, 7.0) if _t >= T_CRACK else 0.0
	if _t >= T_CRACK and _t - delta < T_CRACK:
		Sfx.play_at(self, Sfx.CLAMP_LATCH, _cam.global_position + Vector3(0, -1.5, 0), 2.0, 0.6, 12.0, 60.0)
	if _t >= T_OPEN and _t - delta < T_OPEN:
		Sfx.play_at(self, Sfx.CANISTER_RISE, _cam.global_position + Vector3(0, -1.5, 0), 0.0, 0.5, 12.0, 60.0)
	# The swarm drops out of the racks, front pair first.
	while _dropped < _racks.size() and _t >= T_DROP + _dropped * 0.08:
		var r: Array = _racks[_dropped]
		var mm: Node3D = r[0]
		var at: Vector3 = mm.global_position
		mm.visible = false
		var fwd := -_frame.basis.z
		_spawn_swarm(_dropped, at, 0.55, fwd * 9.0 + Vector3(0, -3.0, 0))
		if _dropped % 2 == 0:
			Sfx.play_at(self, Sfx.MISSILE_LAUNCH, at, -4.0, 0.6, 14.0, 80.0)
		_dropped += 1
	# Then the camera falls through the doors, past the swarm, into the point missile.
	if _cam != null:
		var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * (0.012 if _t < T_CAM else 0.03)
		if _t < T_CAM:
			_cam.global_transform = _cam_from.translated_local(shake)
		else:
			var k := clampf((_t - T_CAM) / (INTRO_TIME - T_CAM), 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			_cam_to = lead.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.8, -1.4))
			var p0 := _cam_from.origin
			var p1 := _frame * Vector3(0, -7.0, 1.0) # straight down out of the bay first
			var p2 := _cam_to.origin
			var a := p0.lerp(p1, e)
			var b := p1.lerp(p2, e)
			var pos := a.lerp(b, e)
			var q := _cam_from.basis.get_rotation_quaternion().slerp(_cam_to.basis.get_rotation_quaternion(), clampf(e * 1.3, 0.0, 1.0))
			_cam.global_transform = Transform3D(Basis(q), pos).translated_local(shake)
			_cam.fov = lerpf(74.0, 78.0, e)
	if _t >= INTRO_TIME:
		_release_lead()


func _dark_mat(c: Color, shaded := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	m.metallic = 0.4
	if not shaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## The bay, in _frame space: 5.2 m wide, 3.2 m tall, 10 m long, doors in the floor between
## x = +-1.65, two rows of four missiles hanging over them.
func _build_bay() -> void:
	_bay = Node3D.new()
	add_child(_bay)
	_bay.global_transform = _frame
	var wall := _dark_mat(Color(0.035, 0.035, 0.04))
	var rib := _dark_mat(Color(0.08, 0.08, 0.085))
	var door := _dark_mat(Color(0.06, 0.06, 0.065))
	_box(_bay, Vector3(5.4, 0.1, 10.4), Vector3(0, 1.65, -1.0), wall) # roof
	for side: float in [-1.0, 1.0]:
		_box(_bay, Vector3(0.1, 3.4, 10.4), Vector3(side * 2.65, 0.0, -1.0), wall)
		_box(_bay, Vector3(1.0, 0.1, 10.4), Vector3(side * 2.15, -1.65, -1.0), wall) # floor beside the doors
	_box(_bay, Vector3(5.4, 3.4, 0.1), Vector3(0, 0.0, -6.2), wall)
	_box(_bay, Vector3(5.4, 3.4, 0.1), Vector3(0, 0.0, 4.2), wall)
	_box(_bay, Vector3(3.3, 0.1, 0.6), Vector3(0, -1.65, -5.9), wall)
	_box(_bay, Vector3(3.3, 0.1, 0.6), Vector3(0, -1.65, 3.9), wall)
	for k in 6:
		var z := -5.4 + k * 1.8
		_box(_bay, Vector3(5.2, 0.16, 0.14), Vector3(0, 1.5, z), rib)
		for side: float in [-1.0, 1.0]:
			_box(_bay, Vector3(0.14, 3.2, 0.14), Vector3(side * 2.5, 0.0, z), rib)
	# Two door panels meeting on the centre line; they slide out sideways.
	for side: float in [-1.0, 1.0]:
		var d := _box(_bay, Vector3(1.64, 0.08, 9.6), Vector3(side * 0.82, -1.66, -1.0), door)
		for k in 5:
			_box(d, Vector3(1.5, 0.04, 0.08), Vector3(0, 0.05, -4.0 + k * 2.0), rib)
		_doors.append(d)
	# The crack of light: a bright strip in the gap that widens with it.
	var cq := QuadMesh.new()
	cq.size = Vector2(1.0, 9.6)
	_crack = MeshInstance3D.new()
	_crack.mesh = cq
	var cm := _dark_mat(Color(1.0, 0.95, 0.82, 1.0), false)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_crack.material_override = cm
	_crack.position = Vector3(0, -1.6, -1.0)
	_crack.rotation = Vector3(-PI * 0.5, 0, 0)
	_crack.visible = false
	_bay.add_child(_crack)
	_bay_light = OmniLight3D.new()
	_bay_light.light_color = Color(1.0, 0.93, 0.8)
	_bay_light.light_energy = 0.0
	_bay_light.omni_range = 9.0
	_bay_light.shadow_enabled = false
	_bay_light.position = Vector3(0, -2.2, -1.0)
	_bay.add_child(_bay_light)
	# The racks: eight missiles, nose forward, over the doors.
	var hang := _dark_mat(Color(0.1, 0.1, 0.11))
	for row in 2:
		for col in 4:
			var pos := Vector3(-1.05 + col * 0.7, -0.75, -3.4 + row * 2.6)
			var mm := MissileModel.new()
			mm.length = 2.2
			mm.unlit = true
			mm.position = pos
			_bay.add_child(mm)
			_racks.append([mm, pos])
			_box(_bay, Vector3(0.06, 2.3, 0.06), pos + Vector3(0, 1.3, -0.4), hang)
			_box(_bay, Vector3(0.06, 2.3, 0.06), pos + Vector3(0, 1.3, 0.5), hang)


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)


## Temporarily invincible: an orange shimmer round the Demolisher while the rain is on.
func _build_shield() -> void:
	var sm := SphereMesh.new()
	var s := owner_tank.data.hull_size
	sm.radius = maxf(s.z, s.x) * 0.62
	sm.height = sm.radius * 1.4
	sm.radial_segments = 24
	sm.rings = 10
	_shield = MeshInstance3D.new()
	_shield.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(SHIELD_COLOR, 0.12)
	_shield.material_override = m
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shield)
	_shield.global_position = owner_tank.get_center()
