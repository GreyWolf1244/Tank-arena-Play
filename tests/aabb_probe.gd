extends Node
## Dev: prints where each tank's right hull side is (for decals).
func _ready():
	for p in GameConfig.TANKS:
		var t := Tank.new()
		t.data = load(p)
		add_child(t)
		await get_tree().process_frame
		var pts: Array[Vector3] = []
		for mi in t.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null: continue
			if t.turret != null and t.turret.is_ancestor_of(mi): continue
			var xf: Transform3D = t.global_transform.affine_inverse() * mi.global_transform
			for v in mi.mesh.get_faces():
				pts.append(xf * v)
		var side := -INF
		for w in pts:
			if absf(w.z) < 0.6 and w.y > 0.5 and w.y < 2.2 and w.x > side: side = w.x
		var ys := {}
		for w in pts:
			if absf(w.z) < 0.8 and w.x > side - 0.08:
				ys[snappedf(w.y, 0.1)] = true
		var k := ys.keys(); k.sort()
		print(p.get_file(), " side_x=", side, " ys=", k, " turret_y=", t.turret.position.y)
		t.queue_free()
	get_tree().quit()
