extends SceneTree
## Cuts individual poses / items out of the art sheets and removes the grey
## background. Run:  godot --headless --path . --script res://tools/make_sprites.gd
## Output: res://assets/sprites/<name>.png  (+ a contact sheet in %TEMP%)

const OUT := "res://assets/sprites/"
const CH := "Character Sheet/"
const IT := "Pickable Items/"
const PU := "Powerups/"

# [name, source file, crop rect (rough, with margin), flip horizontally]
var JOBS := [
	# ---- Farhan (768 x 1376)
	["farhan_back", CH + "Farhan.webp", Rect2i(8, 1062, 258, 278), false],
	["farhan_walk", CH + "Farhan.webp", Rect2i(522, 1062, 243, 278), false],
	["farhan_front", CH + "Farhan.webp", Rect2i(555, 368, 205, 327), false],
	["farhan_side", CH + "Farhan.webp", Rect2i(268, 728, 250, 305), false],
	["farhan_threeq", CH + "Farhan.webp", Rect2i(522, 728, 243, 305), false],
	# ---- Bang Man (768 x 1376)
	["bang_man_back", CH + "Bang Man.webp", Rect2i(5, 1066, 262, 270), false],
	["bang_man_walk", CH + "Bang Man.webp", Rect2i(522, 1066, 244, 270), false],
	["bang_man_front", CH + "Bang Man.webp", Rect2i(522, 398, 244, 300), false],
	["bang_man_side", CH + "Bang Man.webp", Rect2i(270, 745, 245, 290), false],
	# ---- Kak Rozi (941 x 1671)
	["kak_rozi_back", CH + "Kak Rozi.png", Rect2i(517, 1070, 175, 590), false],
	["kak_rozi_walk", CH + "Kak Rozi.png", Rect2i(697, 1070, 241, 590), false],
	["kak_rozi_front", CH + "Kak Rozi.png", Rect2i(702, 612, 236, 450), false],
	["kak_rozi_side", CH + "Kak Rozi.png", Rect2i(172, 1070, 152, 590), false],
	# ---- Muthu (941 x 1672)
	["muthu_back", CH + "Muthu.png", Rect2i(562, 1042, 168, 622), false],
	["muthu_walk", CH + "Muthu.png", Rect2i(737, 1042, 201, 622), false],
	["muthu_front", CH + "Muthu.png", Rect2i(706, 572, 232, 458), false],
	["muthu_side", CH + "Muthu.png", Rect2i(177, 1042, 163, 622), false],
	# ---- Uncle Lim (941 x 1672)
	["uncle_lim_back", CH + "Uncle Lim.png", Rect2i(547, 1068, 163, 595), false],
	["uncle_lim_walk", CH + "Uncle Lim.png", Rect2i(717, 1068, 221, 595), false],
	["uncle_lim_front", CH + "Uncle Lim.png", Rect2i(716, 610, 222, 448), false],
	["uncle_lim_side", CH + "Uncle Lim.png", Rect2i(179, 1068, 161, 595), false],
	# ---- Sapi (941 x 1672); the side shots face left, so flip them
	["sapi_back", CH + "Sapi.png", Rect2i(292, 602, 198, 364), false],
	["sapi_front", CH + "Sapi.png", Rect2i(7, 602, 278, 364), false],
	["sapi_side", CH + "Sapi.png", Rect2i(497, 602, 440, 364), true],
	["sapi_walk", CH + "Sapi.png", Rect2i(7, 1307, 326, 362), true],
	# ---- Pickable items (1536 x 1024)
	["item_durian", IT + "Durian.png", Rect2i(955, 10, 290, 330), false],
	["item_mooncake", IT + "Mooncakes.png", Rect2i(922, 328, 296, 285), false],
	["item_curry", IT + "Curry.png", Rect2i(38, 36, 848, 572), false],
	["item_kek_lapis", IT + "Kek Lapis.png", Rect2i(28, 8, 1062, 515), false],
	# ---- Power-ups
	["pu_magnet", PU + "Magnet.png", Rect2i(28, 8, 752, 610), false],
	["pu_sampan", PU + "Sampan.png", Rect2i(78, 24, 1330, 418), false],
	["pu_wau", PU + "Wau.png", Rect2i(18, 8, 785, 662), false],
	["pu_boots", PU + "Boots.png", Rect2i(28, 36, 718, 708), false],
]

