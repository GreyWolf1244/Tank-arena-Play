class_name StadiumMap
extends Arena
## Map #1, "Tank Arena" (id "stadium"): the 340 m GSL stadium field from Daniel's reference
## (files/uploads/image-7e90e5851151.webp): two 7 m skyway overpasses with tunnels, the raised
## centre hub with the star pad (Zone Control), red 01 / blue 02 team decks, watchtowers,
## hangar tunnels, side terraces, sniper decks and docks. The layout is point-symmetric.

const ZONE_RADIUS := 14.0 ## the star pad at the centre (on the raised hub since 2026-12-24)
const HOME_Z := 146.0 ## spawn line distance from the centre
const FLANK_X := 96.0 ## lateral lanes bots use to flank

# The layout is point-symmetric: everything on the blue half (+Z) is built in "blue frame"
# coordinates and rotated 180 degrees about the centre for red. See _build_half. The two
# skyways are built whole (each runs end to end), at x = +-SKY_X.
const SKY_X := 46.0
const SKY_HALF := Vector2(11.0, 34.0) ## x, z half extents of the deck
const SKY_TOP := 7.0 ## deck height
const SKY_UNDER := 6.0 ## tunnel clearance (a Titan with its walls up is ~4.6 m)
const SKY_TUNNEL_HALF := 11.0 ## tunnel half width (along Z); crates take 2 m each side
const SKY_BALC := Vector2(7.0, 14.0) ## balcony hub: depth toward the centre, half length
const SKY_RAMP_W := 16.0
# Old names some scripts still read (team intro, mode art): the raised deck height.
const DECK_UNDER := SKY_UNDER
const DECK_TOP := SKY_TOP
# Team deck (01 red / 02 blue).
const TEAM_DECK_C := Vector3(47, 0, 112)
const TEAM_DECK_HALF := Vector2(21.0, 14.0)
const DECK_TOP_H := 5.0
const TOWER_C := Vector3(-62, 0, 134)
# Hangar block with a tunnel through it on the far flank (see _bridge).
const BRIDGE_HALF := Vector2(11.0, 15.0)
const BRIDGE_H := 7.0
const TUNNEL_HALF_W := 9.0
const TUNNEL_H := 6.0
const HANGAR_C := Vector3(-112, 0, 100)
# Raised terraces along the side walls, in each team's half.
const TERRACE_W := 16.0
const TERRACE_Z := Vector2(48.0, 150.0)
const TERRACE_H := 3.0
# Long sniper deck down one side (each team builds the one on its right).
const DECK_C := Vector3(112, 0, 0)
const DECK_HALF := Vector2(9.0, 26.0)
const DECK_H := 4.0
# Loading docks: [centre, half extents, way down from the ramp's top edge] in blue frame.
const DOCKS := [[Vector3(-76, 0, 62), Vector2(10.0, 7.0), Vector3(0, 0, -1)], [Vector3(130, 0, 102), Vector2(9.0, 7.0), Vector3(0, 0, -1)]]
const DOCK_H := 2.5
# Raised centre hub (Daniel, 2026-12-24): the star pad / capture zone on a 3.5 m platform,
# a stair ramp up each of its four sides, crate cover on its corners (outside the zone).
const HUB_HALF := 18.0
const HUB_H := 3.5
const HUB_RAMP_W := 14.0

func _init() -> void:
	map_id = "stadium"
	display_name = "Tank Arena"
	field_size = 340.0
	zone_radius = ZONE_RADIUS
	zone_height = HUB_H
	home_z = HOME_Z


func layout_steps() -> Array:
	return [[_build_plaza, "BUILDING ARENA"], [_build_hub, "BUILDING ARENA"],
		[_build_half.bind(1.0), "BUILDING BLUE BASE"], [_build_half.bind(-1.0), "BUILDING RED BASE"]]


## The raised centre hub: a 36 x 36 m platform 3.5 m up with the star pad (the Zone Control
## zone, r 14) painted on top, a 14 m stair ramp down each side (blue end, red end and toward
## each skyway's balcony), team panels with stars on the faces, rails on the edge stubs and
## crate stacks on the four corners (cover that stays outside the zone).
func _build_hub() -> void:
	var h := HUB_H
	var hh := HUB_HALF
	_platform(Vector3.ZERO, Vector2(hh, hh), h, CONCRETE * 0.9, WHITE)
	var yellow := Color(0.9, 0.72, 0.15)
	var rl := _ramp_len(h)
	var hw := HUB_RAMP_W * 0.5
	for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var col := WHITE if d.z == 0.0 else team_color_at(d.z)
		_ramp(d * hh, d, HUB_RAMP_W, rl, h, col)
		var along := Vector3(absf(d.z), 0, absf(d.x))
		for s2: float in [1.0, -1.0]:
			# Rails along the edge either side of the ramp, short of the corner crates.
			_rail(d * (hh - 0.3) + along * s2 * (hw + 0.6) + Vector3(0, h, 0), d * (hh - 0.3) + along * s2 * (hh - 5.5) + Vector3(0, h, 0), col)
			# Face panel in the team colour (white on the skyway sides) with a star, and hazard trim.
			var face := d * (hh + 0.05) + along * s2 * (hw + 5.5) + Vector3(0, h * 0.5, 0)
			_visual_box(face, along * 7.0 + d.abs() * 0.08 + Vector3(0, h * 0.62, 0), _paint(col if d.z != 0.0 else CONCRETE * 0.7))
			if d.z != 0.0:
				_star_decal(face + d * 0.06, d, 1.9)
		_visual_box(d * (hh + 0.04) + Vector3(0, h - 0.15, 0), along * (hh * 2.0) + d.abs() * 0.06 + Vector3(0, 0.22, 0), _paint(yellow))
	for cx: float in [1.0, -1.0]:
		for cz: float in [1.0, -1.0]:
			_cover(Vector3(cx * (hh - 3.2), h, cz * (hh - 3.2)), Vector3(3.2, 2.4, 3.2), "crates")


