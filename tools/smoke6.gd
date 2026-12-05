extends SceneTree
var m: Node3D
func reset() -> void:
	await process_frame
	m.spawn_acc = -100000.0
	for o in m.obstacles.get_children(): o.queue_free()
	for p in m.pickups.get_children(): p.queue_free()
	m.mob.gap = 10.0; m.invuln = 0.0
	m.py = 0.0; m.vy = 0.0; m.fly_y = 0.0; m.fly_vy = 0.0; m.kite_left = 0.0; m.selipar_left = 0.0
	m.drop_t = 0.0; m.dropped_through = false; m.floor_y = 0.0; m.slide_t = 0.0
	await process_frame
func spawn_stall(ramp: bool, z: float) -> Array:
	# one stall with (optionally) a ramp in front; returns [stall, ramp]
	var st: Node3D = m.STALL_SCENE.instantiate()
	st.position = Vector3(0, 0, z)
	m.obstacles.add_child(st)
	var r: Node3D = null
	if ramp:
		r = m._make_ramp()
		r.position = Vector3(0, 0, z + m.STALL_HALF_LEN + m.RAMP_LEN * 0.5)
		m.obstacles.add_child(r)
	return [st, r]
func _init() -> void:
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	# 1) walking up the ramp lands you on the roof
	await reset()
	spawn_stall(true, -22.0)
	var maxpy := 0.0
	var g0: float = m.mob.gap
	for i in 400:
		await process_frame
		maxpy = maxf(maxpy, m.py)
	print("1 ramp: max height reached=", snapped(maxpy, 0.01), " (expect ~", m.STALL_TOP, ") gap loss=", snapped(g0 - m.mob.gap, 0.1), " (expect 0)")
	# 2) normal jump cannot get on a stall without a ramp -> head-on hit
	await reset()
	spawn_stall(false, -9.0)
	var jumped := false
	var stumbled := false
	g0 = m.mob.gap
	for i in 200:
		await process_frame
		if not jumped and m.obstacles.get_child(0).position.z > -4.2:
			m._jump(); jumped = true
		if m.mob.gap < g0 - 1.0: stumbled = true; break
	print("2 normal jump into stall: stumbled=", stumbled, " (expect true)")
	# 3) boots jump clears and lands on the roof
	await reset()
	m.selipar_left = 10.0
	spawn_stall(false, -9.0)
	jumped = false
	var landed := false
	g0 = m.mob.gap
	for i in 260:
		await process_frame
		if not jumped and m.obstacles.get_child(0).position.z > -5.6:
			m._jump(); jumped = true
		if jumped and m.floor_y > 2.0 and absf(m.py - m.floor_y) < 0.02: landed = true; break
	print("3 boots: landed on roof=", landed, " py=", snapped(m.py, 0.01), " gap loss=", snapped(g0 - m.mob.gap, 0.1), " (expect 0)")
	# 4) kite jetpack: hold to climb, release to sink
	await reset()
	m._collect("wau")
	m.jet_hold = true
	for i in 90: await process_frame
	var high: float = m.fly_y
	m.jet_hold = false
	for i in 40: await process_frame
	var lower: float = m.fly_y
	print("4 jetpack: held -> fly_y=", snapped(high, 0.1), " released -> ", snapped(lower, 0.1), " (expect lower < high, high<=", m.JET_MAX, ")")
	# 5) tunnel: running under is safe; flying up into it is a hit; flying over lands on top
	await reset()
	m._spawn_obstacle("tunnel", 1)
	var tun: Node3D = m.obstacles.get_child(0)
	tun.position.z = -12.0
	g0 = m.mob.gap
	for i in 260: await process_frame
	print("5a run under tunnel: gap loss=", snapped(g0 - m.mob.gap, 0.1), " (expect 0)")
	await reset()
	m._spawn_obstacle("tunnel", 1)
	tun = m.obstacles.get_child(0)
	tun.position.z = -30.0
	m.kite_left = 6.0
	m.jet_hold = true
	var on_top := false
	g0 = m.mob.gap
	for i in 500:
		await process_frame
		if m.floor_y > m.TUNNEL_H: on_top = true
	print("5b kite over tunnel: stood on top=", on_top, " gap loss=", snapped(g0 - m.mob.gap, 0.1))
	# 6) fruit height + magnet range
	await reset()
	m._spawn_pickup("durian", 0.0, -30.0)
	print("6 fruit y=", (m.pickups.get_child(0) as Node3D).position.y, " FRUIT_Y=", m.FRUIT_Y, " MAGNET_RANGE=", m.MAGNET_RANGE)
	var s0: int = m.score
	m.magnet_left = 8.0
	m._spawn_pickup("durian", 3.0, -12.0)
	for i in 120: await process_frame
	print("   magnet picks fruit within range: +", m.score - s0, " (expect 25..50)")
	# 7) HUD
	await reset()
	m.magnet_left = 5.0; m.selipar_left = 7.0
	m._update_hud()
	print("7 power cards visible: ", m.power_rows.keys().filter(func(k): return m.power_rows[k]["row"].visible), " label=", m.power_rows["magnet"]["label"].text)
	quit()
