class_name Progression
extends RefCounted
## Tank progression (Daniel's rules, 2026-12-08; tree, numbers and details are Hark's picks).
##
##  - A new player owns Strongarm only and is researching Wasp.
##  - GSL XP from every finished match goes straight into the current research target
##    (no XP wallet). When it reaches the target's cost the tank is READY TO UNLOCK; the player
##    unlocks it by clicking it on the Progression page (unlock_ready, Daniel 2026-12-09). Nothing
##    unlocks on its own. While a tank waits, XP keeps banking on it; on unlock the overflow
##    (xp - cost) carries into the next pick and can make that one READY straight away (Hark's pick).
##  - Every unlock (research or shop) offers the next tanks: up to 3 from the "frontier"
##    (tanks with an owned parent and their extra prereqs met, not owned, not in the shop),
##    children of the tank just unlocked first. The one picked becomes the research target,
##    the others go to the SHOP, where they cost GSL Credits (more than researching).
##  - When the tree's regular offers run out, the branch tanks (Scatter, Demolisher) are offered
##    together, one per branch (see BRANCH).
##  - No target and nothing left to offer (all owned, Scatter included, or the rest are in the
##    shop): XP turns into credits at XP_TO_CREDITS.
##
## Saved in user://progress.cfg [progress]: owned, target, xp, shop, offer (pending choice),
## sets (every offer made, in order: [{after, tanks}], for the Progression page cards)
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
	"vehement": [], "demolisher": ["ram"], "lockdown": [], "relentless_tank": [], "enforcer": [], "ripoff": [],
	"scatter": ["titan"], "paradox": [], "titan": ["mimic"], "mimic": [], "ram": ["paradox"],
}
## Extra tanks that must be owned before a tank can be offered (Daniel's example: Vehement).
const REQUIRES := {"vehement": ["hamr-9", "commander"]}
## The tree splits once it is finished (Daniel, 2026-12-09): once the tree has no more offers
## to make, the player chooses between two branches. BRANCH holds the first tank of each branch
## that exists; Scatter is one of them. The other branch has no tank yet and shows on the
## Progression page as a locked COMING SOON slot (BRANCH_SOON, never offered or unlockable).
## A branch tank is offered once the regular offers run out (Daniel, 2026-12-11; tree_exhausted):
## every tree tank is owned or was skipped into the shop (or can't be offered any more), with none
## pending as an offer or the research target. Shop tanks don't have to be bought first. Cost and price follow its tier like every other tank
## (Scatter is Mythic since Daniel 2026-12-26: 10000 XP / 20000 credits; it was Legendary before).
## BRANCH[0] fills lane A of the split card, BRANCH[1] lane B; with only one tank here lane B is
## the locked COMING SOON slot (BRANCH_SOON).
## Daniel, 2026-12-17: the Demolisher is branch B and Paradox is bumped back behind it: Paradox
## is offered once the Demolisher is owned (TREE "demolisher" -> "paradox") and sits second in
## lane B on the split card (LANE_B_MORE). It is not a tree tank (tree_keys) and not offered with
## the split.
const BRANCH := ["scatter", "demolisher"]
## Hark's pick (2026-12-19): the Ram sits between the Demolisher and Paradox in lane B (TREE
## "demolisher" -> "ram" -> "paradox"); Paradox stays the Mythic finale.
const LANE_B_MORE := ["ram", "paradox"]
## Hark's pick (2026-12-18): the Titan sits behind Scatter in lane A, the way Paradox sits behind
## the Demolisher in lane B: offered once Scatter is owned (TREE "scatter" -> "titan"), second in
## lane A on the split card, not a tree tank and not offered with the split.
## Hark's pick (2026-12-18): the Mimic sits behind the Titan in lane A (TREE "titan" -> "mimic").
const LANE_A_MORE := ["titan", "mimic"]
const BRANCH_SOON := "coming_soon"

