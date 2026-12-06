extends Node
## Dev: runs the boot scene fast (BOOT_FIXED_DT) and reports when the menu takes over.
class Watch extends Node:
	var t := 0.0
	func _process(d: float) -> void:
		t += d
		var cs := get_tree().current_scene
		if cs != null and cs.name == "MainMenu":
			print("BOOT FLOW -> MENU after ", snappedf(t, 0.1), " s")
			get_tree().quit()
		if t > 80.0:
			print("BOOT FLOW TIMEOUT, scene=", cs.name if cs else "none")
			get_tree().quit()
func _ready() -> void:
	get_tree().root.add_child.call_deferred(Watch.new())
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot.tscn")
