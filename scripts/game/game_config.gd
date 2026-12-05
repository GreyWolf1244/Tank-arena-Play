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
]
## Hull number (index into textures/tanks/numbers.png) each tank wears when the player drives it.
const PLAYER_NUMBERS := {"strongarm": 0, "wasp": 1, "hamr-9": 6, "commander": 15, "ripoff": 0, "duo": 0}
## Bot personalities handed out by slot, so a team of the same tank still plays differently.
const BOT_ROLES: Array = ["capture", "flank", "capture", "capture", "flank"]

const MODES: Array = [
	[MODE_ZONE, "ZONE CONTROL", "Hold the center zone to score. Kills add 3. First to 100, or most points at 5:00."],
	[MODE_TDM, "TEAM DEATHMATCH", "First team to 12 kills wins, or most kills at 5:00."],
]

static var tank_path := "res://data/tanks/strongarm.tres"
static var mode := MODE_ZONE
## Set by the menu's PLAY button: the next match builds behind the loading screen. Tests
## leave it off and get the whole match built in one go.
static var show_loading := false


static func mode_title(m: String) -> String:
	for e in MODES:
		if e[0] == m:
			return e[1]
	return ""
