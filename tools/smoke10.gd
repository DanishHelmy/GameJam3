extends SceneTree
var m: Node3D
func swipe(from: Vector2, to: Vector2, idx: int = 0) -> void:
	# goes through the real Input pipeline, like a finger would
	var d := InputEventScreenTouch.new(); d.index = idx; d.position = from; d.pressed = true
	Input.parse_input_event(d)
	await process_frame
	var dr := InputEventScreenDrag.new(); dr.index = idx; dr.position = to; dr.relative = to - from
	Input.parse_input_event(dr)
	await process_frame
	var u := InputEventScreenTouch.new(); u.index = idx; u.position = to; u.pressed = false
	Input.parse_input_event(u)
	await process_frame
func _init() -> void:
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	m._start_game()
	m.spawn_acc = -100000.0
	await process_frame
	await swipe(Vector2(600, 300), Vector2(500, 300))
	print("swipe left : lane=", m.lane, " (expect 0)")
	await swipe(Vector2(500, 300), Vector2(620, 300))
	await swipe(Vector2(500, 300), Vector2(620, 300))
	print("swipe right x2: lane=", m.lane, " (expect 2)")
	await swipe(Vector2(600, 300), Vector2(600, 200))
	print("swipe up   : vy=", snapped(m.vy, 0.1), " (expect >0 = jumped)")
	for i in 80: await process_frame
	await swipe(Vector2(600, 200), Vector2(600, 310))
	print("swipe down : slide_t=", snapped(m.slide_t, 0.01), " (expect >0)")
	for i in 80: await process_frame
	# quick tap = jump
	var d := InputEventScreenTouch.new(); d.index = 0; d.position = Vector2(600, 300); d.pressed = true
	Input.parse_input_event(d)
	await process_frame
	var u := InputEventScreenTouch.new(); u.index = 0; u.position = Vector2(600, 300); u.pressed = false
	Input.parse_input_event(u)
	await process_frame
	print("quick tap  : vy=", snapped(m.vy, 0.1), " (expect >0 = jumped)")
	for i in 80: await process_frame
	# hold while on the kite = jetpack thrust; release = stop
	m._collect("wau")
	var h := InputEventScreenTouch.new(); h.index = 1; h.position = Vector2(600, 300); h.pressed = true
	Input.parse_input_event(h)
	await process_frame
	print("finger down on kite: jet_hold=", m.jet_hold, " (expect true)")
	var r := InputEventScreenTouch.new(); r.index = 1; r.position = Vector2(600, 300); r.pressed = false
	Input.parse_input_event(r)
	await process_frame
	print("finger up        : jet_hold=", m.jet_hold, " (expect false)")
	# double tap no longer calls a sampan
	m.kite_left = 0.0; m.fly_y = 0.0; m.power = m.POWER_MAX
	for k in 2:
		var a := InputEventScreenTouch.new(); a.index = 0; a.position = Vector2(600, 300); a.pressed = true
		Input.parse_input_event(a); await process_frame
		var b := InputEventScreenTouch.new(); b.index = 0; b.position = Vector2(600, 300); b.pressed = false
		Input.parse_input_event(b); await process_frame
	print("double tap : shield_left=", m.shield_left, " (expect 0)")
	# portrait guard
	var vs: Vector2 = m.get_viewport().get_visible_rect().size
	print("viewport ", vs, " portrait hint hidden: ", not m.rotate_hint.visible)
	quit()
