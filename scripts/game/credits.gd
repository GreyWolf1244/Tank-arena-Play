class_name Credits
extends RefCounted
## GSL Credits (Daniel, 2026-12-07): the start of progression. They don't buy anything yet.
## Earned once at the end of every match the player sees through, from how it went; kept in
## user://progress.cfg under [progress] credits (next to [player] tag).
##
## Formula (Hark's pick; round numbers, a typical match lands around 150-400):
##   finished the match   +100
##   win +100 / draw +50 / loss +0
##   each kill            +25
##   each assist          +10   (damaged a tank in the 10 s before a teammate killed it)
##   damage dealt         +5 per full 100 HP
##   Zone Control only:   +5 per full 10 s inside the zone
##   team MVP             +50
## The total is rounded to the nearest 5. Quitting a match early with Q earns nothing (Hark's
## pick: no partial pay for leaving), and a match pays out only once (MatchState.credits_result).

const SECTION := "progress"
const KEY := "credits"
const FINISH := 100
const WIN := 100
const DRAW := 50
const PER_KILL := 25
const PER_ASSIST := 10
const PER_100_DAMAGE := 5
const PER_10S_ZONE := 5
const MVP := 50
const ASSIST_WINDOW := 10.0 ## s: damage this recent counts as an assist when someone else kills

## Where the total lives (tests point it at their own file).
static var file := GameConfig.PROFILE_FILE
## Credits from the match just finished, not yet shown ticking up in the garage.
static var pending_tick := 0


static func total() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return 0
	return int(cfg.get_value(SECTION, KEY, 0))


static func _save_total(n: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(file) # keep [player] tag and anything else in the file
	cfg.set_value(SECTION, KEY, n)
	cfg.save(file)


## What the player earned this match, without paying it: {lines: [[label, detail, amount]], total}.
static func compute(game: MatchState, player: Tank) -> Dictionary:
	var lines: Array = []
	if game == null or player == null:
		return {"lines": lines, "total": 0}
	var st: Dictionary = game.stat_of(player)
	lines.append(["MATCH", "finished", FINISH])
	if game.winner == player.team:
		lines.append(["VICTORY", "", WIN])
	elif game.winner == -1:
		lines.append(["DRAW", "", DRAW])
	var kills: int = st.get("kills", 0)
	if kills > 0:
		lines.append(["KILLS", "x%d" % kills, kills * PER_KILL])
	var assists: int = st.get("assists", 0)
	if assists > 0:
		lines.append(["ASSISTS", "x%d" % assists, assists * PER_ASSIST])
	var dmg: int = st.get("damage", 0)
	if dmg >= 100:
		lines.append(["DAMAGE", "%d HP" % dmg, (dmg / 100) * PER_100_DAMAGE])
	if not game.is_tdm():
		var zs := int(st.get("zone", 0.0))
		if zs >= 10:
			lines.append(["ZONE", "%d s" % zs, (zs / 10) * PER_10S_ZONE])
	if game.mvp(player.team) == player:
		lines.append(["MVP", "", MVP])
	var sum := 0
	for l in lines:
		sum += int(l[2])
	return {"lines": lines, "total": int(round(sum / 5.0)) * 5}


## Pays the match out once (a second call returns the same result without paying again).
static func award(game: MatchState, player: Tank) -> Dictionary:
	if game == null or not game.over:
		return {"lines": [], "total": 0} # only a finished match pays (quitting early with Q: nothing)
	if not game.credits_result.is_empty():
		return game.credits_result
	var r := compute(game, player)
	game.credits_result = r
	if r.total > 0:
		_save_total(total() + int(r.total))
		pending_tick += int(r.total)
	return r


## "1,250" style.
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
