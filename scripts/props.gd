extends RefCounted
## Blocky 3D pickups and power-ups, coloured after the item art sheets.
## Every builder returns a Node3D centred on its own origin (about 1 m big).

const Characters = preload("res://scripts/characters.gd")

static var _durian_mesh: ArrayMesh


static func make(kind: String) -> Node3D:
	match kind:
		"durian": return durian()
		"mooncake": return mooncake()
		"kek_lapis": return kek_lapis()
		"curry": return curry()
		"magnet": return magnet()
		"wau": return wau()
		"selipar": return boots()
		"sampan": return sampan(0.55)
	return Node3D.new()


static func _glow(mi: MeshInstance3D, c: Color) -> void:
	mi.material_override = Characters.mat(c, true)


# ---- pickups -------------------------------------------------------------
static func durian_mesh() -> ArrayMesh:
	if _durian_mesh:
		return _durian_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(Characters.sph(0.3, 12), 0, Transform3D.IDENTITY)
	var cone := Characters.cyl(0.0, 0.075, 0.22, 5)
	var n := 30
	for i in n:
		var yy := 1.0 - (float(i) + 0.5) / n * 2.0
		var r := sqrt(1.0 - yy * yy)
		var th := PI * (3.0 - sqrt(5.0)) * i
		var dir := Vector3(cos(th) * r, yy, sin(th) * r).normalized()
		st.append_from(cone, 0, Transform3D(Basis(Quaternion(Vector3.UP, dir)), dir * 0.34))
	_durian_mesh = st.commit()
	return _durian_mesh


static func durian() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = durian_mesh()
	mi.material_override = Characters.mat(Color(0.62, 0.68, 0.2), true)
	n.add_child(mi)
	Characters.mk(Characters.box(0.09, 0.2, 0.09), Color(0.45, 0.3, 0.15), n, Vector3(0, 0.4, 0), Vector3(0, 0, 12))
	return n


static func mooncake() -> Node3D:
	var n := Node3D.new()
	var gold := Color(0.93, 0.55, 0.16)
	var base := Characters.mk(Characters.cyl(0.36, 0.38, 0.24, 14), gold, n)
	_glow(base, gold)
	Characters.mk(Characters.cyl(0.3, 0.3, 0.05, 14), Color(0.98, 0.66, 0.24), n, Vector3(0, 0.14, 0))
	for i in 8:    # carved petals
		var a := i * TAU / 8.0
		Characters.mk(Characters.box(0.07, 0.04, 0.2), Color(0.8, 0.42, 0.1), n,
			Vector3(cos(a) * 0.17, 0.17, sin(a) * 0.17), Vector3(0, -rad_to_deg(a) + 90.0, 0))
	Characters.mk(Characters.sph(0.07, 8), Color(0.98, 0.7, 0.2), n, Vector3(0, 0.18, 0))
	for i in 12:   # ridged side
		var a2 := i * TAU / 12.0
		Characters.mk(Characters.box(0.03, 0.2, 0.05), Color(0.82, 0.45, 0.12), n,
			Vector3(cos(a2) * 0.375, 0.0, sin(a2) * 0.375), Vector3(0, -rad_to_deg(a2), 0))
	n.rotation_degrees.x = 18.0
	return n


static func kek_lapis() -> Node3D:
	var n := Node3D.new()
	Characters.mk(Characters.box(0.95, 0.04, 0.85), Color(0.3, 0.6, 0.22), n, Vector3(0, -0.3, 0))     # banana leaf
	var layers := 8
	for i in layers:
		var c := Color(0.95, 0.72, 0.18) if i % 2 == 0 else Color(0.42, 0.24, 0.12)
		Characters.mk(Characters.box(0.7, 0.07, 0.6), c, n, Vector3(0, -0.24 + i * 0.07, 0))
	var glaze := Characters.mk(Characters.box(0.72, 0.05, 0.62), Color(0.78, 0.36, 0.1), n, Vector3(0, -0.24 + layers * 0.07 + 0.01, 0))
	_glow(glaze, Color(0.78, 0.36, 0.1))
	return n