## Research cost in XP and shop price in credits, by tier (Hark's picks).
## Mythic (Paradox, the first; Scatter since 2026-12-26): 10000 XP / 20000 credits (Hark's picks, 2026-12-15).
const XP_COST := {"rare": 800, "epic": 3000, "legendary": 7000, "mythic": 10000}
const SHOP_PRICE := {"rare": 1600, "epic": 6000, "legendary": 14000, "mythic": 20000}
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
	"scatter": "Mythic shotgun suppressor. Five pellets a shot, four diving rockets.",
	"titan": "Superheavy. Folds out walls: front and sides untouchable, allies shielded; every hit taken speeds up its reload.",
	"ram": "Ramming heavy. Thrusters for a burst of speed; boosted rams explode for extra damage.",
	"mimic": "Adaptive assault. Copies the class of the last tank that hit it; each use lasts longer.",
	"demolisher": "Assault. Rides a missile swarm down from a bomber; shells set targets ablaze.",
	"paradox": "Mythic medium. Rewinds to a timestamp and leaves an exploding afterimage.",
}

## Tanks unlocked since the garage last showed them (toast + offer popup).
static var just_unlocked: Array = []
## XP result of the last match, for the garage.
static var last_result := {}
## The last finished match's XP result until the garage's post-match window takes it.
static var match_window := {}
static var _unlockall := -1
static var _data_cache := {}


# ------------------------------------------------------------------ data

static func all_keys() -> Array:
	var out := []
	for p in GameConfig.TANKS:
		out.append(_key_of_path(p))
	return out


## The tanks of the tree before the split (every tank but the branch tanks).
static func tree_keys() -> Array:
	var out := []
	for k in all_keys():
		if not k in BRANCH and not k in LANE_B_MORE and not k in LANE_A_MORE:
			out.append(k)
	return out


## True when the tree has no more regular offers to make (the branch can be offered): no tree
## tank is the research target or in a pending offer, and none can be offered any more (each is
## owned, in the shop, or out of reach, e.g. Vehement with Commander still in the shop).
## Buying the shop tanks is not needed (Daniel, 2026-12-11).
static func tree_exhausted(st: Dictionary = {}) -> bool:
	if st.is_empty():
		st = _load()
	for k in tree_keys():
		if k == st.target or k in st.offer:
			return false
		if _offerable_regular(st, k):
			return false
	return true


## True when every tank of the tree before the split is owned.
## The branches still to come (shown as COMING SOON): lane B while BRANCH has a single tank.
static func branch_soon() -> Array:
	return [BRANCH_SOON] if BRANCH.size() < 2 else []


static func tree_complete(st: Dictionary = {}) -> bool:
	if st.is_empty():
		st = _load()
	for k in tree_keys():
		if not k in st.owned:
			return false
	return true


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
		"sets": [],
	}
	if owned.is_empty(): # fresh profile, or a save from before progression: start at Strongarm
		st.owned = [START]
		st.target = FIRST_TARGET
		st.xp = 0
		st.shop = []
		st.offer = []
	elif cfg.has_section_key(SECTION, "sets"):
		for e in cfg.get_value(SECTION, "sets", []):
			if e is Dictionary and e.has("tanks"):
				st.sets.append({"after": String(e.get("after", "")), "tanks": (e.tanks as Array).duplicate()})
	else:
		st.sets = _rebuild_sets(st)
	# A save whose tree has no offers left (finished before the split existed, or with tanks
	# left in the shop from before the 2026-12-11 rule): offer the branch now, so the XP banks on
	# it instead of turning into credits.
	if st.target == "" and st.offer.is_empty() and tree_exhausted(st):
		var fr := frontier(st)
		if not fr.is_empty():
			st.offer = fr.duplicate()
			st.sets.append({"after": "", "tanks": fr.duplicate()})
	return st


## Saves from before the sets were recorded (0f1f6c9..): the tanks seen so far (owned, in the
## shop, the target) in tree order, in sets of 3, then the pending offer.
static func _rebuild_sets(st: Dictionary) -> Array:
	var seen: Array = []
	for k in tree_order():
		if k == START or k == FIRST_TARGET or k in st.offer:
			continue
		if k in st.owned or k in st.shop or k == st.target:
			seen.append(k)
	var out: Array = []
	var i := 0
	while i < seen.size():
		out.append({"after": "", "tanks": seen.slice(i, i + 3)})
		i += 3
	if not st.offer.is_empty():
		out.append({"after": "", "tanks": st.offer.duplicate()})
	return out


