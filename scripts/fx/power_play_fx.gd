class_name PowerPlayFx
extends RefCounted
## What everyone sees when a tank fires its Power Play (Daniel, 2026-12-05):
##  - every tank: a bright ground shockwave in the tank's own colour, a light pillar off the
##    turret and a ring of sparks
##  - Duo: a salvo of signal flares that climb into the sky trailing smoke, calling the
##    Skyguard in
##  - Vehement: the usual ring, pillar and sparks in orange as the mine leaves the gun; the
##    mine's own blast (mine_blast) is a fireball, a ground shock ring at the blast radius,
##    sparks, and dark smoke that hangs for a moment
##  - Pulse: the pillar and sparks in green as the canisters rise; the ground ring waits for the
##    slam (heal_pulse): a bright green ring that races out to the heal radius, a softer second
##    ring and a ground glow disc, plus green motes thrown up
##  - Relentless: EMP Heaven (emp_blast): a blue-white shockwave ring racing out to the EMP
##    radius with a white ring inside it, a pale expanding dome, a ground glow, a crackle of
##    electric arcs round the tank and a big flash
## No shaders: unshaded/additive StandardMaterial3D and CPUParticles3D, all short-lived.

const COLORS := {
	"strongarm": Color(1.0, 0.5, 0.12),
	"wasp": Color(1.0, 0.85, 0.2),
	"hamr-9": Color(1.0, 0.22, 0.18),
	"commander": Color(1.0, 0.62, 0.15),
	"ripoff": Color(1.0, 0.42, 0.1),
	"demolisher": Color(1.0, 0.32, 0.12),
	"duo": Color(0.3, 0.62, 1.0),
	"pulse": Color(0.25, 1.0, 0.45),
	"vehement": Color(1.0, 0.45, 0.08),
	"enforcer": Color(0.3, 0.6, 1.0),
	"ghost": Color(0.6, 0.3, 1.0),
	"relentless_tank": Color(0.4, 0.72, 1.0),
	"mirage": Color(0.3, 0.75, 1.0),
	"lockdown": Color(1.0, 0.32, 0.2),
	"scatter": Color(1.0, 0.72, 0.12),
	"paradox": Color(0.55, 0.38, 1.0),
	"titan": Color(0.35, 0.9, 1.0),
	"mimic": Color(0.38, 1.0, 0.06),
	"ram": Color(1.0, 0.68, 0.14),
}

static var _ring_mesh: TorusMesh
static var _pillar_mesh: CylinderMesh
static var _flare_mesh: SphereMesh
static var _smoke_tex: GradientTexture2D
static var _smoke_mat: StandardMaterial3D
static var _spark_mat: StandardMaterial3D


static func activate(tank: Tank, id: String) -> void:
	if tank == null or not tank.is_inside_tree():
		return
	if Net.is_host():
		Net.power_play(tank, id)
	var parent := tank.get_parent()
	var col: Color = COLORS.get(id, Color(1, 0.8, 0.4))
	if id == "mimic" and tank.kit != null:
		# Adaptability: everything in the colour of the class it adapted to.
		var mc: String = tank.kit.mm_class if tank.kit.mm_class != "" else tank.kit.mm_next
		col = MimicModel.CLASS_COLORS.get(mc, col)
	var base := tank.global_position + Vector3(0, 0.15, 0)
	if id == "pulse":
		# The ring goes out with the heal, when the canisters slam down (heal_pulse).
		Sfx.play_at(parent, Sfx.CANISTER_RISE, tank.turret.global_position, -2.0, 0.8, 14.0, 160.0)
	else:
		_ring(parent, base, col, 14.0, 0.7)
		_ring(parent, base + Vector3(0, 0.1, 0), col.lerp(Color.WHITE, 0.6), 7.0, 0.4)
	_pillar(parent, tank.get_center() + Vector3(0, 1.0, 0), col)
	_sparks(parent, tank.get_center() + Vector3(0, 0.8, 0), col)
	if id == "duo":
		flares(tank)
	if id == "titan":
		titan_walls(tank)
	if id == "mimic":
		mimic_adapt(tank, col)
	if id == "ram":
		ram_thrust(tank)


