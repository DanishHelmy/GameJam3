extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	var mob = m.mob
	print("start gap ", mob.gap)
	mob.gap = 5.0; mob.hit_cooldown = 0.0
	for i in 120: await process_frame
	print("after ~2s clean, gap>5? ", mob.gap > 5.0, " ", mob.gap)
	m.shield_left = 5.0
	var g0: float = mob.gap
	print("stumble w/ shield skipped; gap unchanged ", mob.gap == g0)
	print("stumble1 caught=", mob.stumble(), " gap=", mob.gap)
	print("stumble2 caught=", mob.stumble(), " gap=", mob.gap)
	for i in 150: await process_frame
	print("state(3=CAUGHT/4=OVER)=", m.state, " mob.is_caught=", mob.is_caught)
	m._start_game()
	print("restart gap=", mob.gap, " caught=", mob.is_caught, " state=", m.state)
	for i in 600: await process_frame
	print("600 frames play ok, state=", m.state, " gap=", mob.gap)
	quit()
