extends Node3D
## Dev: occupancy grid at y=Y (default 1.0), 1 m cells, writes user://occ.txt (rows z=-120..120).
var f := 0
func _ready() -> void:
	add_child(load("res://scripts/world/arena.gd").new())
func _physics_process(_d: float) -> void:
	f += 1
	if f < 3: return
	var y := float(OS.get_environment("Y")) if OS.get_environment("Y") != "" else 1.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	var lines := PackedStringArray()
	for z in range(-120, 121):
		var row := ""
		for x in range(-120, 121):
			q.position = Vector3(x, y, z)
			row += "#" if not space.intersect_point(q, 1).is_empty() else "."
		lines.append(row)
	var fa := FileAccess.open("user://occ.txt", FileAccess.WRITE)
	fa.store_string("\n".join(lines))
	fa.close()
	print("OCC DONE")
	get_tree().quit()
