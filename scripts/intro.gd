extends Node3D
## The opening heist, played on the real track with the normal run camera.
## Farhan runs up the middle and swipes something from each stall in turn:
##   1. Bang Man   (left)  - his fruit basket
##   2. Kak Rozi   (right) - her kuih tray
##   3. Uncle Lim  (left)  - his durian
##   4. Muthu      (right) - his curry (and Sapi charges along)
## Each shouts "Hey!" when robbed and starts chasing straight away. After the last theft the
## whole group falls in behind him, and the game proper begins.
##
## main.gd owns Farhan, the camera and the mob. Farhan stays at z = 0 and the world scrolls
## past at run speed, exactly like the real run. A node that runs at Farhan's speed keeps a
## constant z; a node that stands still scrolls toward the camera at RUN_SPEED.

const Characters = preload("res://scripts/characters.gd")
const STALL_SCENE := preload("res://scenes/PasarMalamStall.tscn")

signal finished

const RUN_SPEED := 15.0
const FIRST_Z := -27.0           # where the first stall starts
const SPACING := 17.0            # distance between stalls along the track
const STALL_X := 4.6             # stall centre (just off the track, left or right)
const VENDOR_X := 3.1            # the vendor stands in front of the counter, on the road side
const CRATE_X := 2.45            # the goods sit on a crate right beside them
const LEAN_X := 1.9              # how far Farhan swings out to reach the goods
const GRAB_Z := -1.2             # the goods are grabbed when the stall passes this z
const SHOUT_TIME := 0.3          # standing and shouting before they give chase
const SETTLE_AFTER := 1.4        # after the last theft: how long the group chases in view
const FALL_BACK := 1.4           # ...then they drop back to the mob's starting spots
const SIDES_SPEED := 3.0
const BACK_SPEED := 3.6

# who, name, side (-1 left / +1 right), voice key, what he takes
const CAST := [
	["bang_man", "Bang Man", -1, "Bang Man", "fruit"],
	["kak_rozi", "Kak Rozi", 1, "Kak Rozi", "kuih"],
	["uncle_lim", "Uncle Lim", -1, "Uncle Lim", "durian"],
	["muthu", "Muthu", 1, "Muthu", "curry"],
]
# where each chaser runs while in view (x, z), and where the real mob starts (see pursuit_mob.gd)
const VISIBLE_FORMATION := [Vector2(0.0, 4.0), Vector2(-1.9, 5.0), Vector2(1.9, 5.6), Vector2(-0.8, 6.6), Vector2(1.1, 7.0)]
const MOB_FORMATION := [Vector2(0.0, 9.0), Vector2(-2.0, 10.0), Vector2(2.0, 10.4), Vector2(-0.9, 11.5), Vector2(1.2, 11.7)]

var main_node: Node3D
var farhan: Node3D
var rig_node: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var t := 0.0
var done := false
var last_grab_t := -1.0
var stalls: Array = []
var sapi: Node3D
var sapi_rig: Node3D
var sapi_parts: Dictionary
var sapi_running := false
var caption: Label
var layer: CanvasLayer
var flying_goods: Array = []


func setup(main: Node3D) -> void:
	main_node = main
	farhan = main.player
	rig_node = main.rig
	arm_l = main.arm_l
	arm_r = main.arm_r
	leg_l = main.leg_l
	leg_r = main.leg_r
	_build_scene()
	_build_ui()