## Both skyways (built whole: each one runs from the red end to the blue end).
func _build_plaza() -> void:
	for sx: float in [1.0, -1.0]:
		_skyway(sx)


## One skyway at x = sx * SKY_X: two solid embankments with the tunnel between them, a roof
## slab over the tunnel, a balcony hub on pillars toward the centre, rails with designed drop
## gaps, and a long stair ramp down at each end (blue at +Z, red at -Z).
func _skyway(sx: float) -> void:
	var x0 := sx * SKY_X
	var hx := SKY_HALF.x
	var hz := SKY_HALF.y
	var th := SKY_TUNNEL_HALF
	var top := SKY_TOP
	var under := SKY_UNDER
	var yellow := Color(0.9, 0.72, 0.15)
	var lamp := MeshUtil.material(Color(1.0, 0.9, 0.66), 1.2, 0.4, 0.0)
	for sz: float in [1.0, -1.0]:
		var col := BLUE if sz > 0.0 else RED
		# Embankment: solid from the tunnel wall out to the ramp end.
		var zc := sz * (th + hz) * 0.5
		var size := Vector3(hx * 2.0, top, hz - th)
		var body := _solid(Vector3(x0, 0, zc), size)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size - Vector3(0, 0.02, 0)
		mi.mesh = bm
		mi.material_override = _concrete(CONCRETE * 0.86)
		body.add_child(mi)
		_band(body, Vector3(0, -top * 0.5, 0), size, top * 0.5, top * 0.62, col)
		_band(body, Vector3(0, -top * 0.5, 0), size, 0.0, 0.45, yellow)
		var tp := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size.x, size.z)
		tp.mesh = pm
		tp.material_override = _ground_top(Vector3(x0, 0, zc), Vector2(hx, size.z * 0.5))
		tp.position = Vector3(0, top * 0.5 + 0.01, 0)
		body.add_child(tp)
		# Star panels on the long faces, team colour, like the reference's painted blocks.
		for fx: float in [1.0, -1.0]:
			var face := Vector3(x0 + fx * (hx + 0.05), 3.2, sz * (th + (hz - th) * 0.55))
			_visual_box(face, Vector3(0.08, 3.0, 9.0), _paint(col))
			_star_decal(face + Vector3(fx * 0.06, 0, 0), Vector3(fx, 0, 0), 2.4)
		# Tunnel walls: lamps along the inside faces, hazard band at the mouths.
		for k in 4:
			var lx := x0 - hx + 3.0 + k * (hx * 2.0 - 6.0) / 3.0
			_visual_box(Vector3(lx, 4.6, sz * (th - 0.03)), Vector3(2.4, 0.28, 0.06), lamp)
		for fx: float in [1.0, -1.0]:
			_visual_box(Vector3(x0 + fx * (hx + 0.04), under * 0.5, sz * (th + 0.6)), Vector3(0.08, under, 1.2), _paint(yellow))
		# Crates inside the tunnel, against the walls (18 m stays clear for a Titan's walls).
		_cover(Vector3(x0 - sx * 5.0, 0, sz * (th - 1.05)), Vector3(4.0, 2.6, 2.0), "crates")
		_cover(Vector3(x0 + sx * 6.5, 0, sz * (th - 1.05)), Vector3(3.0, 1.6, 2.0), "crates")
		# Ramp at this end, and short rails either side of it on the end edge.
		_ramp(Vector3(x0, 0, sz * hz), Vector3(0, 0, sz), SKY_RAMP_W, _ramp_len(top), top, col)
		for fx: float in [1.0, -1.0]:
			_rail(Vector3(x0 + fx * (SKY_RAMP_W * 0.5 + 0.2), top, sz * (hz - 0.3)), Vector3(x0 + fx * (hx - 0.3), top, sz * (hz - 0.3)), col)
		# Outer edge rail with a drop gap; inner edge rail from the balcony to the end.
		var xo := x0 + sx * (hx - 0.3)
		_rail(Vector3(xo, top, sz * (th + 0.5)), Vector3(xo, top, sz * 16.0), col)
		_rail(Vector3(xo, top, sz * 24.0), Vector3(xo, top, sz * (hz - 0.3)), col)
		var xi := x0 - sx * (hx - 0.3)
		_rail(Vector3(xi, top, sz * SKY_BALC.y), Vector3(xi, top, sz * (hz - 0.3)), col)
	# Roof slab over the tunnel; its top joins the two embankments.
	var roof := Vector3(hx * 2.0, top - under, th * 2.0)
	var deck := _slab(Vector3(x0, under, 0), roof, Vector2(hx, th))
	deck.name = "SkywayDeck"
	_visual_box(Vector3(x0, under - 0.02, 0), Vector3(hx * 2.0, 0.04, th * 2.0), _strap_mat)
	for k in 4:
		var lz := -th + 2.5 + k * (th * 2.0 - 5.0) / 3.0
		_visual_box(Vector3(x0, under - 0.06, lz), Vector3(hx * 1.4, 0.06, 0.5), lamp)
	for fx: float in [1.0, -1.0]:
		_visual_box(Vector3(x0 + fx * (hx + 0.05), under + 0.5, 0), Vector3(0.1, 0.7, th * 2.0 + 0.2), _paint(WHITE))
	# Outer edge rail over the tunnel (the outer mouth has no balcony).
	var xo2 := x0 + sx * (hx - 0.3)
	_rail(Vector3(xo2, top, -th - 0.5), Vector3(xo2, top, th + 0.5), WHITE)
	# Balcony hub toward the centre, on two pillars, over the inner tunnel mouth.
	var bx := x0 - sx * (hx + SKY_BALC.x * 0.5)
	var bsize := Vector3(SKY_BALC.x, top - under, SKY_BALC.y * 2.0)
	_slab(Vector3(bx, under, 0), bsize, Vector2(SKY_BALC.x * 0.5, SKY_BALC.y))
	var xe := x0 - sx * (hx + SKY_BALC.x)
	for sz2: float in [1.0, -1.0]:
		_pillar(Vector3(xe + sx * 1.0, 0, sz2 * (SKY_BALC.y - 1.0)), Vector3(1.6, under, 1.6), yellow)
		var c2 := team_color_at(sz2)
		# Inner edge: rails with a drop gap in the middle (down onto the star plaza).
		_rail(Vector3(xe + sx * 0.3, top, sz2 * 4.0), Vector3(xe + sx * 0.3, top, sz2 * (SKY_BALC.y - 0.3)), c2)
		# Balcony ends.
		_rail(Vector3(xe + sx * 0.3, top, sz2 * (SKY_BALC.y - 0.3)), Vector3(x0 - sx * hx, top, sz2 * (SKY_BALC.y - 0.3)), c2)
		_visual_box(Vector3(bx, under + 0.45, sz2 * (SKY_BALC.y + 0.05)), Vector3(SKY_BALC.x, 0.5, 0.08), _paint(c2))
	_visual_box(Vector3(xe - sx * 0.05, under + 0.45, 0), Vector3(0.08, 0.5, SKY_BALC.y * 2.0), _paint(WHITE))
	for k in 3:
		_visual_box(Vector3(bx, under - 0.04, -8.0 + k * 8.0), Vector3(1.6, 0.06, 0.5), lamp)


