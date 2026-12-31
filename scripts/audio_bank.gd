extends RefCounted
# Sound bank: uses real CC0 recordings in res://audio when present,
# otherwise synthesizes WAV streams in code (no external files needed).

var _cache = {}

func _wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var n = samples.size()
	var bytes = PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v = clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(round(v * 30000.0)))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

func _file(names: Array):
	for nm in names:
		for ext in ["ogg", "wav", "mp3"]:
			var p = "res://audio/%s.%s" % [nm, ext]
			if not ResourceLoader.exists(p):
				continue
			var s = load(p)
			if s is AudioStream:
				return s
	return null

func get_stream(name: String):
	if _cache.has(name):
		return _cache[name]
	var s = null
	match name:
		"crowd":
			s = _file(["crowd"])
			if s != null:
				if s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = true
				elif s is AudioStreamWAV:
					(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
					(s as AudioStreamWAV).loop_begin = 0
					(s as AudioStreamWAV).loop_end = int((s as AudioStreamWAV).data.size() / 2)
			else:
				s = _crowd()
		"cheer":
			s = _file(["applause"])
			if s != null:
				if s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = false
				elif s is AudioStreamWAV:
					(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
			else:
				s = _cheer()
		"whistle":
			s = _file(["whistle"])
			if s == null:
				s = _whistle()
		"kick":
			s = _thump(0.16, 120.0, 1.0)
		"pass":
			s = _thump(0.12, 150.0, 0.6)
		"post":
			s = _ping()
		"click":
			s = _click()
		"win":
			s = _jingle(true)
		"lose":
			s = _jingle(false)
		_:
			s = _click()
	_cache[name] = s
	return s

func _crowd() -> AudioStreamWAV:
	var rate = 11025
	var n = rate * 4
	var s = PackedFloat32Array()
	s.resize(n)
	var rng = RandomNumberGenerator.new()
	rng.seed = 3311
	var lp1 = 0.0
	var lp2 = 0.0
	for i in range(n):
		var t = float(i) / float(rate)
		var x = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.86 + x * 0.14
		lp2 = lp2 * 0.55 + x * 0.45
		var mod = 0.65 + 0.35 * sin(t * 1.7) * sin(t * 0.63 + 1.0)
		s[i] = (lp1 * 1.6 + lp2 * 0.3) * mod * 0.75
	return _wav(s, rate, true)

func _cheer() -> AudioStreamWAV:
	var rate = 11025
	var n = int(rate * 3.2)
	var s = PackedFloat32Array()
	s.resize(n)
	var rng = RandomNumberGenerator.new()
	rng.seed = 8801
	var lp = 0.0
	var prev = 0.0
	for i in range(n):
		var t = float(i) / float(rate)
		var env = 0.0
		if t < 0.35:
			env = t / 0.35
		else:
			env = pow(maxf(0.0, 1.0 - (t - 0.35) / 2.85), 1.4)
		var x = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.80 + x * 0.20
		var band = lp - prev * 0.15
		prev = lp
		var voice = sin(TAU * (440.0 + 90.0 * sin(t * 3.1)) * t) * 0.07
		s[i] = (band * 2.4 + voice) * env * 0.9
	return _wav(s, rate, false)

func _whistle() -> AudioStreamWAV:
	var rate = 22050
	var n = int(rate * 0.62)
	var s = PackedFloat32Array()
	s.resize(n)
	var rng = RandomNumberGenerator.new()
	rng.seed = 55
	var ph1 = 0.0
	var ph2 = 0.0
	for i in range(n):
		var t = float(i) / float(rate)
		var env = minf(t / 0.03, 1.0) * minf((0.62 - t) / 0.08, 1.0)
		var vib = 1.0 + 0.012 * sin(TAU * 32.0 * t)
		ph1 += TAU * 2680.0 * vib / float(rate)
		ph2 += TAU * 2910.0 * vib / float(rate)
		var v = sin(ph1) * 0.55 + sin(ph2) * 0.35 + rng.randf_range(-1.0, 1.0) * 0.06
		s[i] = v * env * 0.8
	return _wav(s, rate, false)

func _thump(dur: float, freq: float, gain: float) -> AudioStreamWAV:
	var rate = 22050
	var n = int(rate * dur)
	var s = PackedFloat32Array()
	s.resize(n)
	var rng = RandomNumberGenerator.new()
	rng.seed = int(freq * 7.0)
	var ph = 0.0
	for i in range(n):
		var t = float(i) / float(rate)
		var f = maxf(45.0, freq * (1.0 - 1.4 * t / dur))
		ph += TAU * f / float(rate)
		var body = sin(ph) * exp(-t * 32.0)
		var click = rng.randf_range(-1.0, 1.0) * exp(-t * 150.0) * 0.7
		s[i] = (body + click) * gain
	return _wav(s, rate, false)

func _ping() -> AudioStreamWAV:
	var rate = 22050
	var n = int(rate * 0.55)
	var s = PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t = float(i) / float(rate)
		var env = exp(-t * 7.0)
		var v = sin(TAU * 520.0 * t) * 0.45 + sin(TAU * 815.0 * t) * 0.3 + sin(TAU * 1240.0 * t) * 0.2
		s[i] = v * env * 0.8
	return _wav(s, rate, false)

func _click() -> AudioStreamWAV:
	var rate = 22050
	var n = int(rate * 0.05)
	var s = PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t = float(i) / float(rate)
		s[i] = sin(TAU * 1400.0 * t) * exp(-t * 90.0) * 0.7
	return _wav(s, rate, false)

func _jingle(up: bool) -> AudioStreamWAV:
	var rate = 22050
	var dur = 1.1
	var n = int(rate * dur)
	var s = PackedFloat32Array()
	s.resize(n)
	var notes = [523.25, 659.25, 783.99, 1046.5]
	if not up:
		notes = [392.0, 329.63, 261.63]
	var seg = dur / float(notes.size())
	for i in range(n):
		var t = float(i) / float(rate)
		var ni = int(t / seg)
		if ni >= notes.size():
			ni = notes.size() - 1
		var lt = t - float(ni) * seg
		var env = exp(-lt * 4.5) * minf(lt / 0.015, 1.0)
		var fq = float(notes[ni])
		var v = sin(TAU * fq * t) * 0.55 + sin(TAU * fq * 2.0 * t) * 0.18
		s[i] = v * env * 0.8
	return _wav(s, rate, false)
