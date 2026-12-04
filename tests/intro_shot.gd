extends Node
## Dev: plays the match intro the way PLAY does. Visual run (Xvfb): SHOTS="2,13.6,14.7" saves
## user://intro_<time>.png at those intro times, starting a little before the first.
## Headless run: plays it through (time scale 4) and checks the match is handed over.
var main: Node
var shots: Array = []
var f := 0
var t0 := 0
var hits := 0
func _ready() -> void:
	GameConfig.show_loading = true
	if OS.get_environment("SHOTS") != "":
		for s in OS.get_environment("SHOTS").split(","):
			shots.append(float(s))
	elif DisplayServer.get_name() == "headless":
		Engine.time_scale = 4.0
	t0 = Time.get_ticks_msec()
	Events.shell_hit.connect(func(_i): hits += 1)
	main = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE # as when it is the scene root
	add_child(main)
func _process(_d: float) -> void:
	f += 1
	var intro: IntroCinematic = main.get_node_or_null("Intro")
	if intro != null and not intro.finished.is_connected(_on_fin):
		intro.finished.connect(_on_fin)
	if intro != null and not shots.is_empty() and intro._t >= shots[0]:
		get_viewport().get_texture().get_image().save_png("user://intro_%05.1f.png" % shots[0])
		print("SHOT ", shots[0], " at intro t=", intro._t)
		shots.pop_front()
		if shots.is_empty():
			get_tree().quit()
	if intro != null and f % 120 == 0:
		var hurt := 0
		for t in get_tree().get_nodes_in_group("tanks"):
			if t.hp < t.data.max_hp:
				hurt += 1
		print("t=%.1f paused=%s hurt=%d hits=%d" % [intro._t, get_tree().paused, hurt, hits])
	if intro == null and main.get_node_or_null("Quality") != null and not get_tree().paused:
		var pc = main.player.get_node_or_null("PlayerController")
		var at_spawn := 0
		for t in get_tree().get_nodes_in_group("tanks"):
			if t.global_position.distance_to(t._spawn_transform.origin) < 6.0 and t.hp == t.data.max_hp:
				at_spawn += 1
		print("INTRO DONE after %d ms; tanks at spawn and full=%d/10; player bot gone=%s; pc on=%s; game time=%.0f; seen=%d" % [
			Time.get_ticks_msec() - t0, at_spawn, main.player.get_node_or_null("IntroBot") == null,
			pc.process_mode == Node.PROCESS_MODE_INHERIT, main.game.time_left, IntroCinematic.times_seen()])
		get_tree().quit()


func _on_fin() -> void:
	var out := []
	for t in get_tree().get_nodes_in_group("tanks"):
		out.append("%s %.1f" % [t.name, t.global_position.distance_to(t._spawn_transform.origin)])
	print("AT FINISH: ", out)