## One team's half, in blue-frame coordinates (+Z toward this team's base).
func _build_half(t: float) -> void:
	var col := BLUE if t > 0.0 else RED
	_team_deck(t, col)
	_watchtower(_tw(TOWER_C, t), t, col)
	_bridge(_tw(HANGAR_C, t), t)
	# Long side deck for snipers, ramps at both ends and a parapet on the inner edge.
	var dc := _tw(DECK_C, t)
	_platform(dc, DECK_HALF, DECK_H, CONCRETE * 0.9, WHITE)
	for sz: float in [1.0, -1.0]:
		_ramp(_tw(DECK_C + Vector3(0, 0, sz * DECK_HALF.y), t), Vector3(0, 0, sz * t), 12.0, _ramp_len(DECK_H), DECK_H, team_color_at(sz * t))
		_barrier(_tw(Vector3(DECK_C.x - DECK_HALF.x + 0.9, DECK_H, sz * 10.0), t), Vector3(1.2, 1.1, 9.0))
		_rail(_tw(Vector3(DECK_C.x + DECK_HALF.x - 0.3, DECK_H, sz * 4.0), t), _tw(Vector3(DECK_C.x + DECK_HALF.x - 0.3, DECK_H, sz * (DECK_HALF.y - 0.3)), t), WHITE)
	for sx: float in [1.0, -1.0]:
		_terrace(t, sx, col)
	# Loading docks: low platforms (a third deck height) with one ramp each, for side fights.
	for d in DOCKS:
		var dcen: Vector3 = d[0]
		var dh: Vector2 = d[1]
		var ddir: Vector3 = d[2]
		_platform(_tw(dcen, t), dh, DOCK_H, CONCRETE * 0.86, col)
		var dtop := dcen + Vector3(ddir.x * dh.x, 0, ddir.z * dh.y)
		_ramp(_tw(dtop, t), _tw(ddir, t), 9.0, _ramp_len(DOCK_H), DOCK_H, col)
		var far := dcen - Vector3(ddir.x * (dh.x - 0.3), 0, ddir.z * (dh.y - 0.3))
		var across := Vector3(absf(ddir.z) * (dh.x - 0.3), 0, absf(ddir.x) * (dh.y - 0.3))
		_rail(_tw(far - across + Vector3(0, DOCK_H, 0), t), _tw(far + across + Vector3(0, DOCK_H, 0), t), col)
		_cover(_tw(dcen - Vector3(ddir.x * (dh.x - 2.5), -DOCK_H, ddir.z * (dh.y - 2.5)) + across * 0.55, t), Vector3(3, 2.0, 3), "crates")

	var cover: Array = [
		# containers (team yards)
		[Vector3(86, 0, 110), Vector3(5, 5.2, 12), "containers"],
		[Vector3(84, 0, 146), Vector3(12, 2.6, 5), "containers"],
		[Vector3(-70, 0, 158), Vector3(12, 5.2, 5), "containers"],
		[Vector3(-86, 0, 132), Vector3(5, 5.2, 12), "containers"],
		[Vector3(-151, 0, 96), Vector3(5, 5.2, 12), "containers"],
		[Vector3(124, 0, 128), Vector3(12, 5.2, 5), "containers"],
		[Vector3(166.5, TERRACE_H, 118), Vector3(5, 5.2, 12), "containers"],
		[Vector3(-166.5, TERRACE_H, 92), Vector3(5, 5.2, 12), "containers"],
		[Vector3(-140, 0, 56), Vector3(12, 2.6, 5), "containers"],
		[Vector3(64, DECK_TOP_H, 108), Vector3(5, 2.6, 10), "containers"],
		[Vector3(88, 0, 24), Vector3(12, 5.2, 5), "containers"],
		[Vector3(84, 0, 52), Vector3(12, 2.6, 5), "containers"],
		[Vector3(128, 0, 30), Vector3(5, 5.2, 12), "containers"],
		[Vector3(-88, 0, 20), Vector3(5, 5.2, 12), "containers"],
		[Vector3(-128, 0, 70), Vector3(4, 3, 4), "crates"],
		[Vector3(66, 0, 70), Vector3(4, 3, 4), "crates"],
		[Vector3(22, 0, -14), Vector3(3, 2, 3), "crates"],
		[Vector3(86, 0, 92), Vector3(12, 5.2, 5), "containers"],
		[Vector3(140, 0, 66), Vector3(5, 5.2, 12), "containers"],
		[Vector3(64, 0, -18), Vector3(4, 3, 4), "crates"],
		[Vector3(-50, 0, 90), Vector3(4, 3, 4), "crates"],
		[Vector3(108, 0, 150), Vector3(4, 3, 4), "crates"],
		[Vector3(-32, 0, 124), Vector3(8, 1.3, 1.2), "barrier"],
		[Vector3(-120, 0, 8), Vector3(10, 1.3, 2), "barrier"],
		[Vector3(36, 0, 46), Vector3(6, 1.3, 1.2), "barrier"],
		[Vector3(80, 0, 8), Vector3(5, 5.2, 12), "containers"],
		[Vector3(-150, 0, 28), Vector3(12, 5.2, 5), "containers"],
		# military crate stacks
		[Vector3(-22, 0, 62), Vector3(4, 3, 4), "crates"],
		[Vector3(76, 0, 60), Vector3(4, 3, 4), "crates"],
		[Vector3(-72, 0, 88), Vector3(4, 3, 4), "crates"],
		[Vector3(98, 0, 86), Vector3(4, 3, 4), "crates"],
		[Vector3(140, 0, 22), Vector3(4, 3, 4), "crates"],
		[Vector3(-132, 0, 32), Vector3(4, 3, 4), "crates"],
		[Vector3(-38, 0, 150), Vector3(4, 3, 4), "crates"],
		[Vector3(62, DECK_TOP_H, 119), Vector3(4, 2.6, 4), "crates"],
		[Vector3(52, SKY_TOP, 8), Vector3(4, 2.6, 4), "crates"],
		[Vector3(-54, SKY_TOP, 10), Vector3(4, 2.6, 4), "crates"],
		[Vector3(92, 0, -30), Vector3(4, 3, 4), "crates"],
		[Vector3(-96, 0, 156), Vector3(4, 3, 4), "crates"],
		[Vector3(158, TERRACE_H, 142), Vector3(4, 2.6, 4), "crates"],
		# small team barricades
		[Vector3(-20, 0, 52), Vector3(4, 1.4, 1.2), "barricade"],
		[Vector3(66, 0, 36), Vector3(4, 1.4, 1.2), "barricade"],
		[Vector3(-66, 0, 104), Vector3(1.2, 1.4, 4), "barricade"],
		[Vector3(112, 0, 102), Vector3(4, 1.4, 1.2), "barricade"],
		[Vector3(-100, 0, 4), Vector3(1.2, 1.4, 4), "barricade"],
		[Vector3(150, 0, 90), Vector3(4, 1.4, 1.2), "barricade"],
		# blast barriers and low walls
		[Vector3(-36, 0, 70), Vector3(2, 2.2, 10), "barrier"],
		[Vector3(78, 0, 78), Vector3(10, 2.2, 2), "barrier"],
		[Vector3(-96, 0, 76), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(132, 0, 48), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(28, 0, 74), Vector3(2, 2.2, 10), "barrier"],
		[Vector3(-24, 0, 24), Vector3(8, 1.3, 1.2), "barrier"],
		[Vector3(70, 0, -10), Vector3(2, 1.3, 8), "barrier"],
		[Vector3(104, 0, 132), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(-142, 0, 128), Vector3(2, 2.2, 8), "barrier"],
		[Vector3(-60, 0, 80), Vector3(6, 4.5, 6), "bunker"],
		[Vector3(150, 0, -12), Vector3(6, 4.5, 6), "bunker"],
	]
	for c in cover:
		_cover(_tw(c[0], t), c[1], c[2])
	for p in [[Vector3(-22, 0, 36), Vector2(4, 3), "pine"], [Vector3(-76, 0, 112), Vector2(7, 2.5), "oak"],
			[Vector3(72, 0, 136), Vector2(4, 4), "oak"], [Vector3(-140, 0, 150), Vector2(4, 4), "oak"],
			[Vector3(146, 0, 150), Vector2(4, 4), "pine"], [Vector3(-146, 0, 70), Vector2(4, 4), "oak"],
			[Vector3(92, 0, 42), Vector2(3.5, 3.5), "pine"], [Vector3(-44, 0, 114), Vector2(3, 3), "oak"],
			[Vector3(-72, 0, 22), Vector2(3, 3), "pine"], [Vector3(134, 0, -44), Vector2(3, 3), "pine"],
			[Vector3(60, 0, 158), Vector2(3, 3), "pine"], [Vector3(66, 0, -46), Vector2(4, 3), "pine"],
			[Vector3(-100, 0, 124), Vector2(3, 3), "pine"], [Vector3(112, 0, 76), Vector2(4, 3), "oak"], [Vector3(-70, 0, 34), Vector2(3, 3), "oak"], [Vector3(69, 0, 24), Vector2(7, 2.5), "oak"]]:
		_planter(_tw(p[0], t), p[1], p[2], col)
	for b: Vector3 in [Vector3(30, DECK_TOP_H, 122), Vector3(-48, 0, 152), Vector3(66, 0, 88), Vector3(-96, 0, 46), Vector3(100, 0, 140),
			Vector3(-130, 0, 140), Vector3(118, 0, 60), Vector3(-30, 0, 70)]:
		_barrels(_tw(b, t))
	# Rocky cliff under the deck's outer face, and boulders in the corners.
	for r: Vector3 in [Vector3(70.5, 0, 101), Vector3(70.5, 0, 107.5), Vector3(70.5, 0, 114), Vector3(70.5, 0, 120.5),
			Vector3(70.5, 0, 125), Vector3(164, 0, 164), Vector3(-164, 0, 164), Vector3(164, 0, 4)]:
		_rocks(_tw(r, t))


