extends SceneTree
func count(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += count(ch)
	return c
func measure(m: Node3D, label: String, f: Callable) -> void:
	var holder := Node3D.new()
	m.add_child(holder)
	var t0 := Time.get_ticks_usec()
	for i in 10:
		f.call(holder)
	var us := (Time.get_ticks_usec() - t0) / 10.0
	print("%-8s nodes/each=%4d  %6.2f ms" % [label, count(holder) / 10, us / 1000.0])
	holder.queue_free()
func _init() -> void:
	var m: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	measure(m, "house", func(h): m._build_house(h, Vector3.ZERO, 1.0))
	measure(m, "palm", func(h): m._build_palm(h, Vector3.ZERO))
	measure(m, "banana", func(h): m._build_banana(h, Vector3.ZERO))
	measure(m, "bush", func(h): m._build_bush(h, Vector3.ZERO))
	measure(m, "lamp", func(h): m._build_lamp(h, Vector3.ZERO))
	quit()
