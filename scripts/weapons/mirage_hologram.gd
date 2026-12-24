class_name MirageHologram
extends Tank
## One of Mirage's "Holographic Copies" (Daniel's doc, 2026-12-08): a full copy of the real
## Mirage (same model, number, tag, health plate, engine, muzzle flashes, tracers and sounds)
## driven by a BotController, so to the enemy it is just another Mirage. It is a real Tank in
## the "tanks" group, so bots, HAMR-9 locks, drones, missiles, mines and clamps all treat it as
## a target. What makes it fake:
##  - its shells are fake (Tank.fake_shots -> Shell.fake): a hit runs the armour rules and sends
##    the usual shell_hit (hit marker, damage number, screen shake, crew chief line, the HP bar
##    flicker on the HUD) with info.fake = true, but nobody loses HP and nothing charges
##  - it has HOLO_HP (500) of its own; the plate shows the Mirage's HP at deploy minus what it
##    has taken (so a hit looks like a real hit) and at 500 taken it shatters (Hark's pick:
##    the plate starts at max(Mirage's HP, 500))
##  - it never dies the normal way: no wreck, no explosion, no kill feed, no kill credit or
##    score, no MatchState stats (apply_hit never emits tank_damaged / tank_destroyed); it
##    shatters into a holographic glitch (vanish)
##  - it lasts HOLO_LIFE (10 s), heals from nothing, and doesn't count for the zone
##  - the Mirage's own team sees it with a slight blue tint, a scanline bar sweeping up it and
##    the odd flicker (material copies, no shaders); enemies see a perfect copy
## Online: the host runs it and sends it in the "ho" list of each snapshot (Net); clients build
## a PUPPET copy, posed like any other tank.

const HOLO_HP := 500 ## Daniel's doc
const HOLO_LIFE := 10.0 ## Daniel's doc
const SPAWN_SIDE := 6.5 ## Hark's pick: metres to the side of the Mirage (centre to centre)
const MATERIALIZE := 0.45 ## flicker-in, seconds
const SHATTER := 0.4 ## glitch-out, seconds
const TINT := Color(0.45, 0.8, 1.0)
const NET_BASE := 1000 ## network ids of holograms start here (Net._tank resolves them)

var source: Tank ## the real Mirage
var side := 1.0 ## -1 left, +1 right of the Mirage when it deployed
var life_left := HOLO_LIFE
var taken := 0 ## damage soaked so far (of HOLO_HP)
var start_hp := 0 ## what the plate shows at deploy
var gone := false
var gone_why := "" ## time, shot, emp, owner, net
var push_point := Vector3.INF ## where it fake-pushes first (BotController)
var _fx_t := 0.0
var _glitch := 0.0 ## seconds of glitch flicker left (materialize or shatter)
var _glitch_len := 1.0
var _tinted := false
var _tint_copies := {}
var _plain_mats: Array = []
var _scan: MeshInstance3D
var _blink := 0.0
var _rng := RandomNumberGenerator.new()


## A hologram of `src` placed at `xform`, ready to add to the arena.
static func make(src: Tank, p_side: float, xform: Transform3D) -> MirageHologram:
	var h := MirageHologram.new()
	h.source = src
	h.side = p_side
	h.data = src.data
	h.team = src.team
	h.number_index = src.number_index
	h.username = src.username
	h.respawn_delay = 0.0
	h.fake_shots = true
	h.name = "Hologram %s %s" % ["L" if p_side < 0.0 else "R", src.name]
	h.transform = xform
	h.start_hp = maxi(src.hp, HOLO_HP)
	return h


## The match's Arena (a tank's parent in a match; a sibling in the test scenes).
static func find_arena(t: Node) -> Arena:
	var p := t.get_parent()
	if p is Arena:
		return p
	if p != null:
		for c in p.get_children():
			if c is Arena:
				return c
	var cs := t.get_tree().current_scene if t.is_inside_tree() else null
	if cs != null:
		for c in cs.get_children():
			if c is Arena:
				return c
	return null


