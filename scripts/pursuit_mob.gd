extends Node3D
## The angry villagers chasing Farhan.
## `gap` is the distance (metres) between the mob and Farhan: 0 means caught.
## The mob sits behind the player (+Z), the world scrolls toward +Z.

const Characters = preload("res://scripts/characters.gd")

signal caught
signal footstep(strength: float)

const START_GAP := 9.0
const MAX_GAP := 10.0
const RECOVERY := 0.5          # metres per second of clean running
const RECOVERY_DELAY := 1.2    # recovery pauses this long after a hit
const MAX_HITS := 2             # you can be hit twice; the second one catches you
const HIT_GAPS := [9.0, 4.0]    # mob distance after 0, 1 hits
const HEAL_TIME := 7.0          # run clean this long and one hit is forgiven (the mob drops back)
const TENSE_GAP := 3.5         # below this: dust, shake, tense audio
const CATCH_GAP := 1.3
const HOP_DUR := 0.55
const TRIP_DUR := 1.1
const RATE := 22050

class Pursuer:
	var name := ""
	var node: Node3D
	var body: Node3D
	var anim: AnimationPlayer
	var dust: CPUParticles3D
	var dust_extra: CPUParticles3D
	var base_x := 0.0
	var base_z := 0.0
	var off_x := 0.0
	var off_z := 0.0
	var phase := 0.0
	var pace := 1.0
	var hop_t := 0.0
	var trip_t := 0.0
	var lag := 0.0

var gap: float = START_GAP
var hits: int = 0
var clean_t: float = 0.0
var shown_gap: float = START_GAP
var tension: float = 0.0
var closeness: float = 0.0
var is_caught: bool = false
var hit_cooldown: float = 0.0
var t: float = 0.0
var trail_x: float = 0.0
var step_timer: float = 0.3
var shout_timer: float = 3.0
var breath_timer: float = 1.0
var obstacles: Node3D          # set by the game so the mob can react to obstacles

var pursuers: Array[Pursuer] = []
var player_dust: CPUParticles3D
var mat_cache: Dictionary = {}
var dust_mesh: SphereMesh
var dust_mat: StandardMaterial3D
var dust_ramp: Gradient

var snd_step: AudioStreamWAV
var snd_shout: Array[AudioStreamWAV] = []
var snd_pant: AudioStreamWAV
var snd_stinger: AudioStreamWAV

@onready var audio_steps: AudioStreamPlayer3D = $PursuitAudioPlayer
@onready var audio_voice: AudioStreamPlayer3D = $VoicePlayer
@onready var audio_stinger: AudioStreamPlayer3D = $StingerPlayer


# --------------------------------------------------------------------------
# Setup
# --------------------------------------------------------------------------
func _ready() -> void:
	for pl in [$PursuitAudioPlayer, $VoicePlayer, $StingerPlayer]:
		pl.volume_db = -80.0
		pl.autoplay = false
	_make_sounds()
	_make_dust_assets()
	# Bang Man leads, Kak Rozi and Uncle Lim flank, Muthu and Sapi charge at the back
	pursuers.append(_make_pursuer($LeaderPursuer, {
		"who": "bang_man", "x": 0.0, "z": 0.0, "pace": 1.0, "scale": 0.85}))
	pursuers.append(_make_pursuer($FlankPursuer_Left, {
		"who": "kak_rozi", "x": -2.0, "z": 1.0, "pace": 0.93, "scale": 0.82}))
	pursuers.append(_make_pursuer($FlankPursuer_Right, {
		"who": "uncle_lim", "x": 2.0, "z": 1.4, "pace": 0.97, "scale": 0.86}))
	pursuers.append(_make_pursuer($RearPursuer, {
		"who": "muthu", "x": -0.9, "z": 2.5, "pace": 0.9, "scale": 0.95}))
	pursuers.append(_make_pursuer($Sapi, {
		"who": "sapi", "x": 1.2, "z": 2.7, "pace": 1.1, "scale": 0.85}))
	player_dust = _make_dust(1.0)
	add_child(player_dust)
	reset()


func _m(c: Color) -> StandardMaterial3D:
	var key := c.to_html(false)
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	mat_cache[key] = m
	return m


