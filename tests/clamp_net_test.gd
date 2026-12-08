extends Node3D
## Dev: online clamp visual. A client gets "clamped" in a tank's status -> the latched clamp
## (jaws + arcs) appears on that tank; status drops -> it goes away. Prints PASS/FAIL.

var frame := 0
var fails := 0
var t: Tank


func _ready() -> void:
	var arena: Arena = load("res://scripts/world/arena.gd").new()
	add_child(arena)
	t = Tank.new()
	t.data = load("res://data/tanks/strongarm.tres")
	t.team = 1
	t.transform = Transform3D(Basis(), Vector3(-30, 0.2, 100))
	t.name = "StrongarmRed"
	add_child(t)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _physics_process(_d: float) -> void:
	frame += 1
	if frame == 10:
		Net._apply_status(t, 0, 4.5, 0.0, 0.0, 0.0, 0.0)
	if frame == 12:
		var c := t.get_node_or_null(TreadClamp.NODE_NAME) as TreadClamp
		_check(c != null, "latched clamp built on the tank from status")
		_check(c != null and c.net_visual and c.get_child_count() >= 3, "jaws + arcs present")
		Net._apply_status(t, 0, 4.4, 0.0, 0.0, 0.0, 0.0)
	if frame == 14:
		var n := 0
		for ch in t.get_children():
			if ch is TreadClamp:
				n += 1
		_check(n == 1, "no duplicate clamp on repeat status (%d)" % n)
		Net._apply_status(t, 0, 0.0, 0.0, 0.0, 0.0, 0.0)
	if frame == 20:
		_check(t.get_node_or_null(TreadClamp.NODE_NAME) == null, "clamp removed when status ends")
		print("DONE fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
