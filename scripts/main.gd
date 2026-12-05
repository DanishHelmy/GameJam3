extends Node3D
## The Great Kampung Heist - 3-lane endless runner in a Southeast Asian village.
## Everything (models, scenery, HUD) is built procedurally from code.

const Characters = preload("res://scripts/characters.gd")
const Props = preload("res://scripts/props.gd")
const Scenery = preload("res://scripts/scenery.gd")
const UIIcon = preload("res://scripts/ui_icon.gd")
const STALL_SCENE := preload("res://scenes/PasarMalamStall.tscn")
const STALL_TOP := 2.6          # tall like a Subway Surfers train: a normal jump (1.9) can't reach it
const RAMP_LEN := 7.0
const STALL_HALF_LEN := 2.4
const STALL_HALF_W := 1.3

const LANES := [-3.0, 0.0, 3.0]
const SEG_LEN := 40.0
const SEG_COUNT := 6
const SPAWN_Z := -110.0
const FIRST_ROW_PULL := 60.0    # the very first row starts this much closer than normal spawns
const LANE_SPEED := 15.0
const JUMP_V := 11.0
const GRAVITY := 32.0
const SLIDE_TIME := 0.8
const BASE_SPEED := 14.0
const MAX_SPEED := 34.0
const POWER_MAX := 10.0
const MAGNET_TIME := 8.0
const MAGNET_RANGE := 16.0       # a sensible pull range (was 45)
const SHIELD_TIME := 10.0
const RIG_SCALE := 0.95
const SKY_SPAWN_Z := -70.0      # sky fruit and pigeons appear this far ahead (closer than village spawns)
const FLY_SPEED_MULT := 1.7     # the world rushes past this much faster while flying
const KITE_TIME := 22.0        # Wau (kite): carries you up into the clouds
const SKY_Y := 48.0             # the cloud world floats this high above the village
const SKY_RISE := 16.0         # climb speed (m/s) when the kite takes you up
const SKY_FALL := 14.0         # float-down speed when the kite runs out
const SKY_LANE_Y := 0.0         # fruit/pigeons in the sky sit at Farhan's chest height, like on the ground
const FRUIT_Y := 1.0            # fruit at Farhan's chest height
const SELIPAR_TIME := 10.0     # Selipar (flip-flops): super jump
const SELIPAR_JUMP := 1.75      # boots jump apex ~ 5.8 m: clears a stall (2.6) and lands on it
const BRIDGE_CHANCE := 0.3

enum State { START, INTRO, PLAYING, PAUSED, CAUGHT, OVER }

var state: int = State.START
var speed: float = BASE_SPEED
var distance: float = 0.0
var score: int = 0
var best: int = 0
var best_distance: int = 0
var save_path: String = "user://test_save.cfg" if OS.get_environment("KH_TEST") != "" else "user://best.cfg"
var session_best: int = 0
var session_best_distance: int = 0
var collected: int = 0
var power: float = 0.0
var magnet_left: float = 0.0
var shield_left: float = 0.0
var kite_left: float = 0.0
var selipar_left: float = 0.0
var fly_y: float = 0.0           # how high above the village Farhan is (0 on the ground, SKY_Y in the clouds)
var sky_material: ProceduralSkyMaterial
var environment: Environment
var sky_group: Node3D           # cloud scenery, only visible while up there
var sky_clouds: Array[Node3D] = []
var pigeon_hits: int = 0                 # pigeons you've hit in the sky (the second one catches you)
var flock: Node3D                        # the pigeons chasing Farhan after a hit
var flock_birds: Array[Node3D] = []
var flock_shown: float = 14.0
var flock_target: float = 6.0
var cover_group: Node3D         # low clouds that fade the ground out while climbing
var cover_clouds: Array[Node3D] = []
var world_nodes: Array[Node3D] = []   # village scenery hidden while in the clouds
var landing: bool = false
var kite_node: Node3D
var power_rows: Dictionary = {}
var power_box: VBoxContainer
var sampan_btn: Button
var vol_btn: Button
var rotate_hint: ColorRect
var paused_for_rotate := false
var vol_icon: Control
var volume_level: int = 2
var spawn_acc: float = 0.0
var row_extent: float = 0.0
var train_id: int = 0
var sky_acc: float = 0.0
var sky_pigeon_acc: float = 0.0
var sky_lane: int = 1
var next_gap: float = 22.0
var run_t: float = 0.0
var last_tap: float = -10.0

# player state
var lane: int = 1
var py: float = 0.0
var vy: float = 0.0
var slide_t: float = 0.0
var floor_y: float = 0.0          # height of whatever Farhan is standing on (0 = dirt, STALL_TOP = roof)
var drop_t: float = 0.0           # >0: falling through a stall roof on purpose
var dropped_through: bool = false

# nodes
var player: Node3D
var rig: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var shield_node: Node3D
var farhan_head: Node3D
var farhan_boots: Array = []
var player_shadow: MeshInstance3D
var cam: Camera3D
var segments: Array[Node3D] = []
var obstacles: Node3D
var pickups: Node3D
var sun: DirectionalLight3D
var mob: Node3D
var stumble_slow: float = 0.0
var invuln: float = 0.0
var caught_t: float = 0.0
var step_shake: float = 0.0
var bar_gap: ProgressBar
var lbl_gap: Label
var vignette: ColorRect
var hud_layer: CanvasLayer
var audio: Node
var main_menu: Control
var controls_menu: Control

# hud
var lbl_score: Label
var lbl_dist: Label
var lbl_best: Label
var lbl_shield: Label
var bar_power: ProgressBar
var bar_magnet: ProgressBar
var start_panel: Control
var over_panel: Control
var lbl_over: Label
var lbl_over_pb: Label
var lbl_over_session: Label
var lbl_new_best: Label
var pause_panel: Control
var lbl_pause: Label
var pause_btn: Button
var intro: Node3D
var seen_intro := false

var mat_cache: Dictionary = {}
var baked: Dictionary = {}      # prop type -> Array of baked ArrayMesh variants
var durian_mesh: ArrayMesh
var sarong_tex: ImageTexture
var touch_start: Vector2 = Vector2.ZERO
var touching: bool = false


# --------------------------------------------------------------------------
# Setup
# --------------------------------------------------------------------------
func _ready() -> void:
	_load_best()
	audio = (load("res://scripts/audio.gd") as GDScript).new()
	add_child(audio)
	_build_environment()
	_build_player()
	_build_kite()
	obstacles = Node3D.new()
	add_child(obstacles)
	pickups = Node3D.new()
	add_child(pickups)
	mob = (load("res://scenes/PursuitMob.tscn") as PackedScene).instantiate()
	add_child(mob)
	mob.obstacles = obstacles
	mob.caught.connect(_on_mob_caught)
	mob.footstep.connect(func(s: float) -> void: step_shake = maxf(step_shake, s))
	_bake_scenery()
	for i in SEG_COUNT:
		var seg := Node3D.new()
		seg.position.z = 20.0 - i * SEG_LEN
		add_child(seg)
		segments.append(seg)
		_build_segment(seg)
	for seg in segments:
		world_nodes.append(seg)
	_build_sky()
	_build_hud()
	_apply_volume()
	_show_start()
	audio.play_music()
	_update_camera(1.0)


# --------------------------------------------------------------------------
# The cloud world (Wau flight)
# --------------------------------------------------------------------------
## A second world far above the village: a bright sky, a sea of clouds below, and puffy
## clouds streaming past. It only shows while Farhan is up there.
func _build_sky() -> void:
	sky_group = Node3D.new()
	sky_group.visible = false
	add_child(sky_group)
	# a sea of clouds well below the flight path: Farhan flies ABOVE it
	var deep := _mk(_box(300, 0.6, 560), Color(0.7, 0.8, 0.95), sky_group, Vector3(0, SKY_Y - 9.0, -170), Vector3.ZERO, false)
	deep.material_override = _mat(Color(0.7, 0.8, 0.95), true, 1.0)
	for i in 140:
		_make_cloud(Vector3(randf_range(-75.0, 75.0), SKY_Y - randf_range(5.0, 11.0), randf_range(-340.0, 50.0)), randf_range(2.2, 4.4), true)
	# clouds that stream past at the flight height (they scroll toward the camera)
	for i in 38:
		var c := _make_cloud(Vector3(sign(randf() - 0.5) * randf_range(9.0, 42.0), SKY_Y + randf_range(1.0, 20.0), randf_range(-260.0, 30.0)), randf_range(1.0, 2.6), false)
		sky_clouds.append(c)
	# cloud cover: puffs that grow in below Farhan as he climbs, hiding the village before it is hidden
	cover_group = Node3D.new()
	cover_group.visible = false
	add_child(cover_group)
	for i in 110:
		var cc := _make_cloud(Vector3(randf_range(-70.0, 70.0), randf_range(9.0, 19.0), randf_range(-300.0, 40.0)), randf_range(3.0, 6.0), true)
		sky_group.remove_child(cc)
		cover_group.add_child(cc)
		cover_clouds.append(cc)
	# a warm sun disc high up so the sky has a focal point
	var sun_disc := _mk(_sph(14.0, 16), Color(1.0, 0.93, 0.6), sky_group, Vector3(40, SKY_Y + 90.0, -300), Vector3.ZERO, false)
	sun_disc.material_override = _mat(Color(1.0, 0.93, 0.6), true, 1.0)


func _make_cloud(pos: Vector3, size: float, flat: bool) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	sky_group.add_child(n)
	var white := Color(1.0, 0.99, 0.97)
	var parts := randi_range(4, 7)
	for i in parts:
		var r := size * randf_range(0.8, 1.6)
		var b := _mk(_sph(r, 8), white, n, Vector3(randf_range(-1.8, 1.8) * size, randf_range(0.0, 0.9) * size * (0.4 if flat else 1.0), randf_range(-1.4, 1.4) * size), Vector3.ZERO, false)
		b.scale = Vector3(1.0, 0.62, 1.0)
		b.material_override = _mat(white, true, 1.0)
	return n


## Called once when the kite starts: a little whoosh and pickups already on screen are cleared
## so nothing from the village hangs in the air.
func _enter_sky() -> void:
	audio.play("powerup", 1.0, 1.25)
	landing = false
	invuln = maxf(invuln, 1.0)
	for p in pickups.get_children():
		if not p.has_meta("sky"):
			p.queue_free()
	for o in obstacles.get_children():
		o.queue_free()
	# fill the cloud lane ahead of him straight away, close, so it reaches him as he climbs
	var lane_now := 1
	var z := -30.0
	while z > SKY_SPAWN_Z:
		if randf() < 0.18:
			lane_now = clampi(lane_now + (1 if randf() < 0.5 else -1), 0, 2)
		var sp := _make_pickup(["durian", "mooncake", "kek_lapis", "durian", "curry"][randi() % 5])
		sp.position = Vector3(LANES[lane_now], SKY_Y + FRUIT_Y, z)
		sp.set_meta("base_y", SKY_Y + FRUIT_Y)
		sp.set_meta("sky", true)
		sp.scale = Vector3.ONE * 1.5
		pickups.add_child(sp)
		z -= 2.4
	sky_lane = lane_now
	sky_acc = 0.0


## The kite ran out: the sky clears and Farhan floats back down.
func _leave_sky() -> void:
	landing = true
	_clear_flock()      # the pigeons give up the chase
	for p in pickups.get_children():
		if p.has_meta("sky"):
			p.queue_free()
	for o in obstacles.get_children():
		if o.has_meta("sky"):
			o.queue_free()


## Back on the ground: restart the village obstacle stream with a clear run-up.
func _land() -> void:
	landing = false
	py = 0.0
	vy = 0.0
	spawn_acc = 0.0
	next_gap = 12.0
	invuln = maxf(invuln, 1.2)
	for seg in segments:
		seg.visible = true


func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.6, 0.86)
	sky_mat.sky_horizon_color = Color(1.0, 0.82, 0.55)
	sky_mat.ground_horizon_color = Color(1.0, 0.82, 0.55)
	sky_mat.ground_bottom_color = Color(0.45, 0.32, 0.18)
	sky_material = sky_mat
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff0d0")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.78
	env.fog_enabled = true
	env.fog_light_color = Color(1.0, 0.84, 0.6)
	env.fog_density = 0.0055
	environment = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.75)
	sun.light_energy = 0.95
	sun.rotation_degrees = Vector3(-42, 18, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 420.0
	add_child(cam)


# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------
func _mat(c: Color, glow: bool = false, rough: float = 0.9) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(true), glow, rough]
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.8
	mat_cache[key] = m
	return m