# --------------------------------------------------------------------------
# Scene
# --------------------------------------------------------------------------
func _build_scene() -> void:
	var wood := Color(0.5, 0.33, 0.18)
	for i in CAST.size():
		var c: Array = CAST[i]
		var side: float = float(c[2])
		var z := FIRST_Z - i * SPACING
		var root := Node3D.new()
		root.position = Vector3(side * STALL_X, 0, z)
		add_child(root)
		# a roadside stall (the pasar malam stall, slimmed down and lowered to a counter)
		var st: Node3D = STALL_SCENE.instantiate()
		st.scale = Vector3(0.75, 0.62, 0.9)
		root.add_child(st)
		# crate with the goods, between the counter and the road
		Characters.mk(Characters.box(0.7, 0.9, 0.7), wood, root, Vector3(-side * (STALL_X - CRATE_X), 0.45, 0.0))
		var goods := _make_goods(String(c[0]))
		goods.position = Vector3(-side * (STALL_X - CRATE_X), 1.15, 0.0)
		root.add_child(goods)
		# the vendor stands in front of the counter, facing the road
		var vendor := Node3D.new()
		vendor.position = Vector3(side * VENDOR_X, 0, z)
		vendor.rotation.y = side * PI * 0.5            # +90 deg faces -X (right stall), -90 faces +X (left stall)
		add_child(vendor)
		var rig := Characters.pivot(vendor, Vector3.ZERO, "Rig")
		rig.scale = Vector3.ONE * 0.95
		var parts: Dictionary
		match String(c[0]):
			"bang_man": parts = Characters.build_bang_man(rig)
			"kak_rozi": parts = Characters.build_kak_rozi(rig)
			"uncle_lim": parts = Characters.build_uncle_lim(rig)
			_: parts = Characters.build_muthu(rig)
		vendor.add_child(Characters.blob_shadow(0.9))
		stalls.append({"root": root, "vendor": vendor, "rig": rig, "parts": parts, "goods": goods,
			"grabbed": false, "hey": false, "running": false, "grab_t": 0.0, "side": side,
			"name": c[1], "voice": c[3], "item": c[4], "idx": i})
	# Sapi stands beside Muthu (the right-hand stall) and charges with him
	var mu: Dictionary = stalls[3]
	sapi = Node3D.new()
	sapi.position = Vector3(float(mu["side"]) * 3.5, 0, FIRST_Z - 3 * SPACING - 2.2)
	sapi.rotation.y = float(mu["side"]) * PI * 0.5
	add_child(sapi)
	sapi_rig = Characters.pivot(sapi, Vector3.ZERO, "Rig")
	sapi_rig.scale = Vector3.ONE * 0.9
	sapi_parts = Characters.build_sapi(sapi_rig)
	sapi.add_child(Characters.blob_shadow(1.3))


func _make_goods(who: String) -> Node3D:
	var n := Node3D.new()
	match who:
		"bang_man":     # woven basket of fruit
			Characters.mk(Characters.cyl(0.34, 0.26, 0.26, 10), Color(0.7, 0.52, 0.28), n)
			for i in 5:
				var a := i * TAU / 5.0
				Characters.mk(Characters.sph(0.13, 6), [Color(0.9, 0.3, 0.2), Color(0.95, 0.75, 0.2), Color(0.5, 0.2, 0.55)][i % 3],
					n, Vector3(cos(a) * 0.14, 0.2, sin(a) * 0.14))
		"kak_rozi":     # tray of colourful kuih
			Characters.mk(Characters.box(0.7, 0.05, 0.5), Color(0.8, 0.7, 0.5), n)
			for i in 6:
				var col: Color = [Color(0.95, 0.4, 0.55), Color(0.4, 0.8, 0.4), Color(0.98, 0.85, 0.3), Color(0.5, 0.75, 0.95)][i % 4]
				Characters.mk(Characters.box(0.18, 0.12, 0.18), col, n, Vector3(-0.22 + (i % 3) * 0.22, 0.09, -0.1 + (i / 3) * 0.22))
		"uncle_lim":    # a big durian
			var d := Characters.durian_prop(0.9)
			d.position.y = 0.3
			n.add_child(d)
		_:              # a pot of curry
			Characters.mk(Characters.cyl(0.3, 0.26, 0.3, 12), Color(0.35, 0.35, 0.38), n)
			var cur := Characters.mk(Characters.cyl(0.26, 0.26, 0.04, 12), Color(0.92, 0.45, 0.1), n, Vector3(0, 0.16, 0))
			cur.material_override = Characters.mat(Color(0.92, 0.45, 0.1), true)
	return n


func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 38)
	caption.add_theme_color_override("font_color", Color("ffe9a8"))
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	caption.add_theme_constant_override("outline_size", 10)
	caption.set_anchors_preset(Control.PRESET_CENTER_TOP)
	caption.offset_top = 40
	caption.offset_left = -420
	caption.offset_right = 420
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(caption)
	var skip := Label.new()
	skip.text = "tap / space: skip"
	skip.add_theme_font_size_override("font_size", 18)
	skip.modulate.a = 0.75
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -220.0
	skip.offset_top = 20.0
	layer.add_child(skip)


