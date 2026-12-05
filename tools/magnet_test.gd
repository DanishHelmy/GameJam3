extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	m.spawn_acc = -100000.0
	for o in m.obstacles.get_children(): o.queue_free()
	for p in m.pickups.get_children(): p.queue_free()
	await process_frame
	m.mob.gap = 10.0
	# a fruit one lane to the side and 20 m ahead, magnet on, player stays in the centre lane
	m._spawn_pickup("durian", -3.0, -20.0)
	m._spawn_pickup("durian", 3.0, -30.0)
	var s0: int = m.score
	m.magnet_left = 8.0
	var first_y := 0.0
	for i in 150:
		await process_frame
		if i == 20 and m.pickups.get_child_count() > 0:
			first_y = (m.pickups.get_child(0) as Node3D).position.y
	print("magnet on: score gained=", m.score - s0, " (expect 50) pickups left=", m.pickups.get_child_count())
	print("y of first pickup mid-pull=", snapped(first_y, 0.01))
	quit()
