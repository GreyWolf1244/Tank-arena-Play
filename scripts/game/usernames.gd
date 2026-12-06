class_name Usernames
extends RefCounted
## Random gamer tags for the bots (Daniel, 2026-12-06), so the kill feed and name tags read
## like a lobby of players instead of "Red Strongarm 2". Built from word pairs plus an
## optional number or styling; unique within a match.

const FIRST := ["Iron", "Steel", "Turbo", "Night", "Grim", "Pixel", "Rusty", "Atomic", "Shadow",
	"Hyper", "Crimson", "Frost", "Venom", "Rogue", "Chrome", "Static", "Savage", "Lunar", "Neon",
	"Thunder", "Silent", "Feral", "Blitz", "Cobalt", "Wild", "Toxic", "Ghost", "Rapid", "Dusty",
	"Mega", "Sly", "Rad", "Volt", "Stormy", "Mad", "Spicy", "Cyber", "Big", "Lil", "Sir"]
const SECOND := ["Vulture", "Panzer", "Badger", "Rhino", "Howitzer", "Viper", "Wolf", "Falcon",
	"Shell", "Tread", "Bolt", "Hornet", "Mantis", "Golem", "Tusk", "Comet", "Raptor", "Ox",
	"Cannon", "Gunner", "Wrecker", "Brick", "Fang", "Hammer", "Piston", "Torque", "Ranger",
	"Bandit", "Nugget", "Potato", "Goose", "Turtle", "Moose", "Waffle", "Pickle", "Yeti", "Lynx"]
const SOLO := ["xXTreadXx", "NoScopeNate", "ArmorPiercer", "TankYouVeryMuch", "ShellShock",
	"RicochetRick", "Ctrl_Alt_Defeat", "HullBreaker", "BarrelRoll", "TrackStar", "Sabot",
	"GunDepression", "Overmatched", "SideScraper", "ReloadPlz", "AmmoRack", "HE_Enjoyer", "Kettle"]

var _used := {}
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


func pick() -> String:
	for attempt in 20:
		var n := _make()
		if not _used.has(n.to_lower()):
			_used[n.to_lower()] = true
			return n
	return "Player%d" % _rng.randi_range(100, 999)


func _make() -> String:
	var r := _rng.randf()
	if r < 0.12:
		var s: String = SOLO[_rng.randi() % SOLO.size()]
		return s if _rng.randf() < 0.5 else s + str(_rng.randi_range(1, 99))
	var a: String = FIRST[_rng.randi() % FIRST.size()]
	var b: String = SECOND[_rng.randi() % SECOND.size()]
	var style := _rng.randf()
	if style < 0.35:
		return a + b + str(_rng.randi_range(1, 99))
	if style < 0.5:
		return a + b + str([7, 21, 77, 88, 99, 101, 404, 777, 1337][_rng.randi() % 9])
	if style < 0.62:
		return "%s_%s" % [a, b]
	if style < 0.72:
		return (a + b).to_lower()
	if style < 0.8:
		return "The%s" % b
	return a + b
