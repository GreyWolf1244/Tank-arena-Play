class_name ParadoxAfterimage
extends MirageHologram
## Paradox's "Temporal residue" (Daniel's doc, 2026-12-15): when Rewind triggers, Paradox leaves
## an afterimage of itself on the spot it jumped from. It absorbs damage for 3 s, then explodes
## for 500.
##
## It is a MirageHologram underneath (a real Tank in the "tanks" group), so everything that
## already knows holograms treats it right: bots, HAMR-9 locks, drones, missiles and players can
## target and hit it; it never scores, captures the zone, counts for the MVP or gives kill credit;
## hits on it charge nobody; match resets clear it; online it rides in Net's "ho" list (kind 1).
## What is its own (Hark's picks):
##  - it stands still where Paradox was, frozen in its pose (turret and gun included) and never
##    fires; no bot drives it
##  - it absorbs every hit for its whole life: no HP pool, nothing shoots it down early (a
##    Lockdown pierce round goes through it like through a hologram, but it stays). Its plate
##    shows Paradox's HP when it left minus what it has soaked (never below 1), so hits read
##  - everyone sees it as a translucent purple-cyan ghost of the tank with a slow pulse; in its
##    last 0.8 s it flickers faster and a cyan core swells (the warning)
##  - after LIFE s it explodes: BLAST_DAMAGE to enemy tanks (and enemy holograms) within
##    BLAST_FULL m of their hull, falling to BLAST_EDGE x at BLAST_RADIUS m, nothing past it; walls
##    don't block it. Credited to the Paradox (kills too), and it still goes off if the Paradox
##    has died meanwhile
##  - an enemy Relentless's EMP dispels it on the spot with no blast (like Mirage holograms)

const LIFE := 3.0 ## Daniel's doc
const BLAST_DAMAGE := 500 ## Daniel's doc
const BLAST_FULL := 3.0 ## Hark's pick: full damage within this of a hull (0 = touching)
const BLAST_RADIUS := 7.0 ## Hark's pick
const BLAST_EDGE := 0.35 ## Hark's pick: share of the damage at BLAST_RADIUS
const WARN := 0.8 ## s before the blast: fast flicker + swelling core
const GHOST := Color(0.62, 0.42, 1.0)
const NET_KIND := 1 ## Net "ho" list: 0 Mirage hologram, 1 Paradox afterimage

var absorbed := 0 ## damage soaked (tests)
static var total_absorbed := 0 ## every afterimage's soak since start (bot_sim stats)
var blasted := false
var blast_hits: Array = [] ## [tank, damage] the blast dealt (tests)
var _ghost_mats: Array = []
var _orig: Array = []
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _t := 0.0
var _pose_turret := Vector3.ZERO
var _pose_gun := Vector3.ZERO
var _anchor := Transform3D.IDENTITY


## An afterimage of `src` at `xform` (where it just was), frozen in src's pose.
static func make_from(src: Tank, xform: Transform3D) -> ParadoxAfterimage:
	var a := ParadoxAfterimage.new()
	a.source = src
	a.side = 0.0
	a.data = src.data
	a.team = src.team
	a.number_index = src.number_index
	a.username = src.username
	a.respawn_delay = 0.0
	a.fake_shots = true
	a.name = "Afterimage %s" % src.name
	a.transform = xform
	a.start_hp = maxi(src.hp, 1)
	a.life_left = LIFE
	a._pose_turret = src.turret.rotation # frozen as it was (src may jump before this is added)
	a._pose_gun = src.gun.rotation
	return a


func _setup_look() -> void:
	turret.rotation = _pose_turret
	gun.rotation = _pose_gun
	current_speed = 0.0
	lat_speed = 0.0
	# Pinned where it was left: it never moves, so it collides with nothing itself (other tanks
	# still bump into it) and never pushes or gets pushed by its own Paradox (a rewind of a few
	# metres leaves the two overlapping, which shoved one of them into the ground).
	collision_mask = 0
	_anchor = global_transform
	if source != null and is_instance_valid(source):
		add_collision_exception_with(source)
		source.add_collision_exception_with(self)
	intent.clear()
	if _engine != null:
		_engine.stop()
		_engine.queue_free()
		_engine = null
	_build_ghost()
	glitch(0.25)
	if is_inside_tree():
		Effects.flash(get_parent(), get_center(), Color(GHOST.r, GHOST.g, GHOST.b, 0.7), 6.0, 0.35)


