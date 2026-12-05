extends SceneTree
var m: Node3D
func setup_train(n: int, z: float) -> void:
	m.spawn_acc = -100000.0
	for o in m.obstacles.get_children(): o.queue_free()
	for p in m.pickups.get_children(): p.queue_free()
	await process_frame
	m.mob.gap = 10.0; m.invuln = 0.0; m.py = 0.0; m.vy = 0.0; m.floor_y = 0.0
	m.selipar_left = 10.0
	for k in n:
		var st: Node3D = m.STALL_SCENE.instantiate()
		st.position = Vector3(0, 0, z - k * m.STALL_HALF_LEN * 2.0)
		m.obstacles.add_child(st)
	await process_frame
func _init() -> void:
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	for n in [1, 2, 3, 4]:
		await setup_train(n, -9.0)
		var first: Node3D = m.obstacles.get_child(0)
		var jumped := false
		var landed := false
		var fell_through := false
		var g0: float = m.mob.gap
		var slid := false
		for i in 400:
			await process_frame
			if not jumped and first.position.z > -5.6:
				m._jump(); jumped = true
			# like a player would: once above the roof, press down to drop onto it
			if jumped and not slid and m.py > 4.0 and m.vy < 0.0:
				m._slide(); slid = true
			if jumped and m.floor_y > 2.0 and absf(m.py - m.floor_y) < 0.02:
				landed = true
				break
		print("boots, train of ", n, ": landed on roof=", landed, " gap loss=", snapped(g0 - m.mob.gap, 0.1))
	quit()
