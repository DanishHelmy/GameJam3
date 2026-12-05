extends SceneTree
var m: Node3D
func _init() -> void:
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	m.spawn_acc = -100000.0
	# ---- A) pickup placement rules over many generated rows
	var bad_roof := 0; var bad_tunnel := 0; var sky_without_kite := 0; var rows := 0
	var blocked_both := 0; var impassable := 0
	for n in 300:
		for o in m.obstacles.get_children(): o.free()
		for p in m.pickups.get_children(): p.free()
		m.kite_left = 0.0; m.fly_y = 0.0
		m._spawn_row()
		rows += 1
		var lanes_blocked := {}
		for o in m.obstacles.get_children():
			var k := String(o.get_meta("kind", ""))
			if k in ["stall", "ramp", "tunnel"]:
				lanes_blocked[int(round(o.position.x / 3.0)) + 1] = true
		# a lane is passable if it holds no stall/ramp/tunnel train
		if lanes_blocked.size() >= 3: impassable += 1
		if lanes_blocked.size() >= 2: blocked_both += 1
		var has_wau := false; var has_boots := false; var has_ramp := false
		for p in m.pickups.get_children():
			var k := String(p.get_meta("kind"))
			if k == "wau": has_wau = true
			if k == "selipar": has_boots = true
		for o in m.obstacles.get_children():
			if String(o.get_meta("kind", "")) == "ramp": has_ramp = true
		var roof_fruit := false; var tunnel_fruit := false
		for p in m.pickups.get_children():
			var y: float = (p as Node3D).position.y
			if y > m.STALL_TOP and y < m.TUNNEL_H: roof_fruit = true
			if y > m.TUNNEL_H: tunnel_fruit = true
			if y > m.TUNNEL_H + 2.0 and not p.has_meta("train"): sky_without_kite += 1
		if roof_fruit and not (has_ramp or has_boots): bad_roof += 1
		if tunnel_fruit and not has_wau: bad_tunnel += 1
	print("A) rows=", rows, " roof fruit w/o ramp or boots=", bad_roof, " tunnel fruit w/o wau=", bad_tunnel, " loose sky fruit=", sky_without_kite)
	print("   two lanes blocked in ", blocked_both, " rows; all three blocked in ", impassable, " rows (must be 0)")
	# ---- B) mob ignores obstacles
	for o in m.obstacles.get_children(): o.free()
	for p in m.pickups.get_children(): p.free()
	m.mob.gap = 10.0
	m._spawn_obstacle("chicken", 1)
	m.obstacles.get_child(0).position.z = 6.0
	for i in 60: await process_frame
	var reacted := false
	for pr in m.mob.pursuers:
		if pr.hop_t > 0.0 or pr.trip_t > 0.0: reacted = true
	print("B) mob hopped/tripped on obstacles: ", reacted, " (expect false)")
	# ---- C) pause and lose
	m._start_game()
	m.collected = 9; m.distance = 123.0
	m._toggle_pause()
	print("C) paused state=", m.state, " panel=", m.pause_panel.visible, " text=", m.lbl_pause.text.replace("\n", " | "))
	var d0: float = m.distance
	for i in 30: await process_frame
	print("   distance frozen while paused: ", m.distance == d0)
	m._toggle_pause()
	print("   resumed state=", m.state, " (expect 1)")
	m.score = 500; m.distance = 200.0; m.collected = 12
	m._game_over()
	print("   lose: best=", m.best, " session best=", m.session_best, " new-best banner=", m.lbl_new_best.visible)
	m._start_game(); m.score = 100; m.distance = 50.0
	m._game_over()
	print("   second run lower: banner=", m.lbl_new_best.visible, " (expect false) pb=", m.best, " session=", m.session_best)
	# ---- D) bottom bars
	m._start_game(); m.kite_left = 9.0; m.selipar_left = 3.0
	m._update_hud()
	print("D) bars: wau text='", m.power_rows["wau"]["label"].text, "' boots text='", m.power_rows["selipar"]["label"].text, "' parent bottom anchored=", m.power_box.get_parent().anchor_top == 1.0)
	# ---- E) slide pose
	m._start_game(); m.spawn_acc = -100000.0
	m._slide()
	for i in 12: await process_frame
	print("E) slide: rig.rotation.x=", snapped(m.rig.rotation.x, 0.01), " (expect ~1.2)")
	quit()