## Where a hologram goes beside `src` (side -1 left, +1 right): flanking it at SPAWN_SIDE, on
## open ground the Mirage can see; closer in, then behind, then on top of the Mirage's own spot
## as a last resort. Same heading as the Mirage.
static func spawn_transform(src: Tank, p_side: float) -> Transform3D:
	var b := src.global_basis
	var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var back := Vector3(b.z.x, 0.0, b.z.z).normalized()
	var space := src.get_world_3d().direct_space_state
	var from := src.get_center()
	var tries := [right * p_side * SPAWN_SIDE, right * p_side * 5.0, (right * p_side * 0.6 + back).normalized() * 7.0,
		back * 8.0 + right * p_side * 3.0, -back * 7.0 + right * p_side * 4.0]
	var arena := find_arena(src)
	for off: Vector3 in tries:
		var p: Vector3 = src.global_position + off
		if arena != null and arena.has_method("is_walkable") and not arena.is_walkable(p):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, p + Vector3(0, 1.0, 0), Tank.LAYER_WORLD | Tank.LAYER_TANK, [src.get_rid()])
		if not space.intersect_ray(q).is_empty():
			continue
		var down := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5.0, 0), p + Vector3(0, -6.0, 0), Tank.LAYER_WORLD)
		var hit := space.intersect_ray(down)
		if not hit.is_empty():
			p.y = (hit.position as Vector3).y + 0.05
		var box := BoxShape3D.new()
		box.size = Vector3(src.data.hull_size.x, 1.0, src.data.hull_size.z)
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = box
		sq.transform = Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), p + Vector3(0, 1.1, 0))
		sq.collision_mask = Tank.LAYER_WORLD | Tank.LAYER_TANK
		sq.exclude = [src.get_rid()]
		if not space.intersect_shape(sq, 1).is_empty():
			continue
		return Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), p)
	return Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), src.global_position + right * p_side * 4.0)


func _ready() -> void:
	super()
	_rng.randomize()
	hp = start_hp if start_hp > 0 else data.max_hp
	if kit != null:
		kit.dummy = true
	add_to_group("holograms")
	if source != null and is_instance_valid(source):
		turret.rotation = source.turret.rotation
		gun.rotation = source.gun.rotation
		current_speed = source.current_speed
		ammo = data.magazine_size
	_setup_look()


## The hologram's own setup after the Tank is built: its push point, the own-team tint and the
## materialize flicker. ParadoxAfterimage (a still copy of a Paradox) overrides it.
func _setup_look() -> void:
	# Push point (Hark's pick): 40 m ahead of the Mirage and 18 m out to its own side, so the
	# three tanks fan out toward the enemy before the bots' normal fighting takes over.
	var fwd := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	var right := Vector3(global_basis.x.x, 0.0, global_basis.x.z).normalized()
	var pp := global_position + fwd * 40.0 + right * side * 18.0
	var ar := find_arena(self)
	var half := (ar.field_size if ar != null else Arena.DEFAULT_SIZE) * 0.5 - 12.0
	pp.x = clampf(pp.x, -half, half)
	pp.z = clampf(pp.z, -half, half)
	if ar == null or ar.is_walkable(pp):
		push_point = Vector3(pp.x, 0.0, pp.z)
	_tinted = team == Tank.view_team
	if _tinted:
		_build_scan()
	glitch(MATERIALIZE)
	materialize_fx(self)


func _physics_process(delta: float) -> void:
	super(delta)
	_fx_t += delta
	if _glitch > 0.0:
		_glitch = maxf(_glitch - delta, 0.0)
		var on := _rng.randf() < (0.35 if gone else lerpf(0.25, 0.9, 1.0 - _glitch / _glitch_len))
		visual.visible = on
		turret.visible = on
		visual.position.x = _rng.randf_range(-0.35, 0.35) if _glitch > 0.0 else 0.0
		turret.position.x = visual.position.x * 0.6
		if _glitch <= 0.0:
			visual.position.x = 0.0
			turret.position.x = 0.0
			visual.visible = not gone
			turret.visible = not gone
			if gone:
				visible = false
	if gone:
		return
	if _tinted:
		_update_tint(delta)
	if net_mode == NetMode.PUPPET:
		return # the host times it
	life_left -= delta
	if life_left <= 0.0:
		life_left = 0.0
		vanish("time")


