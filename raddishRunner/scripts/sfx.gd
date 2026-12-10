extends Node
## Radish Runner — tiny procedural sound effects.
## Everything is synthesized in code (no audio files): simple sine chirps and
## arpeggios baked into 16-bit AudioStreamWAV at 22050 Hz. A small pool of
## AudioStreamPlayers plays them round-robin.

const RATE := 22050

## Cache so we only synthesize each sound once.
var _cache: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)


# ---------------------------------------------------------------- public API

func jump() -> void:
	_play(_chirp(440.0, 880.0, 0.14, 0.22))


func collect(combo := 1) -> void:
	## Rising chime — each combo step in the chain lifts the arpeggio a little.
	var mult := 1.0 + 0.15 * mini(combo - 1, 4)
	_play(_arpeggio([660.0 * mult, 880.0 * mult, 1320.0 * mult], 0.07, 0.30))


func coin() -> void:
	## Bright little ding for grabbing a golden coin.
	_play(_chirp(988.0, 1319.0, 0.12, 0.20))


func hit() -> void:
	_play(_thud())


func fall() -> void:
	_play(_chirp(500.0, 90.0, 0.5, 0.35))


func splash() -> void:
	_play(_splash_noise())


func crane() -> void:
	## Little motor whir as the rescue crane stands up.
	_play(_chirp(150.0, 340.0, 0.6, 0.16))


func clear() -> void:
	_play(_arpeggio([523.0, 659.0, 784.0, 1047.0], 0.12, 0.5))


func win() -> void:
	_play(_arpeggio([523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0], 0.14, 0.7))


func game_over() -> void:
	_play(_arpeggio([392.0, 330.0, 262.0, 196.0], 0.18, 0.6))


# ---------------------------------------------------------------- internals

func _play(stream: AudioStreamWAV) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.play()


func _chirp(from_hz: float, to_hz: float, dur: float, vol: float) -> AudioStreamWAV:
	var key := "chirp%.0f_%.0f_%.2f_%.2f" % [from_hz, to_hz, dur, vol]
	if _cache.has(key):
		return _cache[key]
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var hz := lerpf(from_hz, to_hz, t)
		phase += TAU * hz / RATE
		# Quick attack, smooth decay envelope.
		var env := minf(t * 12.0, 1.0) * (1.0 - t * t)
		buf[i] = sin(phase) * env * vol
	var s := _to_wav(buf)
	_cache[key] = s
	return s


func _arpeggio(notes: Array, note_dur: float, total_dur: float) -> AudioStreamWAV:
	var key := "arp%d_%.2f_%.2f" % [notes.size(), note_dur, total_dur]
	if _cache.has(key):
		return _cache[key]
	var n := int(total_dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var note_len := int(note_dur * RATE)
	for i in n:
		var idx := i / note_len
		if idx >= notes.size():
			break
		var hz: float = notes[idx]
		var t := float(i % note_len) / float(note_len)
		var env := minf(t * 16.0, 1.0) * (1.0 - t)
		buf[i] += sin(TAU * hz * float(i % note_len) / RATE) * env * 0.25
	var s := _to_wav(buf)
	_cache[key] = s
	return s


func _splash_noise() -> AudioStreamWAV:
	if _cache.has("splash"):
		return _cache["splash"]
	var dur := 0.5
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / float(n)
		# White noise through a cheap low-pass → watery shhh.
		last = lerpf(last, randf() * 2.0 - 1.0, 0.22)
		var env := (1.0 - t) * (1.0 - t)
		buf[i] = last * env * 0.5
	var s := _to_wav(buf)
	_cache["splash"] = s
	return s


func _thud() -> AudioStreamWAV:
	if _cache.has("thud"):
		return _cache["thud"]
	var dur := 0.25
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * lerpf(160.0, 60.0, t) / RATE
		var env := (1.0 - t) * (1.0 - t)
		buf[i] = (sin(phase) * 0.7 + (randf() * 2.0 - 1.0) * 0.3) * env * 0.4
	var s := _to_wav(buf)
	_cache["thud"] = s
	return s


func _to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		var v := clampf(buf[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	return s