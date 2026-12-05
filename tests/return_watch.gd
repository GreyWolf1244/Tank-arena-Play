extends Node
## Dev helper for outro_shot: survives the scene change and reports when the garage is up.
var frame := 0
var seen := false
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
func _process(_d: float) -> void:
	frame += 1
	if LoadingScreen.returning != null:
		seen = true
		if not has_meta("f0"):
			set_meta("f0", frame)
		var k: int = frame - int(get_meta("f0"))
		if DisplayServer.get_name() != "headless" and (k == 4 or k == 12):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://return_%02d.png" % k)
		if frame % 10 == 0:
			print("WATCH loading up, scene=", get_tree().current_scene.name if get_tree().current_scene else "-")
	elif seen:
		print("WATCH BACK IN GARAGE, scene=", get_tree().current_scene.name if get_tree().current_scene else "-", " paused=", get_tree().paused)
		get_tree().quit()
