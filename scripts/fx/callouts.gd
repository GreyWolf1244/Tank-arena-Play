class_name Callouts
extends Node
## Crew chief voice: a confident radio voice that reacts to what happens to the player.
## Lines live in audio/voice/<category>_<n>.ogg (ElevenLabs clips Daniel made, see
## audio/SOURCES.md). A category with no file just stays quiet, so lines can be added any time. One line plays at a time; important lines
## (win, loss, kill, death) cut in, chatter waits its turn and each category has a cooldown.

signal spoke(category: String, length: float)

const COOLDOWN := {
	"hit": 14.0, "bounce_in": 16.0, "bounce_out": 18.0, "ally_down": 20.0, "ready": 25.0,
	"kill": 0.0, "double": 0.0, "zone_ours": 15.0, "zone_lost": 15.0, "power": 6.0, "lock": 6.0,
	"respawn": 20.0, ## "Hold on, team. Help is on the way." every respawn, at most once per 20 s
}
## A missing line falls back to a close one (HAMR-9's lock-on uses the Power Play line).
const FALLBACK := {"lock": "power", "double": "kill"}
const URGENT := ["win", "lose", "draw", "dead", "kill", "double", "low_hp", "respawn"]
## End-of-match lines (win_1/win_2 picked at random, lose_1) wait for the final kill to land,
## then the outro music (it starts 1.2 s after the end) is ducked under them.
const END_DELAY := 0.35
const END_LINES := ["win", "lose", "draw"]
const DOUBLE_WINDOW := 8.0
const LOW_HP := 0.3
const GAP := 3.5 ## quiet time after a line before chatter may play

var player: Tank
var game: MatchState
var _lines := {}
var _last := {} ## category -> time it last played
var _last_pick := {}
var _audio: AudioStreamPlayer
var _busy_until := 0.0
var _last_kill := -99.0
var _low_said := false
var _was_ready := false
var _zone := -1
var _said_once := {}
## Cinematics mute the crew chief (scripts/intro): nothing a staged fight does gets a line.
var muted := false
var said := 0 ## lines that got past every check (counted headless too; tests read it)
var suppressed := 0 ## lines asked for while muted


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS ## the match pauses at the end; the win line still plays
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = 1.0
	add_child(_audio)
	# list_directory sees the original file names in exported builds too.
	for f in ResourceLoader.list_directory("res://audio/voice"):
		if not f.ends_with(".ogg"):
			continue
		var cat := f.get_basename().rsplit("_", true, 1)[0]
		var s: AudioStream = load("res://audio/voice/" + f)
		if s:
			_lines.get_or_add(cat, []).append(s)
	Events.shell_hit.connect(_on_hit)
	Events.tank_destroyed.connect(_on_destroyed)
	Events.tank_respawned.connect(_on_respawned)
	Events.ability_used.connect(_on_ability)
	if game:
		game.match_ended.connect(_on_end)
	if player:
		player.hp_changed.connect(_on_hp)
	get_tree().create_timer(1.6).timeout.connect(say.bind("start"))


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func say(cat: String) -> void:
	if muted:
		suppressed += 1
		return
	if not _lines.has(cat) and FALLBACK.has(cat):
		cat = FALLBACK[cat]
	if not _lines.has(cat):
		return
	var t := _now()
	if t - float(_last.get(cat, -999.0)) < float(COOLDOWN.get(cat, 0.0)):
		return
	var urgent := cat in URGENT
	if not urgent and t < _busy_until:
		return
	var arr: Array = _lines[cat]
	var i := randi() % arr.size()
	if arr.size() > 1 and i == int(_last_pick.get(cat, -1)):
		i = (i + 1) % arr.size()
	_last_pick[cat] = i
	_last[cat] = t
	var s: AudioStream = arr[i]
	said += 1
	if DisplayServer.get_name() == "headless":
		return
	_audio.stream = s
	_audio.play()
	_busy_until = t + s.get_length() + GAP
	if cat in END_LINES:
		Music.duck(s.get_length() + 0.2)
	spoke.emit(cat, s.get_length())


## Mute (or unmute) for a cinematic. Muting cuts off whatever is playing.
func set_muted(on: bool) -> void:
	muted = on
	if on and _audio != null:
		_audio.stop()


## Fresh match start: no line playing, every cooldown and one-off cleared, state re-read from
## the match as it is now (so handing over doesn't trigger a "ready" or zone line).
func reset() -> void:
	if _audio != null:
		_audio.stop()
	_last.clear()
	_last_pick.clear()
	_said_once.clear()
	_busy_until = 0.0
	_last_kill = -99.0
	_low_said = false
	_was_ready = player != null and player.alive and player.kit != null and player.kit.is_ready()
	_zone = game.zone_owner if game != null else -1


func _once(cat: String) -> void:
	if not _said_once.has(cat):
		_said_once[cat] = true
		say(cat)


func _process(_d: float) -> void:
	if player == null or game == null or game.over or muted:
		return
	var r := player.alive and player.kit != null and player.kit.is_ready()
	if r and not _was_ready:
		say("ready")
	_was_ready = r
	if not game.is_tdm():
		if game.zone_owner != _zone:
			if game.zone_owner == player.team:
				say("zone_ours")
			elif _zone == player.team:
				say("zone_lost")
			_zone = game.zone_owner
	elif game.kills[player.team] == MatchState.TDM_KILLS - 1:
		_once("one_more")
	if game.time_left <= 30.0 and game.time_left > 25.0:
		_once("thirty")


func _on_hit(info: Dictionary) -> void:
	var target = info.get("target")
	var shooter = info.get("shooter")
	var res: int = info.get("result", -1)
	if target == player and player.alive:
		if res == ArmorMath.Result.PENETRATION and int(info.get("damage", 0)) > 0:
			say("hit")
		elif res >= 0:
			say("bounce_in")
	elif shooter == player and target is Tank and target.team != player.team \
			and res >= 0 and res != ArmorMath.Result.PENETRATION and info.get("source", "") == "":
		say("bounce_out")


func _on_hp(hp: int, max_hp: int) -> void:
	if hp > 0 and not _low_said and float(hp) / max_hp <= LOW_HP:
		_low_said = true
		say("low_hp")


func _on_destroyed(victim: Node, killer: Node) -> void:
	if game != null and game.over:
		return
	if victim == player:
		say("dead")
	elif killer == player and victim is Tank and victim.team != player.team:
		var t := _now()
		say("double" if t - _last_kill < DOUBLE_WINDOW else "kill")
		_last_kill = t
	elif victim is Tank and victim.team == player.team:
		say("ally_down")


func _on_respawned(tank: Node) -> void:
	if game != null and game.over:
		return # a respawn after the final whistle (the outro is running)
	if tank == player:
		_low_said = false
		say("respawn")


func _on_ability(tank: Node, ability_name: String) -> void:
	if tank != player or player.kit == null:
		return
	if ability_name == player.kit.passive_name:
		say("perk")
	elif player.kit.id == "hamr-9":
		say("lock")
	else:
		say("power")


func _on_end(winner: int) -> void:
	_busy_until = 0.0
	_audio.stop() # a chatter line mid-sentence gives way to the result
	await get_tree().create_timer(END_DELAY, true, false, true).timeout
	if not is_inside_tree():
		return
	say("draw" if winner < 0 else ("win" if winner == player.team else "lose"))
