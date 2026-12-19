extends SceneTree

## Writes the farm's music, assets/music/farm.wav: a gentle 16-bar folk tune in G that loops.
## Made here once rather than when the game starts, because building it note by note takes a
## while. Run it again after changing the tune:
##   godot --headless --path . -s res://tools/make_music.gd
## then open the project (or run with --import) so Godot picks up the new file.
##
## The parts: a soft plucked guitar playing the chords as eighth notes, a quiet bass, and from
## bar 5 a breathy whistle with the tune. Bars 1 to 4 are just the guitar, a breather each loop.

const RATE := 22050
const BPM := 88.0
const OUT := "res://assets/music/farm.wav"

## One chord per bar: root, third, fifth, as MIDI note numbers (55 is the G below middle C).
const CHORDS := {
	"G": [55, 59, 62], "C": [48, 52, 55], "D": [50, 54, 57], "Em": [52, 55, 59],
}
const BARS := ["G", "C", "G", "D", "G", "C", "D", "G", "Em", "C", "G", "D", "Em", "C", "D", "G"]

## The tune, bar by bar from bar 5: [note, beats]. -1 is a rest.
const TUNE := [
	[[71, 1.0], [74, 1.0], [76, 1.5], [74, 0.5]],
	[[72, 2.0], [71, 1.0], [69, 1.0]],
	[[69, 1.5], [71, 0.5], [74, 2.0]],
	[[67, 3.0], [-1, 1.0]],
	[[71, 1.0], [71, 0.5], [74, 0.5], [76, 2.0]],
	[[79, 1.0], [76, 1.0], [74, 2.0]],
	[[74, 1.0], [71, 1.0], [74, 1.0], [76, 1.0]],
	[[74, 3.0], [-1, 1.0]],
	[[76, 1.5], [74, 0.5], [71, 2.0]],
	[[72, 1.0], [71, 1.0], [69, 2.0]],
	[[66, 1.0], [69, 1.0], [72, 1.0], [71, 0.5], [69, 0.5]],
	[[67, 3.0], [-1, 1.0]],
]

var beat := 60.0 / BPM
var buf := PackedFloat32Array()


func _init() -> void:
	var length := int(RATE * beat * 4.0 * BARS.size())
	buf.resize(length)
	for bar in BARS.size():
		var t0 := bar * 4.0 * beat
		var ch: Array = CHORDS[BARS[bar]]
		var r: int = ch[0]
		var th: int = ch[1]
		var f: int = ch[2]
		# Guitar: up and down the chord in eighths, the first of each beat a touch louder.
		var arp := [r, f, r + 12, th + 12, f + 12, th + 12, r + 12, f]
		for i in arp.size():
			_pluck(t0 + i * beat * 0.5, _hz(arp[i]), 0.16 if i % 2 == 0 else 0.11)
		# Bass on beats 1 and 3.
		_bass(t0, _hz(r - 12), 0.30)
		_bass(t0 + 2.0 * beat, _hz((f if bar % 2 == 1 else r) - 12), 0.22)
		if bar >= 4:
			var t := t0
			for n in TUNE[bar - 4]:
				if n[0] > 0:
					_whistle(t, _hz(n[0]), n[1] * beat, 0.20)
				t += n[1] * beat

	# Keep it well clear of clipping; the player sets how loud it really is.
	var peak := 0.0
	for v in buf:
		peak = maxf(peak, absf(v))
	var gain := 0.8 / maxf(peak, 0.001)
	var data := PackedByteArray()
	data.resize(length * 2)
	for i in length:
		data.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := s.save_to_wav(OUT)
	print("music: %s, %.1f s, %s" % [OUT, float(length) / RATE, "ok" if err == OK else error_string(err)])
	quit()


func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


## Adds a sample, wrapping past the end back to the start so the loop has no seam.
func _add(i: int, v: float) -> void:
	buf[i % buf.size()] += v


## A plucked string: a few harmonics, the high ones dying away first.
func _pluck(start: float, f: float, vol: float) -> void:
	var s0 := int(start * RATE)
	var n := int(RATE * 1.3)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for h in range(1, 6):
			v += sin(TAU * f * h * t) * exp(-t * (2.6 + h * 1.6)) / pow(h, 1.4)
		_add(s0 + i, v * minf(1.0, t / 0.004) * vol)


## A round, soft bass note.
func _bass(start: float, f: float, vol: float) -> void:
	var s0 := int(start * RATE)
	var n := int(RATE * beat * 2.0)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.02) * exp(-t * 1.8) * minf(1.0, (n - i) / (RATE * 0.05))
		_add(s0 + i, (sin(TAU * f * t) + 0.15 * sin(TAU * f * 2.0 * t)) * env * vol)


## A breathy whistle: slow to start, a little vibrato once it's held.
func _whistle(start: float, f: float, dur: float, vol: float) -> void:
	var s0 := int(start * RATE)
	var n := int(RATE * (dur + 0.25))
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(start * 1000.0)
	var air := 0.0
	for i in n:
		var t := float(i) / RATE
		var vib := 1.0 + 0.004 * sin(TAU * 5.2 * t) * clampf((t - 0.25) / 0.3, 0.0, 1.0)
		phase += TAU * f * vib / RATE
		var env := minf(1.0, t / 0.06) * (1.0 if t < dur else exp(-(t - dur) * 14.0)) * (1.0 - 0.15 * t / maxf(dur, 0.1))
		air = air * 0.9 + rng.randf_range(-1.0, 1.0) * 0.1
		_add(s0 + i, (sin(phase) + 0.12 * sin(2.0 * phase) + air * 0.25) * env * vol)
