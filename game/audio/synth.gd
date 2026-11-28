class_name Synth
extends RefCounted
## Procedural audio: every sound effect and both music loops are synthesized
## in code (no third-party audio files). Output is 16-bit mono PCM.

const RATE := 22050


static func to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


static func _buf(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	return b


## Simple deterministic noise.
class Hiss:
	var s := 22222

	func next() -> float:
		s = (s * 1103515245 + 12345) & 0x7FFFFFFF
		return float(s) / 1073741823.5 - 1.0


static func _lowpass(b: PackedFloat32Array, k: float) -> void:
	var y := 0.0
	for i in b.size():
		y += (b[i] - y) * k
		b[i] = y


static func _normalize(b: PackedFloat32Array, peak: float = 0.9) -> void:
	var m := 0.0001
	for v in b:
		m = maxf(m, absf(v))
	var g := peak / m
	for i in b.size():
		b[i] *= g


static func musket() -> PackedFloat32Array:
	var b := _buf(0.45)
	var n := Hiss.new()
	n.s = 7
	for i in b.size():
		var t := float(i) / RATE
		var env := exp(-t * 14.0)
		var crack := n.next() * exp(-t * 60.0)
		var thump := sin(TAU * 90.0 * t * (1.0 - t)) * exp(-t * 20.0)
		b[i] = (n.next() * env * 0.6 + crack * 0.8 + thump * 0.7)
	_lowpass(b, 0.35)
	_normalize(b, 0.8)
	return b


static func cannon() -> PackedFloat32Array:
	var b := _buf(1.3)
	var n := Hiss.new()
	n.s = 99
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 75.0 * exp(-t * 2.5) + 30.0
		ph += TAU * f / RATE
		b[i] = sin(ph) * exp(-t * 3.0) * 0.9 + n.next() * exp(-t * 5.0) * 0.6
	_lowpass(b, 0.12)
	_normalize(b, 0.95)
	return b


static func steel() -> PackedFloat32Array:
	var b := _buf(0.3)
	var n := Hiss.new()
	n.s = 3
	for i in b.size():
		var t := float(i) / RATE
		var env := exp(-t * 18.0)
		b[i] = (sin(TAU * 2100.0 * t) * 0.4 + sin(TAU * 3350.0 * t) * 0.3 + sin(TAU * 4700.0 * t) * 0.2) * env \
			+ n.next() * exp(-t * 90.0) * 0.5
	_normalize(b, 0.5)
	return b


static func knock(freq: float, decay: float, secs: float = 0.25) -> PackedFloat32Array:
	var b := _buf(secs)
	var n := Hiss.new()
	n.s = int(freq)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * freq * t) * exp(-t * decay) + n.next() * exp(-t * 120.0) * 0.4
	_lowpass(b, 0.5)
	_normalize(b, 0.6)
	return b


## Plucked string (Karplus-Strong), mixed into a buffer.
static func pluck_into(b: PackedFloat32Array, start: int, freq: float, dur: float, amp: float, seed_v: int) -> void:
	var period := maxi(2, int(RATE / freq))
	var ring := PackedFloat32Array()
	ring.resize(period)
	var n := Hiss.new()
	n.s = seed_v
	for k in period:
		ring[k] = n.next()
	var len := mini(int(dur * RATE), b.size() - start)
	var idx := 0
	for i in len:
		var a := ring[idx]
		var nxt := ring[(idx + 1) % period]
		ring[idx] = (a + nxt) * 0.4985
		b[start + i] += a * amp
		idx = (idx + 1) % period


static func tone_into(b: PackedFloat32Array, start: int, freq: float, dur: float, amp: float,
		shape: int = 0, attack: float = 0.01, release: float = 0.2, vibrato: float = 0.0) -> void:
	var len := mini(int((dur + release) * RATE), b.size() - start)
	var ph := 0.0
	for i in len:
		var t := float(i) / RATE
		var f := freq * (1.0 + vibrato * sin(TAU * 5.5 * t))
		ph += TAU * f / RATE
		var w := sin(ph)
		if shape == 1:
			w = sin(ph) + sin(ph * 2.0) * 0.4 + sin(ph * 3.0) * 0.25 # brassy
		elif shape == 2:
			w = sin(ph) * 0.8 + sin(ph * 2.76) * 0.3 * exp(-t * 3.0) + sin(ph * 5.4) * 0.15 * exp(-t * 6.0) # bell
		var env := minf(t / attack, 1.0)
		if t > dur:
			env *= maxf(0.0, 1.0 - (t - dur) / release)
		b[start + i] += w * env * amp


static func midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


static func chime(notes: Array, step: float, shape: int = 0) -> PackedFloat32Array:
	var b := _buf(step * notes.size() + 0.8)
	for k in notes.size():
		tone_into(b, int(k * step * RATE), midi(notes[k]), step * 0.9, 0.5, shape, 0.005, 0.5)
	_normalize(b, 0.6)
	return b


static func fanfare(notes: Array, step: float) -> PackedFloat32Array:
	var b := _buf(step * notes.size() + 0.9)
	for k in notes.size():
		var last := k == notes.size() - 1
		tone_into(b, int(k * step * RATE), midi(notes[k]), step * (2.2 if last else 0.85), 0.45, 1, 0.02, 0.35, 0.006)
	_lowpass(b, 0.45)
	_normalize(b, 0.6)
	return b


static func whoosh(secs: float, rise: bool) -> PackedFloat32Array:
	var b := _buf(secs)
	var n := Hiss.new()
	n.s = 42
	var y := 0.0
	for i in b.size():
		var t := float(i) / b.size()
		var k := lerpf(0.02, 0.4, t if rise else 1.0 - t)
		y += (n.next() - y) * k
		b[i] = y * sin(PI * t)
	_normalize(b, 0.5)
	return b


