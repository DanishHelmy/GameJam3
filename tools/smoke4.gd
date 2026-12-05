extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	m.spawn_acc = -100000.0                      # no random spawns while testing
	for o in m.obstacles.get_children(): o.queue_free()
	await process_frame
	# 1) ground hit: stall dead ahead, no jump
	m._spawn_obstacle("stall", 1)
	var st: Node3D = m.obstacles.get_child(m.obstacles.get_child_count() - 1)
	print("stall kind=", st.get_meta("kind"), " children=", st.get_child_count(), " has RoofSurface=", st.has_node("RoofSurface"))
	var g0: float = m.mob.gap
	for i in 600:
		await process_frame
		if m.mob.gap < g0 - 1.0: break
	print("ground hit stumbled: gap ", snapped(g0, 0.1), " -> ", snapped(m.mob.gap, 0.1))
	# 2) roof landing: place a stall just ahead and jump onto it
	for o in m.obstacles.get_children(): o.queue_free()
	await process_frame
	m.mob.gap = 10.0; m.invuln = 0.0
	m._spawn_obstacle("stall", 1)
	st = m.obstacles.get_child(m.obstacles.get_child_count() - 1)
	st.position.z = -7.0
	var jumped := false
	var landed := false
	var max_floor := 0.0
	for i in 400:
		await process_frame
		if not jumped and st.position.z > -4.6:
			m._jump(); jumped = true
		max_floor = maxf(max_floor, m.floor_y)
		if jumped and m.floor_y > 1.0 and absf(m.py - m.floor_y) < 0.01 and m.vy == 0.0:
			landed = true
			break
	print("jumped=", jumped, " landed on roof=", landed, " py=", snapped(m.py, 0.01), " floor_y=", m.floor_y, " gap=", snapped(m.mob.gap, 0.1))
	# 3) drop down early with slide while on the roof
	if landed:
		m._slide()
		for i in 40: await process_frame
		print("after slide on roof: py=", snapped(m.py, 0.01), " floor_y=", m.floor_y, " gap=", snapped(m.mob.gap, 0.1), " state=", m.state)
	# 4) walk off the back edge
	for o in m.obstacles.get_children(): o.queue_free()
	await process_frame
	m.drop_t = 0.0; m.dropped_through = false; m.py = 0.0; m.vy = 0.0
	m._spawn_obstacle("stall", 1)
	st = m.obstacles.get_child(m.obstacles.get_child_count() - 1)
	st.position.z = -4.3
	m._jump()
	for i in 20: await process_frame
	var on_roof: bool = m.floor_y > 1.0
	for i in 200:
		await process_frame
	print("was on roof=", on_roof, " later: py=", snapped(m.py, 0.01), " floor_y=", m.floor_y, " (expect 0 after running off)")
	print("roof fruit pickups exist: ", m.pickups.get_child_count() > 0)
	quit()
