extends Node
## Dev: unlock cinematic stills (needs a display). TANK=wasp, OUT=dir (default
## /workspace/work/unlock_shots). Seeks the timeline and saves <tank>_<n>_<phase>.png.

const SHOTS := [["1_dark", 0.9], ["2_screen", 2.3], ["3_spot", 4.4], ["4_orbit", 6.3], ["5_tracks", 7.6], ["6_barrel", 8.36], ["7_hero", 11.2]]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var key := OS.get_environment("TANK")
	if key == "":
		key = "wasp"
	var out := OS.get_environment("OUT")
	if out == "":
		out = "/workspace/work/unlock_shots"
	DirAccess.make_dir_recursive_absolute(out)
	UnlockCinematic.set_enabled(true)
	UnlockCinematic.speed = 0.0
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	await get_tree().process_frame
	var c := UnlockCinematic.play(host, key)
	for i in 6:
		await get_tree().process_frame
	for s in SHOTS:
		c._t = s[1]
		c._real = 99.0
		if s[0] == "6_barrel":
			c._t = 8.32
			for i in 2:
				await get_tree().process_frame
			c._t = s[1]
			await get_tree().process_frame
		for i in (1 if s[0] == "6_barrel" else 4):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var p := "%s/%s_%s.png" % [out, key, s[0]]
		img.save_png(p)
		print("UNLOCK SHOT ", p)
	get_tree().quit()