func _mk(mesh: Mesh, c: Color, parent: Node, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.position = pos
	mi.rotation_degrees = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _sph(r: float, seg: int = 14) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = seg / 2
	return m


func _pivot(parent: Node, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


# --------------------------------------------------------------------------
# Player (Kampung lad: songkok + kain pelikat)
# --------------------------------------------------------------------------
func _make_sarong_tex() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for x in 16:
		for y in 16:
			var c := Color(0.75, 0.15, 0.18)
			if x % 8 < 2 or y % 8 < 2:
				c = Color(0.95, 0.8, 0.25)
			elif x % 8 == 4 or y % 8 == 4:
				c = Color(0.15, 0.2, 0.45)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _build_player() -> void:
	player = Node3D.new()
	add_child(player)
	rig = _pivot(player, Vector3.ZERO)
	rig.scale = Vector3.ONE * RIG_SCALE

	# Farhan: blocky 3D, dressed after his sheet (navy songkok, teal baju, checkered pelikat, rattan bag)
	var parts := Characters.build_farhan(rig)
	leg_l = parts["leg_l"]
	leg_r = parts["leg_r"]
	arm_l = parts["arm_l"]
	arm_r = parts["arm_r"]
	farhan_head = parts["head"]
	farhan_boots = parts["boots"]
	player_shadow = Characters.blob_shadow(0.8)
	add_child(player_shadow)

	# sampan: Farhan rides it while the power-up lasts (absorbs one hit)
	shield_node = _pivot(player, Vector3.ZERO)
	var boat := Props.sampan(0.9)
	boat.name = "SampanModel"
	boat.position = Vector3(0, 0.0, 0.0)
	shield_node.add_child(boat)
	shield_node.visible = false


# --------------------------------------------------------------------------
# Scenery
# --------------------------------------------------------------------------
## Build a handful of variants of each roadside prop ONCE and merge each into a single mesh.
func _bake_scenery() -> void:
	var tmp := Node3D.new()
	add_child(tmp)
	var kinds := {
		"house": [6, func(h: Node3D): _build_house(h, Vector3.ZERO, 1.0)],
		"palm": [8, func(h: Node3D): _build_palm(h, Vector3.ZERO)],
		"banana": [6, func(h: Node3D): _build_banana(h, Vector3.ZERO)],
		"bush": [6, func(h: Node3D): _build_bush(h, Vector3.ZERO)],
		"surau": [2, func(h: Node3D): _build_surau(h, Vector3.ZERO, 1.0)],
	}
	for k in kinds:
		var list: Array = []
		for i in int(kinds[k][0]):
			for c in tmp.get_children():
				c.free()
			(kinds[k][1] as Callable).call(tmp)
			list.append(Scenery.bake(tmp))
		baked[k] = list
	tmp.queue_free()


func _put(seg: Node3D, kind: String, pos: Vector3, scale_v: float = 1.0) -> void:
	var list: Array = baked[kind]
	Scenery.place(seg, list[randi() % list.size()], pos, randf_range(-8.0, 8.0) if kind == "house" else randf() * 360.0, scale_v)


func _build_segment(seg: Node3D) -> void:
	for c in seg.get_children():
		c.queue_free()
	# a river crossing (with a wooden bridge) cuts through some segments
	var has_bridge := randf() < BRIDGE_CHANCE
	var bz := randf_range(-6.0, 6.0)
	var half := 6.0
	if has_bridge:
		_ground(seg, -SEG_LEN * 0.5, bz - half)
		_ground(seg, bz + half, SEG_LEN * 0.5)
		_build_bridge(seg, bz, half)
	else:
		_ground(seg, -SEG_LEN * 0.5, SEG_LEN * 0.5)

	for side in [-1, 1]:
		var sd: float = float(side)
		# a house every ~10 m in each of five rows, from the road out to the horizon
		for row_x in [11.5, 19.0, 27.0, 36.0, 46.0]:
			var z := -SEG_LEN * 0.5 + 4.0
			while z < SEG_LEN * 0.5 - 2.0:
				if randf() < 0.9:
					_put(seg, "house", Vector3(sd * (row_x + randf_range(-1.5, 1.5)), 0, z + randf_range(-2.0, 2.0)), randf_range(0.9, 1.25))
				z += randf_range(8.5, 11.5)
		if randf() < 0.6:
			_put(seg, "surau", Vector3(sd * randf_range(54.0, 58.0), 0, randf_range(-12, 12)))
		# palms: thick bands near the road and between the house rows
		for band in [[6.6, 9.5, 7], [14.5, 17.5, 6], [22.5, 25.5, 6], [31.0, 34.0, 5], [40.0, 44.0, 5], [48.0, 56.0, 6]]:
			for i in int(band[2]):
				_put(seg, "palm", Vector3(sd * randf_range(band[0], band[1]), 0, randf_range(-19.5, 19.5)), randf_range(0.85, 1.3))
		# banana plants and low bushes fill every remaining gap
		for i in 8:
			_put(seg, "banana", Vector3(sd * randf_range(6.3, 13.0), 0, randf_range(-19.5, 19.5)))
		for i in 12:
			_put(seg, "banana", Vector3(sd * randf_range(13.0, 54.0), 0, randf_range(-19.5, 19.5)))
		for i in 18:
			_put(seg, "bush", Vector3(sd * randf_range(6.2, 56.0), 0, randf_range(-19.5, 19.5)), randf_range(0.8, 1.4))
		# oil lamps along the road (a few real lights, flickering)
		for lz in [-12.0, 0.0, 12.0]:
			if randf() < 0.7:
				_build_lamp(seg, Vector3(sd * 4.8, 0, lz + randf_range(-3, 3)))


## Low leafy bush / shrub to cover bare grass.
func _build_bush(seg: Node3D, pos: Vector3) -> void:
	var g := Color(0.2 + randf() * 0.12, 0.45 + randf() * 0.18, 0.16 + randf() * 0.08)
	var r := randf_range(0.5, 0.95)
	var b := _mk(_sph(r, 8), g, seg, pos + Vector3(0, r * 0.55, 0))
	b.scale = Vector3(1.0, 0.75, 1.0)
	if randf() < 0.5:
		_mk(_sph(r * 0.7, 8), g.lightened(0.08), seg, pos + Vector3(r * 0.7, r * 0.4, randf_range(-0.3, 0.3)))
	if randf() < 0.25:
		_mk(_sph(0.11, 6), Color(0.95, 0.35, 0.4), seg, pos + Vector3(r * 0.2, r * 0.95, -r * 0.3), Vector3.ZERO, false)


## Dirt track, grass, wheel ruts and a wooden fence for the z-range [z0, z1] of a segment.
func _ground(seg: Node3D, z0: float, z1: float) -> void:
	var len := z1 - z0
	var mid := (z0 + z1) * 0.5
	if len < 0.5:
		return
	_mk(_box(9.6, 0.4, len), Color(0.55, 0.38, 0.22), seg, Vector3(0, -0.2, mid), Vector3.ZERO, false)
	_mk(_box(60, 0.4, len), Color(0.3, 0.5, 0.2), seg, Vector3(-34.8, -0.24, mid), Vector3.ZERO, false)
	_mk(_box(60, 0.4, len), Color(0.3, 0.5, 0.2), seg, Vector3(34.8, -0.24, mid), Vector3.ZERO, false)
	for x in [-1.5, 1.5]:
		_mk(_box(0.14, 0.02, len), Color(0.45, 0.3, 0.17), seg, Vector3(x, 0.01, mid), Vector3.ZERO, false)
	for i in int(len / 8.0):
		var patch := _cyl(randf_range(0.5, 1.2), randf_range(0.5, 1.2), 0.02, 10)
		_mk(patch, Color(0.48, 0.33, 0.19), seg,
			Vector3(randf_range(-4, 4), 0.012, randf_range(z0 + 1.0, z1 - 1.0)), Vector3.ZERO, false)
	for sd in [-1.0, 1.0]:
		_mk(_box(0.1, 0.1, len), Color(0.5, 0.35, 0.2), seg, Vector3(sd * 5.4, 0.55, mid))
		_mk(_box(0.1, 0.1, len), Color(0.5, 0.35, 0.2), seg, Vector3(sd * 5.4, 0.95, mid))
		var z := z0 + 1.0
		while z < z1:
			_mk(_box(0.18, 1.15, 0.18), Color(0.42, 0.28, 0.16), seg, Vector3(sd * 5.4, 0.575, z))
			z += 5.0


## Wooden jambatan over a kampung river: planks, bamboo rails, posts and lanterns.
func _build_bridge(seg: Node3D, bz: float, half: float) -> void:
	var len := half * 2.0
	# river and muddy banks
	var water := _mk(_box(120, 0.1, len), Color(0.22, 0.45, 0.5), seg, Vector3(0, -0.5, bz), Vector3.ZERO, false)
	water.material_override = _mat(Color(0.22, 0.45, 0.5), true, 0.2)
	_mk(_box(120, 0.9, 0.6), Color(0.38, 0.27, 0.16), seg, Vector3(0, -0.45, bz - half), Vector3.ZERO, false)
	_mk(_box(120, 0.9, 0.6), Color(0.38, 0.27, 0.16), seg, Vector3(0, -0.45, bz + half), Vector3.ZERO, false)
	# deck planks
	var z := bz - half + 0.25
	while z < bz + half:
		var shade := randf_range(-0.04, 0.04)
		_mk(_box(9.4, 0.18, 0.44), Color(0.55 + shade, 0.38 + shade, 0.2), seg, Vector3(0, -0.07, z))
		z += 0.5
	# long beams under the deck
	for x in [-3.8, 0.0, 3.8]:
		_mk(_box(0.3, 0.3, len + 0.6), Color(0.36, 0.23, 0.12), seg, Vector3(x, -0.35, bz))
	# stilts down into the water
	for sd in [-1.0, 1.0]:
		for dz in [-half * 0.7, 0.0, half * 0.7]:
			_mk(_cyl(0.16, 0.2, 1.8, 6), Color(0.33, 0.21, 0.11), seg, Vector3(sd * 4.5, -0.9, bz + dz))
	# bamboo railings, posts and lanterns
	var bamboo := Color(0.78, 0.68, 0.32)
	for sd in [-1.0, 1.0]:
		_mk(_cyl(0.06, 0.06, len, 6), bamboo, seg, Vector3(sd * 4.7, 0.95, bz), Vector3(90, 0, 0))
		_mk(_cyl(0.05, 0.05, len, 6), bamboo, seg, Vector3(sd * 4.7, 0.5, bz), Vector3(90, 0, 0))
		for dz in [-half + 0.3, -half * 0.5, 0.0, half * 0.5, half - 0.3]:
			_mk(_cyl(0.09, 0.09, 1.35, 6), Color(0.72, 0.6, 0.28), seg, Vector3(sd * 4.7, 0.67, bz + dz))
		for dz in [-half + 0.3, half - 0.3]:
			var lantern := _mk(_box(0.28, 0.36, 0.28), Color(0.95, 0.4, 0.2), seg, Vector3(sd * 4.7, 1.7, bz + dz), Vector3.ZERO, false)
			lantern.material_override = _mat(Color(0.95, 0.4, 0.2), true)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.6, 0.25)
			light.light_energy = 1.0
			light.omni_range = 8.0
			light.position = Vector3(sd * 4.7, 1.7, bz + dz)
			light.add_to_group("lamps")
			seg.add_child(light)
	# a little sampan (boat) moored beside the bridge, with a paddle
	var boat := Node3D.new()
	boat.position = Vector3(7.5, -0.4, bz + 1.0)
	boat.rotation_degrees.y = 8.0
	seg.add_child(boat)
	_mk(_box(1.1, 0.35, 3.4), Color(0.55, 0.28, 0.15), boat, Vector3(0, 0.0, 0))
	_mk(_box(0.9, 0.12, 3.0), Color(0.75, 0.55, 0.3), boat, Vector3(0, 0.12, 0))
	_mk(_cyl(0.04, 0.04, 1.6, 6), Color(0.7, 0.55, 0.3), boat, Vector3(0.3, 0.5, 0.2), Vector3(0, 0, 25))


## A surau (small village prayer house) with a green roof, set far back.
func _build_surau(seg: Node3D, pos: Vector3, sd: float) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation_degrees.y = 90.0 * sd * -1.0
	seg.add_child(h)
	_mk(_box(7.0, 0.5, 7.0), Color(0.85, 0.82, 0.75), h, Vector3(0, 0.25, 0))
	_mk(_box(6.0, 3.0, 6.0), Color(0.93, 0.9, 0.82), h, Vector3(0, 2.0, 0))
	_mk(_box(1.2, 2.0, 0.1), Color(0.3, 0.2, 0.1), h, Vector3(0, 1.5, 3.02))
	var roof := PrismMesh.new()
	roof.size = Vector3(7.4, 2.4, 7.4)
	_mk(roof, Color(0.15, 0.5, 0.3), h, Vector3(0, 4.7, 0))
	_mk(_cyl(0.08, 0.1, 1.2, 6), Color(0.85, 0.7, 0.2), h, Vector3(0, 6.5, 0))
	_mk(_sph(0.22, 8), Color(0.95, 0.8, 0.25), h, Vector3(0, 7.2, 0))


func _build_house(seg: Node3D, pos: Vector3, sd: float) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation_degrees.y = randf_range(-6, 6)
	var s := randf_range(0.9, 1.25)
	h.scale = Vector3(s, s, s)
	seg.add_child(h)
	var wood := Color(0.52, 0.34, 0.18)
	for dx in [-1.6, 1.6]:
		for dz in [-1.8, 1.8]:
			_mk(_cyl(0.14, 0.17, 1.8, 6), Color(0.35, 0.22, 0.12), h, Vector3(dx, 0.9, dz))
	_mk(_box(4.2, 0.2, 4.6), wood, h, Vector3(0, 1.85, 0))
	_mk(_box(3.8, 1.8, 4.2), Color(0.66, 0.46, 0.26), h, Vector3(0, 2.95, 0))
	_mk(_box(0.9, 1.0, 0.1), Color(0.25, 0.15, 0.08), h, Vector3(-sd * 1.92, 2.65, 0.0), Vector3(0, 90, 0))
	_mk(_box(0.8, 0.8, 0.1), Color(0.95, 0.85, 0.45), h, Vector3(-sd * 1.92, 3.2, 1.3), Vector3(0, 90, 0), false)
	var roof := PrismMesh.new()
	roof.size = Vector3(5.4, 1.9, 5.4)
	_mk(roof, Color(0.45, 0.2, 0.14), h, Vector3(0, 5.0, 0))
	# steps
	for i in 3:
		_mk(_box(1.0, 0.1, 0.35), wood, h, Vector3(-sd * 2.5 - i * 0.0, 0.4 + i * 0.5, -3.0 + i * 0.35))


func _build_palm(seg: Node3D, pos: Vector3) -> void:
	var p := Node3D.new()
	p.position = pos
	seg.add_child(p)
	var lean := randf_range(-8, 8)
	var trunk_h := randf_range(5.0, 7.0)
	# slightly bent trunk from two segments
	var low := _pivot(p, Vector3.ZERO)
	low.rotation_degrees.z = lean
	_mk(_cyl(0.2, 0.28, trunk_h * 0.5, 7), Color(0.42, 0.32, 0.2), low, Vector3(0, trunk_h * 0.25, 0))
	var up := _pivot(low, Vector3(0, trunk_h * 0.5, 0))
	up.rotation_degrees.z = lean * 0.6
	_mk(_cyl(0.14, 0.2, trunk_h * 0.5, 7), Color(0.4, 0.3, 0.18), up, Vector3(0, trunk_h * 0.25, 0))
	var top := _pivot(up, Vector3(0, trunk_h * 0.5, 0))
	for i in 7:
		var leaf := _pivot(top, Vector3.ZERO)
		leaf.rotation_degrees = Vector3(0, i * 360.0 / 7.0 + randf_range(-10, 10), 0)
		var tilt := _pivot(leaf, Vector3.ZERO)
		tilt.rotation_degrees.x = -28
		_mk(_box(0.5, 0.05, 3.0), Color(0.18, 0.5, 0.2), tilt, Vector3(0, 0, -1.5))
		_mk(_box(0.35, 0.05, 1.6), Color(0.2, 0.55, 0.22), tilt, Vector3(0, -0.35, -3.0), Vector3(-30, 0, 0))
	for i in 3:
		_mk(_sph(0.2, 8), Color(0.4, 0.3, 0.12), top, Vector3(randf_range(-0.25, 0.25), -0.25, randf_range(-0.25, 0.25)))


func _build_banana(seg: Node3D, pos: Vector3) -> void:
	var b := Node3D.new()
	b.position = pos
	seg.add_child(b)
	_mk(_cyl(0.12, 0.18, 1.2, 6), Color(0.35, 0.5, 0.2), b, Vector3(0, 0.6, 0))
	for i in 6:
		var a := _pivot(b, Vector3(0, 1.1, 0))
		a.rotation_degrees.y = i * 60.0 + randf_range(-12, 12)
		var t := _pivot(a, Vector3.ZERO)
		t.rotation_degrees.x = randf_range(-50, -25)
		_mk(_box(0.9, 0.04, 2.1), Color(0.28, 0.65, 0.22), t, Vector3(0, 0, -1.0))


func _build_lamp(seg: Node3D, pos: Vector3) -> void:
	var l := Node3D.new()
	l.position = pos
	seg.add_child(l)
	_mk(_cyl(0.05, 0.07, 2.4, 6), Color(0.72, 0.6, 0.25), l, Vector3(0, 1.2, 0))
	_mk(_cyl(0.12, 0.08, 0.22, 8), Color(0.3, 0.2, 0.1), l, Vector3(0, 2.35, 0))
	var flame := _mk(_sph(0.09, 8), Color(1.0, 0.6, 0.15), l, Vector3(0, 2.55, 0), Vector3.ZERO, false)
	flame.material_override = _mat(Color(1.0, 0.6, 0.15), true)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 1.2
	light.omni_range = 9.0
	light.position = Vector3(0, 2.6, 0)
	light.add_to_group("lamps")
	l.add_child(light)


# --------------------------------------------------------------------------
# Obstacles
# --------------------------------------------------------------------------
func _tag(n: Node3D, kind: String, depth: float) -> Node3D:
	n.set_meta("kind", kind)
	n.set_meta("depth", depth)
	return n


## Low bamboo crossbar + fence rail across a lane: slide under it.
func _make_bamboo() -> Node3D:
	var n := Node3D.new()
	var bamboo := Color(0.78, 0.68, 0.32)
	var wood := Color(0.45, 0.3, 0.17)
	for x in [-1.35, 1.35]:
		_mk(_cyl(0.09, 0.1, 2.0, 6), Color(0.72, 0.6, 0.28), n, Vector3(x, 1.0, 0))
	_mk(_cyl(0.075, 0.075, 2.9, 6), bamboo, n, Vector3(0, 1.32, 0), Vector3(0, 0, 90))      # head-height pole
	_mk(_box(2.8, 0.1, 0.09), wood, n, Vector3(0, 1.62, 0))                                  # weathered rail above
	for x in [-1.35, 1.35]:
		_mk(_sph(0.11, 6), Color(0.62, 0.5, 0.22), n, Vector3(x, 2.02, 0))
	var tag := _mk(_box(0.5, 0.32, 0.03), Color(0.9, 0.25, 0.2), n, Vector3(0, 1.0, 0.02))   # warning cloth
	tag.rotation_degrees.z = 4
	return _tag(n, "bamboo", 0.45)


## An ayam kampung rooster that struts across the lanes (left <-> right). Jump over it.
## Faces -X (head at -X, tail at +X); _move_chicken flips the "Body" node by direction.
func _make_chicken() -> Node3D:
	var n := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	var rust := Color(0.66, 0.27, 0.1)         # rust-red back and wings
	var gold := Color(0.92, 0.62, 0.15)        # golden neck hackles
	var chest := Color(0.2, 0.12, 0.09)        # dark chest
	var green := Color(0.1, 0.38, 0.3)         # iridescent green-black tail
	var red := Color(0.88, 0.1, 0.1)
	var yellow := Color(0.95, 0.75, 0.15)
	# body: broad rounded chest forward, tapering back
	var torso := _mk(_sph(0.5, 12), rust, body, Vector3(0.05, 0.95, 0.0))
	torso.scale = Vector3(1.15, 0.85, 0.8)
	_mk(_sph(0.34, 10), chest, body, Vector3(-0.32, 0.9, 0.0))                          # dark breast
	_mk(_box(0.5, 0.1, 0.5), Color(0.5, 0.2, 0.08), body, Vector3(0.1, 1.2, 0.0), Vector3(0, 0, 8))   # wing fold
	# neck with golden hackle feathers
	_mk(_cyl(0.16, 0.24, 0.55, 8), gold, body, Vector3(-0.5, 1.3, 0.0), Vector3(0, 0, 18))
	_mk(_sph(0.24, 8), gold, body, Vector3(-0.44, 1.18, 0.0))
	# head
	_mk(_sph(0.2, 10), Color(0.75, 0.3, 0.1), body, Vector3(-0.68, 1.62, 0.0))
	_mk(_box(0.16, 0.07, 0.1), yellow, body, Vector3(-0.88, 1.58, 0.0), Vector3(0, 0, -12))   # beak top
	_mk(_box(0.12, 0.04, 0.09), Color(0.85, 0.65, 0.12), body, Vector3(-0.86, 1.5, 0.0))       # beak bottom
	_mk(_sph(0.045, 6), Color(0.05, 0.03, 0.02), body, Vector3(-0.78, 1.68, 0.14))             # eyes
	_mk(_sph(0.045, 6), Color(0.05, 0.03, 0.02), body, Vector3(-0.78, 1.68, -0.14))
	# big red comb (jagged) and wattles
	for i in 3:
		_mk(_box(0.1, 0.18 + (0.07 if i == 1 else 0.0), 0.07), red, body, Vector3(-0.78 + i * 0.1, 1.84, 0.0))
	_mk(_box(0.06, 0.2, 0.1), red, body, Vector3(-0.8, 1.38, 0.0))                               # wattle
	# tail: tall sweeping arc of green-black feathers with a rust base
	_mk(_box(0.3, 0.28, 0.4), rust, body, Vector3(0.62, 1.08, 0.0), Vector3(0, 0, 30))
	for i in 5:
		var f := _mk(_box(0.1, 0.62 - abs(i - 2) * 0.07, 0.1), green, body,
			Vector3(0.78 + i * 0.05, 1.5 - abs(i - 2) * 0.06, (i - 2) * 0.1), Vector3(0, 0, 34 + i * 7))
		f.name = "TailFeather%d" % i
	_mk(_box(0.08, 0.5, 0.08), Color(0.35, 0.18, 0.08), body, Vector3(0.74, 1.4, 0.0), Vector3(0, 0, 28))   # shaft
	# long yellow legs with spurs and toes
	for z in [-0.13, 0.13]:
		var leg := _mk(_box(0.07, 0.52, 0.07), yellow, body, Vector3(0.0, 0.3, z))
		leg.name = "Leg%s" % ("L" if z < 0 else "R")
		_mk(_box(0.28, 0.05, 0.07), yellow, leg, Vector3(-0.1, -0.26, 0))
		_mk(_box(0.1, 0.05, 0.05), yellow, leg, Vector3(0.06, -0.26, 0))
		_mk(_box(0.05, 0.06, 0.05), Color(0.7, 0.55, 0.12), leg, Vector3(0.05, -0.05, 0.0))        # spur
	n.set_meta("dir", 1.0 if randf() < 0.5 else -1.0)
	n.set_meta("speed", randf_range(2.2, 3.4))
	return _tag(n, "chicken", 0.6)


## Solid right-triangle wedge: bottom edge at z=+l/2 (height 0) rising to height h at z=-l/2.
func _wedge_mesh(w: float, h: float, l: float) -> ArrayMesh:
	var hw := w * 0.5
	var hl := l * 0.5
	var v := {
		"bl_f": Vector3(-hw, 0, hl), "br_f": Vector3(hw, 0, hl),
		"bl_b": Vector3(-hw, 0, -hl), "br_b": Vector3(hw, 0, -hl),
		"tl_b": Vector3(-hw, h, -hl), "tr_b": Vector3(hw, h, -hl)}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := [
		["bl_f", "bl_b", "tl_b"], ["br_f", "tr_b", "br_b"],          # two triangular sides
		["bl_f", "tl_b", "tr_b"], ["bl_f", "tr_b", "br_f"],          # sloped top
		["bl_b", "br_b", "tr_b"], ["bl_b", "tr_b", "tl_b"],          # back wall
		["bl_f", "br_f", "br_b"], ["bl_f", "br_b", "bl_b"]]          # underside
	for t in tris:
		for k in t:
			st.add_vertex(v[k])
	st.generate_normals()
	return st.commit()


## Wooden ramp up to a stall roof. Origin = centre of the ramp; the slope rises from
## z=+RAMP_LEN/2 (ground) to z=-RAMP_LEN/2 (STALL_TOP), toward the stalls.
func _make_ramp() -> Node3D:
	var n := Node3D.new()
	var body := _mk(_wedge_mesh(STALL_HALF_W * 2.0 - 0.1, STALL_TOP, RAMP_LEN), Color(0.66, 0.47, 0.26), n)
	var bm := _mat(Color(0.66, 0.47, 0.26)).duplicate() as StandardMaterial3D
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	body.material_override = bm
	var ang := rad_to_deg(atan2(STALL_TOP, RAMP_LEN))
	var slope := sqrt(STALL_TOP * STALL_TOP + RAMP_LEN * RAMP_LEN)
	var k := 9
	for i in k:
		var f := (i + 0.5) / k
		_mk(_box(STALL_HALF_W * 2.0 - 0.05, 0.06, 0.16), Color(0.42, 0.28, 0.14), n,
			Vector3(0, f * STALL_TOP + 0.03, RAMP_LEN * 0.5 - f * RAMP_LEN), Vector3(ang, 0, 0))
	for sx in [-1.0, 1.0]:
		_mk(_box(0.1, 0.12, slope), Color(0.78, 0.68, 0.32), n,
			Vector3(sx * (STALL_HALF_W - 0.1), STALL_TOP * 0.5 + 0.45, 0.0), Vector3(ang, 0, 0))
	for sx in [-1.0, 1.0]:
		_mk(_cyl(0.05, 0.05, 1.6, 6), Color(0.85, 0.85, 0.85), n, Vector3(sx * STALL_HALF_W, 0.8, RAMP_LEN * 0.5))
		var fl := _mk(_box(0.5, 0.3, 0.03), Color(0.95, 0.3, 0.25), n, Vector3(sx * STALL_HALF_W + sx * 0.25, 1.4, RAMP_LEN * 0.5), Vector3.ZERO, false)
		fl.material_override = _mat(Color(0.95, 0.3, 0.25), true)
	n.set_meta("kind", "ramp")
	n.set_meta("depth", RAMP_LEN * 0.5)
	return n


## A flying pigeon that crosses the lanes (left <-> right) in the cloud world.
## Dodge it by changing lane, or jump over it (it flies low enough to hop).
func _make_pigeon() -> Node3D:
	var n := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	var grey := Color(0.62, 0.65, 0.7)
	var dark := Color(0.38, 0.4, 0.46)
	var neck := Color(0.35, 0.6, 0.58)          # iridescent green-purple neck
	var pink := Color(0.9, 0.55, 0.6)
	var t := _mk(_sph(0.42, 10), grey, body, Vector3(0, 1.1, 0))
	t.scale = Vector3(1.25, 0.8, 0.8)
	_mk(_sph(0.3, 8), neck, body, Vector3(-0.42, 1.25, 0))
	_mk(_sph(0.2, 8), grey, body, Vector3(-0.64, 1.42, 0))
	_mk(_box(0.14, 0.06, 0.07), Color(0.95, 0.75, 0.4), body, Vector3(-0.82, 1.4, 0))        # beak
	_mk(_sph(0.04, 6), Color(0.95, 0.5, 0.1), body, Vector3(-0.72, 1.46, 0.12))              # orange eyes
	_mk(_sph(0.04, 6), Color(0.95, 0.5, 0.1), body, Vector3(-0.72, 1.46, -0.12))
	_mk(_box(0.42, 0.06, 0.26), dark, body, Vector3(0.58, 1.05, 0), Vector3(0, 0, -6))       # tail
	_mk(_box(0.1, 0.1, 0.1), pink, body, Vector3(0.0, 0.7, 0.1))                             # feet
	_mk(_box(0.1, 0.1, 0.1), pink, body, Vector3(0.0, 0.7, -0.1))
	for sd in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.name = "WingL" if sd < 0.0 else "WingR"
		wing.position = Vector3(0.0, 1.2, sd * 0.3)
		body.add_child(wing)
		_mk(_box(0.6, 0.06, 0.9), dark, wing, Vector3(0.05, 0, sd * 0.45))
		_mk(_box(0.5, 0.05, 0.5), grey, wing, Vector3(0.1, 0.03, sd * 0.35))
	n.set_meta("dir", 1.0 if randf() < 0.5 else -1.0)
	n.set_meta("speed", randf_range(3.2, 4.6))
	return _tag(n, "pigeon", 0.6)


func _move_pigeon(c: Node3D, delta: float) -> void:
	var dir: float = c.get_meta("dir")
	c.position.x += dir * float(c.get_meta("speed")) * delta
	if c.position.x > 4.0:
		dir = -1.0
	elif c.position.x < -4.0:
		dir = 1.0
	c.set_meta("dir", dir)
	var body := c.get_node("Body") as Node3D
	body.rotation_degrees.y = 0.0 if dir < 0.0 else 180.0
	var flap := sin(run_t * 16.0 + c.position.z)
	body.position.y = flap * 0.12
	for wn in ["WingL", "WingR"]:
		var w := body.get_node_or_null(wn) as Node3D
		if w:
			w.rotation.x = flap * 0.9 * (-1.0 if wn == "WingL" else 1.0)


func _spawn_obstacle(kind: String, lane_i: int, run_len: int = 1) -> float:
	## Returns how far (m) the obstacle extends away from the player.
	if kind == "stall":
		# a "train": several pasar malam stalls end to end, with a ramp up at the front
		train_id += 1
		var with_ramp := randf() < 0.65
		var boots_given := false
		if not with_ramp and randf() < 0.6:
			boots_given = true
			var bt := _make_pickup("selipar")           # boots just before a ramp-less train
			bt.position = Vector3(LANES[lane_i], FRUIT_Y, SPAWN_Z + STALL_HALF_LEN + 7.0)
			bt.set_meta("base_y", FRUIT_Y)
			pickups.add_child(bt)
		var roof_reachable := with_ramp or boots_given
		if with_ramp:
			var r := _make_ramp()
			r.set_meta("train", train_id)
			r.position = Vector3(LANES[lane_i], 0, SPAWN_Z + STALL_HALF_LEN + RAMP_LEN * 0.5)
			obstacles.add_child(r)
		for k in run_len:
			var st := STALL_SCENE.instantiate()
			st.set_meta("train", train_id)
			var sz := SPAWN_Z - k * STALL_HALF_LEN * 2.0
			st.position = Vector3(LANES[lane_i], 0, sz)
			obstacles.add_child(st)
			# golden fruit along the roof, only when the roof can actually be reached
			for i in (4 if roof_reachable else 0):
				var pk := _make_pickup("durian" if (i + k) % 2 == 0 else "mooncake")
				pk.position = Vector3(LANES[lane_i], STALL_TOP + FRUIT_Y, sz - STALL_HALF_LEN + 0.6 + i * 1.2)
				pk.set_meta("base_y", STALL_TOP + FRUIT_Y)
				pk.set_meta("train", train_id)
				pickups.add_child(pk)
		return run_len * STALL_HALF_LEN * 2.0 + (RAMP_LEN if with_ramp else 0.0)
	var o: Node3D = _make_bamboo() if kind == "bamboo" else _make_chicken()
	o.position = Vector3(LANES[lane_i], 0, SPAWN_Z)
	obstacles.add_child(o)
	return 2.0


# --------------------------------------------------------------------------
# Collectibles
# --------------------------------------------------------------------------
func _get_durian_mesh() -> ArrayMesh:
	if durian_mesh:
		return durian_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_sph(0.3, 12), 0, Transform3D.IDENTITY)
	var cone := _cyl(0.0, 0.07, 0.2, 5)
	var n := 28
	for i in n:
		var yy := 1.0 - (float(i) + 0.5) / n * 2.0
		var r := sqrt(1.0 - yy * yy)
		var th := PI * (3.0 - sqrt(5.0)) * i
		var dir := Vector3(cos(th) * r, yy, sin(th) * r).normalized()
		var basis := Basis(Quaternion(Vector3.UP, dir))
		st.append_from(cone, 0, Transform3D(basis, dir * 0.34))
	durian_mesh = st.commit()
	return durian_mesh


