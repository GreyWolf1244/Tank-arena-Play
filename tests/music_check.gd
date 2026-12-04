extends Node
## Dev: checks the menu starts the garage music and PLAY switches to the loading track.
var f := 0
func _ready() -> void:
	add_child(load("res://scenes/menu.tscn").instantiate())
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		print("MENU MUSIC: ", Music._current, " playing=", Music._player != null and Music._player.playing)
		GameConfig.show_loading = true
		get_child(0).queue_free()
		add_child(load("res://scenes/main.tscn").instantiate())
	if f == 9:
		print("LOADING MUSIC: ", Music._current, " playing=", Music._player != null and Music._player.playing)
		get_tree().quit()