static func _save(st: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Credits.file) # keep credits, [player] tag
	cfg.set_value(SECTION, "owned", st.owned)
	cfg.set_value(SECTION, "target", st.target)
	cfg.set_value(SECTION, "xp", st.xp)
	cfg.set_value(SECTION, "shop", st.shop)
	cfg.set_value(SECTION, "offer", st.offer)
	cfg.set_value(SECTION, "sets", st.get("sets", []))
	cfg.save(Credits.file)


static func state() -> Dictionary:
	return _load()


static func owns(key: String) -> bool:
	if key == BRANCH_SOON:
		return false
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


## True when the research target has all its XP and waits for the player to unlock it.
static func is_ready() -> bool:
	if unlock_all():
		return false
	var st := _load()
	return st.target != "" and int(st.xp) >= xp_cost(st.target)


## "owned" | "ready" | "research" | "offer" | "shop" | "locked"
static func status(key: String) -> String:
	if key == BRANCH_SOON:
		return "locked" # the branch still to come: never offered, never unlocked
	if unlock_all():
		return "owned"
	var st := _load()
	if key in st.owned:
		return "owned"
	if key == st.target:
		return "ready" if int(st.xp) >= xp_cost(key) else "research"
	if key in st.offer:
		return "offer"
	if key in st.shop:
		return "shop"
	return "locked"


## Short text for the garage on a tank that isn't owned.
static func lock_reason(key: String) -> String:
	var st := _load()
	if key in BRANCH or key == BRANCH_SOON:
		if key == BRANCH_SOON:
			return "LOCKED - coming soon"
		var have := 0
		var keys := tree_keys()
		for k in keys:
			have += int(k in st.owned or k in st.shop)
		return "LOCKED - get through every offer in the tree first (%d/%d)" % [have, keys.size()]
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
	if key == BRANCH_SOON or data(key) == null:
		return false
	if key in BRANCH:
		return tree_exhausted(st)
	return _offerable_regular(st, key)


## A tree tank (not a branch tank) that can go into the next offer: not owned, in the shop,
## the target or already offered, with an owned parent and its REQUIRES owned.
static func _offerable_regular(st: Dictionary, key: String) -> bool:
	if key in BRANCH or key == BRANCH_SOON or data(key) == null:
		return false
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


## Unlocks `key` in st and sets up what comes next (a new offer, recorded in st.sets).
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
		if not st.offer.is_empty():
			if not st.has("sets"):
				st.sets = []
			st.sets.append({"after": key, "tanks": st.offer.duplicate()})


## Puts XP into the target. It never unlocks anything: at the cost the target is READY and
## waits for unlock_ready(); XP keeps banking on it meanwhile. With no target and no choice
## pending, XP becomes credits. Returns {unlocked: [] (always empty now), ready, converted}.
static func _apply_xp(st: Dictionary, amount: int) -> Dictionary:
	var res := {"unlocked": [], "ready": false, "converted": 0}
	st.xp = int(st.xp) + amount
	res.ready = st.target != "" and int(st.xp) >= xp_cost(st.target)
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


## Unlocks the READY research target (the player clicked it on the Progression page). The XP
## over the cost stays banked for the next pick. Returns the key, or "" when nothing is ready.
static func unlock_ready() -> String:
	if unlock_all():
		return ""
	var st := _load()
	var k: String = st.target
	if k == "" or int(st.xp) < xp_cost(k):
		return ""
	st.xp = int(st.xp) - xp_cost(k)
	_unlock(st, k)
	_apply_xp(st, 0) # nothing left to offer: the overflow turns into credits
	_save(st)
	return k


## The player picks one of the offered tanks: it becomes the research target, the rest go to
## the shop. Banked XP flows into it at once (it may be READY straight away, never unlocked).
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
		r.merge({"target": "", "xp": 0, "xp_before": 0, "cost": 0, "unlocked": [], "ready": false, "converted": 0, "offer_pending": false})
		game.xp_result = r
		last_result = r
		match_window = r.duplicate()
		return r
	var st := _load()
	var toward: String = st.target
	r.xp_before = int(st.xp)
	var a := _apply_xp(st, int(r.total))
	_save(st)
	r.target = toward
	r.unlocked = a.unlocked
	r.converted = a.converted
	r.ready = a.ready
	r.offer_pending = not st.offer.is_empty()
	r.cost = xp_cost(toward) if toward != "" else 0
	r.xp = int(st.xp) # may be over the cost while the tank waits to be unlocked
	game.xp_result = r
	last_result = r
	match_window = r.duplicate()
	return r