static func curry() -> Node3D:
	var n := Node3D.new()
	Characters.mk(Characters.cyl(0.42, 0.2, 0.34, 14), Color(0.96, 0.95, 0.9), n, Vector3(0, -0.05, 0))      # bowl
	Characters.mk(Characters.cyl(0.43, 0.41, 0.05, 14), Color(0.2, 0.3, 0.75), n, Vector3(0, 0.07, 0))        # blue band
	Characters.mk(Characters.cyl(0.18, 0.2, 0.06, 12), Color(0.9, 0.9, 0.85), n, Vector3(0, -0.25, 0))        # foot
	var soup := Characters.mk(Characters.cyl(0.37, 0.37, 0.04, 14), Color(0.92, 0.38, 0.1), n, Vector3(0, 0.1, 0))
	_glow(soup, Color(0.92, 0.38, 0.1))
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var potato := i % 2 == 0
		Characters.mk(Characters.box(0.15, 0.1, 0.15), Color(0.98, 0.72, 0.2) if potato else Color(0.5, 0.28, 0.14), n,
			Vector3(cos(a) * 0.15, 0.15, sin(a) * 0.15), Vector3(10, i * 40, 8))
	Characters.mk(Characters.box(0.2, 0.02, 0.09), Color(0.2, 0.5, 0.2), n, Vector3(0.05, 0.19, -0.02), Vector3(0, 30, 0))
	return n


# ---- power-ups -------------------------------------------------------------
static func magnet() -> Node3D:
	var n := Node3D.new()
	var red := Color(0.9, 0.15, 0.12)
	var silver := Color(0.8, 0.82, 0.86)
	Characters.mk(Characters.box(0.24, 0.62, 0.24), red, n, Vector3(-0.3, 0.0, 0))
	Characters.mk(Characters.box(0.24, 0.62, 0.24), red, n, Vector3(0.3, 0.0, 0))
	Characters.mk(Characters.box(0.84, 0.24, 0.24), red, n, Vector3(0, 0.34, 0))
	Characters.mk(Characters.box(0.14, 0.14, 0.24), red, n, Vector3(-0.38, 0.43, 0))
	Characters.mk(Characters.box(0.14, 0.14, 0.24), red, n, Vector3(0.38, 0.43, 0))
	Characters.mk(Characters.box(0.25, 0.2, 0.26), silver, n, Vector3(-0.3, -0.38, 0))
	Characters.mk(Characters.box(0.25, 0.2, 0.26), silver, n, Vector3(0.3, -0.38, 0))
	n.scale = Vector3.ONE * 1.2
	return n


