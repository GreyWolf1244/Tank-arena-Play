class_name ArmorZone
extends Area3D
## One armor plate. Shells ray-cast against these, never against the visual mesh,
## so the tank's model can be swapped for a better one later without changing armor.

var tank: Node = null
var thickness := 50.0
var zone_name := ""
var base_thickness := -1.0 ## set the first time an ability scales the armor
