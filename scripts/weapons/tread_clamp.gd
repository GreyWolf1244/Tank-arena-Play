class_name TreadClamp
extends Node3D
## Enforcer's Power Play "Going somewhere?" (Daniel's card 2026-12-07): a tread clamp shot out
## of the gun. It flies fast and nearly flat (SPEED, a little gravity, RANGE metres at most).
## If it hits an enemy tank it latches on: the tank's tracks are locked for DURATION s (no
## throttle, no hull turning: Tank.clamp()), but its turret, gun, Power Play and perk all keep
## working. The latched clamp sits on both tracks, yellow-black jaws with blue arcs crawling
## over them, until the lock runs out (or the tank dies).
## Anything else it hits (a wall, the floor, a wreck, the Skyguard) or flying past RANGE is a
## miss: it sparks and drops, and the Enforcer gets MISS_REFUND of its charge back (Hark's pick).
## Teammates and friendly shields are flown through (no friendly fire).

signal finished(hit: bool)

const SPEED := 150.0 ## m/s, Hark's pick: a touch slower than a shell (300), so it can be dodged
const GRAVITY := 3.0
const RANGE := 110.0 ## m, Hark's pick
const DURATION := 5.0 ## Daniel's card
const MISS_REFUND := 0.3 ## Hark's pick: a miss gives 30% of the Power Play charge back
const NODE_NAME := "Clamp"

## For bot_sim / tests: clamps fired and clamps that latched this session.
static var fired := 0
static var latched := 0

var owner_tank: Tank
var team := 0
var velocity := Vector3.ZERO
var target: Tank ## the tank it's latched to
var _travel := 0.0
var _exclude: Array[RID] = []
var _done := false
var _body: Node3D
var _arcs: ElectricArcs
var _trail_t := 0.0


func launch(t: Tank, dir: Vector3) -> void:
	owner_tank = t
	team = t.team
	_exclude = t.armor_rids.duplicate()
	_exclude.append(t.get_rid())
	global_position = t.get_muzzle_position()
	velocity = dir.normalized() * SPEED
	TreadClamp.fired += 1
	Sfx.play_at(get_parent(), Sfx.CLAMP_FIRE, global_position, 2.0 if t.is_player else -1.0, 0.85, 18.0, 220.0)


var net_visual := false ## online client copy: Net poses it, it does nothing


func _ready() -> void:
	if Net.is_host() and not net_visual:
		Net.track(self, "clamp")
	_body = Node3D.new()
	add_child(_body)
	_build_jaws(_body, 0.75, false)
	_arcs = ElectricArcs.new()
	_arcs.boxes = [AABB(Vector3(-0.4, -0.3, -0.4), Vector3(0.8, 0.6, 0.8))]
	_arcs.bolts = 3
	_arcs.width = 0.035
	_arcs.sparks = false
	_arcs.light_energy = 1.2
	add_child(_arcs)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if target != null:
		_latched_tick(delta)
		return
	velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, Tank.LAYER_WORLD | Tank.LAYER_ARMOR, _exclude)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		_travel += velocity.length() * delta
		if velocity.length_squared() > 0.01:
			look_at(global_position + velocity, Vector3.UP)
		_body.rotate_object_local(Vector3.FORWARD, delta * 9.0)
		_trail_t -= delta
		if _trail_t <= 0.0:
			_trail_t = 0.025
			Effects.flash(get_parent(), global_position, Color(0.4, 0.7, 1.0, 0.6), 0.6, 0.18)
		if _travel > RANGE:
			_miss(global_position)
		return
	var col: Object = hit.collider
	var zone := col as ArmorZone
	var passthrough := false
	if zone != null and zone.tank != null and zone.tank.team == team:
		passthrough = true
	elif zone == null and col is Node and col.has_meta("shield_team") and col.get_meta("shield_team") == team:
		passthrough = true
	if passthrough:
		_exclude.append(hit.rid)
		global_position = hit.position + velocity.normalized() * 0.05
		return
	if zone != null and zone.tank != null and zone.tank.alive and not zone.absorbs:
		_latch(zone.tank, hit.position)
	else:
		_miss(hit.position)


## Relentless's EMP Heaven hit its Enforcer: a clamp in flight drops dead (no refund), a latched
## one lets go and the tracks unlock.
func fizzle() -> void:
	if _done or is_queued_for_deletion():
		return
	_done = true
	if target != null and is_instance_valid(target):
		target.clamped_left = 0.0
		Effects.flash(target.get_parent(), target.get_center(), Color(0.45, 0.7, 1.0, 0.6), 2.4, 0.25)
	elif is_inside_tree():
		Effects.flash(get_parent(), global_position, Color(0.45, 0.7, 1.0), 1.6, 0.22)
	queue_free()


func _miss(at: Vector3) -> void:
	_done = true
	Effects.flash(get_parent(), at, Color(0.45, 0.7, 1.0), 1.6, 0.22)
	Sfx.play_at(get_parent(), Sfx.MINE_STICK, at, -2.0, 1.2, 10.0, 120.0)
	finished.emit(false)
	queue_free()


