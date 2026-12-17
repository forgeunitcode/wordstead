class_name Sfx
extends Node

## Small soft sounds, made in code when the game starts: no sound files to load.

var enabled := true
var _players: Array[AudioStreamPlayer] = []
var _streams := {}

const RATE := 22050


func _ready() -> void:
	_streams["tick"] = _tone([1046.5], 0.035, 0.10)
	_streams["new"] = _tone([659.25, 880.0], 0.07, 0.14)
	_streams["found"] = _tone([523.25, 659.25, 783.99, 1046.5], 0.08, 0.24)
	_streams["no"] = _tone([220.0, 196.0], 0.08, 0.16)
	_streams["late"] = _tone([392.0, 329.63], 0.12, 0.12)
	_streams["day"] = _tone([523.25, 659.25, 783.99, 659.25, 783.99, 1046.5], 0.13, 0.26)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String) -> void:
	if not enabled or not _streams.has(sound):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound]
			p.play()
			return


## Notes one after another, each a soft bell: a quick rise, a long fade, a quiet octave above.
func _tone(freqs: Array, note_len: float, volume: float) -> AudioStreamWAV:
	var ring := note_len * 2.5
	var total := int(RATE * (note_len * (freqs.size() - 1) + ring))
	var buf := PackedFloat32Array()
	buf.resize(total)
	for k in freqs.size():
		var start := int(RATE * note_len * k)
		var n := int(RATE * ring)
		for i in n:
			if start + i >= total:
				break
			var t := float(i) / RATE
			var env := minf(1.0, t / 0.006) * exp(-t * 5.5 / ring)
			var f: float = freqs[k]
			buf[start + i] += (sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t)) * env
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		data.encode_s16(i * 2, int(clampf(buf[i] * volume, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