func _physics_process(delta: float) -> void:
	intent.clear() # it never drives or fires
	current_speed = 0.0
	lat_speed = 0.0
	super(delta)
	if net_mode != NetMode.PUPPET:
		global_transform = _anchor
		velocity = Vector3.ZERO
	if gone:
		return
	_t += delta
	var warn := clampf(1.0 - life_left / WARN, 0.0, 1.0) if life_left < WARN else 0.0
	var pulse := 0.5 + 0.5 * sin(_t * (5.0 + warn * 30.0))
	var a := lerpf(0.36, 0.6, pulse)
	if warn > 0.0 and fmod(_t * 18.0, 1.0) < 0.3:
		a *= 0.4
	for m in _ghost_mats:
		(m as StandardMaterial3D).albedo_color.a = a
	if _core != null:
		var s := 0.4 + warn * 2.6 + pulse * 0.15
		_core.scale = Vector3.ONE * s
		_core_mat.albedo_color.a = 0.25 + warn * 0.55


## Absorbs every hit (no HP pool); the plate drops so the hits read.
func apply_hit(damage: int, _attacker: Node, _from := Vector3.INF, _zone := "") -> void:
	if not alive or gone:
		return
	if net_mode == NetMode.PUPPET:
		return # the host keeps its plate
	absorbed += maxi(damage, 0)
	total_absorbed += maxi(damage, 0)
	taken += maxi(damage, 0)
	hp = maxi(start_hp - taken, 1)
	hp_changed.emit(hp, data.max_hp)


## time: explode; emp / net / reset: fade out; shot (a pierce round): stays.
func vanish(why: String) -> void:
	if gone:
		return
	if why == "shot":
		return
	if why == "time":
		_blast()
	super(why)


## Online client: the host's list dropped it (the blast comes as its own fx).
func _blast() -> void:
	if blasted or net_mode == NetMode.PUPPET:
		return
	blasted = true
	var at := get_center()
	var parent := get_parent()
	PowerPlayFx.paradox_blast(parent, at, BLAST_RADIUS)
	var credit: Node = source if (source != null and is_instance_valid(source)) else null
	for n in get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == null or t == self or not t.alive or t.team == team:
			continue
		var dmg := damage_at(StickyMine.distance_to_tank(t, at))
		if dmg <= 0:
			continue
		if AbilityKit.titan_splash_block(t, at, credit if credit != null else self, dmg, "blast", "residue"):
			continue
		blast_hits.append([t, dmg])
		t.apply_hit(dmg, credit if credit != null else self)
		Events.shell_hit.emit({
			"shooter": credit if credit != null else self, "target": t, "zone": "blast", "position": t.get_center(),
			"result": ArmorMath.Result.PENETRATION, "damage": dmg, "effective": 0.0, "angle": 0.0,
			"overmatch": false, "source": "residue",
		})


## Blast damage `d` m from a hull (0 inside).
static func damage_at(d: float) -> int:
	if d <= BLAST_FULL:
		return BLAST_DAMAGE
	if d > BLAST_RADIUS:
		return 0
	return int(round(BLAST_DAMAGE * lerpf(1.0, BLAST_EDGE, (d - BLAST_FULL) / (BLAST_RADIUS - BLAST_FULL))))


func heal(_amount: int, _healer: Node = null) -> int:
	return 0


# ---------------------------------------------------------------- the ghost look

## Translucent purple copies of the tank's own materials (no shaders), for every viewer, and a
## soft additive core in the middle that swells before the blast.
func _build_ghost() -> void:
	var copies := {}
	for mi in _visual_meshes:
		var m: Material = mi.material_override
		_orig.append(m)
		if m == null or not (m is StandardMaterial3D):
			continue
		if not copies.has(m):
			var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			c.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
			c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var a := c.albedo_color
			var lum := (a.r + a.g + a.b) / 3.0
			c.albedo_color = Color(GHOST.r * (0.6 + lum * 0.5), GHOST.g * (0.6 + lum * 0.5), minf(GHOST.b * (0.65 + lum * 0.45), 1.0), 0.6)
			c.albedo_texture = null
			c.emission_enabled = false
			c.normal_enabled = false
			copies[m] = c
			_ghost_mats.append(c)
		mi.material_override = copies[m]
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	_core.mesh = sm
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mat.albedo_color = Color(0.35, 0.9, 1.0, 0.25)
	_core.material_override = _core_mat
	_core.name = "ResidueCore"
	add_child(_core)
	_core.position = Vector3(0, GROUND_CLEARANCE + data.hull_size.y * 0.6, 0)
