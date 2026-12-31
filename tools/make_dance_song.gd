# Writes the Dance-Off's song (audio/dance_off.ogg), an original: sixteen bars
# of bright disco-pop in C that loop without a seam. Everything is synthesised
# here, note by note. It is in C so that the game's four tiles (C, E, G, C)
# sound right over any bar, and BEAT is a whole number of samples: the game
# (TSDanceGame.BEAT_SECONDS) puts each move on a beat.
#   Godot --headless --path . --script res://tools/make_dance_song.gd -- C:/tmp/dance.wav
#   ffmpeg -i C:/tmp/dance.wav -c:a libvorbis -q:a 5 audio/dance_off.ogg
extends SceneTree

const RATE := 44100
const BEAT := 25442             # samples: 104 beats a minute
const BARS := 16
const N := BEAT * 4 * BARS

# Each bar's bass note and chord (MIDI notes).
const CHORDS := [
	[36, [60, 64, 67, 71]], [33, [60, 64, 67, 69]], [41, [60, 65, 69, 72]], [43, [59, 62, 67, 69]],
	[36, [60, 64, 67, 71]], [33, [60, 64, 67, 69]], [38, [60, 62, 65, 69]], [43, [59, 62, 67, 69]],
	[41, [60, 65, 69, 72]], [43, [59, 62, 67, 71]], [40, [60, 64, 67, 72]], [33, [60, 64, 67, 69]],
	[41, [60, 65, 69, 72]], [43, [59, 62, 67, 71]], [36, [60, 64, 67, 72]], [36, [60, 64, 67, 72]],
]
# The tune, in eighths (0 rests). The first four bars leave it out.
const TUNE := [
	[], [], [], [],
	[76, 0, 79, 76, 0, 72, 74, 0], [76, 0, 72, 0, 69, 0, 72, 0], [74, 0, 77, 74, 0, 69, 72, 0], [74, 0, 71, 0, 67, 0, 0, 0],
	[72, 0, 77, 0, 81, 0, 79, 77], [79, 0, 74, 0, 71, 0, 74, 0], [76, 0, 79, 0, 84, 0, 83, 79], [81, 0, 76, 0, 72, 0, 0, 0],
	[77, 0, 81, 0, 84, 81, 0, 77], [79, 0, 83, 0, 86, 83, 0, 79], [84, 0, 79, 0, 76, 0, 79, 0], [84, 0, 0, 0, 0, 0, 0, 0],
]
# The bass, in sixteenths: 1 the root, 2 its octave.
const BASS := [1, 0, 0, 2, 0, 0, 1, 0, 0, 2, 1, 0, 1, 0, 2, 0]

var _left := PackedFloat32Array()
var _right := PackedFloat32Array()
var _pump_l := PackedFloat32Array()      # what ducks under the kick
var _pump_r := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 2027
	for a in [_left, _right, _pump_l, _pump_r]:
		a.resize(N)
	_band()
	_drums()
	_write(OS.get_cmdline_user_args()[0])
	quit()


