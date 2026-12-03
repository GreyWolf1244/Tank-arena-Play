extends Node
## Dev: plays a TDM match with a display and prints every crew callout (needs a display; voice is off headless).
##   DISPLAY=:99 godot --path . --rendering-driver opengl3 res://tests/callout_test.tscn
var t := 0.0
func _ready() -> void:
	GameConfig.mode = GameConfig.MODE_TDM
	var m: Node = load("res://scenes/main.tscn").instantiate()
	Engine.time_scale = 1.0
	add_child(m)
	var c: Callouts = m.get_node("Callouts")
	c.spoke.connect(func(cat, l): print("SAY %6.1f %s (%.1fs)" % [t, cat, l]))
	var bc := BotController.new()
	bc.tank = m.player
	bc.arena = m.arena
	bc.game = m.game
	m.player.add_child(bc)
	m.player.get_node("PlayerController").queue_free()
func _process(d: float) -> void:
	t += d
	if t > 200.0:
		print("CALLOUT TEST DONE")
		get_tree().quit()
