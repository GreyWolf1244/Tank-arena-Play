extends Node3D
## Dev: writes every static collider's world-space points and the sun direction to
## res://tools/shadow_casters.json, which tools/gen_textures.py uses to bake shadows.
func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	await get_tree().physics_frame
	var sun_basis := Basis.from_euler(Arena.SUN_ROT * PI / 180.0)
	var dir := -sun_basis.z # direction the light travels
	var out := {"sun": [dir.x, dir.y, dir.z], "casters": [], "ramps": [], "size": Arena.SIZE}
	for r in arena.ramps:
		out.ramps.append({"top": [r.top.x, r.top.y, r.top.z], "down": [r.down.x, r.down.y, r.down.z], "length": r.length, "width": r.width, "h": r.h})
	var stack: Array[Node] = [arena]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is CollisionShape3D) or not (n.get_parent() is StaticBody3D):
			continue
		var cs := n as CollisionShape3D
		var xf := cs.global_transform
		var pts: Array = []
		if cs.shape is BoxShape3D:
			var h: Vector3 = (cs.shape as BoxShape3D).size * 0.5
			if h.x > 140.0 and h.z > 140.0:
				continue # the floor
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					for sz in [-1, 1]:
						var p := xf * Vector3(h.x * sx, h.y * sy, h.z * sz)
						pts.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
		elif cs.shape is ConvexPolygonShape3D:
			for q in (cs.shape as ConvexPolygonShape3D).points:
				var p2 := xf * q
				pts.append([snappedf(p2.x, 0.01), snappedf(p2.y, 0.01), snappedf(p2.z, 0.01)])
		if pts.size() > 0:
			out.casters.append(pts)
	var f := FileAccess.open("res://tools/shadow_casters.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("DUMPED ", out.casters.size(), " casters, sun ", dir)
	get_tree().quit()
