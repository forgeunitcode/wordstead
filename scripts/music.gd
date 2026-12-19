class_name Music
extends AudioStreamPlayer

## The homestead's music, looping quietly under everything. `level` is the player's setting,
## 0 (off) to 1; even at 1 it stays under the sound effects.
##
## The tune is made by tools/make_music.gd. Each homestead can have its own: add its file to
## TRACKS and call play_for() with its name.

const TRACKS := {"farm": "res://assets/music/farm.wav"}
const LOUDEST := 0.55  ## how loud "all the way up" is, so it never drowns the game

var level := 0.5:
	set(v):
		level = clampf(v, 0.0, 1.0)
		_apply()

var _track := ""


func _ready() -> void:
	bus = "Master"
	_apply()


func play_for(homestead: String) -> void:
	if homestead == _track and playing:
		return
	_track = homestead
	stream = load(TRACKS.get(homestead, TRACKS["farm"]))
	_apply()


func _apply() -> void:
	if not is_inside_tree():
		return
	if level <= 0.0:
		stream_paused = true
		return
	volume_db = linear_to_db(level * LOUDEST)
	if stream == null:
		return
	if not playing:
		play()
	stream_paused = false
