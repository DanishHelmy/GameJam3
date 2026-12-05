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
	var tmp := Node3D.new(); m.add_child(tmp)
	m._build_palm(tmp, Vector3.ZERO)
	var palm: Node3D = tmp.get_child(0)
	var holder := Node3D.new(); m.add_child(holder)
	var t0 := Time.get_ticks_usec()
	for i in 100:
		var d: Node3D = palm.duplicate()
		d.position = Vector3(i, 0, 0)
		holder.add_child(d)
	print("100 duplicated palms: ", snapped((Time.get_ticks_usec() - t0) / 1000.0, 0.1), " ms, nodes ", count(holder))
	quit()