const PICKUP_SPRITES := {
	"durian": ["item_durian", 0.95], "mooncake": ["item_mooncake", 0.85],
	"kek_lapis": ["item_kek_lapis", 1.1], "curry": ["item_curry", 1.0],
	"magnet": ["pu_magnet", 1.25], "wau": ["pu_wau", 1.7],
	"selipar": ["pu_boots", 1.3], "sampan": ["pu_sampan", 1.9],
}


func _make_pickup(kind: String) -> Node3D:
	var n := Node3D.new()
	n.set_meta("kind", kind)
	var model := Props.make(kind)
	model.name = "Model"
	n.add_child(model)
	return n


func _spawn_pickup(kind: String, x: float, z: float) -> void:
	var p := _make_pickup(kind)
	p.position = Vector3(x, FRUIT_Y, z)
	p.set_meta("base_y", FRUIT_Y)
	pickups.add_child(p)


# --------------------------------------------------------------------------
# Spawning
# --------------------------------------------------------------------------
func _spawn_row() -> void:
	var free_lane := randi() % 3
	var blocked: Array[int] = []
	for i in 3:
		if i != free_lane:
			blocked.append(i)
	# crowded like Subway Surfers: usually TWO lanes are blocked, with one clear way through.
	# The open lane may hold a low obstacle (bamboo / chicken) but never a train.
	var count := 2 if randf() < clampf(0.55 + (speed - BASE_SPEED) / (MAX_SPEED - BASE_SPEED) * 0.35, 0.0, 0.9) else 1
	blocked.shuffle()
	blocked = blocked.slice(0, count)
	var longest := 0.0
	var run_len := randi_range(2, 5)
	for li in blocked:
		var r := randf()
		var ext := 0.0
		if r < 0.62 or (blocked.size() == 2 and li == blocked[0]):
			# side lanes fill with stalls; two-lane rows share a train length so the wall looks solid
			ext = _spawn_obstacle("stall", li, run_len if blocked.size() == 2 else randi_range(2, 5))
		elif r < 0.82:
			ext = _spawn_obstacle("bamboo", li)
		else:
			ext = _spawn_obstacle("chicken", li)
		longest = maxf(longest, ext)
	# the open lane gets a small low obstacle some of the time, so no stretch is ever empty
	if randf() < 0.45:
		var kind := "bamboo" if randf() < 0.5 else "chicken"
		var o: Node3D = _make_bamboo() if kind == "bamboo" else _make_chicken()
		o.position = Vector3(LANES[free_lane], 0, SPAWN_Z - randf_range(4.0, 10.0))
		obstacles.add_child(o)
	row_extent = longest

	# collectible trail between this row and the previous one
	var free_lanes: Array[int] = []
	for i in 3:
		if not blocked.has(i):
			free_lanes.append(i)
	var tl: int = free_lanes[randi() % free_lanes.size()]
	var n_items := int(clampf((next_gap - 8.0) / 2.0, 3, 8))
	var special_slot := -1
	var special := ""
	if randf() < 0.22:
		special_slot = randi() % n_items
		special = ["magnet", "wau", "selipar", "sampan"][randi() % 4]
	var roll := randf()
	var fruit := "durian" if roll < 0.35 else ("mooncake" if roll < 0.65 else ("kek_lapis" if roll < 0.9 else "curry"))
	for i in n_items:
		var k := fruit
		if i == special_slot:
			k = special
		_spawn_pickup(k, LANES[tl], SPAWN_Z + 5.0 + i * 2.0)


