extends Node
## Dev: renders the web click-to-continue gate (boot scene with BOOT_GATE=1) to user://shot_gate.png.
var f := 0
func _ready() -> void:
	add_child(load("res://scenes/boot.tscn").instantiate())
func _process(_d: float) -> void:
	f += 1
	if f == 12:
		get_viewport().get_texture().get_image().save_png("user://shot_gate.png")
		print("GATE SHOT")
		get_tree().quit()
