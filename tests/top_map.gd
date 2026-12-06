extends Node3D
## Dev: top-down orthographic map of the arena, user://top_map.png (1 px = 0.25 m, x right, z down).
var f := 0
func _ready() -> void:
	add_child(load("res://scripts/world/arena.gd").new())
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 260.0
	c.far = 500.0
	add_child(c)
	c.look_at_from_position(Vector3(0, 200, 0), Vector3(0, 0, 0), Vector3(0, 0, -1))
	c.make_current()
func _process(_d: float) -> void:
	f += 1
	if f == 4:
		get_viewport().get_texture().get_image().save_png("user://top_map.png")
		get_tree().quit()