# --------------------------------------------------------------------------
# HUD
# --------------------------------------------------------------------------
func _label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _make_bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0
	b.max_value = 1
	b.show_percentage = false
	b.custom_minimum_size = Vector2(220, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(7)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.4)
	bg.set_corner_radius_all(7)
	bg.set_border_width_all(2)
	bg.border_color = Color(1, 1, 1, 0.5)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 68)
	b.add_theme_font_size_override("font_size", 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffb300")
	sb.set_corner_radius_all(28)
	sb.border_width_bottom = 5
	sb.border_color = Color("8a5a00")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("3a2200"))
	b.add_theme_color_override("font_hover_color", Color("3a2200"))
	b.add_theme_color_override("font_pressed_color", Color("3a2200"))
	return b


func _overlay() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.01, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	return root


func _model_icon(kind: String, px: int) -> Control:
	var holder := SubViewportContainer.new()
	holder.custom_minimum_size = Vector2(px, px)
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = Vector2i(px * 2, px * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	holder.add_child(vp)
	var model := Props.make(kind)
	if kind == "sampan":
		model.rotation_degrees = Vector3(20, 90, 0)
		model.scale = Vector3.ONE * 0.5
	elif kind == "wau":
		model.rotation_degrees = Vector3(0, 0, 0)
		model.scale = Vector3.ONE * 0.62
	else:
		model.rotation_degrees = Vector3(12, -25, 0)
	vp.add_child(model)
	var cam3 := Camera3D.new()
	cam3.position = Vector3(0, 0.1, 2.0)
	cam3.fov = 40.0
	vp.add_child(cam3)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	vp.add_child(light)
	return holder


func _stat_card(parent: Control, heading: String, accent: Color) -> Label:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.5)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = accent
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(250, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var h := _label(heading, 20, accent)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	var body := _label("", 26)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_constant_override("line_spacing", -6)
	col.add_child(body)
	card.add_child(col)
	parent.add_child(card)
	return body


## One line per power-up: its picture, name, and what it does.
func _powerup_guide() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var h := _label("POWER-UPS", 24, Color("ffb300"))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(h)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 2)
	for spec in [
			["magnet", "Magnet", "Pulls fruit to you. Stays on with any other power-up."],
			["wau", "Wau (kite)", "Carries you up into the clouds. Fruit up there!"],
			["selipar", "Rubber boots", "Jump very high: reach stall roofs."],
			["sampan", "Sampan", "Ride the boat. It takes one hit for you."]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_model_icon(spec[0], 52))
		var txt := VBoxContainer.new()
		txt.add_child(_label(spec[1], 20, Color("fff59d")))
		var d := _label(spec[2], 17, Color(1, 1, 1, 0.9))
		txt.add_child(d)
		row.add_child(txt)
		grid.add_child(row)
	box.add_child(grid)
	var rule := _label("Hit an obstacle and the mob closes in. Two hits and you're caught.
Run clean and they slowly fall back.", 18, Color(1, 1, 1, 0.9))
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(rule)
	return box


func _keycap(text: String) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f5f0e1")
	sb.set_corner_radius_all(8)
	sb.border_width_bottom = 5
	sb.border_color = Color("9a8f73")
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("3a2200"))
	pc.add_child(l)
	return pc