## Mimic's Adaptability: as the armour panels flip over (~0.3 s in), a burst of class-coloured
## light off each panel and a second tight ring, so everyone can read which class it copied.
static func mimic_adapt(tank: Tank, col: Color) -> void:
	var parent := tank.get_parent()
	var later := func() -> void:
		if not is_instance_valid(tank) or not tank.is_inside_tree() or not tank.alive:
			return
		for e in tank.get_meta("mimic_panels", []):
			if is_instance_valid(e.node): # (untyped first: freed nodes)
				Effects.flash(parent, (e.node as Node3D).global_position, Color(col, 0.8), 1.6, 0.25)
		_ring(parent, tank.global_position + Vector3(0, 0.3, 0), col.lerp(Color.WHITE, 0.3), 5.5, 0.5)
		_sparks(parent, tank.get_center() + Vector3(0, 0.4, 0), col)
	tank.get_tree().create_timer(0.3, false).timeout.connect(later)


## Ram's Coming through: the rear thrusters light with a cyan burst out of each nozzle and a
## shock ring kicked back off the tail (the steady flare and exhaust trail live on the model,
## RamModel.set_boost).
static func ram_thrust(tank: Tank) -> void:
	var parent := tank.get_parent()
	var cyan := Color(0.35, 0.95, 1.0)
	for p in RamModel.nozzles(tank):
		var at: Vector3 = p
		Effects.flash(parent, at, Color(cyan, 0.85), 2.6, 0.3)
		Effects.flash(parent, at + tank.global_basis.z * 1.2, Color(1.0, 0.75, 0.3, 0.6), 1.8, 0.35)
	var tail := tank.global_position + tank.global_basis.z * (tank.data.hull_size.z * 0.5 + 0.6) + Vector3(0, 0.2, 0)
	_ring(parent, tail, cyan, 6.0, 0.45)


## Ram's Explosive contact: a small purple ENERGY blast at the contact point, a flash, sparks
## and a sharp bang (everyone sees it: the host sends it as fx "ram_blast").
static func ram_blast(parent: Node, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if Net.is_host():
		Net.fx("ram_blast", null, at, AbilityKit.RAM_BLAST_SIZE)
	ExplosionFx.spawn(parent, at, AbilityKit.RAM_BLAST_SIZE, ExplosionFx.ENERGY)
	Effects.flash(parent, at, Color(1.0, 0.8, 0.45, 0.9), 4.0, 0.25)
	_sparks(parent, at, COLORS["ram"])
	Sfx.play_at(parent, Sfx.MINE_BLAST, at, 3.0, 1.25, 22.0, 300.0)
	Events.explosion.emit(at, 0.45)


## Titan's Hold the Line: a dust burst where each wall slams out (once they are out, ~0.6 s in),
## a white-cyan flash down each slab, and a slow pale ring marking the cover radius for allies.
static func titan_walls(tank: Tank) -> void:
	var parent := tank.get_parent()
	var base := tank.global_position + Vector3(0, 0.2, 0)
	var slow := func() -> void:
		if not is_instance_valid(tank) or not tank.is_inside_tree():
			return
		for c in TitanModel.wall_centers(tank):
			var at: Vector3 = c
			Effects.flash(parent, Vector3(at.x, tank.global_position.y + 0.4, at.z), Color(0.75, 0.7, 0.62, 0.55), 4.0, 0.5)
			Effects.flash(parent, at, Color(0.55, 0.95, 1.0, 0.7), 3.0, 0.3)
		Sfx.play_at(parent, Sfx.MINE_STICK, tank.get_center(), 1.0 if tank.is_player else -2.0, 0.5, 18.0, 200.0)
		_ring(parent, base, Color(0.55, 0.95, 1.0), AbilityKit.HOLD_ALLY_RADIUS, 1.4)
	tank.get_tree().create_timer(0.6, false).timeout.connect(slow)


static func _add_mat(c: Color, a := 1.0, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, a)
	return m


## A flat glowing ring that races out along the ground and fades.
static func _ring(parent: Node, pos: Vector3, col: Color, radius: float, life: float) -> void:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.93
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 48
		_ring_mesh.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _add_mat(col, 0.9, false) # plain alpha keeps the team colour strong on pale ground
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(1.0, 0.25, 1.0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.25, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## A tall column of light off the turret that thins out.
static func _pillar(parent: Node, pos: Vector3, col: Color) -> void:
	if _pillar_mesh == null:
		_pillar_mesh = CylinderMesh.new()
		_pillar_mesh.top_radius = 0.2
		_pillar_mesh.bottom_radius = 1.0
		_pillar_mesh.height = 1.0
		_pillar_mesh.radial_segments = 12
		_pillar_mesh.rings = 1
		_pillar_mesh.cap_top = false
		_pillar_mesh.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = _pillar_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _add_mat(col.lerp(Color.WHITE, 0.25), 0.6, false)
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 6.0, 0)
	mi.scale = Vector3(1.6, 12.0, 1.6)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(0.15, 16.0, 0.15), 0.55).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tw.chain().tween_callback(mi.queue_free)


