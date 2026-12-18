class_name TankCamera
extends Node3D
## Third-person orbit camera. The mouse moves the camera, and whatever is under the screen
## center becomes the aim point the turret swings toward. Holding RMB switches to a
## first-person gunner sight on the turret (own tank hidden), with mouse-wheel zoom levels.
##
## Camera dynamics (2026-12-07, scripts/camera/camera_fx.gd does the maths): a recoil kick
## and shake when you fire, scaled by the gun; FOV opens up with speed; the view lags a
## little behind the hull when it accelerates, brakes or turns; a dip when you land off a
## ramp; shake when you're hit or something blows up nearby. Never any roll. The aim ray
## always uses the steady camera, so none of this moves where your shot goes.

const SENSITIVITY := 0.0025
const TP_FOV := 70.0
const SCOPE_FOVS: Array[float] = [22.0, 11.0, 5.5]
const TP_PITCH_MIN := -0.85
const TP_PITCH_MAX := 0.3
const SCOPE_PITCH_MIN := -0.4
const SCOPE_PITCH_MAX := 0.35
const AIM_RANGE := 1000.0
## Overall strength of the camera dynamics: 1 = as tuned, 0 = off (CAM_FX env overrides).
const FX_SCALE := 1.0

var target: Tank
var zoomed := false
var yaw := 0.0
var pitch := -0.22
var distance := 11.0

## Results of the aim ray, read by the turret, HUD and pen indicator.
var aim_point := Vector3.ZERO
var aim_zone: ArmorZone = null
var aim_normal := Vector3.UP

var scope_zoom := 0
## Death spectate (Daniel, 2026-12-17): when the player dies, after a beat the camera cuts to the
## tank that killed them and follows it from behind its turret until the player respawns. Not a
## killcam replay: it watches them live. The HUD draws their stats banner while this is on.
const SPECTATE_DELAY := 0.9
const SPECTATE_DISTANCE := 12.0
const SPECTATE_PITCH := -0.26
var spectate: Tank
var _spec_at := 0.0
var _spec_yaw := 0.0
var _spec_snap := true
var _tp_cam: Camera3D
var _scope_cam: Camera3D
var _arm: SpringArm3D
var _captured_at := -10.0
var _socket: Node3D ## where the spring arm puts the steady third-person camera
var fx := CameraFx.new()


func _ready() -> void:
	_arm = SpringArm3D.new()
	_arm.collision_mask = Tank.LAYER_WORLD
	_arm.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.3
	_arm.shape = probe
	add_child(_arm)
	_socket = Node3D.new()
	_arm.add_child(_socket)
	_tp_cam = Camera3D.new()
	_tp_cam.fov = TP_FOV
	_tp_cam.far = 900.0
	_tp_cam.top_level = true # placed each frame: steady socket + the dynamics offsets
	add_child(_tp_cam)
	_tp_cam.current = true
	_scope_cam = Camera3D.new()
	_scope_cam.near = 0.1
	_scope_cam.far = 1500.0
	_scope_cam.cull_mask = Tank.VIS_LAYER_WORLD # own tank lives on layer 2, hidden in the sight
	add_child(_scope_cam)
	if target:
		yaw = target.global_rotation.y
	fx.scale = FX_SCALE
	if OS.get_environment("CAM_FX") != "":
		fx.scale = OS.get_environment("CAM_FX").to_float()
	fx.connect_signals(self)
	Events.tank_destroyed.connect(_on_tank_destroyed)


func _on_tank_destroyed(victim: Node, killer: Node) -> void:
	if victim != target or target == null:
		return
	spectate = null
	if killer is Tank and killer != target and is_instance_valid(killer):
		spectate = killer
		_spec_at = Time.get_ticks_msec() / 1000.0 + SPECTATE_DELAY
		_spec_snap = true


## True while the camera is on the killer (the player is dead and the cut has happened).
func is_spectating() -> bool:
	return spectate != null and is_instance_valid(spectate) and target != null and not target.alive \
			and Time.get_ticks_msec() / 1000.0 >= _spec_at


