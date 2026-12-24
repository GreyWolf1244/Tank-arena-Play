class_name GameConfig
extends RefCounted
## What the main menu picked: the player's tank and the game mode. Static, so it survives
## the change from the menu scene to the match scene and back.

const MODE_ZONE := "zone"
const MODE_TDM := "tdm"

## Tank files, in menu order. Strongarm is the starter tank; more join as they are designed.
const TANKS: Array = [
	"res://data/tanks/strongarm.tres",
	"res://data/tanks/wasp.tres",
	"res://data/tanks/hamr-9.tres",
	"res://data/tanks/commander.tres",
	"res://data/tanks/ripoff.tres",
	"res://data/tanks/duo.tres",
	"res://data/tanks/pulse.tres",
	"res://data/tanks/vehement.tres",
	"res://data/tanks/enforcer.tres",
	"res://data/tanks/ghost.tres",
	"res://data/tanks/relentless_tank.tres",
	"res://data/tanks/mirage.tres",
	"res://data/tanks/lockdown.tres",
	"res://data/tanks/scatter.tres",
	"res://data/tanks/paradox.tres",
	"res://data/tanks/demolisher.tres",
	"res://data/tanks/titan.tres",
	"res://data/tanks/mimic.tres",
	"res://data/tanks/ram.tres",
]
## Hull number (index into textures/tanks/numbers.png) each tank wears when the player drives it.
const PLAYER_NUMBERS := {"strongarm": 0, "wasp": 1, "hamr-9": 6, "commander": 15, "ripoff": 0, "duo": 0, "pulse": 2, "vehement": 15, "enforcer": 14, "ghost": 6, "relentless_tank": 15, "mirage": 0, "lockdown": 15, "scatter": 0, "paradox": 11, "demolisher": 7, "titan": 9, "mimic": 3, "ram": 5}
## Bot personalities handed out by slot, so a team of the same tank still plays differently.
const BOT_ROLES: Array = ["capture", "flank", "capture", "capture", "flank"]

const MODES: Array = [
	[MODE_ZONE, "ZONE CONTROL", "Hold the center zone to score. Kills add 3. First to 100, or most points at 5:00."],
	[MODE_TDM, "TEAM DEATHMATCH", "First team to 12 kills wins, or most kills at 5:00."],
]

## Map registry (see README "Adding a map"): one entry per map, in the offline cycle's order.
## id is saved and sent online (keep it stable), name shows on the loading screen and the match
## intro, script is the map's builder (an Arena subclass in scripts/world/maps/).
const MAPS: Array = [
	{"id": "stadium", "name": "Tank Arena", "script": "res://scripts/world/maps/stadium_map.gd",
		"casters": "res://tools/shadow_casters.json"}, # shadow bake input (default tools/maps/<id>_casters.json)
	{"id": "frostgate", "name": "Frostgate", "script": "res://scripts/world/maps/frostgate_map.gd"},
]
## The map the next match builds; set by Net (online: the host's pick) or by the offline cycle.
## main.gd takes it (and clears it) when the match starts. "" = pick.
static var map_id := ""
## The map the current match was built on (tests and Net read it).
static var built_map_id := ""

static var tank_path := "res://data/tanks/strongarm.tres"
static var mode := MODE_ZONE
## The garage's GAME MODE is ONLINE: PLAY opens the online lobby (which picks TDM / Zone itself).
static var play_online := false
## Set by the menu's PLAY button: the next match builds behind the loading screen. Tests
## leave it off and get the whole match built in one go.
static var show_loading := false


const PROFILE_FILE := "user://progress.cfg"


## The player's tag, picked on first launch (empty until then). Kept for multiplayer later.
static func player_tag() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE_FILE) != OK:
		return ""
	return String(cfg.get_value("player", "tag", ""))


static func set_player_tag(tag: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PROFILE_FILE)
	cfg.set_value("player", "tag", tag)
	cfg.save(PROFILE_FILE)


## Empty when the tag is fine, else what is wrong with it.
static func tag_problem(tag: String) -> String:
	if tag.length() < 3:
		return "At least 3 characters"
	if tag.length() > 16:
		return "16 characters at most"
	var re := RegEx.create_from_string("^[A-Za-z0-9_\\-\\.]+$")
	if re.search(tag) == null:
		return "Letters, numbers, _ - . only"
	return ""


static func mode_title(m: String) -> String:
	for e in MODES:
		if e[0] == m:
			return e[1]
	return ""


## A map's registry entry by id; unknown ids get the first map.
static func map_def(id: String) -> Dictionary:
	for m in MAPS:
		if m.id == id:
			return m
	return MAPS[0]


static func map_name(id: String) -> String:
	return String(map_def(id).name)


## Builds (but doesn't add) the arena node of a map; "" or an unknown id gives map #1.
static func make_arena(id := "") -> Arena:
	var d := map_def(id)
	var a: Arena = load(String(d.script)).new()
	a.map_id = String(d.id)
	if a.display_name == "":
		a.display_name = String(d.name)
	return a


## Offline matches play the maps in order; the index is saved in the profile so the cycle
## carries on across sessions. Returns this match's map id and moves the cycle on one.
static func next_offline_map() -> String:
	var cfg := ConfigFile.new()
	cfg.load(PROFILE_FILE)
	var i := int(cfg.get_value("maps", "next", 0))
	var id := String(MAPS[posmod(i, MAPS.size())].id)
	cfg.set_value("maps", "next", posmod(i + 1, MAPS.size()))
	cfg.save(PROFILE_FILE)
	return id


## Online: the host picks a random map for each match.
static func random_map() -> String:
	if OS.get_environment("MAP") != "":
		return String(map_def(OS.get_environment("MAP")).id) # tests: force the host's pick
	return String(MAPS[randi() % MAPS.size()].id)


## The map this match builds: Net's pick online, MAP=<id> in tests, else the offline cycle
## for real matches (the menu's PLAY) and map #1 for headless tests.
static func take_map(online: bool, real_match: bool) -> String:
	var id := map_id
	map_id = ""
	if id == "" and OS.get_environment("MAP") != "":
		id = OS.get_environment("MAP")
	if id == "":
		id = String(MAPS[0].id) if online or not real_match else next_offline_map()
	built_map_id = String(map_def(id).id)
	return built_map_id