## A one-shot burst of glowing sparks thrown out and up.
static func _sparks(parent: Node, pos: Vector3, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 36
	p.lifetime = 0.9
	p.explosiveness = 0.95
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 15.0
	p.gravity = Vector3(0, -14, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.25
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var mat := _add_mat(col.lerp(Color.WHITE, 0.35))
	mat.vertex_color_use_as_albedo = true
	p.material_override = mat
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = g
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


# ---------------------------------------------------------------- Pulse: healing pulse

static var _disc_mesh: CylinderMesh


static func heal_pulse(tank: Tank, radius: float) -> void:
	if tank == null or not tank.is_inside_tree():
		return
	if Net.is_host():
		Net.fx("heal", tank, tank.global_position, radius)
	var parent := tank.get_parent()
	var col: Color = COLORS["pulse"]
	var base := tank.global_position + Vector3(0, 0.2, 0)
	_ring(parent, base, col, radius, 0.9)
	_ring(parent, base + Vector3(0, 0.08, 0), col.lerp(Color.WHITE, 0.55), radius * 0.62, 0.7)
	_ring(parent, base + Vector3(0, 0.04, 0), col, radius * 0.35, 0.5)
	# A faint glow disc on the ground that grows with the rings.
	if _disc_mesh == null:
		_disc_mesh = CylinderMesh.new()
		_disc_mesh.top_radius = 1.0
		_disc_mesh.bottom_radius = 1.0
		_disc_mesh.height = 0.02
		_disc_mesh.radial_segments = 40
		_disc_mesh.rings = 1
	var disc := MeshInstance3D.new()
	disc.mesh = _disc_mesh
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dm := _add_mat(col, 0.16)
	disc.material_override = dm
	parent.add_child(disc)
	disc.global_position = base
	disc.scale = Vector3(1.5, 1.0, 1.5)
	var tw := disc.create_tween().set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(radius, 1.0, radius), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(dm, "albedo_color:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(disc.queue_free)
	_sparks(parent, tank.turret.global_transform * Vector3(0, 1.0, 1.1), col)
	Effects.flash(parent, tank.turret.global_transform * Vector3(0, 1.0, 1.1), Color(0.5, 1.0, 0.6, 0.7), 2.2, 0.3)
	Sfx.play_at(parent, Sfx.HEAL_PULSE, base, 2.0, 0.85, 22.0, 220.0)


# ---------------------------------------------------------------- Relentless: EMP Heaven

static var _dome_mesh: SphereMesh


## `dome` off for the team intro's freeze-frame finale, where a hanging dome hides the tank.
static func emp_blast(tank: Tank, radius: float, dome_on := true) -> void:
	if tank == null or not tank.is_inside_tree():
		return
	if Net.is_host():
		Net.fx("emp", tank, tank.global_position, radius)
	var parent := tank.get_parent()
	var col: Color = COLORS["relentless_tank"]
	var white := Color(0.85, 0.94, 1.0)
	var base := tank.global_position + Vector3(0, 0.25, 0)
	_ring(parent, base, col, radius, 0.75)
	_ring(parent, base + Vector3(0, 0.12, 0), white, radius * 0.9, 0.62)
	_ring(parent, base + Vector3(0, 1.6, 0), col.lerp(white, 0.4), radius * 0.7, 0.5)
	_ring(parent, base + Vector3(0, 0.06, 0), col, radius * 0.4, 0.4)
	# A pale dome that swells out to the radius (additive, very low alpha) and a ground glow.
	if _dome_mesh == null:
		_dome_mesh = SphereMesh.new()
		_dome_mesh.radius = 1.0
		_dome_mesh.height = 1.0 # a half-height sphere reads as a dome sitting on the ground
		_dome_mesh.radial_segments = 32
		_dome_mesh.rings = 12
	var dome := MeshInstance3D.new()
	dome.visible = dome_on
	dome.mesh = _dome_mesh
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dmat := _add_mat(col.lerp(white, 0.3), 0.22)
	dome.material_override = dmat
	parent.add_child(dome)
	dome.global_position = base
	dome.scale = Vector3.ONE * 2.0
	var tw := dome.create_tween().set_parallel(true)
	tw.tween_property(dome, "scale", Vector3(radius, radius * 0.7, radius), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(dmat, "albedo_color:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(dome.queue_free)
	if _disc_mesh == null:
		_disc_mesh = CylinderMesh.new()
		_disc_mesh.top_radius = 1.0
		_disc_mesh.bottom_radius = 1.0
		_disc_mesh.height = 0.02
		_disc_mesh.radial_segments = 40
		_disc_mesh.rings = 1
	var disc := MeshInstance3D.new()
	disc.mesh = _disc_mesh
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := _add_mat(col, 0.2)
	disc.material_override = gm
	parent.add_child(disc)
	disc.global_position = base
	disc.scale = Vector3(2.0, 1.0, 2.0)
	var tw2 := disc.create_tween().set_parallel(true)
	tw2.tween_property(disc, "scale", Vector3(radius, 1.0, radius), 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw2.tween_property(gm, "albedo_color:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw2.chain().tween_callback(disc.queue_free)
	# Arcs crackling round the tank for a moment.
	var s := tank.data.hull_size
	var arcs := ElectricArcs.new()
	arcs.boxes = [AABB(Vector3(-s.x * 1.4, 0.3, -s.z * 0.9), Vector3(s.x * 2.8, 4.5, s.z * 1.8))]
	arcs.bolts = 9
	arcs.segments = 9
	arcs.width = 0.09
	arcs.jitter = 0.3
	arcs.light_energy = 4.0
	arcs.life = 0.75
	tank.add_child(arcs)
	_sparks(parent, tank.get_center() + Vector3(0, 1.4, 0), white)
	Effects.flash(parent, tank.get_center() + Vector3(0, 1.2, 0), Color(0.6, 0.85, 1.0), 9.0, 0.4)
	Effects.flash(parent, tank.get_center() + Vector3(0, 1.2, 0), Color(1, 1, 1), 4.0, 0.18)
	Sfx.play_at(parent, Sfx.EMP_BLAST, tank.get_center(), 4.0 if tank.is_player else 2.0, 1.0, 30.0, 320.0)


# ---------------------------------------------------------------- Scatter: explosive ammo blast

## A pellet that would have ricocheted goes off: a small orange fireball, a spray of sparks and a
## sharp crack (Explosive ammo). Small on purpose: "minor AOE damage".
static func scatter_blast(parent: Node, at: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if Net.is_host():
		Net.fx("scatter_blast", null, at, radius)
	ExplosionFx.spawn(parent, at, clampf(radius * 0.12, 0.25, 0.45))
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.amount = 14
	sp.lifetime = 0.35
	sp.explosiveness = 1.0
	sp.local_coords = false
	sp.direction = Vector3.UP
	sp.spread = 180.0
	sp.initial_velocity_min = 6.0
	sp.initial_velocity_max = 14.0
	sp.gravity = Vector3(0, -14.0, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	sp.mesh = sm
	if _spark_mat == null:
		_spark_mat = _add_mat(Color(1.0, 0.8, 0.4))
	sp.material_override = _spark_mat
	parent.add_child(sp)
	sp.global_position = at
	sp.emitting = true
	sp.finished.connect(sp.queue_free)
	Sfx.play_at(parent, Sfx.EXPLOSION, at, -4.0, randf_range(1.5, 1.75), 12.0, 160.0)
	Events.explosion.emit(at, 0.12)


# ---------------------------------------------------------------- Vehement: sticky mine blast

static func mine_blast(parent: Node, at: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if Net.is_host():
		Net.fx("mine", null, at, radius)
	var col: Color = COLORS["vehement"]
	ExplosionFx.spawn(parent, at, 1.0)
	var ground := Vector3(at.x, at.y - 0.4, at.z)
	_ring(parent, ground + Vector3(0, 0.15, 0), col, radius, 0.55)
	_ring(parent, ground + Vector3(0, 0.25, 0), col.lerp(Color.WHITE, 0.6), radius * 0.55, 0.35)
	_sparks(parent, at, col)
	Sfx.play_at(parent, Sfx.MINE_BLAST, at, 6.0, 0.95, 30.0, 420.0)
	Sfx.play_at(parent, Sfx.EXPLOSION, at, 4.0, 0.8, 26.0, 360.0)
	Events.explosion.emit(at, 0.85)


# ---------------------------------------------------------------- Duo: signal flares

static func flares(tank: Tank) -> void:
	var parent := tank.get_parent()
	var back := tank.global_basis.z.normalized()
	var right := tank.global_basis.x.normalized()
	var top := tank.turret.global_position + Vector3(0, 1.3, 0)
	for i in 8:
		var f := Flare.new()
		var side := float(i % 2) * 2.0 - 1.0
		var fan := (float(i / 2) - 1.5) * 0.28
		var dir := (Vector3.UP * 1.7 + back * (0.55 + fan * 0.5) + right * side * (0.45 + absf(fan))).normalized()
		f.velocity = dir * randf_range(24.0, 30.0)
		f.delay = i * 0.07
		parent.add_child(f)
		f.global_position = top + right * side * 0.6
	# Flare pops: the missile-launch whoosh pitched up, twice.
	Sfx.play_at(parent, Sfx.MISSILE_LAUNCH, top, -2.0, 1.7, 20.0, 220.0)
	Sfx.play_at(parent, Sfx.MISSILE_LAUNCH, top, -5.0, 2.1, 20.0, 220.0)


static func smoke_material() -> StandardMaterial3D:
	if _smoke_mat == null:
		_smoke_tex = GradientTexture2D.new()
		_smoke_tex.fill = GradientTexture2D.FILL_RADIAL
		_smoke_tex.fill_from = Vector2(0.5, 0.5)
		_smoke_tex.fill_to = Vector2(1.0, 0.5)
		_smoke_tex.width = 64
		_smoke_tex.height = 64
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
		_smoke_tex.gradient = g
		_smoke_mat = StandardMaterial3D.new()
		_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_mat.albedo_texture = _smoke_tex
		_smoke_mat.vertex_color_use_as_albedo = true
		# BILLBOARD_ENABLED + keep_scale (not BILLBOARD_PARTICLES): particle billboards rebuild
		# the basis and show unused particles as black discs on the Compatibility renderer.
		_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_smoke_mat.billboard_keep_scale = true
		_smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _smoke_mat


class Flare extends Node3D:
	## One signal flare: a hot white-red ball that climbs, arcs over and burns out, leaving
	## a lingering white smoke trail (one CPUParticles3D, so one draw call for the trail).
	const BURN := 3.2
	var velocity := Vector3.ZERO
	var delay := 0.0
	var _t := 0.0
	var _ball: MeshInstance3D
	var _glow: MeshInstance3D
	var _trail: CPUParticles3D
	var _done := false

	func _ready() -> void:
		var core := SphereMesh.new()
		core.radius = 0.5
		core.height = 1.0
		core.radial_segments = 8
		core.rings = 4
		_ball = MeshInstance3D.new()
		_ball.mesh = core
		_ball.scale = Vector3.ONE * 0.6
		var core_mat := StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.albedo_color = Color(1.0, 0.97, 0.9)
		_ball.material_override = core_mat
		_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ball)
		_glow = MeshInstance3D.new()
		_glow.mesh = core
		_glow.scale = Vector3.ONE * 1.6
		var glow_mat := StandardMaterial3D.new()
		glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_mat.albedo_color = Color(1.0, 0.62, 0.35, 0.7)
		glow_mat.no_depth_test = false
		_glow.material_override = glow_mat
		_glow.sorting_offset = -1.0
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_glow)
		_trail = CPUParticles3D.new()
		_trail.local_coords = false
		_trail.amount = 110
		_trail.lifetime = 4.0
		_trail.direction = Vector3.UP
		_trail.spread = 180.0
		_trail.initial_velocity_min = 0.2
		_trail.initial_velocity_max = 0.8
		_trail.gravity = Vector3(0.6, 0.5, 0)
		_trail.damping_min = 0.5
		_trail.damping_max = 1.0
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		_trail.mesh = q
		_trail.material_override = PowerPlayFx.smoke_material()
		_trail.scale_amount_min = 1.3
		_trail.scale_amount_max = 1.8
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.6))
		sc.add_point(Vector2(0.3, 2.2))
		sc.add_point(Vector2(1, 4.0))
		_trail.scale_amount_curve = sc
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.1, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1.0, 0.7, 0.55, 0.95), Color(0.97, 0.97, 0.97, 0.9), Color(0.92, 0.92, 0.94, 0.55), Color(0.85, 0.85, 0.88, 0.0)])
		_trail.color_ramp = g
		_trail.emitting = false
		add_child(_trail)
		visible = false

	func _process(delta: float) -> void:
		if delay > 0.0:
			delay -= delta
			if delay <= 0.0:
				visible = true
				_trail.emitting = true
			return
		_t += delta
		if not _done:
			velocity += Vector3(0, -7.0, 0) * delta
			velocity *= 1.0 - 0.35 * delta
			global_position += velocity * delta
			var flick := 0.85 + 0.3 * sin(_t * 47.0) * sin(_t * 13.0)
			_glow.scale = Vector3.ONE * 1.6 * flick
			if _t > BURN:
				_done = true
				_trail.emitting = false
				_ball.visible = false
				_glow.visible = false
		elif _t > BURN + _trail.lifetime + 0.2:
			queue_free()


# ---------------------------------------------------------------- Paradox: Rewind

const PARADOX_CYAN := Color(0.3, 0.92, 1.0)
const PARADOX_PURPLE := Color(0.58, 0.36, 1.0)


## A see-through copy of tank `t` as it looks now (turret and gun pose included), placed at
## `xform`: every merged visual mesh again with one additive material in `col`. For the timestamp
## ghost and the rewind trail. Returns the node (added to `parent`) and its material in meta "mat".
static func ghost_copy(parent: Node, t: Tank, xform: Transform3D, col: Color, alpha: float) -> Node3D:
	var root := Node3D.new()
	root.name = "ParadoxGhost"
	var mat := _add_mat(col, alpha, false) # plain alpha: additive copies stacked up to white
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	var inv := t.global_transform.affine_inverse()
	for mi in t._visual_meshes:
		if not is_instance_valid(mi) or not mi.is_visible_in_tree():
			continue
		var c := MeshInstance3D.new()
		c.mesh = mi.mesh
		c.material_override = mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.transform = inv * mi.global_transform
		root.add_child(c)
	parent.add_child(root)
	root.global_transform = xform
	root.set_meta("mat", mat)
	return root


## The timestamp going down: a cyan clock ring snaps out on the ground, a soft flash and a tick.
static func paradox_stamp(t: Tank) -> void:
	if t == null or not t.is_inside_tree():
		return
	var parent := t.get_parent()
	_ring(parent, t.global_position + Vector3(0, 0.2, 0), PARADOX_CYAN, 9.0, 0.6)
	Effects.flash(parent, t.get_center() + Vector3(0, 0.6, 0), Color(PARADOX_CYAN.r, PARADOX_CYAN.g, PARADOX_CYAN.b, 0.6), 4.0, 0.3)
	Sfx.play_at(parent, Sfx.CLAMP_LATCH, t.get_center(), -4.0 if not t.is_player else 0.0, 1.6, 12.0, 120.0)
	Sfx.play_at(parent, Sfx.PARADOX_REWIND, t.get_center(), -10.0, 2.2, 10.0, 90.0)


## The rewind itself (everyone sees it): a trail of purple-to-cyan ghost copies strung from where
## Paradox was (`from`) back to the timestamp (`to`), fading from the old end first, a flash and a
## ring at both ends, and the rewind sound (a reversed whoosh with a tape-rewind warble).
static func paradox_rewind(t: Tank, from: Transform3D, to: Transform3D) -> void:
	if t == null or not t.is_inside_tree():
		return
	var parent := t.get_parent()
	var n := 6
	for i in n:
		var k := float(i) / float(n - 1)
		var xf := from.interpolate_with(to, k)
		var col := PARADOX_PURPLE.lerp(PARADOX_CYAN, k)
		var g := ghost_copy(parent, t, xf, col, lerpf(0.34, 0.2, k))
		var mat: StandardMaterial3D = g.get_meta("mat")
		var tw := g.create_tween()
		tw.tween_interval(0.05 + k * 0.25)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
		tw.tween_callback(g.queue_free)
	for e: Array in [[from.origin, PARADOX_PURPLE], [to.origin, PARADOX_CYAN]]:
		var at: Vector3 = e[0]
		var col: Color = e[1]
		Effects.flash(parent, at + Vector3(0, 1.4, 0), Color(col.r, col.g, col.b, 0.6), 5.0, 0.3)
		_ring(parent, at + Vector3(0, 0.2, 0), col, 10.0, 0.55)
	_sparks(parent, to.origin + Vector3(0, 1.4, 0), PARADOX_CYAN)
	Sfx.play_at(parent, Sfx.PARADOX_REWIND, to.origin, 3.0 if t.is_player else 1.0, 1.0, 20.0, 240.0)
	Sfx.play_at(parent, Sfx.GHOST_DECLOAK, from.origin, -3.0, 0.7, 14.0, 160.0)


## Temporal residue going off: the afterimage folds in on itself for a blink, then a purple-cyan
## burst, two ground rings out to the blast radius, sparks and a heavy whump.
static func paradox_blast(parent: Node, at: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if Net.is_host():
		Net.fx("paradox_blast", null, at, radius)
	Effects.flash(parent, at, Color(PARADOX_PURPLE.r, PARADOX_PURPLE.g, PARADOX_PURPLE.b, 0.85), radius * 1.3, 0.45)
	Effects.flash(parent, at, Color(0.85, 0.97, 1.0), radius * 0.6, 0.18)
	ExplosionFx.spawn(parent, at, clampf(radius * 0.14, 0.6, 1.1))
	var ground := Vector3(at.x, at.y - 1.0, at.z)
	_ring(parent, ground + Vector3(0, 0.15, 0), PARADOX_PURPLE, radius, 0.55)
	_ring(parent, ground + Vector3(0, 0.25, 0), PARADOX_CYAN, radius * 0.6, 0.4)
	_sparks(parent, at, PARADOX_CYAN)
	_sparks(parent, at, PARADOX_PURPLE)
	# A bright shell that bursts out to the radius and fades.
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 10
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _add_mat(PARADOX_PURPLE.lerp(PARADOX_CYAN, 0.35), 0.6)
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * 0.5
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	Sfx.play_at(parent, Sfx.EMP_BLAST, at, 3.0, 1.35, 26.0, 320.0)
	Sfx.play_at(parent, Sfx.EXPLOSION, at, 4.0, 0.75, 26.0, 360.0)
	Events.explosion.emit(at, 0.8)


## The owner's own marker at the timestamp (only the Paradox's driver sees it): a faint cyan
## ghost of the tank as it was, a slowly turning clock ring on the ground with 12 ticks and a
## thin light beam. It flickers in the last 2 s before the timestamp runs out.
class TimestampMarker extends Node3D:
	var left := 10.0
	var _mat: StandardMaterial3D
	var _ring: Node3D
	var _t := 0.0

	static func make(t: Tank, life: float) -> TimestampMarker:
		var mk := TimestampMarker.new()
		mk.name = "TimestampMarker"
		mk.left = life
		t.get_parent().add_child(mk)
		mk.global_transform = Transform3D(Basis.IDENTITY, t.global_position)
		var g := PowerPlayFx.ghost_copy(mk, t, t.global_transform, PowerPlayFx.PARADOX_CYAN, 0.22)
		mk._mat = g.get_meta("mat")
		mk._ring = Node3D.new()
		mk.add_child(mk._ring)
		var rm := PowerPlayFx._add_mat(PowerPlayFx.PARADOX_CYAN, 0.55)
		var tor := TorusMesh.new()
		tor.inner_radius = 3.6
		tor.outer_radius = 3.75
		tor.rings = 48
		tor.ring_segments = 4
		var r := MeshInstance3D.new()
		r.mesh = tor
		r.material_override = rm
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.scale = Vector3(1, 0.2, 1)
		mk._ring.add_child(r)
		mk._ring.position = Vector3(0, 0.15, 0)
		for i in 12:
			var a := TAU * i / 12.0
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, 0.04, 0.5 if i % 3 == 0 else 0.3)
			b.mesh = bm
			b.material_override = rm
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b.position = Vector3(sin(a) * 3.3, 0.0, cos(a) * 3.3)
			b.rotation.y = a
			mk._ring.add_child(b)
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.12
		cm.height = 9.0
		cm.radial_segments = 8
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		beam.mesh = cm
		beam.material_override = PowerPlayFx._add_mat(PowerPlayFx.PARADOX_CYAN, 0.3)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(0, 4.5, 0)
		mk.add_child(beam)
		return mk

	func _process(delta: float) -> void:
		_t += delta
		left -= delta
		if _ring != null:
			_ring.rotation.y = -_t * 0.6
		var a := 0.22
		if left < 2.0 and fmod(_t * 6.0, 1.0) < 0.4:
			a = 0.07
		if _mat != null:
			_mat.albedo_color.a = a
		if left <= -0.5:
			queue_free()