## Hibiscus wau: black diamond-bodied kite with red flowers, gold trim and tassels.
static func wau(size: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var black := Color(0.1, 0.09, 0.09)
	var gold := Color(0.95, 0.75, 0.15)
	var red := Color(0.88, 0.2, 0.15)
	Characters.mk(Characters.box(1.5, 0.5, 0.05), black, n, Vector3(0, 0.1, 0))                    # wide upper wing
	Characters.mk(Characters.box(1.56, 0.06, 0.07), gold, n, Vector3(0, 0.36, 0))
	Characters.mk(Characters.box(1.56, 0.06, 0.07), gold, n, Vector3(0, -0.16, 0))
	Characters.mk(Characters.box(0.55, 0.4, 0.05), black, n, Vector3(0, -0.4, 0))                  # tail arrow
	Characters.mk(Characters.box(0.06, 1.3, 0.07), gold, n, Vector3(0, 0.0, 0.02))                 # spine
	Characters.mk(Characters.box(0.2, 0.25, 0.06), red, n, Vector3(0, 0.72, 0), Vector3(0, 0, 0))  # top spike
	for x in [-0.45, 0.0, 0.45]:
		var f := Characters.mk(Characters.box(0.3, 0.3, 0.06), red, n, Vector3(x, 0.1, 0.03), Vector3(0, 0, 45))
		Characters.mk(Characters.box(0.1, 0.1, 0.07), gold, f, Vector3.ZERO)
	var f2 := Characters.mk(Characters.box(0.24, 0.24, 0.06), red, n, Vector3(0, -0.4, 0.03), Vector3(0, 0, 45))
	Characters.mk(Characters.box(0.08, 0.08, 0.07), gold, f2, Vector3.ZERO)
	for x in [-0.7, 0.7]:   # gold tassels
		Characters.mk(Characters.box(0.03, 0.2, 0.03), red, n, Vector3(x, -0.32, 0.0))
		Characters.mk(Characters.box(0.16, 0.34, 0.05), gold, n, Vector3(x, -0.58, 0.0))
	n.scale = Vector3.ONE * size
	return n


## Yellow rubber boots with muddy soles.
static func boots() -> Node3D:
	var n := Node3D.new()
	var yellow := Color(0.98, 0.82, 0.12)
	var sole := Color(0.25, 0.16, 0.1)
	for x in [-0.22, 0.22]:
		var b := Node3D.new()
		b.position = Vector3(x, -0.05, 0)
		n.add_child(b)
		Characters.mk(Characters.box(0.3, 0.62, 0.3), yellow, b, Vector3(0, 0.3, 0.06))               # shaft
		Characters.mk(Characters.box(0.34, 0.06, 0.34), Color(0.9, 0.72, 0.08), b, Vector3(0, 0.62, 0.06))  # rim
		Characters.mk(Characters.box(0.3, 0.2, 0.52), yellow, b, Vector3(0, 0.1, -0.08))               # foot
		Characters.mk(Characters.box(0.34, 0.08, 0.58), sole, b, Vector3(0, -0.04, -0.08))             # sole
		for i in 3:
			Characters.mk(Characters.box(0.1, 0.05, 0.1), Color(0.5, 0.33, 0.16), b, Vector3(-0.08 + i * 0.08, 0.12 + i % 2 * 0.06, -0.28))
	n.position.y = 0.0
	n.scale = Vector3.ONE * 1.1
	return n


## Wooden sampan (boat). `size` scales it: ~0.55 as a pickup, 1.0 as the ride.
static func sampan(size: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var plank := Color(0.58, 0.35, 0.18)
	var dark := Color(0.4, 0.24, 0.12)
	var light := Color(0.75, 0.52, 0.3)
	Characters.mk(Characters.box(0.9, 0.12, 2.8), dark, n, Vector3(0, 0.0, 0))                        # keel / floor
	Characters.mk(Characters.box(0.1, 0.5, 2.7), plank, n, Vector3(-0.5, 0.25, 0), Vector3(0, 0, 10))  # hull sides
	Characters.mk(Characters.box(0.1, 0.5, 2.7), plank, n, Vector3(0.5, 0.25, 0), Vector3(0, 0, -10))
	Characters.mk(Characters.box(0.9, 0.12, 2.4), light, n, Vector3(0, 0.1, 0))                       # deck boards
	for z in [-0.6, 0.6]:
		Characters.mk(Characters.box(1.05, 0.08, 0.2), light, n, Vector3(0, 0.38, z))                  # benches
	for z in [-1.4, 1.4]:                                                                              # raised bow and stern
		Characters.mk(Characters.box(0.7, 0.6, 0.18), plank, n, Vector3(0, 0.4, z), Vector3(18 if z < 0.0 else -18, 0, 0))
		Characters.mk(Characters.box(0.18, 0.2, 0.22), dark, n, Vector3(0, 0.75, z * 1.04))
	Characters.mk(Characters.cyl(0.03, 0.03, 1.5, 6), light, n, Vector3(0.55, 0.7, 0.5), Vector3(0, 0, 25))   # paddle
	Characters.mk(Characters.box(0.18, 0.4, 0.04), light, n, Vector3(0.9, 0.18, 0.5), Vector3(0, 0, 25))
	n.scale = Vector3.ONE * size
	return n
