extends RefCounted
## The radio's programme and the ship's bell, made from arithmetic: a slow tune on a small organ, heard through static from a long
## way up. `step()` makes one slice and returns null until the loop is ready; the finished stream is shared by every set.
const RATE := 11025
const BEAT := 0.62                                  ## s
const SLICE := 2000                                 ## samples per step
## [chord notes, melody note per beat], in semitones from A3. 0 in the melody is a rest.
const BARS := [
	[[-9, -5, -2], [7, 0, 10, 12]], [[-16, -12, -9], [8, 7, 0, 3]], [[-4, 0, 3], [5, 0, 8, 7]], [[-14, -10, -7], [2, 5, 7, 0]],
	[[-9, -5, -2], [3, 7, 10, 0]], [[-12, -9, -5], [12, 10, 7, 0]], [[-4, 0, 3], [8, 5, 3, 2]], [[-14, -10, -7], [3, 0, 0, 0]],
]
static var _loop: AudioStreamWAV
static var _bell: AudioStreamWAV

var _data := PackedByteArray()
var _at := 0
var _lp := 0.0
var _rng := RandomNumberGenerator.new()

static func length() -> int: return int(BARS.size() * 4 * BEAT * RATE)
static func _hz(semi: int) -> float: return 220.0 * pow(2.0, semi / 12.0)

func step() -> AudioStreamWAV:
	if _loop: return _loop
	var total := length()
	if _data.is_empty(): _data.resize(total * 2); _rng.seed = 1971
	var end := mini(_at + SLICE, total)
	for i in range(_at, end):
		var t := i / float(RATE)
		var beat := t / BEAT; var bar: Array = BARS[int(beat / 4.0) % BARS.size()]
		var into := fposmod(beat, 1.0) * BEAT; var in_bar := fposmod(beat, 4.0) * BEAT
		var pad := 0.0
		for n: int in bar[0]:
			var w := TAU * _hz(n) * t
			pad += sin(w) + 0.35 * sin(w * 2.0)
		pad *= 0.045 * minf(1.0, in_bar * 5.0) * minf(1.0, (4.0 * BEAT - in_bar) * 5.0)
		var tune := 0.0
		var note: int = bar[1][int(beat) % 4]
		if note != 0:
			var w := TAU * _hz(note) * into + sin(TAU * 5.5 * t) * 0.12
			tune = (sin(w) + 0.5 * sin(w * 2.0) + 0.16 * sin(w * 3.0)) * 0.17 * minf(1.0, into * 60.0) * exp(-into * 2.6)
		# static: soft hiss that breathes, and now and then a crackle
		_lp += (_rng.randf_range(-1.0, 1.0) - _lp) * 0.55
		var noise := _lp * (0.040 + 0.028 * sin(TAU * t / (BEAT * 8.0)))
		if _rng.randf() < 0.00025: noise += _rng.randf_range(-0.35, 0.35)
		var fade := 0.82 + 0.18 * sin(TAU * t / (BEAT * 16.0))       # the signal comes and goes
		var v := clampf((pad + tune) * fade + noise, -0.95, 0.95)
		_data.encode_s16(i * 2, int(v * 32000.0))
	_at = end
	if _at < total: return null
	_loop = _wav(_data, RATE); _loop.loop_mode = AudioStreamWAV.LOOP_FORWARD; _loop.loop_end = total
	return _loop

static func _wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_16_BITS; s.mix_rate = rate; s.data = data
	return s

## A struck bell: a handful of partials that do not quite agree, each dying at its own pace.
static func bell() -> AudioStreamWAV:
	if _bell: return _bell
	var n := int(RATE * 1.8); var data := PackedByteArray(); data.resize(n * 2)
	var parts := [[523.0, 0.32, 1.8], [1046.5, 0.18, 2.4], [1253.0, 0.22, 3.0], [1588.0, 0.12, 3.8], [2630.0, 0.12, 6.0], [3520.0, 0.07, 9.0]]
	for i in n:
		var t := i / float(RATE); var v := 0.0
		for p: Array in parts: v += sin(TAU * p[0] * t) * p[1] * exp(-t * p[2])
		v *= minf(1.0, t * 800.0) * minf(1.0, (1.8 - t) * 5.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	_bell = _wav(data, RATE)
	return _bell
