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
