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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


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
