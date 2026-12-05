extends SceneTree
var m: Node3D
func clear() -> void:
	m.spawn_acc = -100000.0
	for o in m.obstacles.get_children(): o.free()
	for p in m.pickups.get_children(): p.free()
	m.mob.gap = 10.0; m.invuln = 0.0
	m.py = 0.0; m.vy = 0.0; m.fly_y = 0.0; m.fly_vy = 0.0; m.kite_left = 0.0; m.selipar_left = 0.0
	m.magnet_left = 0.0; m.shield_left = 0.0; m.drop_t = 0.0; m.dropped_through = false; m.floor_y = 0.0; m.slide_t = 0.0
	await process_frame
func _init() -> void:
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	print("heights: TUNNEL_H=", m.TUNNEL_H, " roof top=", m.TUNNEL_H + 0.52, " JET_MAX=", m.JET_MAX)
	# 1) kite reaches the tunnel roof and can stand on it
	await clear()
	m._spawn_obstacle("tunnel", 1)
	for o in m.obstacles.get_children(): o.position.z = -26.0
	m._collect("wau")
	m.jet_hold = true
	var on_top := false; var max_fly := 0.0; var loss0: float = m.mob.gap
	for i in 420:
		await process_frame
		max_fly = maxf(max_fly, m.fly_y)
		if m.floor_y > m.TUNNEL_H: on_top = true
	print("1) kite: max height=", snapped(max_fly, 0.1), " stood on tunnel roof=", on_top, " gap loss=", snapped(loss0 - m.mob.gap, 0.1))
	# 2) slide works on ground, and on top of a stall roof
	await clear()
	m._slide()
	await process_frame
	print("2a) slide on ground: slide_t>0=", m.slide_t > 0.0)
	await clear()
	var st: Node3D = m.STALL_SCENE.instantiate(); st.position = Vector3(0, 0, 0); m.obstacles.add_child(st)
	m.py = m.STALL_TOP; m.vy = 0.0
	for i in 5: await process_frame
	m._slide()
	for i in 6: await process_frame
	print("2b) slide on stall roof: floor_y=", m.floor_y, " sliding rotation=", snapped(m.rig.rotation.x, 0.1), " (expect ~1.2) still on roof py=", snapped(m.py, 0.1))
	# 3) sampan only from pickup: no key / call
	await clear()
	m.power = m.POWER_MAX
	m._try_shield()
	print("3a) full power + call: shield_left=", m.shield_left, " (expect 0)  sampan button=", m.sampan_btn)
	m._collect("sampan")
	await process_frame
	print("3b) after pickup: shield_left=", snapped(m.shield_left, 0.1), " boat visible=", m.shield_node.visible)
	# 4) power-ups cancel each other
	await clear()
	m._collect("magnet"); m._collect("selipar")
	print("4a) magnet then boots: magnet=", m.magnet_left, " boots=", snapped(m.selipar_left, 0.1), " (expect 0 / 10)")
	m._collect("wau")
	print("4b) then wau: boots=", m.selipar_left, " kite=", snapped(m.kite_left, 0.1), " (expect 0 / 12)")
	m._collect("sampan")
	print("4c) then sampan: kite=", m.kite_left, " sampan=", snapped(m.shield_left, 0.1), " (expect 0 / 10)")
	# 5) chicken never enters a stall
	await clear()
	var stall: Node3D = m.STALL_SCENE.instantiate(); stall.position = Vector3(0, 0, -30.0); m.obstacles.add_child(stall)
	m._spawn_obstacle("chicken", 0)
	var ch: Node3D = m.obstacles.get_child(m.obstacles.get_child_count() - 1)
	ch.position = Vector3(-3.0, 0, -30.0)
	ch.set_meta("dir", 1.0); ch.set_meta("speed", 3.0)
	m.speed = 0.0
	var entered := false
	for i in 300:
		ch.position.z = -30.0
		m._move_chicken(ch, 1.0 / 60.0)
		if absf(ch.position.x - stall.position.x) < m.STALL_HALF_W + 0.1: entered = true
	print("5) chicken walked into the stall: ", entered, " (expect false) x=", snapped(ch.position.x, 0.1))
	# 6) rooster model
	var rm: Node3D = m._make_chicken()
	print("6) rooster parts: ", rm.get_node("Body").get_child_count(), " (comb/tail/wattle etc.)")
	quit()
