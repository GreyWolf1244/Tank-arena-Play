class_name Burn
extends Node3D
## Burn I (Vehement's Overcharge, Daniel's doc 2026-12-07): the burning tank loses 5% of its
## max HP every second for 5 s (25% in all), credited to the tank that set it alight.
## It doesn't stack: catching fire again while burning just restarts the 5 s (Hark's call).
## Lives as a child of the burning tank: orange flames licking off the hull and turret roof,
## dark smoke trailing behind, a flickering orange light. No shaders: CPUParticles3D quads
## with BILLBOARD_ENABLED + keep_scale (never BILLBOARD_PARTICLES on Compatibility).
## Ends early when the tank dies.

const RATE := 0.05 ## share of max HP per second
const DURATION := 5.0
const NODE_NAME := "Burn"

## All burn damage dealt this session (bot_sim prints it).
static var total_damage := 0

var target: Tank
var attacker: Node
var left := DURATION
var rate := RATE ## share of max HP per second (Burn I 5%, Burn II 7%)
var duration := DURATION
var net_visual := false ## online client: flames only, the host deals the damage and ends it
var dealt := 0 ## HP this burn has taken off so far
var _acc := 0.0
var _flames: CPUParticles3D
var _embers: CPUParticles3D
var _smoke: CPUParticles3D
var _light: OmniLight3D
var _t := 0.0
var _ending := false

static var _flame_mat: StandardMaterial3D
static var _flame_tex: GradientTexture2D


## Sets `t` on fire (or restarts its burn). Returns the Burn.
## Burn II (Demolisher's Burning sensation, Daniel's doc 2026-12-17): 7% of max HP per second
## for 3 s; pass p_rate / p_duration / p_label. A tank already burning keeps the hotter rate and
## the longer time left (Hark's pick).
static func apply(t: Tank, by: Node, p_rate := RATE, p_duration := DURATION, p_label := "BURN") -> Burn:
	if t == null or not t.alive:
		return null
	var b := t.get_node_or_null(NODE_NAME) as Burn
	if b != null and not b._ending:
		b.rate = maxf(b.rate, p_rate)
		b.left = maxf(b.left, p_duration)
		b.attacker = by
		if p_label != "BURN":
			Effects.floating_text(t.get_parent(), t.get_center() + Vector3(0, 1.8, 0), p_label, Color(1.0, 0.35, 0.1), 100)
		return b
	if b != null:
		b.name = "BurnOld"
	b = Burn.new()
	b.name = NODE_NAME
	b.target = t
	b.attacker = by
	b.rate = p_rate
	b.duration = p_duration
	b.left = p_duration
	t.add_child(b)
	Effects.floating_text(t.get_parent(), t.get_center() + Vector3(0, 1.8, 0), p_label, Color(1.0, 0.55, 0.15) if p_label == "BURN" else Color(1.0, 0.35, 0.1), 90)
	return b


static func is_burning(t: Node) -> bool:
	var b := t.get_node_or_null(NODE_NAME) as Burn
	return b != null and not b._ending