## The numbered team deck (01 red / 02 blue): a raised block with a star pad on top, guard
## rails, a wide stair ramp toward the skyway, one down to the spawn, a drop gap toward the
## centre lane, big numbers on its faces and a rocky cliff along its outer face.
func _team_deck(t: float, col: Color) -> void:
	var c := TEAM_DECK_C
	var hx := TEAM_DECK_HALF.x
	var hz := TEAM_DECK_HALF.y
	var h := DECK_TOP_H
	_platform(_tw(c, t), TEAM_DECK_HALF, h, CONCRETE * 0.92, col)
	var x0 := c.x - hx
	var x1 := c.x + hx
	var z0 := c.z - hz
	var z1 := c.z + hz
	var rx := SKY_X
	_ramp(_tw(Vector3(rx, 0, z0), t), _tw(Vector3(0, 0, -1), t), 16.0, _ramp_len(h), h, col)
	_ramp(_tw(Vector3(rx, 0, z1), t), _tw(Vector3(0, 0, 1), t), 14.0, _ramp_len(h), h, col)
	# Rails: front and back edges either side of the ramps, the sides (inner one has a gap).
	_rail(_tw(Vector3(x0 + 0.3, h, z0 + 0.3), t), _tw(Vector3(rx - 8.2, h, z0 + 0.3), t), col)
	_rail(_tw(Vector3(rx + 8.2, h, z0 + 0.3), t), _tw(Vector3(x1 - 0.3, h, z0 + 0.3), t), col)
	_rail(_tw(Vector3(x0 + 0.3, h, z1 - 0.3), t), _tw(Vector3(rx - 7.2, h, z1 - 0.3), t), col)
	_rail(_tw(Vector3(rx + 7.2, h, z1 - 0.3), t), _tw(Vector3(x1 - 0.3, h, z1 - 0.3), t), col)
	_rail(_tw(Vector3(x1 - 0.3, h, z0 + 0.3), t), _tw(Vector3(x1 - 0.3, h, z1 - 0.3), t), col)
	_rail(_tw(Vector3(x0 + 0.3, h, z0 + 0.3), t), _tw(Vector3(x0 + 0.3, h, c.z - 4.0), t), col)
	_rail(_tw(Vector3(x0 + 0.3, h, c.z + 4.0), t), _tw(Vector3(x0 + 0.3, h, z1 - 0.3), t), col)
	# Big painted numbers on the front and inner faces, team panels with stars, hazard trim.
	var num := "02" if t > 0.0 else "01"
	_painted_text(_tw(Vector3(x0 + 6.0, 2.6, z0 - 0.06), t), _tw(Vector3(0, 0, -1), t), num, 620)
	_painted_text(_tw(Vector3(x0 - 0.06, 2.6, z0 + 7.0), t), _tw(Vector3(-1, 0, 0), t), num, 620)
	_painted_text(_tw(Vector3(x1 + 0.06, 3.4, c.z - 6.0), t), _tw(Vector3(1, 0, 0), t), num, 520)
	_painted_text(_tw(Vector3(x1 - 8.0, 2.6, z1 + 0.06), t), _tw(Vector3(0, 0, 1), t), num, 520)
	_visual_box(_tw(Vector3(c.x, h - 0.2, z0 - 0.04), t), Vector3(hx * 2.0 + 0.1, 0.25, 0.06), _paint(Color(0.9, 0.72, 0.15)))
	var panel := _tw(Vector3(x1 - 6.0, 2.6, z0 - 0.06), t)
	_visual_box(panel, Vector3(8.0, 3.6, 0.08), _paint(col))
	_star_decal(panel + _tw(Vector3(0, 0, -0.06), t), _tw(Vector3(0, 0, -1), t), 3.0)
	var side_panel := _tw(Vector3(x0 - 0.05, 2.6, z1 - 7.0), t)
	_visual_box(side_panel, Vector3(0.08, 3.6, 8.0), _paint(col))
	_star_decal(side_panel + _tw(Vector3(-0.06, 0, 0), t), _tw(Vector3(-1, 0, 0), t), 3.0)


