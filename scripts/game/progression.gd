class_name Progression
extends RefCounted
## Tank progression (Daniel's rules, 2026-12-08; tree, numbers and details are Hark's picks).
##
##  - A new player owns Strongarm only and is researching Wasp.
##  - GSL XP from every finished match goes straight into the current research target
##    (no XP wallet). When it reaches the target's cost, the tank unlocks (overflow carries on).
##  - Every unlock (research or shop) offers the next tanks: up to 3 from the "frontier"
##    (tanks with an owned parent and their extra prereqs met, not owned, not in the shop),
##    children of the tank just unlocked first. The one picked becomes the research target,
##    the others go to the SHOP, where they cost GSL Credits (more than researching).
##  - No target and nothing left to offer (all owned, or the rest are in the shop): XP turns
##    into credits at XP_TO_CREDITS.
##
## Saved in user://progress.cfg [progress]: owned, target, xp, shop, offer (pending choice)
## next to credits (same file as Credits.file, so tests point both at their own file). Saves from before this (credits only) start fresh at Strongarm
## and keep their credits. Dev override: ?unlockall=1 (web) / OVERMATCH_UNLOCKALL=1 owns all.

const SECTION := "progress"
const START := "strongarm"
const FIRST_TARGET := "wasp"

## Parent -> children that open up for an offer once the parent is owned.
const TREE := {
	"strongarm": ["wasp"],
	"wasp": ["hamr-9", "commander", "pulse"],
	"hamr-9": ["ghost", "mirage", "vehement"],
	"commander": ["mirage", "duo", "vehement"],
	"pulse": ["ghost", "duo", "lockdown"],
	"ghost": ["enforcer", "ripoff"],
	"mirage": ["ripoff", "relentless_tank"],
	"duo": ["lockdown", "relentless_tank"],
	"vehement": [], "lockdown": [], "relentless_tank": [], "enforcer": [], "ripoff": [],
}
## Extra tanks that must be owned before a tank can be offered (Daniel's example: Vehement).
const REQUIRES := {"vehement": ["hamr-9", "commander"]}

## Research cost in XP and shop price in credits, by tier (Hark's picks).
const XP_COST := {"rare": 800, "epic": 3000, "legendary": 7000, "mythic": 12000}
const SHOP_PRICE := {"rare": 1600, "epic": 6000, "legendary": 14000, "mythic": 24000}
const XP_TO_CREDITS := 0.5

## GSL XP per match (same events as Credits).
const FINISH := 120
const WIN := 120
const DRAW := 60
const PER_KILL := 35
const PER_ASSIST := 15
const PER_100_DAMAGE := 8
const PER_10S_ZONE := 6
const MVP := 80

## One-line pitch on the offer cards and in the shop.
const BLURB := {
	"strongarm": "All-rounder. Stack marks, then halve your reload.",
	"wasp": "Fast light tank. Launches a hunter drone.",
	"hamr-9": "Magazine gun. Locks every enemy and drops 3 missiles.",
	"commander": "Heavy assault. Triple-shell volley and roof rockets.",
	"pulse": "Medic. Heals every ally nearby for up to 500 HP.",
	"ghost": "Flanker. Turns invisible for 8 s and heals while hidden.",
	"mirage": "Chain-gun APC. Sends out two holograms of itself.",
	"vehement": "Huge heavy. Sticky mines and burning overcharged shells.",
	"duo": "Striker. Calls in the Skyguard attack helicopter.",
	"lockdown": "Sniper. Locks its legs for a 2.5x shot through walls.",
	"relentless_tank": "Heavy modern. EMP blast and a roof chain gun.",
	"enforcer": "Medium. Tread clamp and electric shells that stun.",
	"ripoff": "Minigun light. Steers a 1000-damage missile.",
}

## Tanks unlocked since the garage last showed them (toast + offer popup).
static var just_unlocked: Array = []
## XP result of the last match, for the garage.
static var last_result := {}
static var _unlockall := -1
static var _data_cache := {}


# ------------------------------------------------------------------ data

static func all_keys() -> Array:
	var out := []
	for p in GameConfig.TANKS:
		out.append(_key_of_path(p))
	return out


static func _key_of_path(p: String) -> String:
	return p.get_file().get_basename()


static func data(key: String) -> TankData:
	if _data_cache.has(key):
		return _data_cache[key]
	var p := "res://data/tanks/%s.tres" % key
	var d: TankData = load(p) if ResourceLoader.exists(p) else null
	_data_cache[key] = d
	return d


static func tier_of(key: String) -> String:
	var d := data(key)
	return d.tier if d != null else "rare"


static func display(key: String) -> String:
	var d := data(key)
	return d.display_name.to_upper() if d != null else key.to_upper()


static func xp_cost(key: String) -> int:
	return int(XP_COST.get(tier_of(key), 3000))


static func shop_price(key: String) -> int:
	return int(SHOP_PRICE.get(tier_of(key), 6000))


static func parents_of(key: String) -> Array:
	var out := []
	for p in TREE:
		if key in TREE[p]:
			out.append(p)
	return out