func _ready() -> void:
	var s := target.data.hull_size
	var ts := target.data.turret_size
	position = Vector3(0, Tank.GROUND_CLEARANCE + s.y, 0)
	_flames = _particles(64, 0.8, _flame_material(), Vector3(s.x * 0.36, 0.2, s.z * 0.4))
	_flames.initial_velocity_min = 1.8
	_flames.initial_velocity_max = 3.6
	_flames.gravity = Vector3(0, 5.0, 0)
	_flames.scale_amount_min = 1.3
	_flames.scale_amount_max = 2.3
	var fc := Curve.new()
	fc.add_point(Vector2(0, 0.5))
	fc.add_point(Vector2(0.25, 1.0))
	fc.add_point(Vector2(1, 0.2))
	_flames.scale_amount_curve = fc
	var fg := Gradient.new()
	fg.offsets = PackedFloat32Array([0.0, 0.2, 0.6, 1.0])
	fg.colors = PackedColorArray([Color(1.0, 0.92, 0.5, 1.0), Color(1.0, 0.58, 0.1, 1.0), Color(0.92, 0.24, 0.04, 0.8), Color(0.35, 0.07, 0.02, 0.0)])
	_flames.color_ramp = fg
	add_child(_flames)
	# A second patch of flame on the turret roof, so the fire reads from every side.
	_embers = _particles(36, 0.9, _flame_material(), Vector3(ts.x * 0.32, 0.15, ts.z * 0.34))
	_embers.position = Vector3(0, ts.y, target.data.turret_offset_z)
	_embers.initial_velocity_min = 1.0
	_embers.initial_velocity_max = 2.6
	_embers.gravity = Vector3(0, 4.0, 0)
	_embers.scale_amount_min = 1.0
	_embers.scale_amount_max = 1.8
	_embers.scale_amount_curve = fc
	_embers.color_ramp = fg
	add_child(_embers)
	_smoke = _particles(40, 2.6, PowerPlayFx.smoke_material(), Vector3(s.x * 0.25, 0.2, s.z * 0.25))
	_smoke.position = Vector3(0, ts.y + 0.4, target.data.turret_offset_z * 0.5)
	_smoke.initial_velocity_min = 2.0
	_smoke.initial_velocity_max = 3.5
	_smoke.gravity = Vector3(0.4, 1.6, 0)
	_smoke.scale_amount_min = 1.8
	_smoke.scale_amount_max = 2.8
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.6))
	_smoke.scale_amount_curve = sc
	var sg := Gradient.new()
	sg.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	sg.colors = PackedColorArray([Color(0.3, 0.2, 0.15, 0.0), Color(0.1, 0.095, 0.09, 0.85), Color(0.22, 0.21, 0.21, 0.0)])
	_smoke.color_ramp = sg
	add_child(_smoke)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.5, 0.15)
	_light.light_energy = 2.5
	_light.omni_range = 7.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.0, 0)
	add_child(_light)


func _particles(amount: int, life: float, mat: Material, box: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3.UP
	p.spread = 20.0
	p.damping_min = 0.5
	p.damping_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	p.mesh = q
	p.material_override = mat
	p.emitting = true
	return p


static func _flame_material() -> StandardMaterial3D:
	if _flame_mat == null:
		_flame_tex = GradientTexture2D.new()
		_flame_tex.fill = GradientTexture2D.FILL_RADIAL
		_flame_tex.fill_from = Vector2(0.5, 0.5)
		_flame_tex.fill_to = Vector2(1.0, 0.5)
		_flame_tex.width = 64
		_flame_tex.height = 64
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
		_flame_tex.gradient = g
		_flame_mat = StandardMaterial3D.new()
		_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Plain alpha (not additive) so the fire still reads over the pale concrete.
		_flame_mat.albedo_texture = _flame_tex
		_flame_mat.vertex_color_use_as_albedo = true
		_flame_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_flame_mat.billboard_keep_scale = true
		_flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flame_mat


func _physics_process(delta: float) -> void:
	if _ending:
		return
	_t += delta
	if target == null or not is_instance_valid(target) or not target.alive:
		_end()
		return
	if net_visual:
		if _light != null:
			_light.light_energy = 2.2 + 0.9 * sin(_t * 23.0) * sin(_t * 7.0)
		return
	var step := minf(delta, left)
	left -= delta
	_acc += target.data.max_hp * rate * step
	if _acc >= 1.0:
		var d := int(_acc)
		_acc -= d
		var before := target.hp
		target.apply_hit(d, attacker if is_instance_valid(attacker) else null)
		var got := before - target.hp
		dealt += got
		Burn.total_damage += got
	if _light != null:
		_light.light_energy = 2.2 + 0.9 * sin(_t * 23.0) * sin(_t * 7.0)
	if left <= 0.0:
		_end()


## Stop emitting and let the last flames and smoke drift off before freeing.
func _end() -> void:
	_ending = true
	for p in [_flames, _embers, _smoke]:
		if p != null:
			p.emitting = false
	if _light != null:
		_light.visible = false
	get_tree().create_timer(2.5).timeout.connect(queue_free)