# --------------------------------------------------------------------------
# Skip
# --------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if done:
		return
	if (event is InputEventKey and event.pressed and not event.echo and
			event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed):
		_finish()


func _finish() -> void:
	if done:
		return
	done = true
	finished.emit()


# --------------------------------------------------------------------------
# Timeline
# --------------------------------------------------------------------------
func _process(delta: float) -> void:
	if done:
		return
	t += delta
	var dz := RUN_SPEED * delta
	for s in stalls:
		(s["root"] as Node3D).position.z += dz                 # stalls are scenery: they scroll
		if not s["running"]:
			(s["vendor"] as Node3D).position.z += dz            # a vendor standing still scrolls too
	if not sapi_running:
		sapi.position.z += dz

	_run_farhan(delta)
	_tick_villagers(delta)
	_tick_goods()
	main_node.player_shadow.position.x = farhan.position.x

	var all_robbed: bool = stalls[stalls.size() - 1]["grabbed"]
	if all_robbed and t - last_grab_t >= SETTLE_AFTER + FALL_BACK:
		_finish()


func _run_farhan(delta: float) -> void:
	# swing out toward the next stall as it gets close, then back to the middle
	var target_x := 0.0
	for s in stalls:
		var z: float = (s["root"] as Node3D).position.z
		if z < -GRAB_Z + 0.0 and z > -10.0 and not s["grabbed"]:
			var k := clampf(1.0 - absf(z) / 10.0, 0.0, 1.0)
			target_x = float(s["side"]) * LEAN_X * minf(1.0, k * 1.6)
	farhan.position.x = lerpf(farhan.position.x, target_x, minf(1.0, delta * 8.0))
	# running pose
	var sn := sin(t * 14.0)
	leg_l.rotation.x = sn * 0.9
	leg_r.rotation.x = -sn * 0.9
	arm_l.rotation.x = -sn * 0.8
	arm_r.rotation.x = sn * 0.8
	arm_l.rotation.z = 0.0
	arm_r.rotation.z = 0.0
	rig_node.position.y = absf(sn) * 0.08
	rig_node.rotation.x = 0.0
	rig_node.rotation.y = 0.0
	# the reach: near arm out to the side and forward, body twisting toward the goods
	for s in stalls:
		var z2: float = (s["root"] as Node3D).position.z
		var k2 := clampf(1.0 - absf(z2 - GRAB_Z) / 1.7, 0.0, 1.0)
		if k2 > 0.0:
			var side: float = float(s["side"])
			var reach: Node3D = arm_r if side > 0.0 else arm_l
			var e := sin(k2 * PI * 0.5)
			reach.rotation.x = -1.3 * e
			reach.rotation.z = side * 1.25 * e          # +z swings the right arm out to +x; -z the left arm to -x
			rig_node.rotation.y = -side * 0.4 * e       # twist toward the stall


