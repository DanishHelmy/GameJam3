extends SceneTree
func _init() -> void:
	for f in ["main", "pursuit_mob", "characters", "audio", "pasar_stall", "props", "ui_icon", "scenery", "intro"]:
		var s = load("res://scripts/%s.gd" % f)
		print(f, ": ", "OK" if s != null and s.can_instantiate() or f == "characters" and s != null else "FAILED")
	quit()
