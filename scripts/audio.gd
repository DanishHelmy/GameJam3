extends Node
## Music + sound effects, all generated from code (no audio files needed).
## Everything plays through plain (non-positional) players so it is always audible.

const RATE := 12000
const BPM := 124.0
const POOL := 10

var music_player: AudioStreamPlayer
var pool: Array[AudioStreamPlayer] = []
var sfx: Dictionary = {}
var next_voice := 0
var music_on := true
var tracks: Dictionary = {}
var voices: Array = []
var hey: Dictionary = {}     # character name -> their own "Hey!" line
var current_track := ""


func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -6.0
	add_child(music_player)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	_build_sfx()
	_load_real_audio()
	if not tracks.has("chase"):
		tracks["chase"] = _build_music()          # fallback: generated tune
	if not tracks.has("menu"):
		tracks["menu"] = tracks["chase"]


## Your recorded files (res://Audio/). Anything missing falls back to the generated sound.
func _load_real_audio() -> void:
	for pair in [["menu", "Main menu.mp3"], ["chase", "Chasing Scene.mp3"]]:
		var st = _try_load("res://Audio/" + pair[1])
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
		if st:
			tracks[pair[0]] = st
	for pair in [["pickup", "Collect Items.mp3"], ["hit", "Farhan hitting something.mp3"]]:
		var st = _try_load("res://Audio/" + pair[1])
		if st:
			sfx[pair[0]] = st
	for who in ["Bang Man", "Kak Rozi", "Muthu", "Uncle Lim"]:
		var st = _try_load("res://Audio/%s Hey.mp3" % who)
		if st:
			voices.append(st)
			hey[who] = st


func _try_load(path: String) -> Resource:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func play_track(track: String) -> void:
	if not music_on or not tracks.has(track):
		return
	if current_track == track and music_player.playing:
		return
	current_track = track
	music_player.stream = tracks[track]
	music_player.play()


func play_music() -> void:
	play_track("menu")


func stop_music() -> void:
	music_player.stop()
	current_track = ""


func set_music_intensity(k: float) -> void:
	# a little louder / brighter when the mob is close
	music_player.pitch_scale = 1.0 + 0.06 * clampf(k, 0.0, 1.0)


## Play one character's own "Hey!" ("Bang Man", "Kak Rozi", "Uncle Lim", "Muthu").
func play_hey(who: String, volume_db: float = 0.0) -> void:
	if not hey.has(who):
		return
	var p := pool[next_voice]
	next_voice = (next_voice + 1) % POOL
	p.stream = hey[who]
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()


func play_voice(volume_db: float = 0.0) -> void:
	if voices.is_empty():
		return
	var p := pool[next_voice]
	next_voice = (next_voice + 1) % POOL
	p.stream = voices[randi() % voices.size()]
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not sfx.has(sound):
		return
	var p := pool[next_voice]
	next_voice = (next_voice + 1) % POOL
	p.stream = sfx[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


# --------------------------------------------------------------------------
# Synthesis helpers
# --------------------------------------------------------------------------
func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * seconds))
	return b


func _freq(semitones: float) -> float:
	return 293.66 * pow(2.0, semitones / 12.0)      # D4 as the base


# --------------------------------------------------------------------------
# Sound effects
# --------------------------------------------------------------------------
func _build_sfx() -> void:
	# fruit pickup: quick rising two-note blip
	var s := _buf(0.22)
	for i in s.size():
		var t := float(i) / RATE
		var f := 880.0 if t < 0.08 else 1320.0
		s[i] = (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.15) * exp(-t * 11.0) * minf(t / 0.004, 1.0)
	sfx["pickup"] = _wav(s)

	# power-up grabbed: rising arpeggio
	s = _buf(0.5)
	for i in s.size():
		var t := float(i) / RATE
		var step := int(t / 0.09)
		var f: float = [523.0, 659.0, 784.0, 1046.0, 1318.0][mini(step, 4)]
		s[i] = sin(TAU * f * t) * 0.5 * exp(-fmod(t, 0.09) * 14.0) * (1.0 - t / 0.5)
	sfx["powerup"] = _wav(s)

	# jump: short upward whoosh
	s = _buf(0.18)
	for i in s.size():
		var t := float(i) / RATE
		var f := 260.0 + 900.0 * t / 0.18
		s[i] = sin(TAU * f * t) * 0.35 * (1.0 - t / 0.18) + (randf() * 2.0 - 1.0) * 0.08 * (1.0 - t / 0.18)
	sfx["jump"] = _wav(s)

	# slide: dirt swish
	s = _buf(0.35)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += ((randf() * 2.0 - 1.0) - lp) * 0.25
		s[i] = lp * 0.55 * sin(PI * t / 0.35)
	sfx["slide"] = _wav(s)

	# HIT: heavy thud + crunchy crash + descending "oof" - loud and obvious
	s = _buf(0.7)
	for i in s.size():
		var t := float(i) / RATE
		var thud := sin(TAU * (95.0 - 60.0 * t) * t) * exp(-t * 7.0) * 1.0
		var crash := (randf() * 2.0 - 1.0) * exp(-t * 16.0) * 0.8
		var oof := sin(TAU * (330.0 - 210.0 * t) * t) * exp(-t * 6.0) * 0.45
		s[i] = (thud + crash + oof) * minf(t / 0.003, 1.0)
	sfx["hit"] = _wav(s)

	# sampan shattering: glassy noise + descending clink
	s = _buf(0.6)
	for i in s.size():
		var t := float(i) / RATE
		var clink := sin(TAU * (2100.0 - 1200.0 * t) * t) * exp(-t * 9.0) * 0.4
		var shards := (randf() * 2.0 - 1.0) * exp(-t * 10.0) * 0.6
		s[i] = (clink + shards) * minf(t / 0.003, 1.0)
	sfx["shatter"] = _wav(s)

	# caught by the mob: low dissonant stinger
	s = _buf(1.5)
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.0
		for f in [147.0, 155.5, 207.0]:
			v += sin(TAU * f * (1.0 - t * 0.1) * t) * 0.22
		v *= exp(-t * 2.2)
		v += sin(TAU * 48.0 * t) * exp(-t * 4.5) * 0.9
		v += (randf() * 2.0 - 1.0) * exp(-t * 20.0) * 0.5
		s[i] = v
	sfx["caught"] = _wav(s)

	# chicken squawk
	s = _buf(0.28)
	for i in s.size():
		var t := float(i) / RATE
		var f := 700.0 + 500.0 * sin(TAU * 18.0 * t) + 300.0 * (1.0 - t / 0.28)
		s[i] = sign(sin(TAU * f * t)) * 0.18 * sin(PI * t / 0.28)
	sfx["chicken"] = _wav(s)

	# menu click
	s = _buf(0.08)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = sin(TAU * 700.0 * t) * exp(-t * 45.0) * 0.5
	sfx["click"] = _wav(s)