static func thud() -> PackedFloat32Array:
	var b := _buf(0.35)
	var n := Hiss.new()
	n.s = 5
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * (70.0 - t * 60.0) * t) * exp(-t * 12.0) + n.next() * exp(-t * 30.0) * 0.3
	_lowpass(b, 0.2)
	_normalize(b, 0.55)
	return b


static func coins() -> PackedFloat32Array:
	var b := _buf(0.5)
	for k in 4:
		tone_into(b, int(k * 0.07 * RATE), 2400.0 + k * 300.0, 0.03, 0.3, 2, 0.002, 0.15)
	_normalize(b, 0.4)
	return b


static func surge() -> PackedFloat32Array:
	var b := _buf(2.4)
	var ph := 0.0
	var ph2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 110.0 * pow(4.0, t / 2.4)
		ph += TAU * f / RATE
		ph2 += TAU * f * 1.5 / RATE
		b[i] = (sin(ph) + sin(ph2) * 0.5) * sin(PI * t / 2.4)
	_normalize(b, 0.6)
	return b


## All sound effects by name.
static func effects() -> Dictionary:
	return {
		"musket": musket(),
		"cannon": cannon(),
		"steel": steel(),
		"chop": knock(240.0, 30.0),
		"hammer": knock(420.0, 40.0, 0.2),
		"thud": thud(),
		"complete": chime([72, 76, 79], 0.09),
		"trained": chime([67, 74], 0.07),
		"treasure": chime([79, 83, 86, 91], 0.06),
		"tech": chime([69, 73, 76, 81], 0.08),
		"ship": fanfare([62, 66, 69, 74], 0.16),
		"age": fanfare([60, 64, 67, 72, 76], 0.2),
		"alert": fanfare([55, 52, 55, 52], 0.22),
		"bell": chime([81, 81], 0.45, 2),
		"coins": coins(),
		"tap": knock(900.0, 80.0, 0.08),
		"open": whoosh(0.25, true),
		"close": whoosh(0.2, false),
		"surge": surge(),
		"victory": fanfare([60, 64, 67, 72, 67, 72, 76], 0.22),
		"defeat": fanfare([60, 58, 55, 51], 0.4),
	}


## Calm frontier loop: plucked chords and a soft whistle melody.
static func music_calm() -> PackedFloat32Array:
	var bpm := 84.0
	var beat := 60.0 / bpm
	var bars := 16
	var b := _buf(beat * 4.0 * bars)
	var chords := [[50, 57, 62, 66], [47, 54, 59, 62], [43, 50, 55, 59], [45, 52, 57, 61]] # D Bm G A
	var scale := [62, 64, 66, 69, 71, 74, 76, 78]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1777
	var note_i := 2
	for bar in bars:
		var ch: Array = chords[bar % 4]
		var t0 := bar * 4.0 * beat
		# Arpeggio: 8 eighth notes.
		for k in 8:
			var n: int = ch[[0, 1, 2, 3, 2, 1, 2, 3][k]]
			pluck_into(b, int((t0 + k * beat * 0.5) * RATE), midi(n), beat * 1.6, 0.22, bar * 8 + k)
		# Melody on bars 5-16, a note per beat with rests.
		if bar >= 4:
			for k in 4:
				if rng.randf() < 0.3:
					continue
				note_i = clampi(note_i + rng.randi_range(-2, 2), 0, scale.size() - 1)
				var dur := beat * (1.8 if k == 3 else 0.9)
				tone_into(b, int((t0 + k * beat) * RATE), midi(scale[note_i]), dur, 0.09, 0, 0.06, 0.25, 0.008)
		# Low drone.
		tone_into(b, int(t0 * RATE), midi(ch[0] - 12), beat * 4.0, 0.08, 0, 0.3, 0.3)
	_lowpass(b, 0.55)
	_normalize(b, 0.55)
	return b


## Battle loop: drums, a driving low ostinato and brass stabs in D minor.
static func music_battle() -> PackedFloat32Array:
	var bpm := 126.0
	var beat := 60.0 / bpm
	var bars := 16
	var b := _buf(beat * 4.0 * bars)
	var n := Hiss.new()
	n.s = 314
	var roots := [50, 50, 46, 48, 50, 50, 53, 52]
	for bar in bars:
		var t0 := bar * 4.0 * beat
		var root: int = roots[bar % roots.size()]
		for k in 8:
			var start := int((t0 + k * beat * 0.5) * RATE)
			pluck_into(b, start, midi(root - 12 + (7 if k % 4 == 2 else 0)), beat * 0.45, 0.3, bar * 16 + k)
		for k in 4:
			var start := int((t0 + k * beat) * RATE)
			# Kick on 1 and 3, snare on 2 and 4.
			var len := int(0.25 * RATE)
			for i in mini(len, b.size() - start):
				var t := float(i) / RATE
				if k % 2 == 0:
					b[start + i] += sin(TAU * (60.0 - t * 80.0) * t) * exp(-t * 14.0) * 0.6
				else:
					b[start + i] += n.next() * exp(-t * 22.0) * 0.35
		if bar % 2 == 1:
			tone_into(b, int((t0 + 2.0 * beat) * RATE), midi(root + 12), beat * 0.4, 0.12, 1, 0.01, 0.15)
			tone_into(b, int((t0 + 2.5 * beat) * RATE), midi(root + 15), beat * 0.4, 0.12, 1, 0.01, 0.15)
			tone_into(b, int((t0 + 3.0 * beat) * RATE), midi(root + 19), beat * 0.8, 0.12, 1, 0.01, 0.2)
	_lowpass(b, 0.5)
	_normalize(b, 0.55)
	return b
