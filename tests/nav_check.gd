extends Node3D
## Dev: checks the bots' nav mesh: path from each spawn to key spots.
var arena: Arena
var f := 0
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	print("BUILD_MS ", Time.get_ticks_msec() - t0)
func _physics_process(_d: float) -> void:
	f += 1
	if f != 40:
		return
	var goals := {"zone": Vector3(3, 0, 3), "bastion_b": Vector3(34, 0, 64), "bastion_r": Vector3(-34, 0, -64),
		"under_bridge_b": Vector3(25, 0, 41), "gallery_b": Vector3(0, 0, 25), "deck_b": Vector3(88, 0, 0), "hangar_tunnel_b": Vector3(-50, 0, 48), "hangar_top_b": Vector3(-50, 6, 48)}
	for team in 2:
		var from := arena.get_spawn(team, 2).origin
		for g in goals:
			var to: Vector3 = goals[g]
			var tgt: Vector3 = arena._on_surface(to) if g != "hangar_tunnel_b" and g != "under_bridge_b" and g != "gallery_b" else Vector3(to.x, 0.1, to.z)
			var raw := NavigationServer3D.map_get_path(arena.nav_map, from, tgt, true)
			var L := 0.0
			for i in range(1, raw.size()):
				L += raw[i].distance_to(raw[i - 1])
			var end: Vector3 = raw[raw.size() - 1] if raw.size() > 0 else Vector3.INF
			print("team%d %s pts=%d len=%.0f end=(%.1f,%.1f,%.1f) target_y=%.1f miss=%.1f" % [team, g, raw.size(), L, end.x, end.y, end.z, tgt.y, end.distance_to(tgt)])
	get_tree().quit()
