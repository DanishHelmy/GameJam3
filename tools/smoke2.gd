extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	for k in ["durian","mangosteen","magnet","wau","selipar","ketupat"]:
		var n: Node3D = m._make_pickup(k)
		print(k, " model children=", n.get_child_count())
	m._collect("ketupat"); var s0: int = m.score; m._collect("durian")
	print("ketupat x2 durian gives ", m.score - s0, " (expect 50)")
	m._collect("selipar"); m._jump()
	print("selipar jump vy=", m.vy, " (expect ~18.7)")
	m.vy = 0.0; m.py = 0.0
	m._collect("wau")
	for i in 90: await process_frame
	print("kite fly_y=", snapped(m.fly_y, 0.1), " kite visible=", m.kite_node.visible, " state=", m.state)
	var b := 0
	for seg in m.segments:
		for c in seg.get_children():
			if c is MeshInstance3D and (c.mesh is BoxMesh) and (c.mesh as BoxMesh).size.x == 120.0: b += 1
	print("river meshes in segments=", b)
	for i in 900: await process_frame
	print("ran 900 frames ok, state=", m.state, " score=", m.score, " kite_left=", snapped(m.kite_left,0.1))
	quit()