## The team's watchtower building: a concrete block with a glazed cabin on top, team panels
## with stars, a lit sign and an antenna. Solid cover, not drivable.
func _watchtower(pos: Vector3, t: float, col: Color) -> void:
	var base := Vector3(14, 10, 14)
	var body := _solid(pos, base)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = base
	mi.mesh = bm
	mi.material_override = _concrete(CONCRETE * 0.9)
	body.add_child(mi)
	_band(body, Vector3(0, -base.y * 0.5, 0), base, 0.0, 0.6, Color(0.9, 0.72, 0.15))
	_band(body, Vector3(0, -base.y * 0.5, 0), base, 7.4, 8.6, col)
	var glass := MeshUtil.material(Color(0.08, 0.14, 0.24), 0.0, 0.15, 0.6)
	var lamp := MeshUtil.material(Color(0.75, 0.88, 1.0) if t > 0.0 else Color(1.0, 0.8, 0.7), 0.9, 0.3, 0.0)
	for d: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var along := Vector3(absf(d.z), 0, absf(d.x))
		var face := pos + d * (base.x * 0.5 + 0.04)
		_visual_box(face + Vector3(0, 5.2, 0), along * 10.0 + d.abs() * 0.06 + Vector3(0, 1.2, 0), glass)
		_visual_box(face + Vector3(0, 2.6, 0) + along * 3.2, along * 4.0 + d.abs() * 0.08 + Vector3(0, 3.4, 0), _paint(col))
		_star_decal(face + Vector3(0, 2.6, 0) + along * 3.2 + d * 0.06, d, 2.6)
	# Cabin on top.
	var cab := Vector3(10, 4.0, 10)
	var ctop := pos + Vector3(0, base.y, 0)
	_visual_box(ctop + Vector3(0, 0.6, 0), Vector3(cab.x, 1.2, cab.z), _concrete(CONCRETE * 0.8))
	_visual_box(ctop + Vector3(0, 2.4, 0), Vector3(cab.x - 0.4, 2.4, cab.z - 0.4), glass)
	_visual_box(ctop + Vector3(0, 3.8, 0), Vector3(cab.x + 1.2, 0.5, cab.z + 1.2), _paint(col))
	_visual_box(ctop + Vector3(0, 4.15, 0), Vector3(cab.x + 1.4, 0.2, cab.z + 1.4), _steel_mat)
	for d2: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var along2 := Vector3(absf(d2.z), 0, absf(d2.x))
		_visual_box(ctop + d2 * (cab.x * 0.5 - 0.1) + Vector3(0, 1.5, 0), along2 * (cab.x - 0.6) + d2.abs() * 0.1 + Vector3(0, 0.12, 0), lamp)
	_visual_box(ctop + Vector3(2.5, 6.4, 2.5), Vector3(0.2, 5.0, 0.2), _steel_mat)
	_visual_box(ctop + Vector3(2.5, 8.9, 2.5), Vector3(0.5, 0.3, 0.5), MeshUtil.material(Color(1.0, 0.25, 0.2), 1.5, 0.4, 0.0))


