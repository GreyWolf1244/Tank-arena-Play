class_name TankIntent
extends RefCounted
## What a controller wants the tank to do this frame. The player and bots both fill this in,
## so a tank never knows (or cares) who is driving it.

var throttle := 0.0 ## -1 reverse .. +1 forward
var steer := 0.0 ## -1 left .. +1 right
var aim_point := Vector3.ZERO ## world point the turret should swing toward
var has_aim := false
var fire := false
var zoom := false
var ability := false


func clear() -> void:
	throttle = 0.0
	steer = 0.0
	fire = false
	zoom = false
	ability = false
