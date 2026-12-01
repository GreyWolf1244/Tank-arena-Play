class_name TargetDriveController
extends Node
## Practice-range target that drives in a slow loop so you can practice leading shots.
## Replaced by real bots in Milestone 4.

var tank: Tank
var throttle := 0.6
var steer := 0.9


func _physics_process(_delta: float) -> void:
	if tank == null or not tank.alive:
		return
	tank.intent.throttle = throttle
	tank.intent.steer = steer
	tank.intent.has_aim = false
