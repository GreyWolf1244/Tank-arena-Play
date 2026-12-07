extends Node
## Background music that survives scene changes: garage music in the menu, sport music
## over the loading screen (it fades out as the match starts). Crossfades between tracks.

const TRACKS := {
	"garage": "res://audio/music/garage.ogg",
	"loading": "res://audio/music/loading.ogg",
}
const VOLUME_DB := -9.0

var _player: AudioStreamPlayer
var _current := ""
var _tween: Tween


const BUS := "Music"
const DUCK_DB := -11.0 ## how far the music dips under a crew chief line (duck())

var _duck_tween: Tween
var _duck_until := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Music gets its own bus so a voice line can duck it without fighting the track fades.
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")


## Dips the music by DUCK_DB for `seconds` (a voice line over it), then brings it back.
## Overlapping calls extend the dip.
func duck(seconds: float, db := DUCK_DB, fade_in := 0.25, fade_out := 0.9) -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_duck_until = maxf(_duck_until, now + seconds)
	if _duck_tween != null:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_bus_db, AudioServer.get_bus_volume_db(i), db, fade_in)
	_duck_tween.tween_interval(maxf(_duck_until - now - fade_in, 0.0))
	_duck_tween.tween_method(_set_bus_db, db, 0.0, fade_out)


func _set_bus_db(v: float) -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, v)


func bus_db() -> float:
	var i := AudioServer.get_bus_index(BUS)
	return AudioServer.get_bus_volume_db(i) if i >= 0 else 0.0


## Starts a track (looping) unless it's already playing; fades the old one out first.
func play(track: String, fade := 0.8) -> void:
	if track == _current and _player != null and _player.playing:
		return
	var path: String = TRACKS.get(track, "")
	if path == "" or not ResourceLoader.exists(path):
		return
	_current = track
	_fade_out_old(fade * 0.6)
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.volume_db = -40.0
	_player.bus = BUS
	add_child(_player)
	_player.play()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", VOLUME_DB, fade)


func stop(fade := 1.2) -> void:
	_current = ""
	_fade_out_old(fade)
	_player = null


func _fade_out_old(fade: float) -> void:
	if _player == null:
		return
	var old := _player
	var tw := create_tween()
	tw.tween_property(old, "volume_db", -50.0, maxf(fade, 0.05))
	tw.tween_callback(old.queue_free)
