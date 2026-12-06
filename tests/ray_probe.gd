extends Node3D
## Dev: checks line of sight for segments in SEGS="x,y,z>x,y,z;..." against the arena.
var f := 0
func _ready() -> void:
	add_child(load("res://scripts/world/arena.gd").new())
func _physics_process(_d: float) -> void:
	f += 1
	if f < 3: return
	var space := get_world_3d().direct_space_state
	for seg in OS.get_environment("SEGS").split(";"):
		if seg == "": continue
		var ab := seg.split(">")
		var a := _v(ab[0]); var b := _v(ab[1])
		var q := PhysicsRayQueryParameters3D.create(a, b)
		var h := space.intersect_ray(q)
		print(seg, " -> ", "CLEAR" if h.is_empty() else "HIT at %s (%s)" % [h.position, h.collider.name])
	get_tree().quit()
func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