# --------------------------------------------------------------------------
# Music: a bouncy kampung-style loop (D major pentatonic, plucked lead,
# bass and hand-drum). 8 bars, loops seamlessly.
# --------------------------------------------------------------------------
const PENTA := [0, 2, 4, 7, 9]
const PHRASE_A := [0, -1, 2, 3, 4, 3, 2, -1, 3, 4, 5, 4, 3, 2, 0, -1]
const PHRASE_A2 := [0, -1, 2, 3, 4, 3, 2, 3, 4, 5, 6, 5, 4, 3, 2, -1]
const PHRASE_B := [4, -1, 5, 6, 5, 4, 3, -1, 2, 3, 4, 3, 2, 0, -1, 0]
const BASS := [0, 0, -3, -3, 2, 2, -3, -3]      # semitones below, one per 8 steps (D, D, A, A, E, E, A, A)


func _degree_to_semitones(d: int) -> float:
	return float(PENTA[d % 5] + 12 * (d / 5))


func _build_music() -> AudioStreamWAV:
	var step_len := 60.0 / BPM / 2.0                # one eighth note
	var steps := 64
	var total := _buf(step_len * steps)
	var melody: Array = []
	melody.append_array(PHRASE_A)
	melody.append_array(PHRASE_A2)
	melody.append_array(PHRASE_B)
	melody.append_array(PHRASE_A)
	for n in steps:
		var start := int(n * step_len * RATE)
		# lead: pluck
		var deg: int = melody[n]
		if deg >= 0:
			_pluck(total, start, _freq(_degree_to_semitones(deg)), 0.34, 0.42)
		# bass on each half-bar
		if n % 4 == 0:
			var root: float = BASS[(n / 8) % BASS.size()]
			_pluck(total, start, _freq(root - 24.0), 0.5, 0.5, true)
		# hand drums: kick on 1 and 3, slap on 2 and 4, soft shaker every step
		if n % 8 == 0:
			_kick(total, start)
		elif n % 8 == 4:
			_slap(total, start)
		elif n % 8 == 6:
			_slap(total, start, 0.5)
		_shaker(total, start, 0.14 if n % 2 == 0 else 0.08)
	# gentle limiter
	var peak := 0.0
	for v in total:
		peak = maxf(peak, absf(v))
	if peak > 0.9:
		for i in total.size():
			total[i] = total[i] / peak * 0.9
	return _wav(total, true)


func _add(buf: PackedFloat32Array, i: int, v: float) -> void:
	var j := i % buf.size()                          # wraps so the tail loops cleanly
	buf[j] += v


func _pluck(buf: PackedFloat32Array, start: int, f: float, dur: float, amp: float, bass: bool = false) -> void:
	var n := int(RATE * dur)
	for k in n:
		var t := float(k) / RATE
		var env := exp(-t * (6.0 if not bass else 4.0)) * minf(t / 0.004, 1.0)
		var v := sin(TAU * f * t)
		if not bass:
			v += 0.45 * sin(TAU * f * 2.0 * t) * exp(-t * 9.0) + 0.2 * sin(TAU * f * 3.0 * t) * exp(-t * 14.0)
		_add(buf, start + k, v * env * amp)


func _kick(buf: PackedFloat32Array, start: int) -> void:
	var n := int(RATE * 0.22)
	for k in n:
		var t := float(k) / RATE
		_add(buf, start + k, sin(TAU * (110.0 - 70.0 * minf(t / 0.12, 1.0)) * t) * exp(-t * 16.0) * 0.8)


func _slap(buf: PackedFloat32Array, start: int, amp: float = 1.0) -> void:
	var n := int(RATE * 0.12)
	var lp := 0.0
	for k in n:
		var t := float(k) / RATE
		lp += ((randf() * 2.0 - 1.0) - lp) * 0.5
		_add(buf, start + k, (lp * 0.5 + sin(TAU * 210.0 * t) * 0.3) * exp(-t * 28.0) * amp * 0.6)


func _shaker(buf: PackedFloat32Array, start: int, amp: float) -> void:
	var n := int(RATE * 0.05)
	var prev := 0.0
	for k in n:
		var t := float(k) / RATE
		var nz := randf() * 2.0 - 1.0
		_add(buf, start + k, (nz - prev) * exp(-t * 60.0) * amp)
		prev = nz
