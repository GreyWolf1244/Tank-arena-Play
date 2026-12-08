class_name Tiers
extends RefCounted
## Tank tiers (Daniel, 2026-12-07): visual only for now, no unlocks or prices. Each tank sets
## TankData.tier to one of the ids below; everything that shows a tier (garage list and info
## panel, turntable ring, team intro banner, loading screen) reads colour, name and badge here.
## Badges are drawn by tools/make_tier_badges.py (keep its colours in step with COLOR).
##
## Colours: Epic is a magenta-leaning violet so it doesn't read as Ghost's lavender cloak UI,
## and Legendary is an orange-gold so it stays apart from the GSL Credit coin's yellow gold.

const ORDER: Array[String] = ["rare", "epic", "legendary", "mythic"]
const COLOR := {
	"rare": Color("3d8bff"),
	"epic": Color("b13dff"),
	"legendary": Color("ff9f1c"),
	"mythic": Color("ff3b4e"), # defined for later, no tank uses it yet
}
const NAME := {"rare": "RARE", "epic": "EPIC", "legendary": "LEGENDARY", "mythic": "MYTHIC"}
const BADGE := {
	"rare": preload("res://textures/ui/tier_rare.png"),
	"epic": preload("res://textures/ui/tier_epic.png"),
	"legendary": preload("res://textures/ui/tier_legendary.png"),
	"mythic": preload("res://textures/ui/tier_mythic.png"),
}


static func valid(tier: String) -> bool:
	return COLOR.has(tier)


static func color(tier: String) -> Color:
	return COLOR.get(tier, Color(0.6, 0.62, 0.68))


static func label(tier: String) -> String:
	return NAME.get(tier, "")


static func badge(tier: String) -> Texture2D:
	return BADGE.get(tier, null)


## 0 = Rare ... 3 = Mythic, -1 when the tank has no tier.
static func rank(tier: String) -> int:
	return ORDER.find(tier)