## Raised terrace along a side wall (sx picks which wall in blue frame), ramp at the
## centre end, broken railing on the field edge so you can shoot (or drop) off it.
func _terrace(t: float, sx: float, col: Color) -> void:
	var c := Vector3(sx * (field_size * 0.5 - TERRACE_W * 0.5), 0, (TERRACE_Z.x + TERRACE_Z.y) * 0.5)
	var half := Vector2(TERRACE_W * 0.5, (TERRACE_Z.y - TERRACE_Z.x) * 0.5)
	_platform(_tw(c, t), half, TERRACE_H, CONCRETE * 0.88, col)
	_ramp(_tw(Vector3(c.x + sx * 1.0, 0, TERRACE_Z.x), t), Vector3(0, 0, -t), 12.0, _ramp_len(TERRACE_H), TERRACE_H, col)
	var ex := c.x - sx * (half.x - 0.3)
	var z := TERRACE_Z.x + 2.0
	while z + 10.0 <= TERRACE_Z.y - 1.0:
		_rail(_tw(Vector3(ex, TERRACE_H, z), t), _tw(Vector3(ex, TERRACE_H, z + 10.0), t), col)
		z += 16.0


## Hangar block running along Z with a tunnel through it along X (headroom and width for a
## Titan with its walls out), a long stair ramp at each end, rails on both long edges with a
## drop gap on the outer one, lamps and crates in the tunnel.
func _bridge(c: Vector3, sz: float) -> void:
	var half := BRIDGE_HALF
	var tun := TUNNEL_HALF_W
	var stripe := team_color_at(sz)
	var lamp := MeshUtil.material(Color(1.0, 0.9, 0.66), 1.2, 0.4, 0.0)
	# Two solid walls either side of the tunnel, and the roof slab over it.
	for side: float in [-1.0, 1.0]:
		var wz := c.z + side * (tun + (half.y - tun) * 0.5)
		var wsize := Vector3(half.x * 2.0, BRIDGE_H, half.y - tun)
		var body := _solid(Vector3(c.x, 0, wz), wsize)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = wsize
		mi.mesh = bm
		mi.material_override = _concrete(CONCRETE * 0.9)
		body.add_child(mi)
		_band(body, Vector3(0, -BRIDGE_H * 0.5, 0), wsize, 1.8, 2.6, stripe)
		_band(body, Vector3(0, -BRIDGE_H * 0.5, 0), wsize, 0.0, 0.45, Color(0.9, 0.72, 0.15))
		for k in 3:
			_visual_box(Vector3(c.x - half.x + 3.5 + k * (half.x * 2.0 - 7.0) / 2.0, 4.6, c.z + side * (tun - 0.03)), Vector3(2.4, 0.28, 0.06), lamp)
		_cover(Vector3(c.x + side * 4.0, 0, c.z + side * (tun - 1.05)), Vector3(4.0, 2.6, 2.0), "crates")
	var roof := Vector3(half.x * 2.0, BRIDGE_H - TUNNEL_H, tun * 2.0)
	var rb := StaticBody3D.new()
	rb.collision_layer = Tank.LAYER_WORLD
	rb.position = Vector3(c.x, TUNNEL_H + roof.y * 0.5, c.z)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = roof
	col.shape = box
	rb.add_child(col)
	var rmi := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = roof
	rmi.mesh = rmesh
	rmi.material_override = _concrete(CONCRETE * 0.85)
	rb.add_child(rmi)
	add_child(rb)
	# Tunnel mouth frames in the team colour, a dark ceiling with lamps.
	for sx: float in [-1.0, 1.0]:
		_visual_box(Vector3(c.x + sx * (half.x + 0.05), TUNNEL_H + 0.35, c.z), Vector3(0.12, 0.7, tun * 2.0 + 0.4), _paint(stripe))
	_visual_box(Vector3(c.x, TUNNEL_H - 0.02, c.z), Vector3(half.x * 2.0, 0.04, tun * 2.0), _strap_mat)
	for k in 3:
		_visual_box(Vector3(c.x, TUNNEL_H - 0.06, c.z - tun + 3.0 + k * (tun * 2.0 - 6.0) / 2.0), Vector3(half.x * 1.4, 0.06, 0.5), lamp)
	# Deck surface.
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(half.x * 2.0, half.y * 2.0)
	top.mesh = pm
	top.material_override = _ground_top(c, half)
	top.position = Vector3(c.x, BRIDGE_H + 0.01, c.z)
	add_child(top)
	# Ramps at both ends.
	var rl := _ramp_len(BRIDGE_H)
	_ramp(Vector3(c.x, 0, c.z + sz * half.y), Vector3(0, 0, sz), 14.0, rl, BRIDGE_H, stripe)
	_ramp(Vector3(c.x, 0, c.z - sz * half.y), Vector3(0, 0, -sz), 14.0, rl, BRIDGE_H, stripe)
	for ez: float in [-1.0, 1.0]:
		for ex: float in [-1.0, 1.0]:
			_rail(Vector3(c.x + ex * 7.2, BRIDGE_H, c.z + ez * (half.y - 0.3)), Vector3(c.x + ex * (half.x - 0.3), BRIDGE_H, c.z + ez * (half.y - 0.3)), stripe)
	# Rails on the long edges: the centre-facing one whole, the wall-facing one with a gap.
	var inner := c.x - signf(c.x) * (half.x - 0.3)
	var outer := c.x + signf(c.x) * (half.x - 0.3)
	_rail(Vector3(inner, BRIDGE_H, c.z - half.y + 0.3), Vector3(inner, BRIDGE_H, c.z + half.y - 0.3), stripe)
	_rail(Vector3(outer, BRIDGE_H, c.z - half.y + 0.3), Vector3(outer, BRIDGE_H, c.z - 4.0), stripe)
	_rail(Vector3(outer, BRIDGE_H, c.z + 4.0), Vector3(outer, BRIDGE_H, c.z + half.y - 0.3), stripe)
	_barrier(Vector3(inner - signf(c.x) * 0.0 + signf(c.x) * 1.6, BRIDGE_H, c.z), Vector3(1.4, 1.3, 8.0))


