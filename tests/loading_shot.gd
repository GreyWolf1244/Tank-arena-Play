extends Node
## Dev: starts a match the way PLAY does (behind the loading screen), saves screenshots of
## the loading screen to user://loading_shot_<n>.png, and reports when the match is live.
var f := 0
var shots := 0
var main: Node
var t0 := 0
func _ready() -> void:
	GameConfig.show_loading = true
	if OS.get_environment("TANK") != "":
		GameConfig.tank_path = "res://data/tanks/%s.tres" % OS.get_environment("TANK")
	t0 = Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
func _process(_d: float) -> void:
	f += 1
	if f in [4, 12, 20] and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("user://loading_shot_%d.png" % shots)
		shots += 1
	if not get_tree().paused and main.player != null and main.get_node_or_null("Quality") != null:
		print("MATCH LIVE after %d frames, %d ms, tanks=%d" % [f, Time.get_ticks_msec() - t0, get_tree().get_nodes_in_group("tanks").size()])
		get_tree().quit()
