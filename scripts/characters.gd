extends RefCounted
## Procedural 3D versions of the characters on the "Character Sheet" folder.
## Every builder fills a `rig` Node3D (facing -Z, feet at y=0) and returns a
## Dictionary of the pivots used for animation:
##   leg_l, leg_r, arm_l, arm_r, head   (humanoids)
##   leg_fl, leg_fr, leg_bl, leg_br, head, tail   (Sapi)

static var _mats: Dictionary = {}
static var _texs: Dictionary = {}


# --------------------------------------------------------------------------
# Small helpers
# --------------------------------------------------------------------------
static func mat(c: Color, glow: bool = false) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(true), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.6
	_mats[key] = m
	return m


static func tex_mat(t: Texture2D, key: String, uv: Vector3 = Vector3(1, 1, 1), nearest: bool = true) -> StandardMaterial3D:
	var k := "tex_" + key
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.roughness = 0.9
	m.uv1_scale = uv
	if nearest:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mats[k] = m
	return m


static func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func cyl(rt: float, rb: float, h: float, seg: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func sph(r: float, seg: int = 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = maxi(seg / 2, 3)
	return m


static func mk(mesh: Mesh, c: Color, parent: Node, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func pivot(parent: Node, pos: Vector3, pname: String = "") -> Node3D:
	var n := Node3D.new()
	if pname != "":
		n.name = pname
	n.position = pos
	parent.add_child(n)
	return n


# --------------------------------------------------------------------------
# Procedural textures
# --------------------------------------------------------------------------
static func checker_tex(key: String, a: Color, b: Color, c: Color) -> ImageTexture:
	if _texs.has(key):
		return _texs[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for x in 16:
		for y in 16:
			var col := a
			var xs := x % 8 < 4
			var ys := y % 8 < 4
			if xs and ys:
				col = c
			elif xs or ys:
				col = b
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_texs[key] = t
	return t


static func blotch_tex(key: String, palette: Array, cell: int, seed_v: int) -> ImageTexture:
	if _texs.has(key):
		return _texs[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var cells := n / cell
	var grid: Array = []
	for i in cells * cells:
		grid.append(palette[rng.randi() % palette.size()])
	for x in n:
		for y in n:
			var gx := (x / cell) % cells
			var gy := (y / cell) % cells
			var col: Color = grid[gy * cells + gx]
			col = col.darkened(rng.randf() * 0.08)
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_texs[key] = t
	return t


static func cow_tex() -> ImageTexture:
	if _texs.has("cow"):
		return _texs["cow"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var w := 64
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var spots: Array[Vector3] = []
	for i in 9:
		spots.append(Vector3(rng.randf() * w, rng.randf() * h, rng.randf_range(5.0, 9.0)))
	for x in w:
		for y in h:
			var col := Color(0.97, 0.88, 0.78)
			for s in spots:
				var dx: float = minf(absf(x - s.x), w - absf(x - s.x))
				if Vector2(dx, y - s.y).length() < s.z:
					col = Color(0.72, 0.36, 0.2)
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_texs["cow"] = t
	return t


# --------------------------------------------------------------------------
# Shared humanoid body
# --------------------------------------------------------------------------
## Options: skin, top, arm (sleeve colour, default top), legs (colour, default skin),
## top_w, top_d, leg_w, arm_w, shoe, sleeve_len (0..1, 1 = long sleeve)
static func humanoid(rig: Node3D, o: Dictionary) -> Dictionary:
	var skin: Color = o.get("skin", Color(0.75, 0.52, 0.36))
	var top: Color = o.get("top", Color.WHITE)
	var arm_c: Color = o.get("arm", top)
	var leg_c: Color = o.get("legs", skin)
	var tw: float = o.get("top_w", 0.62)
	var td: float = o.get("top_d", 0.36)
	var lw: float = o.get("leg_w", 0.2)
	var aw: float = o.get("arm_w", 0.16)
	var shoe: Color = o.get("shoe", Color(0.15, 0.2, 0.5))
	var sleeve: float = o.get("sleeve_len", 1.0)
	var shoulder_x := tw * 0.5 + aw * 0.5 + 0.02

	var leg_l := pivot(rig, Vector3(-0.18 * (lw / 0.2), 0.75, 0), "LegL")
	var leg_r := pivot(rig, Vector3(0.18 * (lw / 0.2), 0.75, 0), "LegR")
	for leg in [leg_l, leg_r]:
		mk(box(lw, 0.75, lw + 0.02), leg_c, leg, Vector3(0, -0.375, 0))
		mk(box(lw + 0.02, 0.06, lw + 0.2), shoe, leg, Vector3(0, -0.74, -0.06))   # sandal

	mk(box(tw, 0.66, td), top, rig, Vector3(0, 1.43, 0))

	var arm_l := pivot(rig, Vector3(-shoulder_x, 1.7, 0), "ArmL")
	var arm_r := pivot(rig, Vector3(shoulder_x, 1.7, 0), "ArmR")
	for arm in [arm_l, arm_r]:
		mk(box(aw, 0.62 * sleeve, aw), arm_c, arm, Vector3(0, -0.31 * sleeve, 0))
		if sleeve < 1.0:
			mk(box(aw * 0.92, 0.62 * (1.0 - sleeve), aw * 0.92), skin, arm, Vector3(0, -0.62 * sleeve - 0.31 * (1.0 - sleeve), 0))
		mk(box(aw * 0.9, 0.14, aw * 0.9), skin, arm, Vector3(0, -0.68, 0))

	var head := pivot(rig, Vector3(0, 2.02, 0), "Head")
	mk(sph(0.28), skin, head)
	return {"leg_l": leg_l, "leg_r": leg_r, "arm_l": arm_l, "arm_r": arm_r, "head": head}


static func face(head: Node3D, angry: bool, mouth_open: bool = false, teeth: bool = false) -> void:
	for x in [-0.1, 0.1]:
		mk(sph(0.05, 6), Color.WHITE, head, Vector3(x, 0.03, -0.24))
		mk(sph(0.03, 6), Color(0.05, 0.03, 0.02), head, Vector3(x, 0.03, -0.285))
		var brow := mk(box(0.15, 0.04, 0.04), Color(0.08, 0.05, 0.03), head,
			Vector3(x, 0.12 if angry else 0.14, -0.26), Vector3(0, 0, (-22 if x < 0 else 22) if angry else 0))
		brow.name = "Brow"
	mk(box(0.06, 0.07, 0.07), Color(0.62, 0.4, 0.28), head, Vector3(0, -0.04, -0.29))   # nose
	if mouth_open:
		mk(box(0.15, 0.1, 0.04), Color(0.35, 0.05, 0.05), head, Vector3(0, -0.15, -0.26))
		if teeth:
			mk(box(0.13, 0.025, 0.04), Color.WHITE, head, Vector3(0, -0.11, -0.275))
	else:
		mk(box(0.12, 0.025, 0.03), Color(0.3, 0.1, 0.08), head, Vector3(0, -0.15, -0.26))


# --------------------------------------------------------------------------
# Farhan (12): navy songkok, teal baju melayu, checkered pelikat, rattan sling bag
# --------------------------------------------------------------------------
static func build_farhan(rig: Node3D) -> Dictionary:
	var skin := Color(0.78, 0.55, 0.38)
	var d := humanoid(rig, {"skin": skin, "top": Color(0.25, 0.5, 0.5), "legs": Color(0.1, 0.1, 0.12),
		"shoe": Color(0.2, 0.25, 0.6), "sleeve_len": 0.75})
	var sarong := mk(cyl(0.38, 0.46, 0.62, 14), Color.WHITE, rig, Vector3(0, 0.72, 0))
	sarong.material_override = tex_mat(checker_tex("farhan", Color(0.55, 0.12, 0.15),
		Color(0.35, 0.08, 0.1), Color(0.12, 0.05, 0.08)), "farhan", Vector3(3, 1, 1))
	var head: Node3D = d["head"]
	face(head, false)
	# smile
	mk(box(0.14, 0.03, 0.03), Color(0.3, 0.1, 0.08), head, Vector3(0.02, -0.14, -0.265), Vector3(0, 0, 8))
	# messy black hair + navy songkok
	mk(sph(0.29, 10), Color(0.06, 0.05, 0.05), head, Vector3(0, 0.07, 0.04))
	mk(cyl(0.25, 0.28, 0.27, 14), Color(0.1, 0.12, 0.3), head, Vector3(0, 0.3, 0))
	for x in [-0.27, 0.27]:
		mk(box(0.08, 0.14, 0.1), Color(0.06, 0.05, 0.05), head, Vector3(x, 0.02, 0.0))
	# rattan sling bag across the chest
	var bag := pivot(rig, Vector3(0.42, 1.0, 0.0), "Bag")
	mk(box(0.1, 0.9, 0.04), Color(0.7, 0.55, 0.3), rig, Vector3(0.0, 1.5, -0.2), Vector3(0, 0, -35))
	var bag_body := mk(box(0.34, 0.3, 0.2), Color(0.76, 0.6, 0.32), bag)
	bag_body.name = "BagBody"
	mk(box(0.36, 0.05, 0.22), Color(0.55, 0.4, 0.2), bag, Vector3(0, 0.12, 0))
	d["bag"] = bag
	# yellow rubber boots: built onto each leg, shown only while the boots power-up is active
	var boots: Array = []
	for leg_name in ["leg_l", "leg_r"]:
		var leg: Node3D = d[leg_name]
		var bt := Node3D.new()
		bt.name = "Boots"
		bt.visible = false
		leg.add_child(bt)
		mk(box(0.27, 0.46, 0.27), Color(0.98, 0.82, 0.12), bt, Vector3(0, -0.5, 0.0))              # shaft up the shin
		mk(box(0.31, 0.07, 0.31), Color(0.88, 0.7, 0.08), bt, Vector3(0, -0.27, 0.0))              # folded rim
		mk(box(0.27, 0.16, 0.48), Color(0.98, 0.82, 0.12), bt, Vector3(0, -0.66, -0.1))            # toe box
		mk(box(0.3, 0.07, 0.52), Color(0.25, 0.16, 0.1), bt, Vector3(0, -0.76, -0.1))              # dark sole
		boots.append(bt)
	d["boots"] = boots
	return d


# --------------------------------------------------------------------------
# Bang Man: furious fruit-stall man, white songkok, rolled sleeves, plaid sarong
# --------------------------------------------------------------------------
static func build_bang_man(rig: Node3D) -> Dictionary:
	var skin := Color(0.72, 0.5, 0.36)
	var d := humanoid(rig, {"skin": skin, "top": Color(0.62, 0.6, 0.47), "legs": Color(0.12, 0.14, 0.14),
		"shoe": Color(0.15, 0.2, 0.5), "sleeve_len": 0.55, "top_w": 0.66, "top_d": 0.4})
	var sarong := mk(cyl(0.4, 0.5, 0.86, 14), Color.WHITE, rig, Vector3(0, 0.88, 0))
	sarong.material_override = tex_mat(checker_tex("bangman", Color(0.28, 0.3, 0.28),
		Color(0.4, 0.42, 0.4), Color(0.18, 0.2, 0.2)), "bangman", Vector3(3, 1, 1))
	mk(box(0.14, 0.12, 0.04), Color(0.52, 0.5, 0.38), rig, Vector3(0.14, 1.6, -0.21))     # shirt pocket
	var head: Node3D = d["head"]
	head.get_child(0).material_override = mat(Color(0.82, 0.33, 0.27))                    # red with rage
	face(head, true, true, true)
	mk(sph(0.285, 10), Color(0.12, 0.1, 0.09), head, Vector3(0, 0.05, 0.05))
	mk(cyl(0.25, 0.27, 0.24, 14), Color(0.96, 0.96, 0.94), head, Vector3(0, 0.28, 0))     # white songkok
	for x in [-0.28, 0.28]:
		mk(sph(0.06, 6), Color(0.78, 0.4, 0.32), head, Vector3(x, 0.0, 0.0))
	return d


# --------------------------------------------------------------------------
# Kak Rozi: colourful hijab, purple baju, floral apron and skirt, broom
# --------------------------------------------------------------------------
static func build_kak_rozi(rig: Node3D) -> Dictionary:
	var skin := Color(0.72, 0.5, 0.35)
	var purple := Color(0.5, 0.26, 0.58)
	var d := humanoid(rig, {"skin": skin, "top": purple, "legs": skin, "shoe": Color(0.22, 0.14, 0.1),
		"top_w": 0.74, "top_d": 0.42, "aw": 0.17})
	var skirt := mk(cyl(0.44, 0.58, 1.05, 14), Color.WHITE, rig, Vector3(0, 0.55, 0))
	skirt.material_override = tex_mat(blotch_tex("rozi_skirt", [Color(0.1, 0.12, 0.22), Color(0.55, 0.3, 0.12),
		Color(0.1, 0.12, 0.22), Color(0.7, 0.38, 0.14)], 4, 5), "rozi_skirt", Vector3(3, 1, 1), false)
	# floral apron + pocket
	var apron := mk(box(0.64, 0.95, 0.06), Color.WHITE, rig, Vector3(0, 1.22, -0.23))
	apron.material_override = tex_mat(blotch_tex("rozi_apron", [Color(0.78, 0.62, 0.38), Color(0.62, 0.42, 0.2),
		Color(0.82, 0.68, 0.42)], 4, 9), "rozi_apron", Vector3(2, 2, 1), false)
	mk(box(0.3, 0.2, 0.04), Color(0.45, 0.28, 0.12), rig, Vector3(0, 0.95, -0.27))
	var head: Node3D = d["head"]
	face(head, true, true)
	# patterned hijab wrapped around the head and draped over the shoulders
	var hij := mk(sph(0.34, 14), Color.WHITE, head, Vector3(0, 0.03, 0.04))
	hij.material_override = tex_mat(blotch_tex("rozi_hijab", [Color(0.85, 0.25, 0.5), Color(0.2, 0.6, 0.35),
		Color(0.25, 0.4, 0.8), Color(0.95, 0.6, 0.15)], 4, 21), "rozi_hijab", Vector3(2, 2, 1), false)
	mk(sph(0.2, 8), Color(0.45, 0.45, 0.25), head, Vector3(0, 0.09, -0.19))                # inner cap peeks out
	var drape := mk(box(0.78, 0.4, 0.5), Color.WHITE, rig, Vector3(0, 1.72, 0.04))
	drape.material_override = hij.material_override
	# broom held up in the right hand
	var arm_r: Node3D = d["arm_r"]
	mk(cyl(0.03, 0.03, 1.7, 6), Color(0.55, 0.38, 0.18), arm_r, Vector3(0, -1.1, 0))
	var bristles := mk(box(0.34, 0.5, 0.2), Color(0.78, 0.6, 0.28), arm_r, Vector3(0, -2.0, 0), Vector3(0, 0, 0))
	bristles.name = "Broom"
	return d


# --------------------------------------------------------------------------
# Uncle Lim: durian seller, cream shirt, stained durian apron, towel on shoulder
# --------------------------------------------------------------------------
static func durian_prop(size: float) -> Node3D:
	var n := Node3D.new()
	mk(sph(0.3 * size, 10), Color(0.5, 0.58, 0.18), n)
	var count := 24
	for i in count:
		var yy := 1.0 - (float(i) + 0.5) / count * 2.0
		var r := sqrt(1.0 - yy * yy)
		var th := PI * (3.0 - sqrt(5.0)) * i
		var dir := Vector3(cos(th) * r, yy, sin(th) * r).normalized()
		var s := mk(cyl(0.0, 0.06 * size, 0.2 * size, 5), Color(0.4, 0.46, 0.12), n, dir * 0.33 * size)
		s.basis = Basis(Quaternion(Vector3.UP, dir))
		s.position = dir * 0.33 * size
	return n


static func build_uncle_lim(rig: Node3D) -> Dictionary:
	var skin := Color(0.72, 0.52, 0.37)
	var d := humanoid(rig, {"skin": skin, "top": Color(0.9, 0.87, 0.77), "legs": skin, "shoe": Color(0.08, 0.08, 0.08),
		"sleeve_len": 0.4, "top_w": 0.72, "top_d": 0.44, "leg_w": 0.22})
	mk(cyl(0.34, 0.4, 0.55, 12), Color(0.3, 0.19, 0.1), rig, Vector3(0, 0.93, 0))          # brown cargo shorts
	var apron := mk(box(0.66, 0.9, 0.06), Color(0.88, 0.8, 0.6), rig, Vector3(0, 1.1, -0.25))
	apron.name = "Apron"
	mk(sph(0.11, 8), Color(0.45, 0.55, 0.2), rig, Vector3(-0.1, 1.3, -0.29))                 # durian emblem
	mk(sph(0.07, 8), Color(0.95, 0.8, 0.25), rig, Vector3(0.06, 1.24, -0.29))
	mk(box(0.3, 0.2, 0.04), Color(0.78, 0.7, 0.5), rig, Vector3(0, 0.95, -0.29))             # pocket
	mk(box(0.12, 0.7, 0.14), Color(0.96, 0.96, 0.96), rig, Vector3(-0.26, 1.58, 0.02), Vector3(0, 0, 8))   # towel
	var head: Node3D = d["head"]
	face(head, true, true, true)
	mk(sph(0.29, 10), Color(0.1, 0.09, 0.09), head, Vector3(0, 0.07, 0.05))
	for x in [-0.28, 0.28]:
		mk(sph(0.06, 6), Color(0.68, 0.46, 0.33), head, Vector3(x, 0.0, 0.0))
	mk(box(0.1, 0.08, 0.2), Color(0.45, 0.45, 0.45), head, Vector3(-0.2, 0.17, 0.0))        # grey streak
	# durian clutched in the left hand
	var arm_l: Node3D = d["arm_l"]
	var dur := durian_prop(1.0)
	dur.position = Vector3(0, -0.95, -0.2)
	arm_l.add_child(dur)
	return d


# --------------------------------------------------------------------------
# Muthu: big and furious, white vest, blue shorts, flip-flops
# --------------------------------------------------------------------------
static func build_muthu(rig: Node3D) -> Dictionary:
	var skin := Color(0.78, 0.52, 0.34)
	var d := humanoid(rig, {"skin": skin, "top": Color(0.92, 0.9, 0.86), "arm": Color(0.78, 0.52, 0.34),
		"legs": skin, "shoe": Color(0.07, 0.07, 0.07), "top_w": 0.92, "top_d": 0.58,
		"leg_w": 0.28, "aw": 0.24, "sleeve_len": 1.0})
	mk(cyl(0.46, 0.54, 0.56, 14), Color(0.2, 0.27, 0.6), rig, Vector3(0, 0.88, 0))          # blue shorts
	mk(sph(0.5, 12), Color(0.92, 0.9, 0.86), rig, Vector3(0, 1.22, -0.1))                  # belly in the vest
	var head: Node3D = d["head"]
	head.scale = Vector3(1.12, 1.0, 1.05)
	face(head, true, true, true)
	mk(sph(0.285, 10), Color(0.08, 0.07, 0.07), head, Vector3(0, 0.08, 0.04))
	for x in [-0.29, 0.29]:
		mk(sph(0.07, 6), Color(0.8, 0.55, 0.37), head, Vector3(x, 0.0, 0.0))
	return d


# --------------------------------------------------------------------------
# Sapi: Muthu's brown-and-cream cow with a collar bell
# --------------------------------------------------------------------------
static func build_sapi(rig: Node3D) -> Dictionary:
	var cream := Color(0.96, 0.87, 0.77)
	var brown := Color(0.72, 0.36, 0.2)
	var pink := Color(0.93, 0.6, 0.58)
	var body := mk(box(1.0, 0.95, 1.9), Color.WHITE, rig, Vector3(0, 1.2, 0.0))
	body.material_override = tex_mat(cow_tex(), "cow", Vector3(1, 1, 1), false)
	mk(sph(0.34, 10), pink, rig, Vector3(0, 0.72, 0.6))                                    # udder
	var legs := {}
	for spec in [["leg_fl", -0.3, -0.7], ["leg_fr", 0.3, -0.7], ["leg_bl", -0.3, 0.7], ["leg_br", 0.3, 0.7]]:
		var lp := pivot(rig, Vector3(spec[1], 0.8, spec[2]), String(spec[0]).to_upper().replace("LEG_", "Leg"))
		mk(box(0.2, 0.8, 0.2), cream, lp, Vector3(0, -0.4, 0))
		mk(box(0.22, 0.12, 0.22), Color(0.2, 0.12, 0.1), lp, Vector3(0, -0.78, 0))
		legs[spec[0]] = lp
	var head := pivot(rig, Vector3(0, 1.55, -1.0), "Head")
	mk(box(0.55, 0.55, 0.6), brown, head, Vector3(0, 0, -0.15))
	mk(box(0.18, 0.5, 0.05), cream, head, Vector3(0, 0.02, -0.46))                          # white blaze
	mk(box(0.46, 0.3, 0.24), pink, head, Vector3(0, -0.14, -0.5))                           # snout
	for x in [-0.1, 0.1]:
		mk(box(0.06, 0.06, 0.04), Color(0.45, 0.2, 0.2), head, Vector3(x, -0.12, -0.63))
		mk(sph(0.06, 6), Color.WHITE, head, Vector3(x * 2.0, 0.08, -0.42))
		mk(sph(0.032, 6), Color.BLACK, head, Vector3(x * 2.0, 0.08, -0.47))
		mk(cyl(0.0, 0.07, 0.3, 6), Color(0.88, 0.8, 0.6), head, Vector3(x * 2.4, 0.33, -0.1), Vector3(0, 0, -25 if x > 0 else 25) * (1 if x > 0 else 1))
		mk(box(0.34, 0.05, 0.2), pink, head, Vector3(x * 3.1, 0.12, -0.05), Vector3(0, 0, 20 if x > 0 else -20))
	mk(box(0.6, 0.12, 0.6), Color(0.3, 0.18, 0.1), rig, Vector3(0, 1.5, -0.78))             # collar
	mk(sph(0.1, 8), Color(0.82, 0.62, 0.2), rig, Vector3(0, 1.28, -0.95))                   # bell
	var tail := pivot(rig, Vector3(0, 1.55, 0.95), "Tail")
	mk(box(0.06, 0.8, 0.06), brown, tail, Vector3(0, -0.4, 0.05), Vector3(10, 0, 0))
	mk(sph(0.1, 6), Color(0.2, 0.12, 0.1), tail, Vector3(0, -0.85, 0.1))
	legs["head"] = head
	legs["tail"] = tail
	return legs


# --------------------------------------------------------------------------
# Animations
# --------------------------------------------------------------------------
static func _track(anim: Animation, path: String, keys: Array) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, NodePath(path))
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	var i := 0
	while i < keys.size():
		anim.track_insert_key(idx, float(keys[i]), float(keys[i + 1]))
		i += 2


## Adds a looping "run" AnimationPlayer to `root`. Paths are relative to `root`
## and assume the pivots live under Body/Rig (like the mob's setup).
static func add_run_anim(root: Node3D, quad: bool, arm_up: bool = true) -> AnimationPlayer:
	var a := Animation.new()
	a.length = 0.6
	a.loop_mode = Animation.LOOP_LINEAR
	if quad:
		_track(a, "Body/Rig/LegFL:rotation:x", [0.0, 0.7, 0.3, -0.7, 0.6, 0.7])
		_track(a, "Body/Rig/LegBR:rotation:x", [0.0, 0.7, 0.3, -0.7, 0.6, 0.7])
		_track(a, "Body/Rig/LegFR:rotation:x", [0.0, -0.7, 0.3, 0.7, 0.6, -0.7])
		_track(a, "Body/Rig/LegBL:rotation:x", [0.0, -0.7, 0.3, 0.7, 0.6, -0.7])
		_track(a, "Body/Rig/Head:rotation:x", [0.0, 0.12, 0.3, -0.12, 0.6, 0.12])
		_track(a, "Body/Rig/Tail:rotation:z", [0.0, 0.4, 0.3, -0.4, 0.6, 0.4])
		_track(a, "Body/Rig:position:y", [0.0, 0.0, 0.15, 0.12, 0.3, 0.0, 0.45, 0.12, 0.6, 0.0])
	else:
		_track(a, "Body/Rig/LegL:rotation:x", [0.0, 0.9, 0.3, -0.9, 0.6, 0.9])
		_track(a, "Body/Rig/LegR:rotation:x", [0.0, -0.9, 0.3, 0.9, 0.6, -0.9])
		_track(a, "Body/Rig/ArmL:rotation:x", [0.0, -0.8, 0.3, 0.8, 0.6, -0.8])
		if arm_up:   # right arm raised, shaking whatever they grabbed at Farhan
			_track(a, "Body/Rig/ArmR:rotation:x", [0.0, 2.2, 0.15, 1.9, 0.3, 2.2, 0.45, 1.9, 0.6, 2.2])
		else:
			_track(a, "Body/Rig/ArmR:rotation:x", [0.0, 0.8, 0.3, -0.8, 0.6, 0.8])
		_track(a, "Body/Rig:position:y", [0.0, 0.0, 0.15, 0.1, 0.3, 0.0, 0.45, 0.1, 0.6, 0.0])
	var lib := AnimationLibrary.new()
	lib.add_animation("run", a)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.add_animation_library("", lib)
	ap.play("run")
	return ap


# --------------------------------------------------------------------------
# 2D art placed in the 3D world (cut from the Character Sheet / item art)
# --------------------------------------------------------------------------
static var _sprite_tex: Dictionary = {}
static var _blob_mesh: CylinderMesh
static var _blob_mat: StandardMaterial3D


static func sprite_tex(sprite_name: String) -> Texture2D:
	if not _sprite_tex.has(sprite_name):
		_sprite_tex[sprite_name] = load("res://assets/sprites/%s.png" % sprite_name)
	return _sprite_tex[sprite_name]


## A Sprite3D of `sprite_name` that is `height` metres tall with its feet on y = 0.
## Not shaded, so the painted colours stay exactly as drawn.
static func sprite(sprite_name: String, height: float, billboard: bool = false) -> Sprite3D:
	var s := Sprite3D.new()
	var tex := sprite_tex(sprite_name)
	s.texture = tex
	s.pixel_size = height / float(tex.get_height())
	s.offset = Vector2(0, tex.get_height() * 0.5)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.shaded = false
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.modulate = Color(1.0, 0.97, 0.9)
	if billboard:
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return s


## Same, but centred on its middle (for pickups that float).
static func icon(sprite_name: String, size: float) -> Sprite3D:
	var s := sprite(sprite_name, size, true)
	var tex := sprite_tex(sprite_name)
	s.offset = Vector2.ZERO
	var longest: float = maxf(tex.get_width(), tex.get_height())
	s.pixel_size = size / longest
	return s


## Soft dark disc on the ground so flat sprites feel planted in the world.
static func blob_shadow(radius: float) -> MeshInstance3D:
	if _blob_mesh == null:
		_blob_mesh = cyl(1.0, 1.0, 0.02, 20)
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.albedo_color = Color(0, 0, 0, 0.32)
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = _blob_mesh
	mi.material_override = _blob_mat
	mi.scale = Vector3(radius, 1.0, radius * 0.7)
	mi.position.y = 0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Looping run bob/sway for a sprite character. Needs Body/Rig under `root`.
static func add_sprite_anim(root: Node3D, sway: float = 0.06, bob: float = 0.14) -> AnimationPlayer:
	var a := Animation.new()
	a.length = 0.5
	a.loop_mode = Animation.LOOP_LINEAR
	_track(a, "Body/Rig:position:y", [0.0, 0.0, 0.125, bob, 0.25, 0.0, 0.375, bob, 0.5, 0.0])
	_track(a, "Body/Rig:rotation:z", [0.0, -sway, 0.25, sway, 0.5, -sway])
	var lib := AnimationLibrary.new()
	lib.add_animation("run", a)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.add_animation_library("", lib)
	ap.play("run")
	return ap


## Swap the image on a sprite made by sprite(), keeping feet on y = 0.
static func set_sprite(s: Sprite3D, sprite_name: String, height: float) -> void:
	var tex := sprite_tex(sprite_name)
	s.texture = tex
	s.pixel_size = height / float(tex.get_height())
	s.offset = Vector2(0, tex.get_height() * 0.5)
