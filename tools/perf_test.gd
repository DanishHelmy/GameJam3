extends SceneTree
func count(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += count(ch)
	return c
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	var seg: Node3D = m.segments[0]
	var nodes := count(seg)
	var t0 := Time.get_ticks_usec()
	for i in 5:
		m._build_segment(seg)
	var ms := (Time.get_ticks_usec() - t0) / 5000.0
	print("nodes per segment: ", nodes, "  x", m.SEG_COUNT, " segments = ", nodes * m.SEG_COUNT)
	print("rebuild time per segment: ", snapped(ms, 0.1), " ms")
	quit()
