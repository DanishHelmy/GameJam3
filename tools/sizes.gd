extends SceneTree
func _init() -> void:
	for dir in ["Character Sheet", "Pickable Items", "Powerups"]:
		for f in DirAccess.get_files_at("res://" + dir):
			if f.ends_with(".import"):
				continue
			var img := Image.load_from_file(ProjectSettings.globalize_path("res://%s/%s" % [dir, f]))
			print(dir, "/", f, " ", img.get_size() if img else "LOAD FAILED")
	quit()