func _tick_villagers(delta: float) -> void:
	var last_idx := stalls.size() - 1
	var falling_back := last_grab_t >= 0.0 and t - last_grab_t >= SETTLE_AFTER
	for i in stalls.size():
		var s: Dictionary = stalls[i]
		var root: Node3D = s["root"]
		var vendor: Node3D = s["vendor"]
		var rig: Node3D = s["rig"]
		var p: Dictionary = s["parts"]
		# the theft happens when the goods reach Farhan
		if not s["grabbed"] and root.position.z >= GRAB_Z:
			s["grabbed"] = true
			s["grab_t"] = t
			_take_goods(s)
			caption.text = "Farhan swipes %s's %s!" % [s["name"], s["item"]]
			if i == last_idx:
				last_grab_t = t
				caption.text = "They're all after him!"
		# the shout, a beat later
		if s["grabbed"] and not s["hey"] and t - float(s["grab_t"]) >= 0.12:
			s["hey"] = true
			main_node.audio.play_hey(String(s["voice"]), 0.0)
			_pop_shout(vendor)
		# after shouting, give chase
		if s["grabbed"] and not s["running"] and t - float(s["grab_t"]) >= SHOUT_TIME:
			s["running"] = true
		if s["running"]:
			var target: Vector2 = (MOB_FORMATION[i] if falling_back else VISIBLE_FORMATION[i])
			vendor.position.x = move_toward(vendor.position.x, target.x, SIDES_SPEED * delta)
			vendor.position.z = move_toward(vendor.position.z, target.y, BACK_SPEED * delta)
			vendor.rotation.y = lerp_angle(vendor.rotation.y, 0.0, minf(1.0, delta * 9.0))   # 0 = facing down the track
			var ph := t * 15.0 + i * 1.3
			rig.position.y = absf(sin(ph)) * 0.1
			rig.rotation.x = 0.0
			(p["leg_l"] as Node3D).rotation.x = sin(ph) * 0.9
			(p["leg_r"] as Node3D).rotation.x = -sin(ph) * 0.9
			(p["arm_l"] as Node3D).rotation.x = -sin(ph) * 0.8
			(p["arm_r"] as Node3D).rotation.x = 2.1 + sin(ph * 1.3) * 0.25
		elif s["grabbed"]:
			# robbed: arms up, shaking a fist, leaning toward the thief
			var shake := sin((t - float(s["grab_t"])) * 24.0) * 0.14
			(p["arm_r"] as Node3D).rotation.x = lerpf((p["arm_r"] as Node3D).rotation.x, 2.5 + shake, minf(1.0, delta * 14.0))
			(p["arm_l"] as Node3D).rotation.x = lerpf((p["arm_l"] as Node3D).rotation.x, 2.2 - shake, minf(1.0, delta * 14.0))
			rig.rotation.x = lerpf(rig.rotation.x, -0.15, minf(1.0, delta * 10.0))
		else:
			# going about their business: a little idle sway
			rig.position.y = sin(t * 2.0 + i * 1.7) * 0.015
			(p["arm_r"] as Node3D).rotation.x = sin(t * 3.0 + i) * 0.25 - 0.35
	# Sapi charges as soon as Muthu is robbed
	if stalls[last_idx]["grabbed"] and t - float(stalls[last_idx]["grab_t"]) >= SHOUT_TIME:
		sapi_running = true
	if sapi_running:
		var target_s: Vector2 = (MOB_FORMATION[4] if falling_back else VISIBLE_FORMATION[4])
		sapi.position.x = move_toward(sapi.position.x, target_s.x, SIDES_SPEED * delta)
		sapi.position.z = move_toward(sapi.position.z, target_s.y, BACK_SPEED * delta)
		sapi.rotation.y = lerp_angle(sapi.rotation.y, 0.0, minf(1.0, delta * 9.0))
		var sph := t * 14.0
		sapi_rig.position.y = absf(sin(sph)) * 0.1
		(sapi_parts["leg_fl"] as Node3D).rotation.x = sin(sph) * 0.8
		(sapi_parts["leg_br"] as Node3D).rotation.x = sin(sph) * 0.8
		(sapi_parts["leg_fr"] as Node3D).rotation.x = -sin(sph) * 0.8
		(sapi_parts["leg_bl"] as Node3D).rotation.x = -sin(sph) * 0.8
		(sapi_parts["tail"] as Node3D).rotation.z = sin(sph) * 0.5


func _take_goods(s: Dictionary) -> void:
	var g: Node3D = s["goods"]
	g.reparent(self, true)
	flying_goods.append({"node": g, "t0": t, "from": g.global_position})


func _tick_goods() -> void:
	for it in flying_goods.duplicate():
		var n: Node3D = it["node"]
		var k := clampf((t - float(it["t0"])) / 0.3, 0.0, 1.0)
		var target := farhan.global_position + Vector3(0.0, 1.0, 0.3)
		var from: Vector3 = it["from"]
		n.global_position = from.lerp(target, k) + Vector3(0, sin(k * PI) * 0.6, 0)
		n.scale = Vector3.ONE * (1.0 - k * 0.7)
		if k >= 1.0:
			n.queue_free()
			flying_goods.erase(it)


## A comic "HEY!" that pops above the vendor's head.
func _pop_shout(vendor: Node3D) -> void:
	var l := Label3D.new()
	l.text = "HEY!"
	l.font_size = 96
	l.pixel_size = 0.0075
	l.modulate = Color("ffe14d")
	l.outline_modulate = Color(0.55, 0.05, 0.05)
	l.outline_size = 22
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 3.0, 0)
	vendor.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.3, 0.12)
	tw.tween_property(l, "scale", Vector3.ONE, 0.1)
	tw.tween_interval(0.55)
	tw.tween_property(l, "modulate:a", 0.0, 0.2)
	tw.tween_callback(l.queue_free)