func get_active_camera() -> Camera3D:
	if target != null and target.kit != null and target.kit.in_missile_view():
		return get_viewport().get_camera_3d()
	return _scope_cam if zoomed else _tp_cam


## True once the mouse is locked to the game (ignores the click that locked it).
func is_input_active() -> bool:
	if GameInput.touch_mode:
		return GameInput.touch_live
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Time.get_ticks_msec() / 1000.0 - _captured_at > 0.2


func _unhandled_input(event: InputEvent) -> void:
	if GameInput.touch_mode:
		return # TouchControls moves the camera; ignore the mouse events touch emulates
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_captured_at = Time.get_ticks_msec() / 1000.0
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if zoomed:
				scope_zoom = mini(scope_zoom + 1, SCOPE_FOVS.size() - 1)
			else:
				distance = maxf(distance - 1.0, 6.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if zoomed:
				scope_zoom = maxi(scope_zoom - 1, 0)
			else:
				distance = minf(distance + 1.0, 18.0)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := SENSITIVITY
		if zoomed:
			s *= SCOPE_FOVS[scope_zoom] / TP_FOV * 1.4
		yaw -= event.relative.x * s
		pitch -= event.relative.y * s
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if target == null:
		return
	if target.kit != null and target.kit.in_missile_view():
		return # the missile's own camera is live
	if target.alive:
		spectate = null
	elif is_spectating():
		_process_spectate(delta)
		return
	if zoomed:
		pitch = clampf(pitch, SCOPE_PITCH_MIN, SCOPE_PITCH_MAX)
	else:
		pitch = clampf(pitch, TP_PITCH_MIN, TP_PITCH_MAX)
	fx.update(delta, target, zoomed)
	global_position = target.global_position + Vector3(0, target.get_camera_height(), 0) + fx.lag
	_arm.rotation = Vector3(pitch, yaw, 0)
	_arm.spring_length = distance
	if zoomed:
		var base := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), target.get_sight_position())
		_scope_cam.global_transform = base * fx.offset()
		_scope_cam.fov = SCOPE_FOVS[scope_zoom]
		_scope_cam.current = true
	else:
		_tp_cam.global_transform = _socket.global_transform * fx.offset()
		_tp_cam.fov = TP_FOV + fx.fov_add
		_tp_cam.current = true
	_update_aim()


## Follows the killer from behind and above its turret, easing round as it turns.
func _process_spectate(delta: float) -> void:
	zoomed = false
	var t := spectate
	var want := t.turret.global_rotation.y if t.turret != null else t.global_rotation.y
	if _spec_snap:
		_spec_yaw = want
		_spec_snap = false
	else:
		_spec_yaw = lerp_angle(_spec_yaw, want, 1.0 - exp(-2.5 * delta))
	global_position = t.global_position + Vector3(0, t.get_camera_height(), 0)
	_arm.rotation = Vector3(SPECTATE_PITCH, _spec_yaw, 0)
	_arm.spring_length = SPECTATE_DISTANCE
	_arm.force_update_transform()
	_tp_cam.global_transform = _socket.global_transform
	_tp_cam.fov = TP_FOV
	_tp_cam.current = true


## The camera as it would be with no dynamics (aim ray, tests).
func steady_transform() -> Transform3D:
	if zoomed:
		return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), target.get_sight_position())
	return _socket.global_transform


func _update_aim() -> void:
	var cam := get_active_camera()
	var origin := cam.global_position
	var dir := -cam.global_basis.z
	if cam == _tp_cam or cam == _scope_cam:
		var st := steady_transform() # shake and kick never move the aim
		origin = st.origin
		dir = -st.basis.z
	var exclude := target.armor_rids.duplicate()
	exclude.append(target.get_rid())
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * AIM_RANGE, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, exclude)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		aim_point = origin + dir * AIM_RANGE
		aim_zone = null
	else:
		aim_point = hit.position
		aim_normal = hit.normal
		aim_zone = hit.collider as ArmorZone