var cache: Dictionary = {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var results: Array = []
	for j in JOBS:
		var img := _cut(String(j[1]), j[2], bool(j[3]))
		if img == null:
			printerr("FAILED: ", j[0])
			continue
		img.save_png(ProjectSettings.globalize_path(OUT + String(j[0]) + ".png"))
		results.append([j[0], img])
		print("%-18s %dx%d" % [j[0], img.get_width(), img.get_height()])
	_contact_sheet(results)
	quit()


func _src(path: String) -> Image:
	if not cache.has(path):
		cache[path] = Image.load_from_file(ProjectSettings.globalize_path("res://" + path))
	return cache[path]


## Background = low-saturation grey/white that is not dark (outlines are black).
func _is_bg(c: Color) -> bool:
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	var sat := 0.0 if mx <= 0.0 else (mx - mn) / mx
	return sat < 0.2 and mx > 0.28


func _cut(path: String, rect: Rect2i, flip: bool) -> Image:
	var src := _src(path)
	if src == null:
		return null
	var r := rect.intersection(Rect2i(Vector2i.ZERO, src.get_size()))
	var img := src.get_region(r)
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var bg := PackedByteArray()
	bg.resize(w * h)
	var stack := PackedInt32Array()
	for x in w:
		_seed(img, bg, stack, w, x, 0)
		_seed(img, bg, stack, w, x, h - 1)
	for y in h:
		_seed(img, bg, stack, w, 0, y)
		_seed(img, bg, stack, w, w - 1, y)
	while stack.size() > 0:
		var i: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var x := i % w
		var y := i / w
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var ni := ny * w + nx
			if bg[ni] == 0 and _is_bg(img.get_pixel(nx, ny)):
				bg[ni] = 1
				stack.append(ni)
	for i in w * h:
		if bg[i] == 1:
			img.set_pixel(i % w, i / w, Color(0, 0, 0, 0))
	_keep_largest(img, w, h)
	_defringe(img, w, h)
	var used := img.get_used_rect()
	if used.size.x < 4 or used.size.y < 4:
		return null
	var out := Image.create(used.size.x + 4, used.size.y + 4, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, used, Vector2i(2, 2))
	if flip:
		out.flip_x()
	return out


func _seed(img: Image, bg: PackedByteArray, stack: PackedInt32Array, w: int, x: int, y: int) -> void:
	var i := y * w + x
	if bg[i] == 0 and _is_bg(img.get_pixel(x, y)):
		bg[i] = 1
		stack.append(i)


## Drops stray blobs (labels, neighbouring panel edges): keep only the largest piece.
func _keep_largest(img: Image, w: int, h: int) -> void:
	var label := PackedInt32Array()
	label.resize(w * h)
	var sizes: Array[int] = [0]
	var next := 1
	for start in w * h:
		if label[start] != 0 or img.get_pixel(start % w, start / w).a < 0.5:
			continue
		var stack := PackedInt32Array([start])
		label[start] = next
		var count := 0
		while stack.size() > 0:
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			count += 1
			var x := i % w
			var y := i / w
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx: int = x + dx
					var ny: int = y + dy
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					var ni := ny * w + nx
					if label[ni] == 0 and img.get_pixel(nx, ny).a >= 0.5:
						label[ni] = next
						stack.append(ni)
		sizes.append(count)
		next += 1
	var best := 1
	for k in range(1, sizes.size()):
		if sizes[k] > sizes[best]:
			best = k
	for i in w * h:
		if label[i] != best:
			img.set_pixel(i % w, i / w, Color(0, 0, 0, 0))


## Removes the light-grey halo left on the outer edge of the outline.
func _defringe(img: Image, w: int, h: int) -> void:
	var kill: Array[int] = []
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.5 or not _is_bg(c):
				continue
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h or img.get_pixel(nx, ny).a < 0.5:
					edge = true
					break
			if edge:
				kill.append(y * w + x)
	for i in kill:
		img.set_pixel(i % w, i / w, Color(0, 0, 0, 0))


func _contact_sheet(results: Array) -> void:
	var cell := Vector2i(190, 260)
	var cols := 8
	var rows := ceili(float(results.size()) / cols)
	var sheet := Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.35, 0.28))     # green: any grey fringe stands out
	for n in results.size():
		var img: Image = (results[n][1] as Image).duplicate()
		var s := minf(float(cell.x - 10) / img.get_width(), float(cell.y - 10) / img.get_height())
		img.resize(maxi(1, int(img.get_width() * s)), maxi(1, int(img.get_height() * s)), Image.INTERPOLATE_BILINEAR)
		var ox := (n % cols) * cell.x + (cell.x - img.get_width()) / 2
		var oy := (n / cols) * cell.y + (cell.y - img.get_height()) / 2
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(ox, oy))
	var tmp := OS.get_environment("TEMP")
	if tmp == "":
		tmp = "."
	var p := tmp + "/sprites_contact.png"
	sheet.save_png(p)
	print("contact sheet: ", p)
