extends Node
## Dev: health plates over tanks. INTRO=0. Saves user://plates.png
var frame := 0
var main: Node
var picks: Array = []
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _process(_d: float) -> void:
	frame += 1
	var p: Tank = main.player
	if p == null:
		return
	if frame == 3:
		for n in get_tree().get_nodes_in_group("tanks"):
			if n != p and picks.size() < 4:
				picks.append(n)
	var cb: Basis = main.camera.get_viewport().get_camera_3d().global_transform.basis
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var offs := [[16.0, -6.0], [30.0, 6.0], [90.0, -10.0], [170.0, 14.0]]
	for i in picks.size():
		var t: Tank = picks[i]
		t.global_position = p.global_position + fwd * offs[i][0] + right * offs[i][1]
		t.velocity = Vector3.ZERO
	if frame == 10:
		var hps := [1.0, 0.72, 0.45, 0.2]
		for i in picks.size():
			picks[i].hp = int(picks[i].data.max_hp * hps[i])
	if frame == 40:
		picks[1].hp = int(picks[1].data.max_hp * 0.5)
	if frame == 44:
		get_viewport().get_texture().get_image().save_png("user://plates.png")
		print("PLATES SHOT")
		get_tree().quit()