func _controls_column(heading: String, rows: Array) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	var h := _label(heading, 26, Color("ffb300"))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var icons := HBoxContainer.new()
		icons.custom_minimum_size = Vector2(150, 56)
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		for ic in r[0]:
			if ic[0] == "key":
				icons.add_child(_keycap(ic[1]))
			else:
				icons.add_child(UIIcon.new(ic[0], Color.WHITE))
		row.add_child(icons)
		row.add_child(_label(r[1], 22))
		col.add_child(row)
	return col


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	hud_layer = layer
	add_child(layer)

	var stats := VBoxContainer.new()
	stats.position = Vector2(20, 12)
	layer.add_child(stats)
	lbl_score = _label("Score 0", 28, Color("ffd54a"))
	lbl_dist = _label("Distance 0 m", 22)
	lbl_best = _label("Best 0", 22)
	stats.add_child(lbl_score)
	stats.add_child(lbl_dist)
	stats.add_child(lbl_best)

	bar_power = ProgressBar.new()      # kept as a hidden value holder; the sampan button shows the charge
	bar_gap = ProgressBar.new()
	bar_magnet = ProgressBar.new()
	lbl_shield = Label.new()
	lbl_gap = Label.new()

	# pause button (top right)
	pause_btn = Button.new()
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -84.0
	pause_btn.offset_right = -20.0
	pause_btn.offset_top = 16.0
	pause_btn.offset_bottom = 80.0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0, 0, 0, 0.55)
	psb.set_corner_radius_all(32)
	psb.set_border_width_all(3)
	psb.border_color = Color(1, 1, 1, 0.8)
	for st in ["normal", "hover", "pressed"]:
		pause_btn.add_theme_stylebox_override(st, psb)
	pause_btn.pressed.connect(_toggle_pause)
	var pi: Control = UIIcon.new("pause", Color.WHITE)
	pi.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_btn.add_child(pi)
	layer.add_child(pause_btn)

	# portrait phones: ask for landscape
	rotate_hint = ColorRect.new()
	rotate_hint.color = Color(0.08, 0.05, 0.02, 0.96)
	rotate_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotate_hint.visible = false
	var rv := VBoxContainer.new()
	rv.set_anchors_preset(Control.PRESET_FULL_RECT)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 18)
	rotate_hint.add_child(rv)
	var rl := _label("Turn your phone sideways", 40, Color("ffd54a"))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(rl)
	var rl2 := _label("The game plays in landscape.", 24)
	rl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rl2)
	layer.add_child(rotate_hint)

	# volume button: tap to cycle loud / quiet / muted (M on the keyboard)
	vol_btn = Button.new()
	vol_btn.focus_mode = Control.FOCUS_NONE
	vol_btn.custom_minimum_size = Vector2(64, 64)
	vol_btn.anchor_left = 0.0
	vol_btn.anchor_top = 1.0
	vol_btn.anchor_bottom = 1.0
	vol_btn.offset_left = 20.0
	vol_btn.offset_right = 84.0
	vol_btn.offset_top = -88.0
	vol_btn.offset_bottom = -24.0
	var vsb := StyleBoxFlat.new()
	vsb.bg_color = Color(0, 0, 0, 0.55)
	vsb.set_corner_radius_all(32)
	vsb.set_border_width_all(3)
	vsb.border_color = Color(1, 1, 1, 0.8)
	for st in ["normal", "hover", "pressed"]:
		vol_btn.add_theme_stylebox_override(st, vsb)
	vol_btn.pressed.connect(_cycle_volume)
	vol_icon = UIIcon.new("speaker", Color.WHITE)
	vol_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	vol_btn.add_child(vol_icon)
	layer.add_child(vol_btn)

	sampan_btn = null

	# power-up timers: wide bars along the BOTTOM of the screen, like Subway Surfers.
	# icon on the left, a draining fill, and the seconds written on the bar.
	var strip_anchor := Control.new()
	strip_anchor.anchor_left = 0.5
	strip_anchor.anchor_right = 0.5
	strip_anchor.anchor_top = 1.0
	strip_anchor.anchor_bottom = 1.0
	layer.add_child(strip_anchor)
	power_box = VBoxContainer.new()
	power_box.add_theme_constant_override("separation", 8)
	power_box.alignment = BoxContainer.ALIGNMENT_END
	power_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	power_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	power_box.offset_left = -190.0
	power_box.offset_right = 190.0
	power_box.offset_top = -28.0
	power_box.offset_bottom = -28.0
	strip_anchor.add_child(power_box)
	for spec in [["magnet", "Magnet", Color("ff5252"), "magnet"], ["wau", "Wau", Color("ff9100"), "wau"],
			["selipar", "Boots", Color("ffea00"), "selipar"], ["sampan", "Sampan", Color("40c4ff"), "sampan"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.custom_minimum_size = Vector2(380, 50)
		# icon: a little SubViewport render of the blocky model
		var icon := _model_icon(spec[3], 50)
		row.add_child(icon)
		# bar with the seconds written on it
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 1
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 36)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = spec[2]
		fill.set_corner_radius_all(18)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.6)
		bg.set_corner_radius_all(18)
		bg.set_border_width_all(3)
		bg.border_color = Color(1, 1, 1, 0.85)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		var lab := _label("", 24, Color.WHITE)
		lab.set_anchors_preset(Control.PRESET_FULL_RECT)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.add_theme_constant_override("outline_size", 8)
		bar.add_child(lab)
		row.add_child(bar)
		row.visible = false
		power_box.add_child(row)
		power_rows[spec[0]] = {"row": row, "label": lab, "bar": bar, "name": spec[1]}
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.color = Color(0.8, 0.05, 0.02, 0.0)
	layer.add_child(vignette)
	layer.move_child(vignette, 0)

	# main menu: your painting on the right, title + Start / Controls / Exit on the left
	start_panel = Control.new()
	start_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var warm := ColorRect.new()
	warm.set_anchors_preset(Control.PRESET_FULL_RECT)
	warm.color = Color(0.24, 0.15, 0.08)
	start_panel.add_child(warm)
	var menu_tex: Texture2D = load("res://assets/menu_screen.webp")
	main_menu = HBoxContainer.new()
	main_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	(main_menu as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	main_menu.add_theme_constant_override("separation", 40)
	start_panel.add_child(main_menu)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(540, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	main_menu.add_child(left)
	for line in ["The Great", "Kampung Heist"]:
		var tl := _label(line, 56, Color("ffd54a"))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(tl)
	var tag := _label("Farhan swiped everyone's snacks. Run!", 22, Color(1, 1, 1, 0.92))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(tag)
	var menu_gap := Control.new()
	menu_gap.custom_minimum_size = Vector2(0, 22)
	left.add_child(menu_gap)
	for spec in [["Start", _on_start], ["Controls", _show_controls.bind(true)], ["Exit", _quit_game]]:
		var b := _button(spec[0])
		b.custom_minimum_size = Vector2(260, 64)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(spec[1])
		left.add_child(b)
	var art_box := AspectRatioContainer.new()
	art_box.ratio = float(menu_tex.get_width()) / float(menu_tex.get_height())
	art_box.stretch_mode = AspectRatioContainer.STRETCH_FIT
	art_box.custom_minimum_size = Vector2(405, 0)
	art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := TextureRect.new()
	art.texture = menu_tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_box.add_child(art)
	main_menu.add_child(art_box)

	controls_menu = Control.new()
	controls_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_panel.add_child(controls_menu)
	var cdim := ColorRect.new()
	cdim.set_anchors_preset(Control.PRESET_FULL_RECT)
	cdim.color = Color(0.05, 0.03, 0.01, 0.9)
	controls_menu.add_child(cdim)
	var cbox := VBoxContainer.new()
	cbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	cbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cbox.add_theme_constant_override("separation", 10)
	controls_menu.add_child(cbox)
	var ch := _label("Controls", 54, Color("ffd54a"))
	ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cbox.add_child(ch)
	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 70)
	cbox.add_child(cols)
	cols.add_child(_controls_column("KEYBOARD", [
		[[["left", ""], ["right", ""]], "Change lane"],
		[[["up", ""]], "Jump"],
		[[["down", ""]], "Slide  (also on roofs)"],
		[[["key", "P"]], "Pause"],
		[[["key", "M"]], "Volume"]]))
	cols.add_child(_controls_column("TOUCH", [
		[[["swipe_h", ""]], "Swipe: change lane"],
		[[["swipe_up", ""]], "Swipe up: jump"],
		[[["swipe_down", ""]], "Swipe down: slide"]]))
	cbox.add_child(_powerup_guide())
	# X button: back to the menu
	var xbtn := Button.new()
	xbtn.custom_minimum_size = Vector2(64, 64)
	xbtn.focus_mode = Control.FOCUS_NONE
	xbtn.anchor_left = 1.0
	xbtn.anchor_right = 1.0
	xbtn.offset_left = -88.0
	xbtn.offset_right = -24.0
	xbtn.offset_top = 22.0
	xbtn.offset_bottom = 86.0
	var xsb := StyleBoxFlat.new()
	xsb.bg_color = Color("e53935")
	xsb.set_corner_radius_all(32)
	xsb.set_border_width_all(3)
	xsb.border_color = Color.WHITE
	for st in ["normal", "hover", "pressed"]:
		xbtn.add_theme_stylebox_override(st, xsb)
	xbtn.pressed.connect(_show_controls.bind(false))
	var xi: Control = UIIcon.new("close", Color.WHITE)
	xi.set_anchors_preset(Control.PRESET_FULL_RECT)
	xbtn.add_child(xi)
	controls_menu.add_child(xbtn)
	controls_menu.visible = false
	layer.add_child(start_panel)

	# lose screen
	over_panel = _overlay()
	var ov := VBoxContainer.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.alignment = BoxContainer.ALIGNMENT_CENTER
	ov.add_theme_constant_override("separation", 12)
	over_panel.add_child(ov)
	var t2 := _label("You got caught!", 60, Color("ff8a65"))
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(t2)
	lbl_new_best = _label("NEW PERSONAL BEST!", 30, Color("ffd54a"))
	lbl_new_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(lbl_new_best)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 22)
	ov.add_child(cards)
	lbl_over = _stat_card(cards, "THIS RUN", Color("4dd0e1"))
	lbl_over_pb = _stat_card(cards, "PERSONAL BEST", Color("ffd54a"))
	lbl_over_session = _stat_card(cards, "BEST THIS SESSION", Color("a5d6a7"))
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 16)
	ov.add_child(brow)
	for spec in [["Run Again", _start_game], ["Menu", _show_start], ["Exit", _quit_game]]:
		var ob := _button(spec[0])
		ob.custom_minimum_size = Vector2(200, 62)
		ob.pressed.connect(spec[1])
		brow.add_child(ob)
	layer.add_child(over_panel)
	over_panel.visible = false

	# pause screen: what you have so far + Resume / Restart / Menu
	pause_panel = _overlay()
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 14)
	pause_panel.add_child(pv)
	var pt := _label("Paused", 60, Color("ffd54a"))
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pt)
	var pcards := HBoxContainer.new()
	pcards.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_child(pcards)
	lbl_pause = _stat_card(pcards, "SO FAR", Color("4dd0e1"))
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 16)
	pv.add_child(prow)
	for spec in [["Resume", _toggle_pause], ["Restart", _start_game], ["Menu", _show_start]]:
		var pb := _button(spec[0])
		pb.custom_minimum_size = Vector2(200, 62)
		pb.pressed.connect(spec[1])
		prow.add_child(pb)
	layer.add_child(pause_panel)
	pause_panel.visible = false