## Places worth driving through on the way somewhere (bots pick one per life, map_test checks
## every one is reachable): {name, pos (on its surface), kind "high" / "tunnel"}.
func hotspots() -> Array:
	var out := []
	for sx: float in [1.0, -1.0]:
		var x0 := sx * SKY_X
		out.append({"name": "skyway%+d_blue" % int(sx), "pos": Vector3(x0, SKY_TOP, 24.0), "kind": "high"})
		out.append({"name": "skyway%+d_red" % int(sx), "pos": Vector3(x0, SKY_TOP, -24.0), "kind": "high"})
		out.append({"name": "balcony%+d" % int(sx), "pos": Vector3(x0 - sx * (SKY_HALF.x + SKY_BALC.x * 0.5), SKY_TOP, 0.0), "kind": "high"})
		out.append({"name": "tunnel%+d" % int(sx), "pos": Vector3(x0, 0.0, 0.0), "kind": "tunnel"})
	out.append({"name": "hub", "pos": Vector3(0, HUB_H, 0), "kind": "high"})
	for t: float in [1.0, -1.0]:
		var nm := "blue" if t > 0.0 else "red"
		out.append({"name": "deck_" + nm, "pos": _tw(TEAM_DECK_C + Vector3(-6, DECK_TOP_H, -4), t), "kind": "high"})
		out.append({"name": "hangar_top_" + nm, "pos": _tw(HANGAR_C + Vector3(0, BRIDGE_H, 0), t), "kind": "high"})
		out.append({"name": "hangar_tunnel_" + nm, "pos": _tw(HANGAR_C, t), "kind": "tunnel"})
		out.append({"name": "side_deck_" + nm, "pos": _tw(DECK_C + Vector3(0, DECK_H, 14), t), "kind": "high"})
		for sx: float in [1.0, -1.0]:
			out.append({"name": "terrace_%s%+d" % [nm, int(sx)], "pos": _tw(Vector3(sx * (field_size * 0.5 - TERRACE_W * 0.5), TERRACE_H, 70), t), "kind": "high"})
		for i in DOCKS.size():
			out.append({"name": "dock_%s%d" % [nm, i], "pos": _tw(DOCKS[i][0] + Vector3(0, DOCK_H, 0), t), "kind": "high"})
	return out