## Latch on: become the clamp on the target's tracks (a child of the tank, like Burn).
func _latch(t: Tank, at: Vector3) -> void:
	TreadClamp.latched += 1
	Effects.flash(get_parent(), at, Color(0.5, 0.8, 1.0), 2.6, 0.3)
	Sfx.play_at(get_parent(), Sfx.CLAMP_LATCH, at, 3.0, 1.0, 18.0, 200.0)
	finished.emit(true)
	var old := t.get_node_or_null(NODE_NAME) as TreadClamp
	if old != null and old != self:
		# Already clamped: the fresh clamp just restarts the lock.
		t.clamp_tracks(DURATION, owner_tank)
		queue_free()
		_done = true
		return
	target = t
	t.clamp_tracks(DURATION, owner_tank)
	visible = false
	call_deferred("_attach", t)
	Effects.floating_text(t.get_parent(), t.get_center() + Vector3(0, 2.0, 0), "CLAMPED", Color(0.45, 0.75, 1.0), 96)


## Online client: the latched clamp on a tank the host says is clamped (jaws + arcs only; it
## frees itself when the host's clamp time runs out, like the host's own).
static func net_latch(t: Tank) -> void:
	if t.get_node_or_null(NODE_NAME) != null:
		return
	var c := TreadClamp.new()
	c.net_visual = true
	c.name = NODE_NAME
	t.add_child(c)
	c.target = t
	c.transform = Transform3D.IDENTITY
	c._body.queue_free()
	c._arcs.queue_free()
	c._build_latched(t)


## Deferred from _latch (not while the physics step is running): move onto the tank.
func _attach(t: Tank) -> void:
	if not is_instance_valid(t) or not t.alive:
		queue_free()
		return
	if get_parent() != null:
		get_parent().remove_child(self)
	name = NODE_NAME
	t.add_child(self)
	transform = Transform3D.IDENTITY
	_body.queue_free()
	_arcs.queue_free()
	_build_latched(t)
	visible = true


func _latched_tick(_delta: float) -> void:
	if not is_instance_valid(target) or not target.alive or target.clamped_left <= 0.0:
		_done = true
		if is_instance_valid(target) and target.alive:
			Effects.flash(target.get_parent(), target.get_center(), Color(0.45, 0.7, 1.0, 0.6), 2.4, 0.25)
		queue_free()


## The clamp on the tracks: a jaw on each side gripping the track at mid length, a bar under
## the hull between them, blue arcs crawling over the jaws.
func _build_latched(t: Tank) -> void:
	var s := t.data.hull_size
	var hx := s.x * 0.5
	var z := s.z * 0.06
	var boxes: Array[AABB] = []
	for side: float in [-1.0, 1.0]:
		var j := Node3D.new()
		j.position = Vector3(side * (hx + 0.14), 0.62, z)
		j.rotation.y = 0.0 if side > 0 else PI
		add_child(j)
		_build_jaws(j, 1.0, true)
		boxes.append(AABB(Vector3(side * (hx - 0.4) - 0.6, 0.0, z - 0.8), Vector3(1.2, 1.4, 1.6)))
	_arcs = ElectricArcs.new()
	_arcs.boxes = boxes
	_arcs.bolts = 14
	_arcs.width = 0.08
	_arcs.light_energy = 2.0
	add_child(_arcs)


## One clamp jaw (local +X faces out from the track): a yellow-black hazard block outside, top and
## bottom jaws over the track, a blue glowing coil. `latched` opens it round a track.
static func _build_jaws(parent: Node3D, sc: float, latched: bool) -> void:
	var hazard := _hazard_mat()
	var dark := MeshUtil.material(Color(0.08, 0.08, 0.09), 0.0, 0.5, 0.6)
	var steel := MeshUtil.material(Color(0.42, 0.42, 0.44), 0.0, 0.4, 0.8)
	var glow := MeshUtil.material(Color(0.2, 0.55, 1.0), 1.3, 0.3, 0.0)
	var gap := 1.02 if latched else 0.3 # vertical opening between the jaws
	var reach := 1.0 if latched else 0.55
	var parts := [
		[Vector3(0.3, gap + 0.2, 1.0), Vector3(0.0, 0, 0), hazard], # outer block
		[Vector3(0.34, 0.2, 1.1), Vector3(0.02, gap * 0.5 + 0.12, 0), dark], # caps
		[Vector3(0.34, 0.2, 1.1), Vector3(0.02, -gap * 0.5 - 0.12, 0), dark],
		[Vector3(reach, 0.14, 0.7), Vector3(-reach * 0.5, gap * 0.5 + 0.12, 0), dark], # top jaw over the track
		[Vector3(reach, 0.12, 0.7), Vector3(-reach * 0.5, -gap * 0.5 - 0.1, 0), dark], # bottom jaw
		[Vector3(0.14, 0.26, 0.26), Vector3(-reach + 0.07, gap * 0.5 - 0.02, 0), steel], # teeth
		[Vector3(0.06, gap * 0.8, 0.08), Vector3(0.17, 0.0, 0.3), glow], # blue coils
		[Vector3(0.06, gap * 0.8, 0.08), Vector3(0.17, 0.0, -0.3), glow],
		[Vector3(0.1, 0.16, 0.9), Vector3(0.18, 0.0, 0), steel], # clamp bolt bar
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0] * sc
		mi.mesh = bm
		mi.position = p[1] * sc
		mi.material_override = p[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


static var _hz_mat: StandardMaterial3D

static func _hazard_mat() -> StandardMaterial3D:
	if _hz_mat == null:
		_hz_mat = ModelKit.tex_mat(EnforcerModel.TEX_HAZARD, 2.2, 0.6, 0.2)
	return _hz_mat