# ------------------------------------------------------------------ state

static func unlock_all() -> bool:
	if _unlockall < 0:
		_unlockall = 0
		if OS.get_environment("OVERMATCH_UNLOCKALL") == "1":
			_unlockall = 1
		elif OS.has_feature("web"):
			var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('unlockall') || ''", true)
			if q is String and q == "1":
				_unlockall = 1
	return _unlockall == 1


## Tests: force the override on or off (-1 = read env/URL again).
static func set_unlock_all(v: int) -> void:
	_unlockall = v


static func _load() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(Credits.file)
	var owned: Array = cfg.get_value(SECTION, "owned", [])
	var st := {
		"owned": owned.duplicate(),
		"target": String(cfg.get_value(SECTION, "target", "")),
		"xp": int(cfg.get_value(SECTION, "xp", 0)),
		"shop": (cfg.get_value(SECTION, "shop", []) as Array).duplicate(),
		"offer": (cfg.get_value(SECTION, "offer", []) as Array).duplicate(),
	}
	if owned.is_empty(): # fresh profile, or a save from before progression: start at Strongarm
		st.owned = [START]
		st.target = FIRST_TARGET
		st.xp = 0
		st.shop = []
		st.offer = []
	return st


static func _save(st: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Credits.file) # keep credits, [player] tag
	cfg.set_value(SECTION, "owned", st.owned)
	cfg.set_value(SECTION, "target", st.target)
	cfg.set_value(SECTION, "xp", st.xp)
	cfg.set_value(SECTION, "shop", st.shop)
	cfg.set_value(SECTION, "offer", st.offer)
	cfg.save(Credits.file)


static func state() -> Dictionary:
	return _load()


static func owns(key: String) -> bool:
	return unlock_all() or key in _load().owned


static func owns_path(path: String) -> bool:
	return owns(_key_of_path(path))


static func target() -> String:
	return "" if unlock_all() else String(_load().target)


static func xp() -> int:
	return int(_load().xp)


static func shop() -> Array:
	return [] if unlock_all() else _load().shop


static func pending_offer() -> Array:
	return [] if unlock_all() else _load().offer


## A path to an owned tank (the given one if owned, else the first owned in menu order).
static func owned_path_or_default(path: String) -> String:
	if owns_path(path):
		return path
	for p in GameConfig.TANKS:
		if owns_path(p):
			return p
	return GameConfig.TANKS[0]


## "owned" | "research" | "offer" | "shop" | "locked"
static func status(key: String) -> String:
	if unlock_all():
		return "owned"
	var st := _load()
	if key in st.owned:
		return "owned"
	if key == st.target:
		return "research"
	if key in st.offer:
		return "offer"
	if key in st.shop:
		return "shop"
	return "locked"


## Short text for the garage on a tank that isn't owned.
static func lock_reason(key: String) -> String:
	var st := _load()
	var need: Array = []
	var ps := parents_of(key)
	var any_parent := false
	for p in ps:
		if p in st.owned:
			any_parent = true
	if not any_parent and not ps.is_empty() and not REQUIRES.has(key): # REQUIRES names the parents
		var names := PackedStringArray()
		for p in ps:
			names.append(display(p))
		need.append(" or ".join(names))
	for r in REQUIRES.get(key, []):
		if not r in st.owned:
			need.append(display(r))
	if need.is_empty():
		return "LOCKED - unlock another tank to get it offered"
	return "LOCKED - needs " + " + ".join(PackedStringArray(need))


static func _offerable(st: Dictionary, key: String) -> bool:
	if key in st.owned or key in st.shop or key == st.target or key in st.offer:
		return false
	var parent_ok := false
	for p in parents_of(key):
		if p in st.owned:
			parent_ok = true
	if not parent_ok:
		return false
	for r in REQUIRES.get(key, []):
		if not r in st.owned:
			return false
	return true


static func frontier(st: Dictionary = {}) -> Array:
	if st.is_empty():
		st = _load()
	var out := []
	for k in all_keys():
		if _offerable(st, k):
			out.append(k)
	return out


## Up to 3 frontier tanks, children of `just` first, then the rest in menu order.
static func _make_offer(st: Dictionary, just: String) -> Array:
	var fr := frontier(st)
	var out := []
	for k in TREE.get(just, []):
		if k in fr and out.size() < 3:
			out.append(k)
	for k in fr:
		if not k in out and out.size() < 3:
			out.append(k)
	return out


## Unlocks `key` in st and sets up what comes next. Returns nothing; mutates st.
static func _unlock(st: Dictionary, key: String) -> void:
	if not key in st.owned:
		st.owned.append(key)
	st.shop.erase(key)
	st.offer.erase(key)
	if st.target == key:
		st.target = ""
	just_unlocked.append(key)
	if st.target == "" and st.offer.is_empty():
		st.offer = _make_offer(st, key)