func _mk(mesh: Mesh, c: Color, parent: Node, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _m(c)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func _cyl(rt: float, rb: float, h: float, seg: int = 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


func _sph(r: float, seg: int = 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = seg / 2
	return m


func _pivot(pname: String, parent: Node, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = pname
	n.position = pos
	parent.add_child(n)
	return n


func _make_dust_assets() -> void:
	dust_mesh = _sph(0.2, 6)
	dust_mat = StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.62, 0.46, 0.28)
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.vertex_color_use_as_albedo = true
	dust_ramp = Gradient.new()
	dust_ramp.set_color(0, Color(1, 1, 1, 0.55))
	dust_ramp.set_color(1, Color(1, 1, 1, 0.0))


func _make_dust(size: float) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.amount = 14
	d.lifetime = 0.8
	d.local_coords = false
	d.emitting = false
	d.mesh = dust_mesh
	d.material_override = dust_mat
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	d.emission_sphere_radius = 0.3
	d.direction = Vector3(0, 0.5, 1)
	d.spread = 35.0
	d.initial_velocity_min = 4.0
	d.initial_velocity_max = 8.0
	d.gravity = Vector3(0, 0.6, 0)
	d.scale_amount_min = 0.5 * size
	d.scale_amount_max = 1.2 * size
	d.color_ramp = dust_ramp
	return d


func _make_pursuer(root: Node3D, cfg: Dictionary) -> Pursuer:
	var p := Pursuer.new()
	p.node = root
	p.base_x = cfg["x"]
	p.base_z = cfg["z"]
	p.off_x = p.base_x
	p.off_z = p.base_z
	p.pace = cfg["pace"]
	p.phase = randf() * TAU
	p.name = String(cfg["who"])

	var body := _pivot("Body", root, Vector3.ZERO)
	p.body = body
	var rig := _pivot("Rig", body, Vector3.ZERO)
	rig.scale = Vector3.ONE * float(cfg["scale"])
	# Blocky 3D characters, coloured and dressed after the character sheets
	var quad := false
	match String(cfg["who"]):
		"bang_man":
			Characters.build_bang_man(rig)
		"kak_rozi":
			Characters.build_kak_rozi(rig)
		"uncle_lim":
			Characters.build_uncle_lim(rig)
		"muthu":
			Characters.build_muthu(rig)
		"sapi":
			Characters.build_sapi(rig)
			quad = true
	rig.scale = Vector3.ONE * float(cfg["scale"])
	root.add_child(Characters.blob_shadow(1.0 if not quad else 1.3))
	p.anim = Characters.add_run_anim(root, quad)
	p.dust = _make_dust(1.0)
	p.dust_extra = _make_dust(1.5)
	p.dust_extra.amount = 18
	root.add_child(p.dust)
	root.add_child(p.dust_extra)
	p.dust.position = Vector3(0, 0.1, 0.1)
	p.dust_extra.position = Vector3(0, 0.1, 0.1)
	return p


# --------------------------------------------------------------------------
# Procedural audio (no files needed)
# --------------------------------------------------------------------------
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _make_sounds() -> void:
	# footstep: dull thud + dirt crunch
	var n := int(RATE * 0.18)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var tt := float(i) / RATE
		lp += ((randf() * 2.0 - 1.0) - lp) * 0.3
		s[i] = (lp * 0.7 * exp(-tt * 28.0) + sin(TAU * 70.0 * tt) * exp(-tt * 30.0)) * 0.9
	snd_step = _wav(s)

	# angry shouts (two voices)
	for base in [150.0, 205.0]:
		snd_shout.append(_make_shout(base, 0.55))

	# panting: breathy noise bursts
	n = int(RATE * 0.28)
	s = PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	for i in n:
		var tt := float(i) / n
		var nz := randf() * 2.0 - 1.0
		var hp := nz - prev
		prev = nz
		s[i] = hp * 0.35 * pow(sin(tt * PI), 2.0)
	snd_pant = _wav(s)

	# catch stinger: low boom + descending dissonant cluster
	n = int(RATE * 1.4)
	s = PackedFloat32Array()
	s.resize(n)
	for i in n:
		var tt := float(i) / RATE
		var env := exp(-tt * 2.6)
		var v := 0.0
		for f in [196.0, 207.65, 277.18]:
			v += sin(TAU * f * (1.0 - tt * 0.12) * tt) * 0.22
		v *= env
		v += sin(TAU * 52.0 * tt) * exp(-tt * 5.0) * 0.8
		v += (randf() * 2.0 - 1.0) * exp(-tt * 18.0) * 0.5
		s[i] = v
	snd_stinger = _wav(s)

	audio_steps.stream = snd_step
	audio_stinger.stream = snd_stinger


func _make_shout(base: float, dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var tt := float(i) / RATE
		var f := base * (1.25 - 0.45 * tt / dur) * (1.0 + 0.04 * sin(TAU * 6.0 * tt))
		phase += TAU * f / RATE
		var v := 0.0
		for k in range(1, 8):
			v += sin(phase * k) / k
		lp += (v + (randf() * 2.0 - 1.0) * 0.5 - lp) * 0.35
		var env: float = minf(tt / 0.04, 1.0) * (1.0 - pow(tt / dur, 2.0))
		s[i] = lp * env * 0.55
	return _wav(s)


# --------------------------------------------------------------------------
# Public API
# --------------------------------------------------------------------------
func reset() -> void:
	gap = START_GAP
	hits = 0
	clean_t = 0.0
	shown_gap = START_GAP
	tension = 0.0
	closeness = 0.0
	is_caught = false
	hit_cooldown = 0.0
	trail_x = 0.0
	step_timer = 0.3
	shout_timer = 3.0
	breath_timer = 1.0
	position = Vector3(0, 0, shown_gap)
	for p in pursuers:
		p.off_x = p.base_x
		p.off_z = p.base_z
		p.hop_t = 0.0
		p.trip_t = 0.0
		p.lag = 0.0
		p.body.position = Vector3.ZERO
		p.body.rotation = Vector3.ZERO
		p.dust.emitting = false
		p.dust_extra.emitting = false
		p.anim.speed_scale = 1.0
	player_dust.emitting = false


## After the cutscene the mob is still right on Farhan's heels, then eases back to its usual gap.
func start_close(close_gap: float = 4.0) -> void:
	gap = close_gap
	shown_gap = close_gap
	hit_cooldown = 1.5     # keep chasing closely for a moment before they start to fall back
	position = Vector3(0, 0, shown_gap)


## Farhan clipped something. Returns true if that was the last hit and the mob caught him.
func stumble() -> bool:
	if is_caught:
		return true
	hits += 1
	clean_t = 0.0
	hit_cooldown = RECOVERY_DELAY
	if hits >= MAX_HITS:
		gap = 0.0
		trigger_catch()
		return true
	gap = minf(gap, HIT_GAPS[hits])     # the mob steps closer, and stays closer
	return false


func trigger_catch() -> void:
	if is_caught:
		return
	is_caught = true
	for p in pursuers:
		p.dust.emitting = false
		p.dust_extra.emitting = false
	player_dust.emitting = false
	caught.emit()   # the game plays the catch sound; the mob makes no noise of its own


func tick(delta: float, player_pos: Vector3, speed: float, grounded: bool) -> void:
	t += delta
	if is_caught:
		_tick_caught(delta, player_pos)
		return

	# natural recovery while running cleanly
	hit_cooldown = maxf(0.0, hit_cooldown - delta)
	if hit_cooldown <= 0.0:
		# like Subway Surfers: run clean and the mob slowly falls back, forgiving one hit at a time
		clean_t += delta
		if clean_t >= HEAL_TIME and hits > 0:
			hits -= 1
			clean_t = 0.0
		gap = move_toward(gap, HIT_GAPS[mini(hits, HIT_GAPS.size() - 1)], RECOVERY * delta)
	tension = clampf(1.0 - gap / TENSE_GAP, 0.0, 1.0) if gap < TENSE_GAP else 0.0
	closeness = clampf(1.0 - gap / MAX_GAP, 0.0, 1.0)

	# mob trails Farhan's lane with a lag and a slight weave
	trail_x = lerpf(trail_x, player_pos.x, minf(1.0, delta * 2.5))
	shown_gap = lerpf(shown_gap, gap, minf(1.0, delta * 8.0))
	position = Vector3(trail_x + sin(t * 1.7) * 0.3, 0.0, shown_gap)

	var run_rate := 0.75 + speed * 0.028
	for p in pursuers:
		_check_obstacles(p)
		_tick_pursuer(p, delta, run_rate, speed)

	# player's own dust kicks up when the mob is right behind
	player_dust.global_position = Vector3(player_pos.x, 0.1, player_pos.z + 0.2)
	player_dust.emitting = tension > 0.0 and grounded
	player_dust.initial_velocity_min = speed * 0.4
	player_dust.initial_velocity_max = speed * 0.7

	_tick_audio(delta)


func _tick_pursuer(p: Pursuer, delta: float, run_rate: float, speed: float) -> void:
	p.off_x = lerpf(p.off_x, p.base_x, minf(1.0, delta * 4.0))
	p.off_z = lerpf(p.off_z, p.base_z, minf(1.0, delta * 4.0))
	var y := 0.0
	var tilt := 0.0
	var lag_target := 0.0
	var sluggish := 1.0

	if p.hop_t > 0.0:
		p.hop_t = maxf(0.0, p.hop_t - delta)
		var k := 1.0 - p.hop_t / HOP_DUR
		y = sin(k * PI) * 1.25
		tilt = -sin(k * PI) * 0.25
	if p.trip_t > 0.0:
		p.trip_t = maxf(0.0, p.trip_t - delta)
		var k := 1.0 - p.trip_t / TRIP_DUR
		tilt = -sin(k * PI) * 1.25
		y = -sin(k * PI) * 0.15
		lag_target = sin(k * PI) * 2.2
		sluggish = 0.3
	p.lag = lerpf(p.lag, lag_target, minf(1.0, delta * 6.0))
	p.body.position.y = y
	p.body.rotation.x = tilt

	p.node.position = Vector3(
		p.off_x + sin(t * 2.0 + p.phase) * 0.25, 0.0, p.off_z + p.lag)

	# villagers sprint harder the closer they get
	p.anim.speed_scale = run_rate * p.pace * (1.0 + 0.6 * closeness + 0.5 * tension) * sluggish

	# dust
	var grounded := y < 0.1
	p.dust.emitting = shown_gap < 7.0 and grounded
	p.dust_extra.emitting = tension > 0.0 and grounded
	for d in [p.dust, p.dust_extra]:
		d.initial_velocity_min = speed * 0.4
		d.initial_velocity_max = speed * 0.7


## The mob ignores obstacles completely: it runs straight through them, with no hop,
## no trip and no sound.
func _check_obstacles(_p: Pursuer) -> void:
	return


func _tick_caught(delta: float, player_pos: Vector3) -> void:
	shown_gap = lerpf(shown_gap, CATCH_GAP, minf(1.0, delta * 5.0))
	trail_x = lerpf(trail_x, player_pos.x, minf(1.0, delta * 5.0))
	position = Vector3(trail_x, 0.0, shown_gap)
	var spots := [Vector2(0.0, 0.2), Vector2(-1.4, 0.6), Vector2(1.4, 0.9), Vector2(-0.6, 1.6), Vector2(0.9, 1.9)]
	for i in pursuers.size():
		var p := pursuers[i]
		p.off_x = lerpf(p.off_x, spots[i].x, minf(1.0, delta * 5.0))
		p.off_z = lerpf(p.off_z, spots[i].y, minf(1.0, delta * 5.0))
		p.lag = lerpf(p.lag, 0.0, minf(1.0, delta * 5.0))
		p.node.position = Vector3(p.off_x, 0.0, p.off_z)
		p.body.position.y = lerpf(p.body.position.y, 0.0, minf(1.0, delta * 8.0))
		p.body.rotation.x = lerpf(p.body.rotation.x, -0.15, minf(1.0, delta * 6.0))
		p.anim.speed_scale = lerpf(p.anim.speed_scale, 0.8, minf(1.0, delta * 3.0))


# --------------------------------------------------------------------------
# Audio behaviour
# --------------------------------------------------------------------------
## The mob is silent while chasing: no footsteps, shouts or panting. Only the dust and the
## camera shake on footsteps remain (so you still feel it close behind). The one sound it
## makes is the stinger when it catches Farhan.
func _tick_audio(delta: float) -> void:
	step_timer -= delta
	if step_timer <= 0.0:
		step_timer = lerpf(0.5, 0.2, closeness) * randf_range(0.95, 1.05)
		if tension > 0.0:
			footstep.emit(0.35 * tension)


func _play_shout(pitch: float) -> void:
	audio_voice.stream = snd_shout[randi() % snd_shout.size()]
	audio_voice.volume_db = lerpf(-12.0, 0.0, maxf(closeness, 0.4))
	audio_voice.pitch_scale = pitch * randf_range(0.92, 1.08)
	audio_voice.play()


func _play_thump() -> void:
	audio_stinger.stream = snd_step
	audio_stinger.volume_db = 4.0
	audio_stinger.pitch_scale = 0.55
	audio_stinger.play()
