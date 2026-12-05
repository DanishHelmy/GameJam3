extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	print("menu: start visible=", m.start_panel.visible, " main_menu=", m.main_menu.visible, " controls=", m.controls_menu.visible, " state=", m.state)
	m._show_controls(true)
	print("controls shown: ", m.controls_menu.visible, " main hidden: ", not m.main_menu.visible)
	m._show_controls(false)
	m._start_game()
	print("music playing: ", m.audio.music_player.playing, " stream len(s)=", snapped(m.audio.music_player.stream.get_length(), 0.1))
	m.spawn_acc = -100000.0
	for o in m.obstacles.get_children(): o.queue_free()
	for p in m.pickups.get_children(): p.queue_free()
	await process_frame
	m.mob.gap = 10.0
	# MAGNET at roof height + sky height while Farhan stays on the ground
	m._spawn_pickup("durian", -3.0, -20.0); (m.pickups.get_child(0) as Node3D).set_meta("base_y", 2.3); (m.pickups.get_child(0) as Node3D).position.y = 2.3
	m._spawn_pickup("durian", 3.0, -24.0); (m.pickups.get_child(1) as Node3D).set_meta("base_y", 5.8); (m.pickups.get_child(1) as Node3D).position.y = 5.8
	m._spawn_pickup("durian", 0.0, -28.0)
	var s0: int = m.score
	m.magnet_left = 8.0
	for i in 200: await process_frame
	print("magnet roof+sky+ground fruit: gained=", m.score - s0, " (expect 75) left=", m.pickups.get_child_count())
	# TRAIN of stalls
	for o in m.obstacles.get_children(): o.queue_free()
	for p in m.pickups.get_children(): p.queue_free()
	await process_frame
	var ext: float = m._spawn_obstacle("stall", 1, 3)
	print("train: stalls=", m.obstacles.get_child_count(), " extent=", ext, " roof fruit=", m.pickups.get_child_count())
	# BAMBOO: slide passes, standing hits
	for o in m.obstacles.get_children(): o.queue_free()
	await process_frame
	m.mob.gap = 10.0; m.invuln = 0.0
	m._spawn_obstacle("bamboo", 1)
	var b: Node3D = m.obstacles.get_child(0)
	b.position.z = -6.0
	var slid := false
	var g0: float = m.mob.gap
	for i in 120:
		await process_frame
		if not slid and b.position.z > -2.5:
			m._slide(); slid = true
	print("bamboo slid under: gap ", snapped(g0, 0.1), " -> ", snapped(m.mob.gap, 0.1), " (expect unchanged)")
	for o in m.obstacles.get_children(): o.queue_free()
	await process_frame
	m.mob.gap = 10.0; m.invuln = 0.0; m.slide_t = 0.0
	m._spawn_obstacle("bamboo", 1)
	b = m.obstacles.get_child(0); b.position.z = -6.0
	for i in 120: await process_frame
	print("bamboo standing hit: gap -> ", snapped(m.mob.gap, 0.1), " (expect <= 6.5)")
	# CHICKEN moves sideways and can be jumped
	for o in m.obstacles.get_children(): o.queue_free()
	await process_frame
	m.mob.gap = 10.0; m.invuln = 0.0
	m._spawn_obstacle("chicken", 1)
	var c: Node3D = m.obstacles.get_child(0)
	c.position.z = -14.0
	var x0 := c.position.x
	for i in 40: await process_frame
	print("chicken moved sideways: ", absf(c.position.x - x0) > 0.5)
	var jumped := false
	g0 = m.mob.gap
	for i in 200:
		await process_frame
		if not jumped and c.position.z > -3.6:
			m._jump(); jumped = true
	print("chicken jumped: gap ", snapped(g0, 0.1), " -> ", snapped(m.mob.gap, 0.1), " (expect unchanged or recovered)")
	# SAMPAN ride + WAU
	m._collect("sampan")
	for i in 5: await process_frame
	print("sampan riding: visible=", m.shield_node.visible, " left=", snapped(m.shield_left, 0.1))
	m._collect("wau")
	for i in 60: await process_frame
	print("wau: visible=", m.kite_node.visible, " fly_y=", snapped(m.fly_y, 0.1), " sky fruit=", m.pickups.get_child_count())
	print("rows visible: ", m.power_rows.keys().filter(func(k): return m.power_rows[k]["row"].visible))
	quit()