## Puts XP into the target, unlocking (and carrying overflow) as costs are met. With no target
## and no choice pending, XP becomes credits. Returns {unlocked: [], converted: credits}.
static func _apply_xp(st: Dictionary, amount: int) -> Dictionary:
	var res := {"unlocked": [], "converted": 0}
	st.xp = int(st.xp) + amount
	var guard := 0
	while st.target != "" and int(st.xp) >= xp_cost(st.target) and guard < 20:
		guard += 1
		var k: String = st.target
		st.xp = int(st.xp) - xp_cost(k)
		_unlock(st, k)
		res.unlocked.append(k)
	if st.target == "" and st.offer.is_empty() and int(st.xp) > 0:
		var c := int(floor(int(st.xp) * XP_TO_CREDITS))
		res.converted = c
		st.xp = 0
		if c > 0:
			Credits._save_total(Credits.total() + c)
			Credits.pending_tick += c
	return res


## Adds XP from outside a match (tests, tools). Saves.
static func add_xp(amount: int) -> Dictionary:
	var st := _load()
	var r := _apply_xp(st, amount)
	_save(st)
	return r


## The player picks one of the offered tanks: it becomes the research target, the rest go to
## the shop. Banked XP flows into it at once (may unlock it straight away).
static func pick(key: String) -> bool:
	var st := _load()
	if not key in st.offer:
		return false
	for k in st.offer:
		if k != key and not k in st.shop and not k in st.owned:
			st.shop.append(k)
	st.offer = []
	st.target = key
	_apply_xp(st, 0)
	_save(st)
	return true


## Buys a shop tank with credits. False when it isn't in the shop or credits fall short.
static func buy(key: String) -> bool:
	var st := _load()
	if not key in st.shop:
		return false
	var price := shop_price(key)
	if Credits.total() < price:
		return false
	Credits._save_total(Credits.total() - price)
	_unlock(st, key)
	_save(st)
	return true


# ------------------------------------------------------------------ match XP

## What the player earned this match, without applying it: {lines, total}.
static func compute(game: MatchState, player: Tank) -> Dictionary:
	var lines: Array = []
	if game == null or player == null:
		return {"lines": lines, "total": 0}
	var st: Dictionary = game.stat_of(player)
	lines.append(["MATCH", FINISH])
	if game.winner == player.team:
		lines.append(["VICTORY", WIN])
	elif game.winner == -1:
		lines.append(["DRAW", DRAW])
	var kills: int = st.get("kills", 0)
	if kills > 0:
		lines.append(["KILLS", kills * PER_KILL])
	var assists: int = st.get("assists", 0)
	if assists > 0:
		lines.append(["ASSISTS", assists * PER_ASSIST])
	var dmg: int = st.get("damage", 0)
	if dmg >= 100:
		lines.append(["DAMAGE", (dmg / 100) * PER_100_DAMAGE])
	if not game.is_tdm():
		var zs := int(st.get("zone", 0.0))
		if zs >= 10:
			lines.append(["ZONE", (zs / 10) * PER_10S_ZONE])
	if game.mvp(player.team) == player:
		lines.append(["MVP", MVP])
	var sum := 0
	for l in lines:
		sum += int(l[1])
	return {"lines": lines, "total": sum}


## Applies the match XP once (MatchState.xp_result). Unfinished (quit with Q) = 0.
## Result: {total, target (the tank it went toward), xp, cost, unlocked: [], converted}.
static func award(game: MatchState, player: Tank) -> Dictionary:
	if game == null or not game.over:
		return {"lines": [], "total": 0, "target": "", "xp": 0, "cost": 0, "unlocked": [], "converted": 0}
	if not game.xp_result.is_empty():
		return game.xp_result
	var r := compute(game, player)
	if unlock_all():
		r.merge({"target": "", "xp": 0, "cost": 0, "unlocked": [], "converted": 0})
		game.xp_result = r
		last_result = r
		return r
	var st := _load()
	var toward: String = st.target
	var a := _apply_xp(st, int(r.total))
	_save(st)
	r.target = toward
	r.unlocked = a.unlocked
	r.converted = a.converted
	# Progress shown for the tank the XP went toward (full when it unlocked).
	r.cost = xp_cost(toward) if toward != "" else 0
	r.xp = r.cost if toward in a.unlocked else int(st.xp)
	game.xp_result = r
	last_result = r
	return r


## One line for result screens: "+420 XP toward WASP  640/800", "WASP UNLOCKED!" etc.
static func result_line(r: Dictionary) -> String:
	if r.is_empty() or int(r.get("total", 0)) <= 0:
		return ""
	var t := int(r.total)
	if String(r.get("target", "")) == "":
		if int(r.get("converted", 0)) > 0:
			return "+%d XP  =  +%s GSL CREDITS (nothing to research)" % [t, Credits.fmt(int(r.converted))]
		return "+%d XP" % t
	var name := display(r.target)
	if r.target in r.get("unlocked", []):
		return "+%d XP toward %s  -  %s UNLOCKED!" % [t, name, name]
	return "+%d XP toward %s  %s / %s" % [t, name, Credits.fmt(int(r.xp)), Credits.fmt(int(r.cost))]
