class_name RepairDrone
extends Node3D
## Pulse's Perk, "The backup has backup": a small white quadcopter that lifts out of the
## turret bustle, hovers over Pulse and plays a green repair beam onto the hull, healing it
## a little at a time. Leaves (climbs and shrinks away) when its time is up or Pulse dies;
## `finished` fires then, and the perk's cooldown starts.
## Can't be shot down; it hugs its own tank.

signal finished

const HOVER := Vector3(1.9, 4.2, 2.4) ## tank-local spot it hovers at (right, up, behind)
const TICK := 0.25 ## heals in small steps
const TEXT_EVERY := 1.0 ## a "+N" over Pulse once a second, not every tick

var owner_tank: Tank
var lifetime := 6.0
var rate := 45.0
var life := 0.0
var leaving := false

var _heal_acc := 0.0
var _tick_t := 0.0
var _text_acc := 0
var _text_t := 0.0
var _leave_t := 0.0
var _rotors: Array[Node3D] = []
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _spot: MeshInstance3D
var _spot_mat: StandardMaterial3D
var _body: Node3D
var _vel := Vector3.ZERO


var net_visual := false ## online client copy: Net poses it, it does nothing


func _ready() -> void:
	_build_model()
	if Net.is_host() and not net_visual:
		Net.track(self, "repair")
	scale = Vector3.ONE * 0.3
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _physics_process(delta: float) -> void:
	for r in _rotors:
		r.rotate_y(delta * 55.0)
	if leaving:
		_leave_t += delta
		global_position += Vector3(0, 9.0, 0) * delta
		_beam.visible = false
		_spot.visible = false
		scale = Vector3.ONE * maxf(1.0 - _leave_t / 0.6, 0.01)
		if _leave_t >= 0.6:
			queue_free()
		return
	if owner_tank == null or not is_instance_valid(owner_tank) or not owner_tank.alive:
		leave()
		return
	life += delta
	# Hover over the bustle, bobbing, following the hull (not the turret).
	var goal := owner_tank.global_transform * (HOVER + Vector3(0, 0.18 * sin(life * 2.6), 0))
	var want := (goal - global_position) * 6.0
	_vel = _vel.lerp(want, 1.0 - exp(-8.0 * delta))
	global_position += _vel * delta
	var to := owner_tank.get_center() + Vector3(0, 0.6, 0) - global_position
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() > 0.1:
		rotation = Vector3(0.0, atan2(-flat.x, -flat.z), -0.12 * clampf(_vel.x, -1.0, 1.0))
	_update_beam(delta)
	# Heal.
	_tick_t -= delta
	_heal_acc += rate * delta
	if _tick_t <= 0.0:
		_tick_t = TICK
		var n := int(_heal_acc)
		_heal_acc -= n
		_text_acc += owner_tank.heal(n, owner_tank)
	_text_t -= delta
	if _text_t <= 0.0:
		_text_t = TEXT_EVERY
		if _text_acc > 0:
			Effects.floating_text(owner_tank.get_parent(), owner_tank.get_center() + Vector3(0, 1.0, 0), "+%d" % _text_acc, Color(0.35, 1.0, 0.5), 80)
		_text_acc = 0
	if life >= lifetime:
		leave()


func leave() -> void:
	if leaving:
		return
	leaving = true
	finished.emit()


## Green beam from the drone's belly to the hull: a thin cone, flickering, plus a glow spot
## where it lands.
func _update_beam(_delta: float) -> void:
	var from := global_position + Vector3(0, -0.3, 0)
	var to := owner_tank.global_transform * Vector3(0.35 * sin(life * 1.7), 1.65, 0.6 + 0.6 * sin(life * 1.1))
	var d := to - from
	var L := d.length()
	if L < 0.2:
		_beam.visible = false
		return
	_beam.visible = true
	_spot.visible = true
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	_beam.global_transform = Transform3D(Basis(x, y * L, z), from + d * 0.5)
	_beam_mat.albedo_color.a = 0.45 + 0.25 * sin(life * 31.0) * sin(life * 7.0)
	_spot.global_position = to
	_spot.scale = Vector3.ONE * (0.55 + 0.12 * sin(life * 23.0))


func _build_model() -> void:
	_body = Node3D.new()
	_body.scale = Vector3.ONE * 1.5
	add_child(_body)
	var white := MeshUtil.material(Color(0.9, 0.91, 0.9), 0.0, 0.45, 0.2)
	var dark := MeshUtil.material(Color(0.1, 0.11, 0.12), 0.0, 0.5, 0.5)
	var teal := MeshUtil.material(Color(0.05, 0.6, 0.46), 0.0, 0.5, 0.2)
	var green := MeshUtil.material(Color(0.25, 1.0, 0.45), 3.0)
	var blade := MeshUtil.material(Color(0.1, 0.1, 0.1, 0.5), 0.0, 0.5, 0.0)
	blade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(Vector3(0.62, 0.2, 0.78), Vector3.ZERO, white)
	_box(Vector3(0.64, 0.05, 0.14), Vector3(0, 0.03, 0.12), teal)
	_box(Vector3(0.48, 0.08, 0.6), Vector3(0, -0.13, 0), dark)
	# Green cross on the back.
	_box(Vector3(0.3, 0.03, 0.09), Vector3(0, 0.115, -0.12), green)
	_box(Vector3(0.09, 0.03, 0.3), Vector3(0, 0.115, -0.12), green)
	# Repair emitter under the nose.
	var lens := CylinderMesh.new()
	lens.top_radius = 0.09
	lens.bottom_radius = 0.11
	lens.height = 0.08
	lens.radial_segments = 10
	var lm := MeshInstance3D.new()
	lm.mesh = lens
	lm.material_override = green
	lm.position = Vector3(0, -0.2, 0)
	_body.add_child(lm)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var tip := Vector3(sx * 0.62, 0.04, sz * 0.58)
			var arm := _box(Vector3(0.07, 0.05, 0.85), tip * 0.5, dark)
			arm.rotation.y = atan2(tip.x, tip.z)
			var motor := CylinderMesh.new()
			motor.top_radius = 0.08
			motor.bottom_radius = 0.09
			motor.height = 0.12
			motor.radial_segments = 8
			var mm := MeshInstance3D.new()
			mm.mesh = motor
			mm.material_override = teal
			mm.position = tip
			_body.add_child(mm)
			var rotor := Node3D.new()
			rotor.position = tip + Vector3(0, 0.08, 0)
			_body.add_child(rotor)
			var disk := CylinderMesh.new()
			disk.top_radius = 0.32
			disk.bottom_radius = 0.32
			disk.height = 0.01
			disk.radial_segments = 16
			var dm := MeshInstance3D.new()
			dm.mesh = disk
			dm.material_override = blade
			rotor.add_child(dm)
			var bar := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.62, 0.015, 0.05)
			bar.mesh = bb
			bar.material_override = dark
			rotor.add_child(bar)
			_rotors.append(rotor)
	# Beam (a unit cylinder scaled to the gap every frame) and its glow spot on the hull.
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(0.3, 1.0, 0.5, 0.6)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.16
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_beam = MeshInstance3D.new()
	_beam.mesh = cyl
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	add_child(_beam)
	_spot_mat = _beam_mat.duplicate()
	_spot_mat.albedo_color = Color(0.4, 1.0, 0.6, 0.55)
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 10
	sph.rings = 5
	_spot = MeshInstance3D.new()
	_spot.mesh = sph
	_spot.material_override = _spot_mat
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spot.top_level = true
	add_child(_spot)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_body.add_child(mi)
	return mi