func _hz(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


## Adds a sound at a beat, wrapping round the end so the loop has no seam.
func _mix(l: PackedFloat32Array, r: PackedFloat32Array, sound: PackedFloat32Array, beat: float, vol: float, pan := 0.0) -> void:
	var at := roundi(beat * BEAT)
	var vl := vol * sqrt(0.5 - pan * 0.5) * 1.414
	var vr := vol * sqrt(0.5 + pan * 0.5) * 1.414
	for i in sound.size():
		var k := (at + i) % N
		l[k] += sound[i] * vl
		r[k] += sound[i] * vr


## A note of stacked harmonics: `edge` is how fast the high ones fade, `count`
## how many there are, `fall` how fast the whole note dies away.
func _note(hz: float, seconds: float, count: int, edge: float, fall: float, detune := 0.0) -> PackedFloat32Array:
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for voice in ([-1.0, 1.0] if detune > 0.0 else [0.0]):
		var f: float = hz * (1.0 + detune * voice)
		for h in range(1, count + 1):
			if f * h > 15000.0:
				break
			var step := TAU * f * h / RATE
			var phase := _rng.randf() * TAU if detune > 0.0 else 0.0
			var amp := (0.5 if detune > 0.0 else 1.0) / h
			var keep := exp(-(fall + edge * (h - 1)) / RATE)
			for i in n:
				out[i] += sin(phase) * amp
				phase += step
				amp *= keep
	for i in mini(n, 90):               # no clicks at either end
		out[i] *= i / 90.0
	for i in mini(n, 700):
		out[n - 1 - i] *= i / 700.0
	return out


## The tune's bell: a music box, a pure note with a glassy strike on it.
func _bell(hz: float) -> PackedFloat32Array:
	var n := int(0.75 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := i / float(RATE)
		out[i] = (sin(TAU * hz * t) * exp(-t * 5.5) + 0.32 * sin(TAU * hz * 2.0 * t) * exp(-t * 9.0) + 0.22 * sin(TAU * hz * 4.0 * t) * exp(-t * 22.0)) * minf(t / 0.002, 1.0) * minf((n - i) / 900.0, 1.0)
	return out


func _band() -> void:
	var stabs := {}
	var basses := {}
	var plucks := {}
	var bells := {}
	for bar in BARS:
		var start := bar * 4.0
		var chord: Array = CHORDS[bar][1]
		if not stabs.has(str(chord)):
			var all := PackedFloat32Array()
			for note: int in chord:
				var one := _note(_hz(note), 0.34, 9, 9.0, 6.0, 0.004)
				if all.is_empty():
					all = one
				else:
					for i in one.size():
						all[i] += one[i]
			stabs[str(chord)] = all
		for beat in 4:                   # the chord on every off beat
			_mix(_pump_l, _pump_r, stabs[str(chord)], start + beat + 0.5, 0.105, -0.25 if beat % 2 == 0 else 0.25)
		for k in 16:
			var part: int = BASS[k]
			if part == 0 or (bar == BARS - 1 and k >= 12):
				continue
			var root: int = int(CHORDS[bar][0]) + (12 if part == 2 else 0)
			if not basses.has(root):
				basses[root] = _note(_hz(root), 0.26, 10, 7.0, 5.0)
			_mix(_pump_l, _pump_r, basses[root], start + k * 0.25, 0.36)
		for k in 16:                     # a quiet ripple of the chord, side to side
			var note: int = int(chord[[0, 2, 1, 3][k % 4]]) + 12
			if not plucks.has(note):
				plucks[note] = _note(_hz(note), 0.2, 4, 18.0, 16.0)
			_mix(_pump_l, _pump_r, plucks[note], start + k * 0.25, 0.06 if bar < 8 else 0.045, sin(k * PI / 4.0) * 0.7)
		var tune: Array = TUNE[bar]
		for k in tune.size():
			var note: int = tune[k]
			if note == 0:
				continue
			if not bells.has(note):
				bells[note] = _bell(_hz(note))
			_mix(_left, _right, bells[note], start + k * 0.5, 0.17)
			_mix(_left, _right, bells[note], start + k * 0.5 + 0.75, 0.05, -0.6)   # and its echo, each side
			_mix(_left, _right, bells[note], start + k * 0.5 + 1.5, 0.025, 0.6)


func _drums() -> void:
	var kick := _kick()
	var clap := _clap()
	var hat := _hat(0.045)
	var open := _hat(0.16)
	var snare := _snare()
	for bar in BARS:
		var start := bar * 4.0
		var last := bar == BARS - 1
		for beat in 4:
			if not (last and beat == 3):
				_mix(_left, _right, kick, start + beat, 0.62)
			if beat % 2 == 1 and not (last and beat == 3):
				_mix(_left, _right, clap, start + beat, 0.3)
			_mix(_left, _right, open, start + beat + 0.5, 0.11, 0.15)
			for q in [0.0, 0.25, 0.75]:
				_mix(_left, _right, hat, start + beat + q, 0.075 if q > 0.0 else 0.05, -0.2)
		if bar % 4 == 3:                 # a small fill every four bars, a big one to go round again
			var hits: Array = [3.0, 3.25, 3.5, 3.625, 3.75, 3.875] if last else [3.5, 3.75]
			for k in hits.size():
				_mix(_left, _right, snare, start + float(hits[k]), 0.16 + 0.03 * k)


func _kick() -> PackedFloat32Array:
	var n := int(0.32 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := i / float(RATE)
		phase += TAU * (47.0 + 120.0 * exp(-t * 32.0)) / RATE
		out[i] = tanh(sin(phase) * 1.5) * exp(-t * 9.0) * minf((n - i) / 900.0, 1.0) + _rng.randf_range(-0.25, 0.25) * exp(-t * 700.0)
	return out


## Noise with its lows (below `low`) and highs (above `high`) taken off, 0 to 1.
func _noise(n: int, low: float, high: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		a += (_rng.randf_range(-1.0, 1.0) - a) * high
		b += (a - b) * low
		out[i] = a - b
	return out


func _clap() -> PackedFloat32Array:
	var out := _noise(int(0.24 * RATE), 0.12, 0.5)
	for i in out.size():
		var t := i / float(RATE)
		var env := exp(-t * 20.0) * 0.8
		for burst in 3:                  # three hands, not quite together
			var since := t - burst * 0.011
			if since >= 0.0:
				env = maxf(env, exp(-since * 160.0))
		out[i] *= env * 1.6
	return out


func _snare() -> PackedFloat32Array:
	var out := _noise(int(0.14 * RATE), 0.1, 0.7)
	for i in out.size():
		var t := i / float(RATE)
		out[i] = out[i] * exp(-t * 28.0) * 1.2 + sin(TAU * 205.0 * t) * exp(-t * 32.0) * 0.6
	return out


func _hat(seconds: float) -> PackedFloat32Array:
	var out := _noise(int(seconds * RATE), 0.75, 1.0)
	for i in out.size():
		out[i] *= pow(1.0 - i / float(out.size()), 2.0) * 1.8
	return out


## Everything together: the band ducks under each kick, and a soft limit.
func _write(path: String) -> void:
	var data := PackedByteArray()
	data.resize(N * 4)
	for i in N:
		var since := (i % BEAT) / float(BEAT)
		var duck := 0.45 + 0.55 * smoothstep(0.0, 0.42, since)
		data.encode_s16(i * 4, int(tanh((_left[i] + _pump_l[i] * duck) * 1.15) * 30000.0))
		data.encode_s16(i * 4 + 2, int(tanh((_right[i] + _pump_r[i] * duck) * 1.15) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	wav.data = data
	print("wrote %s, %.2f s: %s" % [path, N / float(RATE), error_string(wav.save_to_wav(path))])
