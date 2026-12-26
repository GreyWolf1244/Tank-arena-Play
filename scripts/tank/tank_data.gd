class_name TankData
extends Resource
## Every stat for one tank. Edit the .tres files in data/tanks/ to rebalance without touching code.
## Distances are meters, speeds m/s, angles degrees, armor and penetration millimeters.

@export var display_name := "Tank"
## Internal id (kit, numbers, blurbs, loading art, data/tanks/<id>.tres). Empty = display_name
## lower-cased. Set when the display name would clash with something else: Relentless the tank
## is "relentless_tank" because Strongarm's Power Play is already called Relentless.
@export var tank_id := ""
@export var role := ""
@export_enum("rare", "epic", "legendary", "mythic") var tier := "rare" ## visual rank only (Tiers: colour + badge)
## Which of the five broad classes the tank counts as (Mimic's Adaptability reads the last
## attacker's): "light", "medium", "heavy", "assault" or "support". From the "Name | class"
## lines of Daniel's units doc; "" counts as medium.
@export_enum("light", "medium", "heavy", "assault", "support") var role_class := "medium"
@export_multiline var quote := "" ## garage idle bubble line, from Daniel's units doc (no outer quote marks)

@export_group("Body")
@export var hull_size := Vector3(3.0, 0.9, 4.8) ## width, height, length (tracks included in width)
@export var turret_size := Vector3(1.8, 0.75, 2.0)
@export var turret_offset_z := 0.3 ## + is toward the rear
@export var barrel_length := 3.0
@export var barrel_radius := 0.12
@export var body_color := Color(1.0, 0.5, 0.1)
@export var model := "" ## detailed model builder ("strongarm"); empty = placeholder blocks
@export var gun_pivot := Vector3.ZERO ## gun pivot in turret space; zero = automatic

@export_group("Model (Meshy GLB)")
## Artist model split by tools/split_tank_glb.py (README "Adding a Meshy tank model").
## model_hull empty = the code-built model above. Hitboxes, collision and the turret pivot stay
## from Body; the model is scaled and slid onto them. Numbers in model units come from the
## split script's printout (split_info.json).
@export_file("*.glb") var model_hull := ""
@export_file("*.glb") var model_turret := ""
@export_file("*.glb") var model_barrel := "" ## empty = gun part of the turret (no pitch/recoil)
@export var model_albedo: Texture2D ## team blue (and the default)
@export var model_albedo_red: Texture2D ## team red (hue-swapped); null = model_albedo
@export var model_orm: Texture2D ## glTF metallic-roughness (G roughness, B metal)
@export var model_normal: Texture2D
@export var model_scale := 1.0 ## model units -> metres
@export var model_offset := Vector3.ZERO ## extra nudge of the whole model, metres
@export var model_hull_box := Vector3.ZERO ## hull bounds in model units (w, h, l), for the light strips
@export var model_turret_ring := Vector3.ZERO ## turret ring centre in hull-model space
@export var model_trunnion := Vector3.ZERO ## gun pivot in turret-model space
@export var model_muzzle := 0.0 ## barrel length from the trunnion to the tip, model units
@export var model_drum := false ## barrel model turns on a "Drum" about its own axis after each shot (Tank.spin_drum; HAMR-9's rotary barrels)
@export var model_strip_height := 0.4 ## team light strips: height on the hull side (share of hull height)
@export var model_strip_inset := 1.0 ## team light strips: share of the half width

@export_group("Mobility")
@export var max_hp := 1500
@export var forward_speed := 12.0
@export var reverse_speed := 6.0
@export var acceleration := 10.0
@export var hull_turn_rate := 50.0 ## deg/s

@export_group("Gun")
@export var turret_traverse := 45.0 ## deg/s, how fast the turret catches up to your aim
@export var gun_elevation := 18.0
@export var gun_depression := 8.0
@export var reload_time := 5.0 ## between shots (within a magazine, when magazine_size > 1)
@export var magazine_size := 1 ## rounds per clip; 1 = single-shot gun
@export var clip_reload := 0.0 ## seconds to refill an empty clip
@export var muzzle_offset := Vector3.ZERO ## muzzle position offset in gun space (e.g. top barrel of a drum)
@export var shell_damage := 240
@export var shell_penetration := 180.0
@export var shell_caliber := 90.0
@export var shell_speed := 260.0
@export var base_dispersion := 0.35 ## deg, fully aimed accuracy cone
@export var aim_time := 2.2 ## seconds for the reticle to close after moving
@export var move_bloom := 1.6 ## extra dispersion at full speed (multiplier of base)
@export var traverse_bloom := 1.0 ## extra dispersion at full turret traverse
## Shotgun (Scatter): projectiles per shot, each with shell_damage. 1 = a normal gun.
@export var pellets := 1
@export var pellet_spread := 0.0 ## deg, radius of the fixed pellet ring round the aim line
## Damage falloff with distance flown (pellets): full up to falloff_start m, then linear down to
## falloff_min x damage (pen to the same share, but never below 70%) at falloff_end m and on.
@export var falloff_start := 0.0 ## 0 = no falloff
@export var falloff_end := 0.0
@export var falloff_min := 1.0

@export_group("Armor (mm)")
@export var armor_hull_front := 110.0 ## upper glacis, sloped
@export var armor_hull_lower := 90.0
@export var armor_hull_side := 60.0
@export var armor_hull_rear := 40.0
@export var armor_hull_roof := 30.0
@export var armor_turret_front := 140.0
@export var armor_turret_side := 80.0
@export var armor_turret_rear := 50.0
@export var armor_turret_roof := 30.0


## The tank's internal id (see tank_id).
func key() -> String:
	return tank_id if tank_id != "" else display_name.to_lower()