func apply_hit(damage: int, attacker: Node, _from := Vector3.INF, _zone := "") -> void:
	if not alive or gone or invulnerable:
		return
	if net_mode == NetMode.PUPPET:
		return # the host keeps its HP
	taken += maxi(damage, 0)
	hp = maxi(start_hp - taken, 1)
	hp_changed.emit(hp, data.max_hp)
	if taken >= HOLO_HP:
		vanish("shot")


## Holograms take no healing (Pulse skips them too).
func heal(_amount: int, _healer: Node = null) -> int:
	return 0


## Holographic remaining HP (of HOLO_HP).
func holo_hp() -> int:
	return maxi(HOLO_HP - taken, 0)


## The hologram ends: shatters into a holographic glitch, then is gone. `why` is time, shot,
## emp, owner (the Mirage died) or net (the host dropped it).
func vanish(why: String) -> void:
	if gone:
		return
	gone = true
	gone_why = why
	alive = false
	intent.clear()
	_volley_left = 0
	clear_status()
	remove_from_group("tanks")
	for z in armor_zones:
		z.collision_layer = 0
	collision_layer = 0
	collision_mask = LAYER_WORLD
	if _scan != null:
		_scan.visible = false
	if _engine != null:
		_engine.stop()
	for c in get_children():
		if c is BotController:
			c.set_physics_process(false)
	glitch(SHATTER)
	if is_inside_tree():
		shatter_fx(self)
		var t := get_tree().create_timer(SHATTER + 0.6, false)
		t.timeout.connect(func() -> void:
			if is_instance_valid(self):
				queue_free())
	if source != null and is_instance_valid(source) and source.kit != null:
		source.kit.holo_gone(self)


## Flicker for `secs` (materialize, shatter; the real Mirage gets one too when it deploys, so
## all three look the same for that moment).
func glitch(secs: float) -> void:
	_glitch = secs
	_glitch_len = maxf(secs, 0.01)


## The flicker on any tank (the real Mirage at deploy): a HoloFlicker child does it.
static func flicker_tank(t: Tank, secs: float) -> void:
	var f := HoloFlicker.new()
	f.target = t
	f.left = secs
	t.add_child(f)


# ---------------------------------------------------------------- own-team look

## Blue-tinted copies of the tank's own materials (no shaders), swapped in once.
func _apply_tint(on: bool) -> void:
	if _plain_mats.size() != _visual_meshes.size():
		_plain_mats.clear()
		for mi in _visual_meshes:
			_plain_mats.append(mi.material_override)
	for i in _visual_meshes.size():
		var m: Material = _plain_mats[i]
		_visual_meshes[i].material_override = _tint_copy(m) if on else m


func _tint_copy(m: Material) -> Material:
	if m == null or not (m is StandardMaterial3D):
		return m
	if _tint_copies.has(m):
		return _tint_copies[m]
	var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
	if c.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		c.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	var a := c.albedo_color
	c.albedo_color = Color(lerpf(a.r, TINT.r, 0.22), lerpf(a.g, TINT.g, 0.22), lerpf(a.b, TINT.b, 0.22), 0.9)
	if not c.emission_enabled:
		c.emission_enabled = true
		c.emission = TINT
		c.emission_energy_multiplier = 0.22
	_tint_copies[m] = c
	return c


func _build_scan() -> void:
	var bm := BoxMesh.new()
	var s := data.hull_size
	bm.size = Vector3(s.x + 0.3, 0.06, s.z + 0.3)
	_scan = MeshInstance3D.new()
	_scan.mesh = bm
	_scan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(TINT.r, TINT.g, TINT.b, 0.45)
	_scan.material_override = mat
	_scan.name = "HoloScan"
	add_child(_scan)
	_apply_tint(true)


