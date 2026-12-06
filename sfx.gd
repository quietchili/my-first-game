extends RefCounted
## Sound effects made from math, so we don't need audio files yet.
## Each sound is built the first time it's asked for, then reused.

const RATE := 22050   # samples per second

static var _cache := {}


## Short, soft thud (footsteps, landings).
static func thud(duration: float, tone_hz: float) -> AudioStreamWAV:
	var key := "thud_%s_%s" % [duration, tone_hz]
	if _cache.has(key):
		return _cache[key]
	var count := int(RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var muffled := 0.0
	for i in count:
		var t := float(i) / RATE
		muffled += (randf_range(-1.0, 1.0) - muffled) * 0.12   # low-pass filter = muffled
		var tone := sin(TAU * tone_hz * t) * exp(-t * 25.0)
		samples[i] = (muffled * 3.0 + tone * 0.6) * exp(-t * 35.0)
	_cache[key] = _to_wav(samples)
	return _cache[key]


## "Fwoosh" when a fireball is thrown: noise that brightens then dies, with a low push.
static func whoosh() -> AudioStreamWAV:
	if _cache.has("whoosh"):
		return _cache["whoosh"]
	var duration := 0.6
	var count := int(RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var filtered := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		var brightness := lerpf(0.04, 0.35, exp(-t * 6.0))   # starts bright, gets duller
		filtered += (randf_range(-1.0, 1.0) - filtered) * brightness
		phase += TAU * lerpf(180.0, 60.0, t / duration) / RATE
		var envelope := minf(t / 0.03, 1.0) * exp(-t * 5.0)
		samples[i] = (filtered * 2.5 + sin(phase) * 0.5) * envelope
	_cache["whoosh"] = _to_wav(samples)
	return _cache["whoosh"]


## Looping fire crackle that follows the fireball through the air.
static func crackle_loop() -> AudioStreamWAV:
	if _cache.has("crackle"):
		return _cache["crackle"]
	var count := RATE   # 1 second, looped
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rumble := 0.0
	var pop := 0.0
	for i in count:
		rumble += (randf_range(-1.0, 1.0) - rumble) * 0.06   # soft roar
		if randf() < 0.002:
			pop = randf_range(0.5, 1.0)                       # random crackle pops
		pop *= 0.993
		samples[i] = rumble * 1.5 + randf_range(-1.0, 1.0) * pop
	_cache["crackle"] = _to_wav(samples, true)
	return _cache["crackle"]


## Impact boom: a sharp crack, a deep falling tone, and a rumble tail.
static func boom() -> AudioStreamWAV:
	if _cache.has("boom"):
		return _cache["boom"]
	var duration := 1.4
	var count := int(RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var crack := 0.0
	var rumble := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		crack += (randf_range(-1.0, 1.0) - crack) * 0.35
		rumble += (randf_range(-1.0, 1.0) - rumble) * 0.03
		phase += TAU * lerpf(110.0, 35.0, minf(t / 0.6, 1.0)) / RATE
		samples[i] = crack * 1.5 * exp(-t * 14.0) \
			+ sin(phase) * 0.9 * exp(-t * 3.5) \
			+ rumble * 4.0 * exp(-t * 2.5)
	_cache["boom"] = _to_wav(samples)
	return _cache["boom"]


## Turns a list of samples into a playable sound (scaled to a safe volume).
static func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] / peak * 0.9 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
