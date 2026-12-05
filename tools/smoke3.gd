extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	print("mob pursuers: ", m.mob.pursuers.size(), " -> ", m.mob.pursuers.map(func(p): return p.name))
	m._on_play()
	print("state after Play (1=CUTSCENE): ", m.state)
	var seen := {}
	for i in 1100:
		await process_frame
		if m.cutscene:
			for k in m.cutscene.stolen:
				seen[k] = true
		if m.state != 1:
			break
	print("steals seen: ", seen.keys())
	print("state after cutscene (2=PLAYING): ", m.state, " cutscene freed: ", m.cutscene == null)
	for i in 300: await process_frame
	print("gameplay ok, state=", m.state, " gap=", snapped(m.mob.gap, 0.1))
	# skip path
	m._start_game(); m.state = 0; m.seen_intro = false
	m._on_play()
	for i in 10: await process_frame
	m.cutscene._finish()
	for i in 5: await process_frame
	print("after skip state=", m.state)
	quit()
