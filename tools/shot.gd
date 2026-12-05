extends SceneTree
## Windowed screenshot helper:  godot --path . --script res://tools/shot.gd -- <scene> <out.png> [frames]
## scenes: menu | controls | play | stalls | tunnel
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "menu"
	var out: String = args[1] if args.size() > 1 else "shot.png"
	var frames: int = int(args[2]) if args.size() > 2 else 40
	# for 'intro' the 4th arg = simulated frames; fixed frame rate keeps the timing repeatable
	var wh := OS.get_environment("SHOT_SIZE").split("x")
	get_root().size = Vector2i(int(wh[0]), int(wh[1])) if wh.size() == 2 else Vector2i(1280, 720)
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	match what:
		"controls":
			m._show_controls(true)
		"pause":
			m._start_game()
			m.audio.stop_music()
			m.collected = 17; m.distance = 342.0; m.score = 560
			m._toggle_pause()
		"lose":
			m._start_game()
			m.audio.stop_music()
			m.collected = 23; m.distance = 512.0; m.score = 910; m.best = 790
			m._game_over()
		"stalls_near", "tunnel_near":
			m._start_game()
			m.audio.stop_music()
			m.spawn_acc = -100000.0
			for o in m.obstacles.get_children(): o.queue_free()
			for p in m.pickups.get_children(): p.queue_free()
			m.mob.gap = 10.0
			m.invuln = 99.0
			if what == "stalls_near":
				m._spawn_obstacle("stall", 0, 3)
				m._spawn_obstacle("stall", 2, 3)
				for o in m.obstacles.get_children(): o.position.z += 96.0
			else:
				m._spawn_obstacle("tunnel", 1)
				for o in m.obstacles.get_children(): o.position.z += 98.0
				for p in m.pickups.get_children(): p.position.z += 98.0
		"intro":
			m.audio.stop_music()
			m._play_intro()
			var upto := int(args[3]) if args.size() > 3 else 100
			for i in upto:
				await process_frame
		"sky", "sky_pigeon", "land":
			m._start_game()
			m.audio.stop_music()
			m.spawn_acc = -100000.0
			for o in m.obstacles.get_children(): o.queue_free()
			for p in m.pickups.get_children(): p.queue_free()
			m.mob.gap = 10.0
			m.kite_left = 14.0
			m.speed = 20.0
			for i in (200 if what != "land" else 250):
				m._step_game(1.0 / 60.0)
			var sky_fruit := 0
			for p in m.pickups.get_children():
				if p.has_meta("sky"): sky_fruit += 1
			print("sky fruit spawned: ", sky_fruit, " fly_y=", snapped(m.fly_y, 0.1), " kite_left=", snapped(m.kite_left, 0.1))
			if what == "sky_pigeon":
				var pg: Node3D = m._make_pigeon()
				pg.position = Vector3(-2.0, m.SKY_Y, -18.0)
				pg.set_meta("sky", true)
				m.obstacles.add_child(pg)
			if what == "land":
				m.kite_left = 0.0
				for i in 55:
					m._step_game(1.0 / 60.0)
		"play", "stalls", "tunnel":
			m._start_game()
			m.audio.stop_music()
			if what != "play":
				m.spawn_acc = -100000.0
				for o in m.obstacles.get_children(): o.queue_free()
				for p in m.pickups.get_children(): p.queue_free()
				m.mob.gap = 10.0
				if what == "stalls":
					m._spawn_obstacle("stall", 0, 3)
					m._spawn_obstacle("stall", 2, 2)
					m._spawn_obstacle("bamboo", 1)
					for o in m.obstacles.get_children(): o.position.z += 70.0
					m.selipar_left = 6.0
					m.magnet_left = 5.0
				else:
					m._spawn_obstacle("tunnel", 1)
					for o in m.obstacles.get_children(): o.position.z += 70.0
					m.kite_left = 8.0
	for i in frames:
		await process_frame
	if what == "tunnel":
		for o in m.obstacles.get_children():
			print("obstacle ", o.get_meta("kind", "?"), " z=", snapped(o.position.z, 0.1), " visible=", o.visible, " children=", o.get_child_count())
	print("state=", m.state, " start_panel=", m.start_panel.visible, " main_menu=", m.main_menu.visible, " vp=", m.get_viewport().get_visible_rect().size, " args=", args)
	var img := get_root().get_texture().get_image()
	img.save_png(out)
	print("saved ", out, " ", img.get_size())
	quit()