func _update_hud() -> void:
	if pause_btn:
		pause_btn.visible = state == State.PLAYING or state == State.PAUSED
	lbl_score.text = "Score %d" % score
	lbl_dist.text = "Distance %d m" % int(distance)
	lbl_best.text = "Best %d" % best
	bar_power.value = power / POWER_MAX
	var left := {"magnet": magnet_left, "wau": kite_left, "selipar": selipar_left, "sampan": shield_left}
	var total := {"magnet": MAGNET_TIME, "wau": KITE_TIME, "selipar": SELIPAR_TIME, "sampan": SHIELD_TIME}
	for k in power_rows:
		var r: Dictionary = power_rows[k]
		var t: float = left[k]
		(r["row"] as Control).visible = t > 0.0
		if t > 0.0:
			(r["label"] as Label).text = ("%.1f s" % t) if t < 10.0 else ("%d s" % ceili(t))
			(r["bar"] as ProgressBar).value = t / float(total[k])
			# blink in the last 2 seconds
			(r["row"] as Control).modulate.a = 1.0 if t > 2.0 else (0.5 + 0.5 * sin(run_t * 14.0))
	if mob:
		var g: float = clampf(mob.gap / mob.MAX_GAP, 0.0, 1.0)
		bar_gap.value = g
		vignette.color.a = mob.tension * 0.28 * (0.7 + 0.3 * sin(run_t * 9.0))


# --------------------------------------------------------------------------
# Game flow
# --------------------------------------------------------------------------
func _set_play_hud(on: bool) -> void:
	for n in [vol_btn]:
		if n:
			n.visible = on or n == vol_btn
	if power_box:
		power_box.get_parent().visible = on


func _toggle_pause() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
		audio.play("click")
		audio.music_player.stream_paused = true
		pause_panel.visible = true
		lbl_pause.text = "Collected  %d
Distance  %d m
Score  %d" % [collected, int(distance), score]
	elif state == State.PAUSED:
		state = State.PLAYING
		audio.play("click")
		audio.music_player.stream_paused = false
		pause_panel.visible = false
		touch_id = -1


func _show_start() -> void:
	audio.play("click")
	audio.play_track("menu")
	state = State.START
	start_panel.visible = true
	_show_controls(false)
	over_panel.visible = false
	pause_panel.visible = false
	audio.music_player.stream_paused = false
	_update_hud()


func _show_controls(on: bool) -> void:
	audio.play("click")
	main_menu.visible = not on
	controls_menu.visible = on


const VOLUME_DB := [-80.0, -12.0, 0.0]


func _cycle_volume() -> void:
	volume_level = (volume_level + 2) % 3        # 2 loud -> 1 quiet -> 0 muted -> 2 loud
	_apply_volume()
	if volume_level > 0:
		audio.play("click")
	var cf := ConfigFile.new()
	cf.load(save_path)
	cf.set_value("settings", "volume", volume_level)
	cf.save(save_path)


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, VOLUME_DB[volume_level])
	AudioServer.set_bus_mute(0, volume_level == 0)
	if vol_icon:
		vol_icon.set_level(volume_level)


func _quit_game() -> void:
	audio.play("click")
	get_tree().quit()


## Start from the main menu: the first time, play the heist; afterwards go straight to the run.
func _on_start() -> void:
	if seen_intro:
		_start_game()
	else:
		_play_intro()


func _play_intro() -> void:
	audio.play("click")
	audio.play_track("chase")
	seen_intro = true
	_reset_run_state()
	state = State.INTRO
	start_panel.visible = false
	over_panel.visible = false
	pause_panel.visible = false
	# the HUD stays hidden during the cutscene; the camera is the normal run camera
	hud_layer.visible = false
	mob.visible = false
	intro = (load("res://scripts/intro.gd") as GDScript).new()
	add_child(intro)
	intro.setup(self)
	intro.finished.connect(_end_intro)


func _end_intro() -> void:
	if intro:
		intro.queue_free()
		intro = null
	hud_layer.visible = true
	mob.visible = true
	_start_game(true)


func _start_game(from_intro: bool = false) -> void:
	if not from_intro:
		audio.play("click")
		audio.play_track("chase")
	_reset_run_state()
	start_panel.visible = false
	over_panel.visible = false
	pause_panel.visible = false
	audio.music_player.stream_paused = false
	collected = 0
	# the first obstacles show up close: spawn a row now and slide it toward Farhan
	_spawn_row()
	for o in obstacles.get_children():
		o.position.z += FIRST_ROW_PULL
	for p in pickups.get_children():
		p.position.z += FIRST_ROW_PULL
	spawn_acc = 0.0
	next_gap = 6.0
	if from_intro:
		mob.start_close()
	state = State.PLAYING
	_update_hud()


## Put Farhan, the world and the mob back to a fresh start.
func _reset_run_state() -> void:
	for o in obstacles.get_children():
		o.queue_free()
	for p in pickups.get_children():
		p.queue_free()
	speed = BASE_SPEED
	distance = 0.0
	score = 0
	power = 0.0
	magnet_left = 0.0
	shield_left = 0.0
	kite_left = 0.0
	selipar_left = 0.0
	fly_y = 0.0
	sky_acc = 0.0
	kite_node.visible = false
	spawn_acc = 0.0
	next_gap = 22.0
	lane = 1
	py = 0.0
	vy = 0.0
	slide_t = 0.0
	floor_y = 0.0
	drop_t = 0.0
	dropped_through = false
	player.position = Vector3(0, 0, 0)
	player.rotation = Vector3.ZERO
	rig.rotation = Vector3.ZERO
	rig.scale = Vector3.ONE * RIG_SCALE
	stumble_slow = 0.0
	invuln = 0.0
	caught_t = 0.0
	mob.reset()
	_clear_flock()
	shield_node.visible = false


func _on_mob_caught() -> void:
	if state != State.PLAYING:
		return
	state = State.CAUGHT
	audio.play("caught", 2.0)
	caught_t = 0.0
	shake = 1.0
	rig.rotation.x = -0.6
	shield_node.visible = false


func _game_over() -> void:
	state = State.OVER
	audio.play_track("menu")
	var dist := int(distance)
	var new_best := score > best
	if new_best:
		best = score
	best_distance = maxi(best_distance, dist)
	session_best = maxi(session_best, score)
	session_best_distance = maxi(session_best_distance, dist)
	_save_best()
	lbl_new_best.visible = new_best and score > 0
	lbl_over.text = "%d pts
%d m
%d collected" % [score, dist, collected]
	lbl_over_pb.text = "%d pts
%d m" % [best, best_distance]
	lbl_over_session.text = "%d pts
%d m" % [session_best, session_best_distance]
	over_panel.visible = true
	shield_node.visible = false
	_update_hud()


func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load(save_path) == OK:
		best = int(cf.get_value("score", "best", 0))
		best_distance = int(cf.get_value("score", "best_distance", 0))
		volume_level = clampi(int(cf.get_value("settings", "volume", 2)), 0, 2)


func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.load(save_path)
	cf.set_value("score", "best", best)
	cf.set_value("score", "best_distance", best_distance)
	cf.set_value("settings", "volume", volume_level)
	cf.save(save_path)


func _try_shield() -> void:
	pass          # the sampan can only be picked up in the world; there is no button for it any more


# --------------------------------------------------------------------------
# Input
# --------------------------------------------------------------------------
func _move_lane(d: int) -> void:
	if state == State.PLAYING:
		lane = clampi(lane + d, 0, 2)


## Height of the surface under Farhan: a stall roof if he is above it, else the dirt.
## Height of the surface under Farhan, given his current height `py`.
## - ramp: a slope that is always walkable from the bottom
## - stall roof: only if he is already at roof height (arrived by ramp, or jumped up with the boots)
func _floor_under(h: float) -> float:
	if drop_t > 0.0:
		return 0.0
	var best := 0.0
	var px := player.position.x
	for o in obstacles.get_children():
		if not o.has_meta("kind"):
			continue
		var on := o as Node3D
		var dx := absf(on.position.x - px)
		var kind := String(on.get_meta("kind"))
		if kind == "ramp":
			if dx < STALL_HALF_W + 0.1 and absf(on.position.z) < RAMP_LEN * 0.5:
				var f := clampf((on.position.z + RAMP_LEN * 0.5) / RAMP_LEN, 0.0, 1.0)
				best = maxf(best, f * STALL_TOP)
		elif kind == "stall":
			if dx < STALL_HALF_W + 0.1 and absf(on.position.z) < STALL_HALF_LEN and h >= STALL_TOP - 0.45:
				best = maxf(best, STALL_TOP)
	return best


func _jump() -> void:
	if kite_left > 0.0 or fly_y > 0.0:
		return          # no jumping while on the kite
	if state == State.PLAYING and py <= floor_y + 0.001:
		vy = JUMP_V * (SELIPAR_JUMP if selipar_left > 0.0 else 1.0)
		slide_t = 0.0
		audio.play("jump", -6.0)


