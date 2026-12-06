extends Node
## Dev: renders boot-trailer frames. SHOTS="0.3,2,5..." (seconds). Saves user://boot_<t*100>.png
var tr: BootTrailer
var times: Array = []
var i := 0
var phase := 0
var frames := 0
func _ready() -> void:
	tr = BootTrailer.new()
	tr.set_meta("wait", true)
	add_child(tr)
	for s in OS.get_environment("SHOTS").split(","):
		if s != "": times.append(float(s))
func _process(_d: float) -> void:
	if i >= times.size():
		print("BOOT SHOTS DONE")
		get_tree().quit()
		return
	var t: float = times[i]
	if phase == 0:
		tr._t = maxf(t - 0.4, 0.0)
		phase = 1
	if phase == 1:
		tr._t = minf(tr._t + 1.0 / 15.0, t)
		tr._update(1.0 / 15.0)
		if tr._t >= t:
			phase = 2
			frames = 0
		return
	frames += 1
	if frames == 2:
		get_viewport().get_texture().get_image().save_png("user://boot_%04d.png" % int(t * 100))
		print("SHOT ", t)
		i += 1
		phase = 0