## Scanline bar sweeping up the hull every 1.6 s, and a short blink now and then.
func _update_tint(delta: float) -> void:
	var top := GROUND_CLEARANCE + data.hull_size.y + data.turret_size.y + 0.2
	var k := fmod(_fx_t, 1.6) / 1.6
	if _scan != null:
		_scan.position = Vector3(0, 0.1 + k * top, 0)
		_scan.visible = k < 0.8
	_blink -= delta
	if _blink <= -_rng.randf_range(1.1, 2.0):
		_blink = 0.07
	var a := 0.5 if _blink > 0.0 else 0.9
	for c in _tint_copies.values():
		var m := c as StandardMaterial3D
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			m.albedo_color.a = a


# ---------------------------------------------------------------- effects

## Holo-materialize: a scan pillar and ring in Mirage blue, a soft flash.
static func materialize_fx(t: Tank) -> void:
	if not t.is_inside_tree():
		return
	var parent := t.get_parent()
	var c := t.get_center()
	Effects.flash(parent, c, Color(0.35, 0.75, 1.0, 0.6), 5.0, 0.35)
	_slices(t, 4, 0.35)
	Sfx.play_at(parent, Sfx.GHOST_CLOAK, c, -2.0, 1.35, 14.0, 150.0)


## The holographic glitch when a hologram goes: cyan pixel cubes thrown off the hull, flat
## glitch slices that jump sideways, a cold flash and a crackle. No wreck, no explosion.
static func shatter_fx(t: Tank) -> void:
	if not t.is_inside_tree():
		return
	var parent := t.get_parent()
	var c := t.get_center()
	Effects.flash(parent, c + Vector3(0, 0.3, 0), Color(0.4, 0.8, 1.0, 0.7), 6.0, 0.3)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 48
	p.lifetime = 0.7
	p.explosiveness = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var s := t.data.hull_size
	p.emission_box_extents = Vector3(s.x * 0.5, s.y * 0.8, s.z * 0.5)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, 1.5, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	p.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.5, 0.85, 1.0)
	p.material_override = mat
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(0.8, 0.95, 1.0, 1.0), Color(0.3, 0.7, 1.0, 0.8), Color(0.2, 0.5, 1.0, 0.0)])
	p.color_ramp = g
	parent.add_child(p)
	p.global_position = c
	p.emitting = true
	p.finished.connect(p.queue_free)
	_slices(t, 6, 0.4)
	Sfx.play_at(parent, Sfx.GHOST_DECLOAK, c, 1.0, 1.5, 14.0, 160.0)
	Sfx.play_at(parent, Sfx.SHOCK_ZAP, c, -6.0, 1.6, 10.0, 120.0)


## Flat glowing slices through the tank that blink and jump sideways (the glitch look).
static func _slices(t: Tank, n: int, life: float) -> void:
	var parent := t.get_parent()
	var s := t.data.hull_size
	var top := GROUND_CLEARANCE + s.y + t.data.turret_size.y
	var b := t.global_basis
	for i in n:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(s.x * randf_range(0.7, 1.15), randf_range(0.05, 0.16), s.z * randf_range(0.6, 1.1))
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(0.4, 0.8, 1.0, 0.6)
		mi.material_override = mat
		parent.add_child(mi)
		var y := randf_range(0.2, top)
		mi.global_transform = Transform3D(b.orthonormalized(), t.global_position + b.y * y)
		var tw := mi.create_tween()
		tw.tween_interval(randf_range(0.0, life * 0.4))
		tw.tween_property(mi, "global_position", mi.global_position + b.x * randf_range(-0.8, 0.8), 0.06)
		tw.tween_property(mat, "albedo_color:a", 0.0, life * 0.6)
		tw.tween_callback(mi.queue_free)


## Flickers a real tank's hull and turret for a moment (the Mirage as it deploys).
class HoloFlicker extends Node:
	var target: Tank
	var left := 0.45
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		_rng.randomize()
		name = "HoloFlicker"

	func _process(delta: float) -> void:
		left -= delta
		if target == null or not is_instance_valid(target):
			queue_free()
			return
		var on := left <= 0.0 or _rng.randf() < 0.6
		target.visual.visible = on
		target.turret.visible = on
		target.visual.position.x = 0.0 if left <= 0.0 else _rng.randf_range(-0.3, 0.3)
		target.turret.position.x = target.visual.position.x * 0.6
		if left <= 0.0:
			queue_free()