func _slide() -> void:
	if state != State.PLAYING:
		return
	if py > floor_y + 0.001:
		vy = -20.0  # in the air: fast fall
		return
	slide_t = SLIDE_TIME            # slide on the ground, on a ramp, or on top of any roof
	audio.play("slide", -8.0)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_move_lane(-1)
			KEY_RIGHT, KEY_D:
				_move_lane(1)
			KEY_UP, KEY_W:
				_jump()
			KEY_SPACE:
				if state == State.PLAYING:
					_jump()
				elif state == State.START and main_menu.visible:
					_on_start()
				elif state == State.OVER:
					_start_game()
			KEY_ENTER, KEY_KP_ENTER:
				if state == State.START and main_menu.visible:
					_on_start()
				elif state == State.OVER:
					_start_game()
			KEY_ESCAPE, KEY_P:
				if state == State.START and controls_menu.visible:
					_show_controls(false)
				elif state == State.PLAYING or state == State.PAUSED:
					_toggle_pause()
			KEY_M:
				_cycle_volume()
			KEY_DOWN, KEY_S:
				_slide()
	elif event is InputEventScreenTouch:
		_touch_event(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_touch_drag(event.index, event.position)


# --- touch: swipe left/right/up/down, hold for the kite jetpack, double-tap = sampan ---
var touch_id: int = -1
var touch_t0: float = 0.0
var touch_swiped: bool = false


func _touch_event(index: int, pos: Vector2, pressed: bool) -> void:
	if state != State.PLAYING:
		return
	if pressed:
		if touch_id == -1:
			touch_id = index
			touch_start = pos
			touch_t0 = Time.get_ticks_msec() / 1000.0
			touch_swiped = false
	elif index == touch_id:
		touch_id = -1
		# a quick tap with no swipe = jump
		var dur := Time.get_ticks_msec() / 1000.0 - touch_t0
		if not touch_swiped and dur < 0.22:
			_jump()


func _touch_drag(index: int, pos: Vector2) -> void:
	if state != State.PLAYING or index != touch_id or touch_swiped:
		return
	var d := pos - touch_start
	var min_swipe := maxf(36.0, get_viewport().get_visible_rect().size.y * 0.055)
	if d.length() < min_swipe:
		return
	touch_swiped = true
	if absf(d.x) > absf(d.y):
		_move_lane(1 if d.x > 0.0 else -1)
	elif d.y < 0.0:
		_jump()
	else:
		_slide()


# --------------------------------------------------------------------------
# Main loop
# --------------------------------------------------------------------------
func _process(delta: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var portrait := vs.y > vs.x * 1.05
	rotate_hint.visible = portrait
	if portrait:
		return                      # frozen until the phone is turned (no unfair crashes)
	run_t += delta
	_flicker_lamps()
	_animate_pickups(delta)
	if state == State.PLAYING:
		_step_game(delta)
	elif state == State.START:
		_animate_runner(delta, 6.0)
	elif state == State.INTRO:
		_scroll_scenery(BASE_SPEED * delta)
	elif state == State.CAUGHT:
		_step_caught(delta)
	_update_camera(delta)


func _scroll_scenery(dz: float) -> void:
	var min_z := 0.0
	for seg in segments:
		seg.position.z += dz
		min_z = minf(min_z, seg.position.z)
	for seg in segments:
		if seg.position.z > SEG_LEN * 1.5:
			seg.position.z = min_z - SEG_LEN
			min_z = seg.position.z
			_build_segment(seg)


func _step_caught(delta: float) -> void:
	caught_t += delta
	rig.rotation.x = lerpf(rig.rotation.x, -1.2, minf(1.0, delta * 4.0))
	rig.scale.y = lerpf(rig.scale.y, RIG_SCALE * 0.8, minf(1.0, delta * 6.0))
	mob.tick(delta, player.position, 0.0, true)
	_update_hud()
	if caught_t > 1.6:
		_game_over()


func _flicker_lamps() -> void:
	for l in get_tree().get_nodes_in_group("lamps"):
		(l as OmniLight3D).light_energy = 1.1 + sin(run_t * 13.0 + l.get_instance_id() % 7) * 0.15 + randf() * 0.1


func _animate_pickups(delta: float) -> void:
	for p in pickups.get_children():
		p.rotation.y += delta * 3.0
		if p.has_meta("pulled"):
			continue          # the magnet is steering this one: don't fight it
		var base_y: float = float(p.get_meta("base_y", FRUIT_Y))
		(p as Node3D).position.y = base_y + sin(run_t * 3.0 + p.position.z) * 0.1


func _animate_runner(_delta: float, rate: float) -> void:
	var sn := sin(run_t * rate)
	leg_l.rotation.x = sn * 0.9
	leg_r.rotation.x = -sn * 0.9
	arm_l.rotation.x = -sn * 0.8
	arm_r.rotation.x = sn * 0.8
	rig.position.y = absf(sn) * 0.08
	rig.rotation.z = 0.0


func _step_game(delta: float) -> void:
	speed = minf(BASE_SPEED + distance * 0.004, MAX_SPEED)
	if stumble_slow > 0.0:
		stumble_slow = maxf(0.0, stumble_slow - delta)
		speed *= lerpf(1.0, 0.55, minf(1.0, stumble_slow / 0.6))
	invuln = maxf(0.0, invuln - delta)
	var dz := speed * delta
	distance += dz * 0.1
	score += 0  # score comes from pickups; distance shown separately

	# power-ups timers
	if magnet_left > 0.0:
		magnet_left = maxf(0.0, magnet_left - delta)
	if shield_left > 0.0:
		shield_left = maxf(0.0, shield_left - delta)
	selipar_left = maxf(0.0, selipar_left - delta)
	var was_flying := kite_left > 0.0
	kite_left = maxf(0.0, kite_left - delta)
	var flying := kite_left > 0.0
	if flying and not was_flying:
		_enter_sky()
	# up into the clouds while the kite lasts, back down (gently) when it runs out
	if flying:
		fly_y = minf(SKY_Y, fly_y + SKY_RISE * delta)
	elif fly_y > 0.0:
		if was_flying:
			_leave_sky()
		fly_y = maxf(0.0, fly_y - SKY_FALL * delta)
		if fly_y <= 0.0:
			_land()
	# the kite is on his back: the whole world rushes past faster once he is off the ground
	dz *= lerpf(1.0, FLY_SPEED_MULT, clampf(fly_y / 8.0, 0.0, 1.0))
	var in_sky := fly_y > 8.0
	var alt := clampf(fly_y / SKY_Y, 0.0, 1.0)
	sky_material.sky_top_color = Color(0.36, 0.6, 0.86).lerp(Color(0.16, 0.45, 0.92), alt)
	sky_material.sky_horizon_color = Color(1.0, 0.82, 0.55).lerp(Color(0.72, 0.88, 1.0), alt)
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	environment.fog_light_color = Color(1.0, 0.84, 0.6).lerp(Color(0.78, 0.9, 1.0), alt)
	environment.fog_density = lerpf(0.0055, 0.0016, alt)
	sky_group.visible = fly_y > 2.0
	if sky_group.visible:
		var fwd := maxf(speed, BASE_SPEED) * 1.15 * delta
		for c in sky_clouds:
			c.position.z += fwd
			if c.position.z > 40.0:
				c.position.z -= 300.0
				c.position.x = signf(randf() - 0.5) * randf_range(9.0, 42.0)
				c.position.y = SKY_Y + randf_range(1.0, 20.0)
	# the ground disappears behind a growing bank of clouds (full cover by ~60% of the climb)
	var cover := clampf((fly_y - 3.0) / (SKY_Y * 0.4), 0.0, 1.0)
	cover_group.visible = cover > 0.0
	if cover_group.visible:
		var cfwd := maxf(speed, BASE_SPEED) * 1.0 * delta
		for cc in cover_clouds:
			cc.position.z += cfwd
			if cc.position.z > 40.0:
				cc.position.z -= 340.0
				cc.position.x = randf_range(-70.0, 70.0)
			cc.scale = Vector3.ONE * smoothstep(0.0, 1.0, cover)
	for w in world_nodes:
		w.visible = fly_y < SKY_Y * 0.6
	kite_node.visible = fly_y > 0.5
	if kite_node.visible:
		# flying: the kite is strapped to his back. Descending: he holds it over his head.
		var held := kite_left <= 0.0
		var kite_to := Vector3(0, 3.1, 0.1) if held else Vector3(0, 1.9, 0.8)
		kite_node.position = kite_node.position.lerp(kite_to, minf(1.0, delta * 8.0))
		(kite_node.get_node("String") as Node3D).visible = held
		kite_node.rotation.z = sin(run_t * 3.0) * 0.12
		kite_node.rotation.x = (-0.35 if held else 0.7) + sin(run_t * 2.2) * 0.05
	shield_node.visible = shield_left > 0.0
	if shield_node.visible:
		# gentle bobbing on the "water"
		shield_node.position.y = sin(run_t * 5.0) * 0.05
		shield_node.rotation.z = sin(run_t * 3.2) * 0.04

	# player: lane lerp, jump, slide
	var target_x: float = LANES[lane]
	player.position.x = move_toward(player.position.x, target_x, LANE_SPEED * delta)
	drop_t = maxf(0.0, drop_t - delta)
	floor_y = _floor_under(py + fly_y)
	if py > floor_y + 0.001 or vy > 0.0:
		vy -= GRAVITY * delta
		py += vy * delta
		if py <= floor_y and vy <= 0.0:
			py = floor_y
			vy = 0.0
	elif py < floor_y:
		py = floor_y
	player.position.y = py + fly_y
	player_shadow.visible = fly_y < 3.0
	player_shadow.position = Vector3(player.position.x, 0.02, 0.0)
	player_shadow.scale = Vector3(0.8, 1.0, 0.56) * clampf(1.0 - (py + fly_y) * 0.12, 0.4, 1.0)
	if slide_t > 0.0:
		slide_t -= delta
	var airborne_fly := fly_y > 0.3
	var grounded := py <= floor_y + 0.001
	var sliding := slide_t > 0.0 and grounded and not airborne_fly
	for bt in farhan_boots:
		(bt as Node3D).visible = selipar_left > 0.0
	rig.scale.y = lerpf(rig.scale.y, RIG_SCALE, minf(1.0, delta * 20.0))
	var ride := 0.2 if shield_left > 0.0 else 0.0       # feet on the boat's deck
	leg_l.rotation.z = 0.0
	leg_r.rotation.z = 0.0
	arm_l.rotation.z = 0.0
	arm_r.rotation.z = 0.0
	if sliding:
		# slide: lean way back, legs thrust forward, arms up and back (a real slide, not a squash)
		rig.scale.y = lerpf(rig.scale.y, RIG_SCALE, minf(1.0, delta * 20.0))
		rig.rotation.x = lerpf(rig.rotation.x, 1.25, minf(1.0, delta * 22.0))
		rig.position.y = lerpf(rig.position.y, 0.62, minf(1.0, delta * 22.0))
		leg_l.rotation.x = -1.35
		leg_r.rotation.x = -1.2
		arm_l.rotation.x = 2.3
		arm_r.rotation.x = 2.5
	elif kite_left > 0.0 and airborne_fly:
		# flying fast with the kite on his back: leaning forward, arms out like wings, legs trailing
		rig.rotation.x = lerpf(rig.rotation.x, -1.0, minf(1.0, delta * 6.0))
		rig.position.y = lerpf(rig.position.y, 0.0, minf(1.0, delta * 6.0))
		leg_l.rotation.x = 0.5
		leg_r.rotation.x = 0.4
		arm_l.rotation.x = -0.2
		arm_r.rotation.x = -0.2
		arm_l.rotation.z = 1.3
		arm_r.rotation.z = -1.3
	elif not grounded or airborne_fly:
		rig.rotation.x = lerpf(rig.rotation.x, 0.0, minf(1.0, delta * 12.0))
		rig.position.y = ride
		leg_l.rotation.x = -0.7
		leg_r.rotation.x = 0.6
		arm_l.rotation.x = -2.4
		arm_r.rotation.x = -2.4
	elif shield_left > 0.0:
		rig.rotation.x = lerpf(rig.rotation.x, 0.0, minf(1.0, delta * 12.0))
		# riding the sampan: wide, slightly bent stance, arms out for balance, rocking with the boat
		rig.position.y = ride + sin(run_t * 5.0) * 0.03
		rig.rotation.z = sin(run_t * 3.2) * 0.05
		leg_l.rotation.x = 0.1
		leg_r.rotation.x = -0.1
		leg_l.rotation.z = 0.16
		leg_r.rotation.z = -0.16
		arm_l.rotation.x = 0.1
		arm_r.rotation.x = 0.1
		arm_l.rotation.z = 0.75
		arm_r.rotation.z = -0.75
	else:
		rig.rotation.x = lerpf(rig.rotation.x, 0.0, minf(1.0, delta * 12.0))
		_animate_runner(delta, 4.0 + speed * 0.45)
	player.rotation.z = lerpf(player.rotation.z, (player.position.x - target_x) * 0.08, minf(1.0, delta * 10.0))

	_scroll_scenery(dz)

	# up in the clouds: a stream of fruit and the odd pigeon, at chest height like on the ground
	if flying:
		sky_acc += dz
		while sky_acc >= 2.4:
			sky_acc -= 2.4
			if randf() < 0.14:
				sky_lane = clampi(sky_lane + (1 if randf() < 0.5 else -1), 0, 2)
			var sp := _make_pickup(["durian", "mooncake", "kek_lapis", "durian", "curry"][randi() % 5])
			sp.position = Vector3(LANES[sky_lane], SKY_Y + FRUIT_Y, SKY_SPAWN_Z - sky_acc)
			sp.set_meta("base_y", SKY_Y + FRUIT_Y)
			sp.set_meta("sky", true)
			sp.scale = Vector3.ONE * 1.5
			pickups.add_child(sp)
		sky_pigeon_acc += dz
		if sky_pigeon_acc >= 15.0:
			sky_pigeon_acc = 0.0
			var pg := _make_pigeon()
			pg.position = Vector3(LANES[randi() % 3], SKY_Y, SKY_SPAWN_Z)
			pg.set_meta("sky", true)
			obstacles.add_child(pg)
	else:
		sky_acc = 0.0
		sky_pigeon_acc = 0.0

	# spawn (the village stops sending obstacles while Farhan is up in the clouds)
	spawn_acc += dz
	if spawn_acc >= next_gap and fly_y < 14.0 and not flying:
		spawn_acc = 0.0
		var n_obs := obstacles.get_child_count()
		var n_pick := pickups.get_child_count()
		_spawn_row()
		if fly_y > 0.5:
			# still floating down: bring the row in close so it reaches him as he lands
			for i in range(n_obs, obstacles.get_child_count()):
				(obstacles.get_child(i) as Node3D).position.z += FIRST_ROW_PULL
			for i in range(n_pick, pickups.get_child_count()):
				(pickups.get_child(i) as Node3D).position.z += FIRST_ROW_PULL
		next_gap = row_extent + maxf(9.0, speed * 0.5) + randf_range(0.0, 6.0)

	# move obstacles + collide
	var px := player.position.x
	for o in obstacles.get_children():
		var on := o as Node3D
		on.position.z += dz
		if String(on.get_meta("kind")) == "chicken":
			_move_chicken(on, delta)
		elif String(on.get_meta("kind")) == "pigeon":
			_move_pigeon(on, delta)
		if on.position.z > 14.0:
			on.queue_free()
			continue
		var kind := String(on.get_meta("kind"))
		var h := py + fly_y                          # Farhan's feet height above the dirt
		if kind == "ramp":
			continue                                 # ramps never hurt: they are a walkable slope
		if kind == "stall" and dropped_through and (drop_t > 0.0 or py > 0.001):
			continue                                 # dropping through the roof: the stall can't hurt us
		var reach := float(on.get_meta("depth")) + 0.4
		var half_x := 1.15
		match kind:
			"stall":
				reach = float(on.get_meta("depth")) - 0.2
				half_x = STALL_HALF_W + 0.2
			"chicken":
				half_x = 0.8
			"pigeon":
				half_x = 0.85
		if absf(on.position.z) < reach and absf(on.position.x - px) < half_x:
			var hit := false
			match kind:
				"stall":
					hit = h < STALL_TOP - 0.45               # below roof height: the carriage front/side
				"bamboo":
					hit = not sliding and h < 1.6            # slide under the pole (jetpack flies over)
				"chicken":
					hit = h < floor_y + 0.9 and fly_y < 1.5  # jump over it
				"pigeon":
					# a pigeon crosses the sky lanes at Farhan's height: jump (or change lane) to dodge it
					hit = fly_y > SKY_Y - 4.0 and py < 0.9
				_:
					hit = true
			if hit and invuln <= 0.0:
				if on.has_meta("train"):
					_clear_train(int(on.get_meta("train")))
				else:
					on.queue_free()
				if shield_left > 0.0:
					shield_left = 0.0
					audio.play("shatter", 2.0)
					_pop_camera()
					_shatter_shield()
				else:
					audio.play("hit", 4.0)
					# a pigeon hit sends the pigeons after him instead of the mob
					var was_caught: bool = _pigeon_hit() if kind == "pigeon" else mob.stumble()
					stumble_slow = 0.6
					invuln = 0.9
					shake = 0.9
					if was_caught:
						return

	# move pickups + collect
	var pcenter := Vector3(px, py + fly_y + FRUIT_Y, 0.0)
	for p in pickups.get_children():
		var pn := p as Node3D
		pn.position.z += dz
		if pn.position.z > 12.0:
			pn.queue_free()
			continue
		if magnet_left > 0.0 and not pn.has_meta("pulled") and pn.position.z > -MAGNET_RANGE and pn.position.z < 4.0:
			if not String(pn.get_meta("kind")) in ["magnet", "wau", "selipar", "sampan"] 					and absf(pn.position.x - px) < 4.5 and absf(pn.position.y - pcenter.y) < 5.0:
				pn.set_meta("pulled", true)
		if pn.has_meta("pulled"):
			# fly straight at Farhan's chest (including height on a roof / the kite)
			var to := pcenter - pn.position
			var step := maxf(22.0, speed * 1.4) * delta
			if to.length() <= step:
				pn.position = pcenter
			else:
				pn.position += to.normalized() * step
		if pn.position.distance_to(pcenter) < (1.25 if not pn.has_meta("pulled") else 1.6):
			_collect(String(pn.get_meta("kind")))
			pn.queue_free()

	_update_flock(delta)
	mob.tick(delta, player.position, speed, py <= 0.001)
	_update_hud()


func _clear_train(id: int) -> void:
	for o in obstacles.get_children():
		if o.has_meta("train") and int(o.get_meta("train")) == id:
			o.queue_free()
	for p in pickups.get_children():
		if p.has_meta("train") and int(p.get_meta("train")) == id:
			p.queue_free()


func _chicken_blocked(c: Node3D, new_x: float) -> bool:
	for o in obstacles.get_children():
		if o == c or not o.has_meta("kind"):
			continue
		var k := String(o.get_meta("kind"))
		if k != "stall" and k != "ramp":
			continue
		var depth := float(o.get_meta("depth", 2.4)) + 0.6
		var half := STALL_HALF_W + 0.55
		if absf((o as Node3D).position.z - c.position.z) < depth and absf((o as Node3D).position.x - new_x) < half:
			return true
	return false


func _move_chicken(c: Node3D, delta: float) -> void:
	var dir: float = c.get_meta("dir")
	var step: float = dir * float(c.get_meta("speed")) * delta
	if _chicken_blocked(c, c.position.x + step):
		dir = -dir                      # bounce off a stall instead of walking through it
		c.set_meta("dir", dir)
		step = dir * float(c.get_meta("speed")) * delta
		if _chicken_blocked(c, c.position.x + step):
			step = 0.0                  # boxed in: stand still
	c.position.x += step
	if c.position.x > 3.7:
		c.position.x = 3.7
		dir = -1.0
	elif c.position.x < -3.7:
		c.position.x = -3.7
		dir = 1.0
	c.set_meta("dir", dir)
	var body := c.get_node("Body") as Node3D
	body.rotation_degrees.y = 0.0 if dir < 0.0 else 180.0       # beak points the way it runs
	var ph := run_t * 11.0 + c.position.z
	body.position.y = absf(sin(ph)) * 0.09
	body.rotation_degrees.z = sin(ph) * 3.0                        # strutting rock
	var legl := body.get_node_or_null("LegL") as Node3D
	var legr := body.get_node_or_null("LegR") as Node3D
	if legl and legr:
		legl.rotation.z = sin(ph) * 0.7
		legr.rotation.z = -sin(ph) * 0.7
	for i in 5:
		var tf := body.get_node_or_null("TailFeather%d" % i) as Node3D
		if tf:
			tf.rotation.x = sin(run_t * 6.0 + i) * 0.12



## Wau, boots and sampan replace each other (one at a time). The MAGNET is the exception:
## it never cancels anything and is never cancelled.
func _cancel_powerups(except_kind: String) -> void:
	if except_kind == "magnet":
		return
	if except_kind != "wau":
		kite_left = 0.0
	if except_kind != "selipar":
		selipar_left = 0.0
	if except_kind != "sampan":
		shield_left = 0.0


func _collect(kind: String) -> void:
	if kind in ["magnet", "wau", "selipar", "sampan"]:
		audio.play("powerup", -2.0)
	else:
		collected += 1
		audio.play("pickup", -7.0, randf_range(0.95, 1.1))
	if kind in ["magnet", "wau", "selipar", "sampan"]:
		_cancel_powerups(kind)
	match kind:
		"durian":
			score += 25
			power = minf(POWER_MAX, power + 1.0)
		"mooncake":
			score += 15
			power = minf(POWER_MAX, power + 1.5)
		"kek_lapis":
			score += 20
			power = minf(POWER_MAX, power + 1.2)
		"curry":
			score += 40
			power = minf(POWER_MAX, power + 2.0)
		"magnet":
			magnet_left = MAGNET_TIME
			score += 10
		"wau":
			kite_left = KITE_TIME
			score += 10
		"selipar":
			selipar_left = SELIPAR_TIME
			score += 10
		"sampan":
			shield_left = SHIELD_TIME      # sampan hoverboard: absorbs the next hit
			score += 10


## Farhan hit a pigeon in the sky: a flock takes up the chase. Returns true if it catches him.
func _pigeon_hit() -> bool:
	pigeon_hits += 1
	if pigeon_hits >= 2:
		_set_flock(6)
		flock_target = 1.5
		mob.trigger_catch()
		return true
	_set_flock(3)
	flock_shown = 14.0
	flock_target = 6.0
	return false


func _set_flock(count: int) -> void:
	if flock == null:
		flock = Node3D.new()
		add_child(flock)
	for b in flock_birds:
		b.queue_free()
	flock_birds.clear()
	for i in count:
		var bird := _make_pigeon()
		(bird.get_node("Body") as Node3D).rotation_degrees.y = -90.0    # beak points the way he runs
		bird.scale = Vector3.ONE * 1.4
		bird.position = Vector3(player.position.x, player.position.y, flock_shown)
		flock.add_child(bird)
		flock_birds.append(bird)


func _clear_flock() -> void:
	for b in flock_birds:
		b.queue_free()
	flock_birds.clear()
	pigeon_hits = 0


func _update_flock(delta: float) -> void:
	flock_shown = lerpf(flock_shown, flock_target, minf(1.0, delta * 3.0))
	for i in flock_birds.size():
		var b := flock_birds[i]
		var side := float(i % 3 - 1) * 1.1
		var row := i / 3
		b.position = Vector3(
			lerpf(b.position.x, player.position.x + side, minf(1.0, delta * 4.0)),
			player.position.y + 0.9 + row * 0.7 + sin(run_t * 9.0 + i) * 0.15,
			flock_shown + row * 1.2 + absf(side) * 0.5)
		var flap := sin(run_t * 16.0 + i)
		var body := b.get_node("Body") as Node3D
		for wn in ["WingL", "WingR"]:
			var w := body.get_node_or_null(wn) as Node3D
			if w:
				w.rotation.x = flap * 0.9 * (-1.0 if wn == "WingL" else 1.0)


func _build_kite() -> void:
	kite_node = Node3D.new()
	kite_node.position = Vector3(0, 3.2, 0.3)
	var wau := Props.wau(1.7)
	wau.rotation_degrees.x = -20.0
	wau.name = "WauModel"
	kite_node.add_child(wau)
	var line := _mk(_cyl(0.015, 0.015, 2.2, 4), Color(0.95, 0.9, 0.7), kite_node, Vector3(0, -1.25, 0.1), Vector3(8, 0, 0), false)
	line.name = "String"
	player.add_child(kite_node)
	kite_node.visible = false


func _shatter_shield() -> void:
	var burst := CPUParticles3D.new()
	burst.amount = 40
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.lifetime = 0.7
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 1.2
	burst.direction = Vector3(0, 1, 0)
	burst.spread = 180.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 7.0
	burst.gravity = Vector3(0, -9, 0)
	burst.mesh = _box(0.12, 0.12, 0.03)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.6, 1.0, 1.0)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burst.material_override = bm
	burst.position = player.position + Vector3(0, 1.0, 0)
	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.2).timeout.connect(burst.queue_free)