## Bot lanes (blue frame): the two flanks run between the skyways and the hangars / side decks,
## the centre over the hub. "via" routes are the tunnel ways a flanker may take each life (a
## point is a Vector3 or [Vector3, seconds to hold it]): into the skyway tunnel from the flank
## side, holding it a while (it looks straight out over the hub), then on down the flank; on
## the left also through the team's own hangar tunnel and out along the wall; on the right
## down the flank and through the enemy's hangar tunnel round behind them.
func lanes() -> Array:
	return [
		{"name": "left", "x": -94.0, "kind": "flank", "via": [
			[Vector3(-82, 0, 56), Vector3(-66, 0, 6), [Vector3(-46, 0, 0), 20.0], Vector3(-72, 0, -10)],
			[Vector3(-82, 0, 56), Vector3(-66, 0, 6), [Vector3(-46, 0, 0), 20.0], Vector3(-72, 0, -10)],
			[Vector3(-92, 0, 100), [Vector3(-112, 0, 100), 10.0], Vector3(-136, 0, 98), Vector3(-136, 0, 50), Vector3(-104, 0, 20)]]},
		{"name": "centre", "x": 0.0, "kind": "centre"},
		{"name": "right", "x": 94.0, "kind": "flank", "via": [
			[Vector3(82, 0, 56), Vector3(66, 0, -6), [Vector3(46, 0, 0), 20.0], Vector3(72, 0, 10)],
			[Vector3(82, 0, 56), Vector3(66, 0, -6), [Vector3(46, 0, 0), 20.0], Vector3(72, 0, 10)],
			[Vector3(96, 0, 40), Vector3(98, 0, -60), Vector3(90, 0, -100), [Vector3(112, 0, -100), 10.0], Vector3(136, 0, -98), Vector3(136, 0, -50)]]},
	]


## Tunnel interiors (world), for bots that hold a tunnel mouth as cover: [centre, half x, half z].
func tunnels() -> Array:
	var out := []
	for sx: float in [1.0, -1.0]:
		out.append([Vector3(sx * SKY_X, 0, 0), SKY_HALF.x, SKY_TUNNEL_HALF - 2.5])
	for t: float in [1.0, -1.0]:
		out.append([_tw(HANGAR_C, t), BRIDGE_HALF.x, TUNNEL_HALF_W - 2.5])
	return out


## The stadium's cinematic set points (the numbers the intros were laid out with).
func camera_spots() -> Dictionary:
	return {
		"intro_k": field_size / 240.0, # match intro: horizontal scale of the flight
		"intro_battle": Vector3(48.0 * field_size / 240.0, 0, 0), # match intro: staged fight
		"team_gate_z": field_size * 0.5 - 0.15, # team intro: the walkout gate in the blue end wall
		"team_ramp": [SKY_X, SKY_HALF.y, SKY_TOP, 26.0], # team intro: tank 2's jump ramp [x, top z, h, length]
		"end_lip": Vector3(6, 0, 88), # end cinematic: top edge of its jump ramp
		"boot_lip": Vector3(6, 0, 88), # boot trailer: its two jump ramps
		"boot_lip2": Vector3(-6, 0, -88),
	}