## The garage's post-match XP window takes the last finished match's result once.
static func take_match_window() -> Dictionary:
	var r := match_window
	match_window = {}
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
	if bool(r.get("ready", false)):
		return "+%d XP toward %s  -  READY TO UNLOCK!" % [t, name]
	return "+%d XP toward %s  %s / %s" % [t, name, Credits.fmt(int(r.xp)), Credits.fmt(int(r.cost))]


# ------------------------------------------------------------------ Progression page cards

## Every tank, breadth first from Strongarm (menu order for anything off the tree).
static func tree_order() -> Array:
	var order: Array = []
	var q: Array = [START]
	while not q.is_empty():
		var k: String = q.pop_front()
		if k in order:
			continue
		order.append(k)
		q.append_array(TREE.get(k, []))
	for k in all_keys():
		if not k in order:
			order.append(k)
	return order


## The Progression page's cards, in order: STARTER (Strongarm), FIRST RESEARCH (Wasp), every
## offer made so far (st.sets), the next offer as it would come once the current target unlocks
## (kind "next"), then the tanks not met yet in sets of 3 in tree order (kind "later").
## Each: {kind, after, keys}.
static func cards() -> Array:
	var st := _load()
	var out: Array = [{"kind": "starter", "after": "", "keys": [START]}, {"kind": "first", "after": START, "keys": [FIRST_TARGET]}]
	var seen: Array = [START, FIRST_TARGET]
	seen.append_array(BRANCH) # the branch tanks always sit on the split card at the end
	seen.append_array(LANE_A_MORE) # ...and the tanks behind them in lane A
	seen.append_array(LANE_B_MORE) # ...and in lane B
	for e in st.sets:
		var keys: Array = []
		for k in e.tanks:
			if not k in seen and data(k) != null:
				keys.append(k)
				seen.append(k)
		if not keys.is_empty():
			out.append({"kind": "offer", "after": String(e.after), "keys": keys})
	if st.target != "" and not unlock_all():
		var c := st.duplicate(true)
		c.owned.append(st.target)
		c.target = ""
		c.offer = []
		var nxt: Array = []
		for k in _make_offer(c, st.target):
			if not k in seen:
				nxt.append(k)
				seen.append(k)
		if not nxt.is_empty():
			out.append({"kind": "next", "after": String(st.target), "keys": nxt})
	var rest: Array = []
	for k in tree_order():
		if not k in seen:
			rest.append(k)
	var i := 0
	while i < rest.size():
		out.append({"kind": "later", "after": "", "keys": rest.slice(i, i + 3)})
		i += 3
	# The split after the full tree: one card with a lane per branch (the page draws the track
	# forking into them). keys = the branch tanks that exist; soon = branches still to come.
	# keys: lane A's tanks then lane B's; lanes: the same split per lane.
	var lane_a: Array = [BRANCH[0]] + LANE_A_MORE
	var lane_b: Array = (BRANCH.slice(1) + LANE_B_MORE) if BRANCH.size() > 1 else []
	out.append({"kind": "branch", "after": "", "keys": lane_a + lane_b, "lanes": [lane_a, lane_b], "soon": branch_soon()})
	return out


## Where the research stands on the cards: index of the card being worked on plus how far
## through it (0..1); cards before it are done. With nothing to research: just past the last
## card holding an owned tank.
static func track_progress(list: Array = []) -> float:
	if list.is_empty():
		list = cards()
	if unlock_all():
		return float(list.size())
	var st := _load()
	for i in list.size():
		var keys: Array = list[i].keys
		if st.target != "" and st.target in keys: # (a READY card stays just short of the next one)
			return i + clampf(float(st.xp) / xp_cost(st.target), 0.0, 0.9999)
		if not st.offer.is_empty() and st.offer[0] in keys:
			return float(i)
	var last := 0
	for i in list.size():
		for k in list[i].keys:
			if k in st.owned:
				last = i
	return last + 1.0