var shake: float = 0.0
func _pop_camera() -> void:
	shake = 0.6


func _update_camera(delta: float) -> void:
	var tx := player.position.x * 0.6
	var cx := lerpf(cam.position.x, tx, minf(1.0, delta * 6.0))
	var speed_f := clampf((speed - BASE_SPEED) / (MAX_SPEED - BASE_SPEED), 0.0, 1.0)
	var jitter := Vector3.ZERO
	if state == State.PLAYING or state == State.CAUGHT or state == State.INTRO:
		jitter = Vector3(randf() - 0.5, randf() - 0.5, 0.0) * (0.03 * speed_f + shake * 0.3 + step_shake * 0.12 + (mob.tension * 0.04 if mob else 0.0))
	shake = maxf(0.0, shake - delta * 2.0)
	step_shake = maxf(0.0, step_shake - delta * 4.0)
	# base framing on the ground; while up in the clouds the whole frame rises with Farhan.
	var climb := clampf(fly_y / SKY_Y, 0.0, 1.0)
	var base_y := 4.8 + minf(player.position.y, 5.0) * 0.3       # small lift for normal jumps / roofs
	var cam_y := base_y + fly_y
	var back := 11.0 + climb * 3.0                                  # pull back a little in the sky
	var pos := Vector3(cx, cam_y, back) + jitter
	cam.look_at_from_position(pos, Vector3(player.position.x * 0.4, fly_y + 1.4, -8.0), Vector3.UP)
	cam.fov = 60.0 + speed_f * 8.0
