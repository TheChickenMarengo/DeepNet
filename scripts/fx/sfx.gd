class_name Sfx
extends RefCounted
## Battle and ability sounds, synthesised in code (no sound files): deep
## thuds for heavy hits, slashes, zaps, whooshes, glitches, shatters and
## scans. Each is a short mono AudioStreamWAV built once and cached.

const RATE := 22050
const NAMES := [&"thud", &"hit", &"slash", &"zap", &"whoosh", &"glitch", &"shatter", &"scan", &"blip", &"lance"]

static var _cache := {}


static func stream(name: StringName) -> AudioStreamWAV:
	if not _cache.has(name):
		_cache[name] = _make(name)
	return _cache[name]


## Plays a sound on a throwaway player under `parent`.
static func play(parent: Node, name: StringName, volume_db := -6.0, pitch := 1.0) -> AudioStreamPlayer:
	if parent == null or not parent.is_inside_tree():
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream(name)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	parent.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


static func _make(name: StringName) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	match name:
		&"thud":
			samples = _sweep(0.45, 75.0, 32.0, 0.0, rng, 0.35, 6.0)
		&"hit":
			samples = _sweep(0.18, 190.0, 90.0, 0.0, rng, 0.5, 14.0)
		&"slash":
			samples = _noise_sweep(0.28, 0.9, 0.15, rng, 9.0)
		&"zap":
			samples = _sweep(0.22, 900.0, 180.0, 1.0, rng, 0.1, 10.0)
		&"whoosh":
			samples = _noise_sweep(0.42, 0.08, 0.35, rng, 2.5, true)
		&"glitch":
			for i in int(RATE * 0.3):
				var on := int(i / 600.0) % 3 != 1
				samples.append((1.0 if (i / int(rng.randf_range(8, 40))) % 2 == 0 else -1.0) * 0.4 * float(on))
		&"shatter":
			samples = _noise_sweep(0.5, 0.95, 0.6, rng, 7.0)
			for i in samples.size():
				samples[i] += sin(i * 0.9 + sin(i * 0.013) * 30.0) * 0.25 * exp(-i / (RATE * 0.12))
		&"scan":
			for i in int(RATE * 0.45):
				var t := float(i) / RATE
				samples.append(sin(TAU * 1200.0 * t) * 0.25 * (0.5 + 0.5 * sin(TAU * 18.0 * t)) * minf(1.0, (0.45 - t) * 8.0))
		&"blip":
			for i in int(RATE * 0.06):
				samples.append(sin(TAU * 1000.0 * i / RATE) * 0.3 * (1.0 - float(i) / (RATE * 0.06)))
		&"lance":
			for i in int(RATE * 0.7):
				var t := float(i) / RATE
				var saw := fmod(t * (110.0 + t * 200.0), 1.0) * 2.0 - 1.0
				samples.append((saw * 0.35 + rng.randf_range(-0.2, 0.2)) * minf(1.0, t * 10.0) * exp(-t * 2.2))
	return _to_wav(samples)


## A pitch sweep (sine, or square when `square` is 1) with a noise click at the start.
static func _sweep(length: float, f0: float, f1: float, square: float, rng: RandomNumberGenerator, click: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var phase := 0.0
	for i in int(RATE * length):
		var t := float(i) / RATE
		var f := lerpf(f0, f1, t / length)
		phase += TAU * f / RATE
		var s := sin(phase)
		if square > 0.0:
			s = signf(s)
		var env := exp(-t * decay)
		var n := rng.randf_range(-1.0, 1.0) * click * exp(-t * 60.0)
		out.append((s * 0.8 + n) * env)
	return out


## Filtered noise whose brightness moves from `b0` to `b1` (0..1).
static func _noise_sweep(length: float, b0: float, b1: float, rng: RandomNumberGenerator, decay: float, swell := false) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var lp := 0.0
	for i in int(RATE * length):
		var t := float(i) / RATE
		var k := lerpf(b0, b1, t / length)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * k
		var env := sin(PI * t / length) if swell else exp(-t * decay)
		out.append(lp * env * 0.9)
	return out


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
